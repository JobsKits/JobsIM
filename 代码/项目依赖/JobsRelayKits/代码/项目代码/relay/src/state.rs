use super::config::{now, token, Config};
use anyhow::{ensure, Result};
use base64::{engine::general_purpose::STANDARD, Engine};
use hmac::{Hmac, Mac};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use sha1::Sha1;
use sha2::Sha256;
use std::{
    collections::HashMap,
    net::{IpAddr, SocketAddr},
    sync::{Arc, Mutex},
    time::Instant,
};
use tokio::{net::UdpSocket, sync::mpsc::Sender, task::JoinHandle};

#[derive(Clone, Copy, Hash, PartialEq, Eq, Debug)]
pub struct Client {
    pub transport: &'static str,
    pub addr: SocketAddr,
    pub stream: u64,
}
#[derive(Clone)]
pub enum Sink {
    Udp(Arc<UdpSocket>, SocketAddr),
    Stream(Sender<Vec<u8>>),
}
impl Sink {
    pub async fn send(&self, mut bytes: Vec<u8>) -> bool {
        match self {
            Self::Udp(s, addr) => s.send_to(&bytes, *addr).await.is_ok(),
            Self::Stream(out) => {
                bytes.resize((bytes.len() + 3) & !3, 0);
                out.try_send(bytes).is_ok()
            }
        }
    }
}
pub struct Allocation {
    pub socket: Arc<UdpSocket>,
    pub public: SocketAddr,
    pub sink: Sink,
    pub username: String,
    pub tenant: String,
    pub subject: String,
    pub tx: [u8; 12],
    pub expires: u64,
    pub permissions: HashMap<IpAddr, u64>,
    pub channels: HashMap<u16, (SocketAddr, u64)>,
    pub receiver: JoinHandle<()>,
    pub traffic: Budget,
    pub control: Budget,
}
impl Drop for Allocation {
    fn drop(&mut self) {
        self.receiver.abort()
    }
}
impl Allocation {
    pub fn allowed(&self, p: SocketAddr, t: u64) -> bool {
        self.expires > t && self.permissions.get(&p.ip()).is_some_and(|end| *end > t)
    }
}
pub struct Budget {
    since: Instant,
    remaining: usize,
    max: usize,
}
impl Budget {
    pub fn new(max: usize) -> Self {
        Self {
            since: Instant::now(),
            remaining: max,
            max,
        }
    }
    pub fn take(&mut self, n: usize) -> bool {
        if self.since.elapsed().as_secs() > 0 {
            self.remaining = self.max;
            self.since = Instant::now();
        }
        if n > self.remaining {
            return false;
        }
        self.remaining -= n;
        true
    }
}
#[derive(Serialize, Default)]
pub struct Counters {
    pub bindings: u64,
    pub challenges: u64,
    pub auth_denied: u64,
    pub invalid: u64,
    pub allocated: u64,
    pub permission_grants: u64,
    pub channel_binds: u64,
    pub released: u64,
    pub expired: u64,
    pub revoked: u64,
    pub refreshes: u64,
    pub denied_peers: u64,
    pub quota_denied: u64,
    pub to_peer: u64,
    pub from_peer: u64,
    pub drops: u64,
    pub io_errors: u64,
    pub admission_limited: u64,
    pub control_limited: u64,
    pub ingress_limited: u64,
    pub media_queued: u64,
    pub media_dequeued: u64,
    pub queue_overflow: u64,
    pub queue_expired: u64,
    pub queue_cancelled: u64,
    pub queue_max_wait_us: u64,
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Issue {
    pub tenant: String,
    pub subject: String,
    pub session: String,
    #[serde(default = "auto")]
    pub policy: String,
    #[serde(default = "all")]
    pub transport: String,
    #[serde(default = "native")]
    pub provider: String,
}
fn auto() -> String {
    "auto".into()
}
fn all() -> String {
    "all".into()
}
fn native() -> String {
    "native".into()
}
#[derive(Clone, Copy, PartialEq, Eq)]
pub enum GrantKind {
    Direct,
    Native,
    External,
    Diagnostic,
}
#[derive(Clone)]
pub struct Grant {
    pub tenant: String,
    pub subject: String,
    pub session: String,
    pub expires: u64,
    pub password: String,
    pub kind: GrantKind,
}
pub type Shared = Arc<Mutex<Core>>;
pub struct Core {
    pub cfg: Config,
    pub draining: bool,
    pub grants: HashMap<String, Grant>,
    pub seats: HashMap<String, (Arc<UdpSocket>, SocketAddr)>,
    pub cancelled: HashMap<(String, String), u64>,
    pub diagnostics: HashMap<String, crate::diagnostic::Reservation>,
    pub allocations: HashMap<Client, Allocation>,
    pub stats: Counters,
    pub nonce_key: String,
    pub instance: String,
    pub source: HashMap<IpAddr, Budget>,
    pub api_budget: Budget,
    pub traffic: crate::traffic::Traffic,
    pub next_port: u16,
}
pub fn password(secret: &str, user: &str) -> String {
    // coturn REST authentication uses the standard base64 alphabet.
    let mut h = Hmac::<Sha1>::new_from_slice(secret.as_bytes()).expect("HMAC key");
    h.update(user.as_bytes());
    STANDARD.encode(h.finalize().into_bytes())
}
impl Core {
    pub fn new(mut cfg: Config) -> Self {
        // Each boot gets a new signing epoch. Old issued credentials are never persisted.
        cfg.secret = password(&cfg.secret, &token());
        Self {
            draining: false,
            grants: HashMap::new(),
            seats: Default::default(),
            cancelled: Default::default(),
            diagnostics: HashMap::new(),
            allocations: HashMap::new(),
            stats: Default::default(),
            nonce_key: token(),
            instance: token(),
            source: HashMap::new(),
            api_budget: Budget::new(256),
            traffic: crate::traffic::Traffic::new(Instant::now()),
            next_port: cfg.min_port,
            cfg,
        }
    }
    pub fn nonce(&self, c: Client, epoch: u64) -> String {
        let mut h = Hmac::<Sha256>::new_from_slice(self.nonce_key.as_bytes()).expect("HMAC key");
        h.update(format!("{}:{}:{}", c.addr, c.stream, epoch).as_bytes());
        STANDARD.encode(h.finalize().into_bytes())
    }
    // An unclaimed pair consumes capacity and per-user quota just like a live allocation.
    pub fn quota_available(&self, tenant: &str, subject: &str, except: Option<&str>) -> bool {
        let pending = self
            .seats
            .keys()
            .filter(|u| Some(u.as_str()) != except)
            .filter_map(|u| self.grants.get(u))
            .map(|g| (&g.tenant, &g.subject));
        let used = self.allocations.values().map(|a| (&a.tenant, &a.subject));
        let mut total = 0;
        let mut own = 0;
        for (t, s) in pending.chain(used) {
            if t == tenant {
                total += 1;
                own += usize::from(s == subject);
            }
        }
        total < self.cfg.tenant_limit && own < self.cfg.subject_limit
    }
    pub fn issue(&mut self, req: Issue) -> Result<Value> {
        self.issue_until(req, u64::MAX, false)
    }
    pub(crate) fn issue_until(
        &mut self,
        req: Issue,
        deadline: u64,
        reserve: bool,
    ) -> Result<Value> {
        ensure!(req.tenant != crate::diagnostic::TENANT, "reserved tenant");
        for s in [&req.tenant, &req.subject, &req.session] {
            ensure!(
                (1..=64).contains(&s.len())
                    && s.bytes()
                        .all(|b| b.is_ascii_alphanumeric() || b"-_.".contains(&b)),
                "invalid identifier"
            )
        }
        ensure!(
            matches!(req.policy.as_str(), "auto" | "relay" | "direct"),
            "invalid policy"
        );
        ensure!(self.grants.len() < self.cfg.capacity * 8, "grant limit");
        let t = now();
        let expires = (t + self.cfg.ttl).min(deadline);
        ensure!(expires > t, "expired lease");
        if req.policy == "direct" {
            // A direct session can be revoked cooperatively. It never gets TURN credentials.
            self.grants.insert(
                token(),
                Grant {
                    tenant: req.tenant,
                    subject: req.subject,
                    session: req.session,
                    expires,
                    password: String::new(),
                    kind: GrantKind::Direct,
                },
            );
            return Ok(
                json!({"iceServers":[],"iceTransportPolicy":"all","policy":"direct","expires":expires,"immediateRevocation":false}),
            );
        }
        ensure!(!self.draining, "node unavailable");
        let external = req.provider == "coturn";
        let (urls, secret) = if external {
            let provider = self
                .cfg
                .coturn
                .as_ref()
                .ok_or_else(|| anyhow::anyhow!("provider unavailable"))?;
            let urls: Vec<_> = provider
                .urls
                .iter()
                .filter(|x| match req.transport.as_str() {
                    "all" => true,
                    "udp" => x.starts_with("turn:") && !x.contains("transport=tcp"),
                    "tcp" => x.starts_with("turn:") && x.contains("transport=tcp"),
                    "tls" => x.starts_with("turns:"),
                    _ => false,
                })
                .cloned()
                .collect();
            ensure!(!urls.is_empty(), "transport unavailable");
            (urls, &provider.secret)
        } else {
            ensure!(req.provider == "native", "invalid provider");
            (self.cfg.urls(&req.transport)?, &self.cfg.secret)
        };
        let user = format!("{}:{}", expires, token());
        let pass = password(secret, &user);
        if reserve {
            ensure!(
                !external && self.quota_available(&req.tenant, &req.subject, None),
                "pair quota exhausted"
            );
            let slot = self
                .bind_peer()
                .ok_or_else(|| anyhow::anyhow!("no free relay port"))?;
            self.seats.insert(user.clone(), slot);
        }
        let reply = json!({"iceServers":[{"urls":urls,"username":user,"credential":pass}],"iceTransportPolicy":if req.policy=="relay"{"relay"}else{"all"},"policy":req.policy,"provider":req.provider,"expires":expires,"immediateRevocation":!external});
        self.grants.insert(
            user,
            Grant {
                tenant: req.tenant,
                subject: req.subject,
                session: req.session,
                expires,
                password: pass,
                kind: if external {
                    GrantKind::External
                } else {
                    GrantKind::Native
                },
            },
        );
        Ok(reply)
    }
    pub fn session_active(&self, tenant: &str, session: &str, time: u64) -> bool {
        ["A", "B"].iter().all(|side| {
            self.grants.values().any(|g| {
                g.expires > time && g.tenant == tenant && g.session == session && g.subject == *side
            })
        })
    }
    pub fn revoke(&mut self, tenant: &str, session: &str) -> (usize, usize) {
        let before = self.allocations.len();
        let mut external = 0;
        self.grants.retain(|_, g| {
            let hit = g.tenant == tenant && g.session == session;
            if hit && g.kind == GrantKind::External {
                external += 1
            };
            !hit
        });
        self.allocations
            .retain(|_, a| self.grants.contains_key(&a.username));
        self.seats.retain(|u, _| self.grants.contains_key(u));
        self.diagnostics
            .retain(|name, _| self.grants.contains_key(name));
        let closed = before - self.allocations.len();
        self.stats.revoked += closed as u64;
        (closed, external)
    }
    pub fn expire(&mut self, t: u64) {
        self.cancelled.retain(|_, until| *until > t);
        self.grants.retain(|_, g| g.expires > t);
        self.seats.retain(|u, _| self.grants.contains_key(u));
        self.diagnostics
            .retain(|name, _| self.grants.contains_key(name));
        let n = self.allocations.len();
        self.allocations.retain(|_, a| {
            a.permissions.retain(|_, exp| *exp > t);
            a.channels.retain(|_, (_, exp)| *exp > t);
            a.expires > t && self.grants.contains_key(&a.username)
        });
        self.stats.expired += (n - self.allocations.len()) as u64;
        self.source.retain(|_, v| v.since.elapsed().as_secs() < 10);
    }
    pub fn status(&self) -> Value {
        json!({"instance":self.instance,"version":env!("CARGO_PKG_VERSION"),"draining":self.draining,"production":self.cfg.production,"reserved":self.reserved(),"active":self.allocations.len(),"grants":self.grants.len(),"capacity":self.cfg.effective_capacity(),"tls":self.cfg.cert.is_some(),"external":self.cfg.coturn.is_some(),"stats":self.stats,"queue":self.traffic.status(),"sampleAt":now()})
    }
}
