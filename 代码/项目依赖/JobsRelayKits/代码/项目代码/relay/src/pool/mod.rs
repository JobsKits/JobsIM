//! An independent local control endpoint. Only short-lived TURN credentials reach callers.
mod journal;
mod quota;
mod routes;
mod tenant;
pub use tenant::manage;
#[cfg(test)]
mod tests;
use crate::{
    api::local_only,
    config::{now, token, Config},
    probe::local_api,
};
use anyhow::{ensure, Context, Result};
use axum::{
    extract::{DefaultBodyLimit, State},
    http::{HeaderMap, StatusCode as Code},
    middleware,
    response::Html,
    routing::{get, post},
    Json, Router,
};
use journal::Journal;
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use sha2::{Digest, Sha256};
use std::{
    collections::{HashMap, HashSet},
    fs,
    path::{Path, PathBuf},
    sync::{Arc, Mutex},
    time::{Duration, Instant},
};
use subtle::ConstantTimeEq;
use tokio::{net::TcpListener, task::JoinSet, time::timeout};
use tower_http::timeout::TimeoutLayer;

#[derive(Clone, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
struct Node {
    name: String,
    api_port: u16,
    issuer_token: String,
    observer_token: String,
}
#[derive(Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
struct Spec {
    id: String,
    port: u16,
    production: bool,
    service_token: String,
    observer_token: String,
    nodes: Vec<Node>,
    ttl: u64,
    #[serde(default = "tenant_default")]
    tenant_limit: usize,
    #[serde(default = "subject_default")]
    subject_limit: usize,
}
fn tenant_default() -> usize {
    128
}
fn subject_default() -> usize {
    8
}
#[derive(Clone)]
struct Route {
    node: String,
    instance: String,
    tenant: String,
    lease: String,
    transport: String,
    subjects: [String; 2],
    generation: u32,
    expires: u64,
    deadline: Instant,
}
struct Engine {
    spec: Spec,
    journal: Journal,
    sessions: Mutex<HashMap<String, Route>>,
    delegations: Vec<tenant::Bucket>,
    // Operations on a session serialize. No network await holds the database or map lock.
    gates: Vec<tokio::sync::Mutex<()>>,
    capacity: tokio::sync::Semaphore,
}
type Pool = Arc<Engine>;
type Reply = std::result::Result<Json<Value>, Code>;
fn valid(text: &str) -> bool {
    (1..=64).contains(&text.len())
        && text
            .bytes()
            .all(|x| x.is_ascii_alphanumeric() || b"-_.".contains(&x))
}
fn private_file(path: &Path) -> Result<()> {
    let meta = fs::symlink_metadata(path)?;
    ensure!(meta.is_file(), "regular private file required");
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        ensure!(
            meta.permissions().mode() & 0o077 == 0,
            "private 0600 file required"
        );
    }
    Ok(())
}
impl Spec {
    fn validate(&self) -> Result<()> {
        ensure!(
            self.tenant_limit > 0 && self.subject_limit > 0,
            "pool quotas must be positive"
        );
        ensure!(
            (2..=8).contains(&self.nodes.len()) && self.port > 0 && (30..=600).contains(&self.ttl),
            "need 2..8 distinct nodes and a valid port and TTL"
        );
        let mut ports = HashSet::from([self.port]);
        let mut names = HashSet::new();
        let mut keys = HashSet::new();
        let mut add = |s: &str| {
            s.len() >= 32 && s.bytes().all(|b| b.is_ascii_graphic()) && keys.insert(s.to_owned())
        };
        ensure!(
            add(&self.service_token) && add(&self.observer_token) && add(&self.id),
            "invalid pool credentials"
        );
        for n in &self.nodes {
            ensure!(
                valid(&n.name)
                    && names.insert(&n.name)
                    && n.api_port > 0
                    && ports.insert(n.api_port)
                    && add(&n.issuer_token)
                    && add(&n.observer_token),
                "duplicate or invalid node"
            );
        }
        Ok(())
    }
    fn identity(&self) -> String {
        let mut h = Sha256::new();
        h.update(format!("{}:{}:{}", self.id, self.port, self.production));
        for n in &self.nodes {
            h.update(format!(":{}:{}", n.name, n.api_port));
        }
        format!("{:x}", h.finalize())
    }
}
pub fn init(file: &Path, port: u16, paths: &[PathBuf], production: bool) -> Result<()> {
    ensure!(
        (2..=8).contains(&paths.len()),
        "supply --node twice or up to eight times"
    );
    let mut spec = Spec {
        id: token(),
        port,
        production,
        service_token: token(),
        observer_token: token(),
        ttl: 300,
        nodes: Vec::new(),
        tenant_limit: usize::MAX,
        subject_limit: usize::MAX,
    };
    for (i, path) in paths.iter().enumerate() {
        let c = Config::load(path)?;
        ensure!(
            c.production == production,
            "mixed debug and production nodes"
        );
        spec.ttl = spec.ttl.min(c.ttl);
        spec.tenant_limit = spec.tenant_limit.min(c.tenant_limit);
        spec.subject_limit = spec.subject_limit.min(c.subject_limit);
        spec.nodes.push(Node {
            name: format!("n{}", i + 1),
            api_port: c.api_port,
            issuer_token: c.issuer_token,
            observer_token: c.observer_token,
        });
    }
    spec.validate()?;
    Config::write_private(&spec, file)
}
impl Engine {
    fn authorize(&self, h: &HeaderMap, observe: bool) -> std::result::Result<(), Code> {
        let key = h
            .get("authorization")
            .and_then(|v| v.to_str().ok())
            .and_then(|s| s.strip_prefix("Bearer "))
            .ok_or(Code::UNAUTHORIZED)?;
        if bool::from(key.as_bytes().ct_eq(self.spec.service_token.as_bytes()))
            || (observe && bool::from(key.as_bytes().ct_eq(self.spec.observer_token.as_bytes())))
        {
            Ok(())
        } else {
            Err(Code::FORBIDDEN)
        }
    }
    fn node(&self, name: &str) -> Option<&Node> {
        self.spec.nodes.iter().find(|n| n.name == name)
    }
    fn map(&self) -> std::sync::MutexGuard<'_, HashMap<String, Route>> {
        self.sessions.lock().expect("route mutex")
    }
    async fn inspect(&self) -> Vec<Snapshot> {
        let mut tasks = JoinSet::new();
        for node in &self.spec.nodes {
            let node = node.clone();
            let production = self.spec.production;
            tasks.spawn(async move { node.inspect(production).await });
        }
        let mut all = Vec::new();
        while let Some(Ok(result)) = tasks.join_next().await {
            all.push(result);
        }
        all.sort_by_key(|s| (!s.ready, s.load, s.node.name.clone()));
        all
    }
    async fn recover(&self) -> Result<()> {
        // Release every reachable batch, including queues larger than a single retry window.
        let until = Instant::now() + Duration::from_secs(5);
        while self.journal.waiting()? && Instant::now() < until {
            self.cleanup(None).await?;
        }
        Ok(())
    }
    async fn cleanup(&self, id: Option<&str>) -> Result<u64> {
        let mut jobs = JoinSet::new();
        for entry in self.journal.due(id, now())? {
            let Some(node) = self.node(&entry.node).cloned() else {
                continue;
            };
            jobs.spawn(async move {
                let answer = node
                    .post(
                        "revoke",
                        json!({"tenant":entry.tenant,"session":entry.lease,"cancel_lease":true}),
                    )
                    .await
                    .ok()?;
                Some((entry.lease, cancellation_ack(&answer)?))
            });
        }
        let mut closed = 0;
        while let Some(task) = jobs.join_next().await {
            if let Ok(Some((lease, n))) = task {
                if self.journal.completed(&lease)? {
                    closed += n;
                }
            }
        }
        Ok(closed)
    }
}
// Legacy nodes confirm by returning both counters. A negative or malformed
// cancellation flag, when present, never counts as a positive acknowledgement.
fn cancellation_ack(answer: &Value) -> Option<u64> {
    if answer.get("cancelled").is_some_and(|flag| flag != true)
        || answer["externalMayRemain"].as_u64() != Some(0)
    {
        return None;
    }
    answer["closed"].as_u64().filter(|n| *n <= 65535)
}
struct Snapshot {
    node: Node,
    raw: Value,
    ready: bool,
    load: u64,
}
impl Node {
    async fn post(&self, endpoint: &str, body: Value) -> Result<Value> {
        timeout(
            Duration::from_millis(850),
            local_api(self.api_port, &self.issuer_token, endpoint, Some(body)),
        )
        .await?
    }
    async fn inspect(self, production: bool) -> Snapshot {
        let sample = timeout(
            Duration::from_millis(750),
            local_api(self.api_port, &self.observer_token, "status", None),
        )
        .await;
        let raw = sample.ok().and_then(Result::ok).unwrap_or(Value::Null);
        let capacity = raw["capacity"].as_u64().unwrap_or(0);
        let used = raw["active"]
            .as_u64()
            .unwrap_or(u64::MAX)
            .saturating_add(raw["reserved"].as_u64().unwrap_or(u64::MAX));
        let ready = raw["production"] == production
            && raw["role"] == "observer"
            && raw["draining"] == false
            && raw["instance"].is_string()
            && raw["sampleAt"]
                .as_u64()
                .is_some_and(|t| t.abs_diff(now()) <= 5)
            && used.saturating_add(2) <= capacity
            && capacity > 0;
        let load = used.saturating_mul(10000) / capacity.max(1);
        Snapshot {
            node: self,
            ready,
            load,
            raw,
        }
    }
}
async fn status(State(p): State<Pool>, h: HeaderMap) -> Reply {
    p.authorize(&h, true)?;
    let nodes:Vec<_>=p.inspect().await.into_iter().map(|s|json!({
        "name":s.node.name,"ready":s.ready,"reachable":s.raw["instance"].is_string(),
        "draining":s.raw["draining"],"active":s.raw["active"],"capacity":s.raw["capacity"],
        "reserved":s.raw["reserved"],"stats":s.raw["stats"],"grants":s.raw["grants"],"sampleAt":s.raw["sampleAt"]
    })).collect();
    let pending = p
        .journal
        .count(None)
        .map_err(|_| Code::SERVICE_UNAVAILABLE)?;
    let count = p.map().len();
    let quota = p
        .journal
        .quota_status(&p.spec)
        .map_err(|_| Code::SERVICE_UNAVAILABLE)?;
    Ok(Json(
        json!({"nodes":nodes,"sessions":count,"pending":pending,"quota":quota,"production":p.spec.production,"sampleAt":now()}),
    ))
}
async fn debug(State(p): State<Pool>, h: HeaderMap) -> Reply {
    if p.spec.production || h.get("x-jobs-debug").is_none_or(|x| x != "local") {
        return Err(Code::NOT_FOUND);
    }
    Ok(Json(json!({"token":p.spec.service_token})))
}
pub async fn serve(path: &Path, production: bool) -> Result<()> {
    private_file(path)?;
    let spec: Spec =
        serde_json::from_slice(&fs::read(path)?).context("invalid pool configuration")?;
    spec.validate()?;
    ensure!(spec.production == production, "pool mode mismatch");
    let port = spec.port;
    let listener = TcpListener::bind((std::net::Ipv4Addr::LOCALHOST, port)).await?;
    let mut file = path.as_os_str().to_owned();
    file.push(".routes.sqlite");
    let file = PathBuf::from(file);
    let journal = Journal::open(&file, &spec.identity())?;
    let pool = Arc::new(Engine {
        spec,
        journal,
        sessions: Default::default(),
        delegations: (0..64).map(|_| tenant::Bucket::default()).collect(),
        gates: (0..128).map(|_| tokio::sync::Mutex::new(())).collect(),
        capacity: tokio::sync::Semaphore::new(48),
    });
    let mut router = Router::new()
        .route("/v1/tenant-grant", post(tenant::grant))
        .route("/v1/tenant-stop", post(tenant::stop))
        .route("/v1/start", post(routes::start))
        .route("/v1/switch", post(routes::switch))
        .route("/v1/session", post(routes::session))
        .route("/v1/revoke", post(routes::revoke))
        .route("/v1/status", get(status));
    if !production {
        router = router.route("/v1/debug", get(debug)).route(
            "/pool-demo",
            get(|| async { Html(include_str!("../../Web/pool.html")) }),
        );
    }
    let app = router
        .with_state(pool.clone())
        .layer(DefaultBodyLimit::max(4096))
        .layer(TimeoutLayer::with_status_code(
            Code::REQUEST_TIMEOUT,
            Duration::from_secs(9),
        ))
        .layer(middleware::from_fn_with_state(port, local_only));
    pool.journal.sweep(now())?;
    pool.recover().await?;
    let cleanup = async {
        loop {
            let expired: Vec<_> = pool
                .map()
                .iter()
                .filter(|(_, r)| !r.live())
                .map(|(key, _)| key.clone())
                .collect();
            for key in expired {
                if let Ok(_guard) = pool.gate(&key).try_lock() {
                    if pool.map().get(&key).is_some_and(|r| !r.live()) {
                        pool.journal.retire(&key)?;
                        pool.map().remove(&key);
                    }
                }
            }
            pool.journal.sweep(now())?;
            pool.cleanup(None).await?;
            tokio::time::sleep(Duration::from_secs(1)).await;
        }
        #[allow(unreachable_code)]
        anyhow::Ok(())
    };
    println!(
        "JobsRelayKits pool http://127.0.0.1:{port} · {} nodes",
        pool.spec.nodes.len()
    );
    let shutdown = async {
        let _ = tokio::signal::ctrl_c().await;
    };
    tokio::select! {
        result=axum::serve(listener,app).with_graceful_shutdown(shutdown)=>result?,
        result=cleanup=>result?,
    }
    pool.journal.retire_all()?;
    pool.recover().await?;
    let pending = pool.journal.count(None)?;
    if pending > 0 {
        eprintln!("pending releases retained in journal: {pending}");
    }
    Ok(())
}
