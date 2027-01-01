use super::{config::Config, state::*};
use axum::{
    extract::{DefaultBodyLimit, Request, State},
    http::{HeaderMap, StatusCode as Status},
    middleware::{self, Next},
    response::{Html, IntoResponse, Response},
    routing::{get, post},
    Json, Router,
};
use serde::Deserialize;
use serde_json::{json, Value};
use std::time::Duration;
use subtle::ConstantTimeEq;
use tower_http::services::ServeDir;
type Reply = Result<Json<Value>, Status>;
fn access(h: &HeaderMap, c: &Config, role: &str) -> Result<(), Status> {
    let key = h
        .get("authorization")
        .and_then(|v| v.to_str().ok())
        .and_then(|v| v.strip_prefix("Bearer "))
        .ok_or(Status::UNAUTHORIZED)?;
    let matches = |t: &str| bool::from(key.as_bytes().ct_eq(t.as_bytes()));
    if matches(&c.admin_token)
        || (role == "issue" && matches(&c.issuer_token))
        || (role == "observe" && matches(&c.observer_token))
    {
        Ok(())
    } else {
        Err(Status::FORBIDDEN)
    }
}
pub(crate) async fn local_only(State(port): State<u16>, req: Request, next: Next) -> Response {
    let headers = req.headers();
    let host = headers
        .get("host")
        .and_then(|x| x.to_str().ok())
        .unwrap_or_default();
    if !(host == format!("localhost:{port}") || host == format!("127.0.0.1:{port}"))
        || headers
            .get("origin")
            .is_some_and(|v| v.as_bytes() != format!("http://{host}").as_bytes())
        || headers
            .get("sec-fetch-site")
            .is_some_and(|v| v != "same-origin" && v != "none")
    {
        return Status::FORBIDDEN.into_response();
    }
    let mut r = next.run(req).await;
    for (k, v) in [
        ("x-content-type-options", "nosniff"),
        ("cache-control", "no-store"),
        ("x-frame-options", "DENY"),
        ("referrer-policy", "no-referrer"),
        ("cross-origin-resource-policy", "same-origin"),
    ] {
        r.headers_mut().insert(k, v.parse().unwrap());
    }
    r
}
async fn status(State(s): State<Shared>, h: HeaderMap) -> Reply {
    let state = s.lock().unwrap();
    access(&h, &state.cfg, "observe")?;
    let mut status = state.status();
    status["role"] = json!(if access(&h, &state.cfg, "admin").is_ok() {
        "admin"
    } else {
        "observer"
    });
    status["site"] = json!(state.cfg.site_dir.is_some());
    Ok(Json(status))
}
async fn issue(State(s): State<Shared>, h: HeaderMap, Json(req): Json<Issue>) -> Reply {
    let mut state = s.lock().unwrap();
    access(&h, &state.cfg, "issue")?;
    if !state.api_budget.take(1) {
        return Err(Status::TOO_MANY_REQUESTS);
    }
    if state.draining && req.policy != "direct" {
        return Err(Status::SERVICE_UNAVAILABLE);
    }
    state
        .issue(req)
        .map(Json)
        .map_err(|_| Status::UNPROCESSABLE_ENTITY)
}
#[derive(Deserialize)]
struct Revoke {
    tenant: String,
    session: String,
    subjects: Option<[String; 2]>,
    #[serde(default)]
    cancel_lease: bool,
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Lease {
    tenant: String,
    session: String,
    transport: String,
    instance: String,
    accept_until: u64,
    expires: u64,
    subjects: [String; 2],
}
// Both endpoints are issued under the same node lock. A partial pair is never returned.
async fn lease(State(s): State<Shared>, h: HeaderMap, Json(req): Json<Lease>) -> Reply {
    let mut core = s.lock().unwrap();
    access(&h, &core.cfg, "issue")?;
    if !core.api_budget.take(2) {
        return Err(Status::TOO_MANY_REQUESTS);
    }
    let clock = super::config::now();
    if !(clock..=clock + 5).contains(&req.accept_until)
        || !matches!(req.transport.as_str(), "udp" | "tcp" | "tls")
        || core
            .cancelled
            .contains_key(&(req.tenant.clone(), req.session.clone()))
    {
        return Err(Status::CONFLICT);
    }
    if req.instance != core.instance
        || core.draining
        || core.allocations.len() + core.reserved() + 2 > core.cfg.effective_capacity()
    {
        return Err(Status::SERVICE_UNAVAILABLE);
    }
    if core
        .grants
        .values()
        .any(|g| g.tenant == req.tenant && g.session == req.session)
    {
        return Err(Status::CONFLICT);
    }
    let expires = req.expires.min(super::config::now() + core.cfg.ttl);
    let mut endpoints = Vec::new();
    if req.subjects[0] == req.subjects[1] {
        return Err(Status::BAD_REQUEST);
    }
    for side in req.subjects {
        let result = core.issue_until(
            Issue {
                tenant: req.tenant.clone(),
                subject: side,
                session: req.session.clone(),
                transport: req.transport.clone(),
                provider: "native".into(),
                policy: "relay".into(),
            },
            expires,
            true,
        );
        match result {
            Ok(endpoint) => endpoints.push(endpoint),
            Err(_) => {
                core.revoke(&req.tenant, &req.session);
                return Err(Status::UNPROCESSABLE_ENTITY);
            }
        }
    }
    Ok(Json(
        json!({"peers":endpoints,"expires":expires,"instance":core.instance}),
    ))
}
async fn session(State(s): State<Shared>, h: HeaderMap, Json(r): Json<Revoke>) -> Reply {
    let state = s.lock().unwrap();
    access(&h, &state.cfg, "issue")?;
    let t = super::config::now();
    let active = match r.subjects {
        Some(subjects) => {
            subjects[0] != subjects[1]
                && subjects.iter().all(|s| {
                    state.grants.values().any(|g| {
                        g.expires > t
                            && g.tenant == r.tenant
                            && g.session == r.session
                            && g.subject == *s
                            && g.kind == GrantKind::Native
                    })
                })
        }
        None => state.session_active(&r.tenant, &r.session, t),
    };
    Ok(Json(json!({"active":active,"instance":state.instance})))
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct NewPair {
    transport: String,
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct EndPair {
    session: String,
}
async fn tickets(State(s): State<Shared>, h: HeaderMap, Json(req): Json<NewPair>) -> Reply {
    let mut state = s.lock().unwrap();
    access(&h, &state.cfg, "admin")?;
    if state.draining {
        return Err(Status::SERVICE_UNAVAILABLE);
    }
    state
        .create_pair(&req.transport)
        .map(Json)
        .map_err(|_| Status::UNPROCESSABLE_ENTITY)
}
async fn finish(State(s): State<Shared>, h: HeaderMap, Json(req): Json<EndPair>) -> Reply {
    let mut state = s.lock().unwrap();
    access(&h, &state.cfg, "admin")?;
    state
        .end_pair(&req.session)
        .map(Json)
        .map_err(|_| Status::NOT_FOUND)
}
async fn revoke(State(s): State<Shared>, h: HeaderMap, Json(r): Json<Revoke>) -> Reply {
    let mut state = s.lock().unwrap();
    access(&h, &state.cfg, "issue")?;
    if r.tenant == crate::diagnostic::TENANT {
        return Err(Status::FORBIDDEN);
    }
    let (closed, external) = state.revoke(&r.tenant, &r.session);
    if r.cancel_lease {
        // A delayed issuance must not revive a lease already acknowledged as cancelled.
        if state.cancelled.len() >= 8192 {
            return Err(Status::SERVICE_UNAVAILABLE);
        }
        state
            .cancelled
            .insert((r.tenant, r.session), super::config::now() + 10);
    }
    Ok(Json(
        json!({"closed":closed,"externalMayRemain":external,"cancelled":r.cancel_lease}),
    ))
}
async fn drain(State(s): State<Shared>, h: HeaderMap) -> Reply {
    set_drain(s, h, true)
}
async fn resume(State(s): State<Shared>, h: HeaderMap) -> Reply {
    set_drain(s, h, false)
}
fn set_drain(s: Shared, h: HeaderMap, flag: bool) -> Reply {
    let mut state = s.lock().unwrap();
    access(&h, &state.cfg, "admin")?;
    state.draining = flag;
    Ok(Json(state.status()))
}
async fn rotate(State(s): State<Shared>, h: HeaderMap) -> Reply {
    let mut state = s.lock().unwrap();
    access(&h, &state.cfg, "admin")?;
    state.cfg.secret = super::config::token();
    Ok(Json(
        json!({"rotated":true,"previousGrants":"until expiration or revocation"}),
    ))
}
async fn debug(State(s): State<Shared>, h: HeaderMap) -> Reply {
    let m = s.lock().unwrap();
    if m.cfg.production || h.get("x-jobs-debug").is_none_or(|v| v != "local") {
        return Err(Status::NOT_FOUND);
    }
    Ok(Json(json!({"token":m.cfg.admin_token})))
}
pub fn router(c: &Config, shared: Shared) -> anyhow::Result<Router> {
    let mut app = Router::new()
        .route(
            "/",
            get(|| async { Html(include_str!("../Web/index.html")) }),
        )
        .route("/v1/status", get(status))
        .route("/v1/ice", post(issue))
        .route("/v1/lease", post(lease))
        .route("/v1/revoke", post(revoke))
        .route("/v1/session", post(session))
        .route("/v1/drain", post(drain))
        .route("/v1/resume", post(resume))
        .route("/v1/tickets", post(tickets))
        .route("/v1/finish", post(finish))
        .route("/v1/rotate", post(rotate));
    if !c.production {
        app = app.route("/v1/debug", get(debug)).route(
            "/demo",
            get(|| async { Html(include_str!("../../../.测试/接入验证/Web/demo.html")) }),
        );
    }
    if let Some(path) = &c.site_dir {
        anyhow::ensure!(
            path.is_absolute() && path.join("index.html").is_file(),
            "JR_SITE_DIR must contain index.html"
        );
        app = app.nest_service("/site", ServeDir::new(path));
    }
    Ok(app
        .with_state(shared.clone())
        .layer(DefaultBodyLimit::max(4096))
        .layer(tower_http::timeout::TimeoutLayer::with_status_code(
            Status::REQUEST_TIMEOUT,
            Duration::from_secs(10),
        ))
        .layer(middleware::from_fn_with_state(c.api_port, local_only)))
}
