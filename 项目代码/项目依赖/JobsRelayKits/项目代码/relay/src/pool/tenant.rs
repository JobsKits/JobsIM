//! Ephemeral delegation: only the trusted operator may mint or stop a tenant.
//! The process stores a digest, not the bearer. Restart invalidates every delegation.
use super::*;
use tokio::sync::{RwLock, RwLockReadGuard};

pub(super) struct Key {
    digest: [u8; 32],
    expires: u64,
    deadline: Instant,
}
impl Key {
    fn live(&self) -> bool {
        now() < self.expires && Instant::now() < self.deadline
    }
}

type Keys = HashMap<String, Key>;
pub(super) type Bucket = RwLock<Keys>;
pub(super) struct Permit<'a> {
    _guard: RwLockReadGuard<'a, Keys>,
    pub expires: u64,
    pub deadline: Instant,
}

fn valid_tenant(t: &str) -> bool {
    valid(t) && t != crate::diagnostic::TENANT
}
impl Engine {
    fn bucket(&self, tenant: &str) -> &Bucket {
        let i = Sha256::digest(tenant.as_bytes())[0] as usize;
        &self.delegations[i % self.delegations.len()]
    }
    pub(super) async fn access<'a>(
        &'a self,
        h: &HeaderMap,
        tenant: &str,
    ) -> std::result::Result<Permit<'a>, Code> {
        if !valid_tenant(tenant) {
            return Err(Code::BAD_REQUEST);
        }
        let secret = h
            .get("authorization")
            .and_then(|v| v.to_str().ok())
            .and_then(|v| v.strip_prefix("Bearer "))
            .ok_or(Code::UNAUTHORIZED)?;
        let guard = self.bucket(tenant).read().await;
        let mut expires = now() + self.spec.ttl;
        let mut deadline = Instant::now() + Duration::from_secs(self.spec.ttl);
        if self.authorize(h, false).is_err() {
            let key = guard.get(tenant).ok_or(Code::FORBIDDEN)?;
            let digest: [u8; 32] = Sha256::digest(secret.as_bytes()).into();
            if !bool::from(key.digest.ct_eq(&digest)) || !key.live() {
                return Err(Code::FORBIDDEN);
            }
            expires = expires.min(key.expires);
            deadline = deadline.min(key.deadline);
        }
        Ok(Permit {
            _guard: guard,
            expires,
            deadline,
        })
    }
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub(super) struct Grant {
    tenant: String,
    seconds: u64,
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub(super) struct Stop {
    tenant: String,
}
pub(super) async fn grant(State(p): State<Pool>, h: HeaderMap, Json(req): Json<Grant>) -> Reply {
    p.authorize(&h, false)?;
    if !valid_tenant(&req.tenant) || !(30..=3600).contains(&req.seconds) {
        return Err(Code::BAD_REQUEST);
    }
    let mut keys = p.bucket(&req.tenant).write().await;
    keys.retain(|_, k| k.live());
    if keys.contains_key(&req.tenant) {
        return Err(Code::CONFLICT);
    }
    if keys.len() >= 64 {
        return Err(Code::TOO_MANY_REQUESTS);
    }
    let secret = token();
    let expires = now() + req.seconds;
    let key = Key {
        digest: Sha256::digest(secret.as_bytes()).into(),
        expires,
        deadline: Instant::now() + Duration::from_secs(req.seconds),
    };
    keys.insert(req.tenant.clone(), key);
    Ok(Json(
        json!({"tenant":req.tenant,"token":secret,"expires":expires,"api_port":p.spec.port,"production":p.spec.production}),
    ))
}
pub(super) async fn stop(State(p): State<Pool>, h: HeaderMap, Json(req): Json<Stop>) -> Reply {
    p.authorize(&h, false)?;
    if !valid_tenant(&req.tenant) {
        return Err(Code::BAD_REQUEST);
    }
    // Block new starts and let all in-flight requests for this tenant finish before retirement.
    let mut keys = p.bucket(&req.tenant).write().await;
    let disabled = keys.remove(&req.tenant).is_some();
    p.journal
        .retire_tenant(&req.tenant)
        .map_err(|_| Code::SERVICE_UNAVAILABLE)?;
    let removed = {
        let mut map = p.map();
        let before = map.len();
        map.retain(|_, route| route.tenant != req.tenant);
        before - map.len()
    };
    p.recover().await.map_err(|_| Code::SERVICE_UNAVAILABLE)?;
    let pending = p
        .journal
        .pending_tenant(&req.tenant)
        .map_err(|_| Code::SERVICE_UNAVAILABLE)?;
    Ok(Json(
        json!({"keyRemoved":disabled,"retiredSessions":removed,"pending":pending}),
    ))
}
impl Journal {
    fn retire_tenant(&self, tenant: &str) -> Result<()> {
        self.db()?
            .execute("UPDATE assignments SET retry_at=0 WHERE tenant=?", [tenant])?;
        Ok(())
    }
    fn pending_tenant(&self, tenant: &str) -> Result<i64> {
        Ok(self.db()?.query_row(
            "SELECT count(*) FROM assignments WHERE tenant=?",
            [tenant],
            |r| r.get(0),
        )?)
    }
}

pub async fn manage(
    path: &Path,
    production: bool,
    tenant: &str,
    output: Option<&Path>,
    seconds: u64,
) -> Result<Value> {
    private_file(path)?;
    let spec: Spec =
        serde_json::from_slice(&fs::read(path)?).context("invalid pool configuration")?;
    spec.validate()?;
    ensure!(
        spec.production == production && valid_tenant(tenant),
        "pool mode or tenant invalid"
    );
    let (op, body) = if let Some(out) = output {
        ensure!(
            !out.try_exists()? && (30..=3600).contains(&seconds),
            "require new private output and 30..3600 seconds"
        );
        ("tenant-grant", json!({"tenant":tenant,"seconds":seconds}))
    } else {
        ("tenant-stop", json!({"tenant":tenant}))
    };
    let response = timeout(
        Duration::from_secs(11),
        local_api(spec.port, &spec.service_token, op, Some(body)),
    )
    .await??;
    if let Some(out) = output {
        ensure!(
            response["tenant"] == tenant
                && response["production"] == production
                && response["api_port"] == spec.port
                && response["expires"]
                    .as_u64()
                    .is_some_and(|t| t > now() && t <= now() + seconds)
                && response["token"]
                    .as_str()
                    .is_some_and(|s| s.len() == 43 && valid(s)),
            "bad grant"
        );
        Config::write_private(&response, out)
            .context("write failed; use tenant-stop to invalidate the grant or wait for expiry")?;
        Ok(json!({"granted":true,"expires":response["expires"]}))
    } else {
        // Print only the expected non-sensitive fields of the peer response.
        Ok(
            json!({"keyRemoved":response["keyRemoved"].as_bool().context("missing key state")?,
            "retiredSessions":response["retiredSessions"].as_u64().context("missing sessions")?,
            "pending":response["pending"].as_u64().context("missing pending")?}),
        )
    }
}
