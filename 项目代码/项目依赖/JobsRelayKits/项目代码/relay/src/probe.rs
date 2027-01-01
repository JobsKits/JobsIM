//! End-to-end TURN probe. It uses the public wire format, never the allocation table.
use super::{
    config::{now, token, Config},
    server::certs,
    state::password,
    wire::*,
};
use anyhow::{ensure, Context, Result};
use serde_json::{json, Value};
use std::{
    net::{IpAddr, SocketAddr},
    sync::Arc,
};
use stun::{attributes::*, integrity::MessageIntegrity, message::*};
use tokio::{
    io::{AsyncRead, AsyncReadExt, AsyncWrite, AsyncWriteExt},
    net::{TcpStream, UdpSocket},
    time::{timeout, Duration},
};
use tokio_rustls::{rustls, TlsConnector};
mod isolation;
pub use isolation::isolation;
mod soak;
mod sustain;
pub use sustain::sustain;
pub mod watch;
pub mod witness;
pub use soak::soak;
trait Stream: AsyncRead + AsyncWrite + Send + Unpin {}
impl<T: AsyncRead + AsyncWrite + Send + Unpin> Stream for T {}
enum Link {
    Stream(Box<dyn Stream>),
    Udp(UdpSocket),
}
impl Link {
    async fn open(c: &Config, mode: &str) -> Result<Self> {
        let name = c
            .tls_name
            .clone()
            .unwrap_or_else(|| c.public_ip.to_string());
        Self::connect(c.listen(), c.tls_port, Some(&name), c.cert.as_deref(), mode).await
    }
    async fn connect(
        server: SocketAddr,
        tls_port: u16,
        tls_name: Option<&str>,
        ca: Option<&std::path::Path>,
        mode: &str,
    ) -> Result<Self> {
        if mode == "udp" {
            let udp = UdpSocket::bind((if server.is_ipv4() { "0.0.0.0" } else { "::" }, 0)).await?;
            udp.connect(server).await?;
            return Ok(Self::Udp(udp));
        }
        let tcp = TcpStream::connect((
            server.ip(),
            if mode == "tls" {
                tls_port
            } else {
                server.port()
            },
        ))
        .await?;
        tcp.set_nodelay(true)?;
        if mode != "tls" {
            return Ok(Self::Stream(Box::new(tcp)));
        }
        let mut roots = rustls::RootCertStore::empty();
        for cert in certs(ca.context("TLS needs a trusted PEM file")?)? {
            roots.add(cert)?
        }
        let client =
            rustls::ClientConfig::builder_with_provider(Arc::new(crate::server::provider()))
                .with_safe_default_protocol_versions()?
                .with_root_certificates(roots)
                .with_no_client_auth();
        let name = tls_name
            .map(str::to_owned)
            .unwrap_or_else(|| server.ip().to_string());
        let tls = TlsConnector::from(Arc::new(client))
            .connect(name.try_into()?, tcp)
            .await?;
        Ok(Self::Stream(Box::new(tls)))
    }
    async fn send(&mut self, mut data: Vec<u8>) -> Result<()> {
        match self {
            Self::Udp(s) => {
                s.send(&data).await?;
            }
            Self::Stream(s) => {
                data.resize((data.len() + 3) & !3, 0);
                s.write_all(&data).await?
            }
        }
        Ok(())
    }
    async fn read(&mut self) -> Result<Vec<u8>> {
        match self {
            Self::Udp(s) => {
                let mut v = vec![0; 65536];
                let n = s.recv(&mut v).await?;
                v.truncate(n);
                Ok(v)
            }
            Self::Stream(s) => Ok(read_frame(s).await?),
        }
    }
    async fn request(&mut self, m: Message, k: Option<&MessageIntegrity>) -> Result<Message> {
        let tx = m.transaction_id;
        let method = m.typ.method;
        let releasing = method == METHOD_REFRESH && int(&m, ATTR_LIFETIME) == Some(0);
        self.send(encode(m, k)?).await?;
        let mut frame = self.read().await?;
        // The remote endpoint may still be finishing its echo when Refresh(0) is sent.
        if releasing {
            for _ in 0..32 {
                if unpack(&frame).is_none() {
                    break;
                }
                frame = self.read().await?;
            }
        }
        let mut r = parse(&frame)?;
        ensure!(
            r.transaction_id == tx && r.typ.method == method,
            "unmatched response"
        );
        if let Some(key) = k {
            key.check(&mut r).context("response integrity")?
        }
        Ok(r)
    }
}
pub async fn api(c: &Config, path: &str, body: Option<Value>) -> Result<Value> {
    local_api(c.api_port, &c.admin_token, path, body).await
}
pub(crate) async fn local_api(
    port: u16,
    token: &str,
    path: &str,
    body: Option<Value>,
) -> Result<Value> {
    let addr = SocketAddr::from(([127, 0, 0, 1], port));
    ensure!(token.bytes().all(|b| b.is_ascii_graphic()), "invalid token");
    let mut s = TcpStream::connect(addr).await?;
    let verb = if body.is_some() { "POST" } else { "GET" };
    let data = body.map(|v| v.to_string()).unwrap_or_default();
    let request=format!("{verb} /v1/{path} HTTP/1.1\r\nHost: {}\r\nConnection: close\r\nAuthorization: Bearer {}\r\nContent-Type: application/json\r\nContent-Length: {}\r\n\r\n{data}",addr,token,data.len());
    s.write_all(request.as_bytes()).await?;
    let mut buf = String::new();
    s.take(65536).read_to_string(&mut buf).await?;
    let (h, v) = buf.split_once("\r\n\r\n").context("invalid API reply")?;
    ensure!(
        h.starts_with("HTTP/1.1 200 "),
        "API {path} failed (check service, credentials and drain status)"
    );
    Ok(serde_json::from_str(v)?)
}
struct Peer {
    link: Link,
    user: String,
    key: MessageIntegrity,
    realm: Vec<u8>,
    nonce: Vec<u8>,
    addr: SocketAddr,
}
fn alloc(server: SocketAddr) -> Message {
    let mut m = message(METHOD_ALLOCATE, CLASS_REQUEST, None);
    m.add(ATTR_REQUESTED_TRANSPORT, &[17, 0, 0, 0]);
    if server.is_ipv6() {
        m.add(ATTR_REQUESTED_ADDRESS_FAMILY, &[2, 0, 0, 0]);
    }
    m
}
impl Peer {
    async fn open(c: &Config, mode: &str, sid: &str, side: &str, external: bool) -> Result<Self> {
        let (user, pass) = if external {
            let u = format!("{}:{}", now() + 120, token());
            let pass = password(&std::env::var("JR_TEST_SECRET")?, &u);
            (u, pass)
        } else {
            let resp=api(c,"ice",Some(json!({"tenant":"probe","subject":format!("{side}-{sid}"),"session":sid,"transport":mode,"policy":"relay"}))).await?;
            let srv = &resp["iceServers"][0];
            (
                srv["username"].as_str().context("no username")?.to_owned(),
                srv["credential"]
                    .as_str()
                    .context("no credential")?
                    .to_owned(),
            )
        };
        Self::authenticate(Link::open(c, mode).await?, c.listen(), user, pass).await
    }
    async fn authenticate(
        mut link: Link,
        server: SocketAddr,
        user: String,
        pass: String,
    ) -> Result<Self> {
        let binding = link
            .request(message(METHOD_BINDING, CLASS_REQUEST, None), None)
            .await?;
        ensure!(
            binding.typ.class == CLASS_SUCCESS_RESPONSE
                && addrs(&binding, ATTR_XORMAPPED_ADDRESS).is_some(),
            "binding failed"
        );
        let first = link.request(alloc(server), None).await?;
        ensure!(int_error(&first) == Some(401), "expected challenge");
        let realm = first.get(ATTR_REALM)?;
        let nonce = first.get(ATTR_NONCE)?;
        let key = MessageIntegrity::new_long_term_integrity(
            user.clone(),
            String::from_utf8(realm.clone())?,
            pass,
        );
        let mut peer = Self {
            link,
            user,
            key,
            realm,
            nonce,
            addr: server,
        };
        let resp = peer.request(alloc(server)).await?;
        peer.addr = addrs(&resp, ATTR_XOR_RELAYED_ADDRESS).context("missing relay address")?[0];
        Ok(peer)
    }
    async fn signed(&mut self, mut m: Message) -> Result<Message> {
        m.add(ATTR_USERNAME, self.user.as_bytes());
        m.add(ATTR_REALM, &self.realm);
        m.add(ATTR_NONCE, &self.nonce);
        self.link.request(m, Some(&self.key)).await
    }
    async fn request(&mut self, m: Message) -> Result<Message> {
        let mut r = self.signed(m.clone()).await?;
        // Only retry a signed challenge for the same realm, with a fresh transaction.
        if r.typ.class == CLASS_ERROR_RESPONSE && int_error(&r) == Some(438) {
            let next = r.get(ATTR_NONCE)?;
            ensure!(
                r.get(ATTR_REALM)? == self.realm && (1..=763).contains(&next.len()),
                "bad nonce challenge"
            );
            self.nonce = next;
            let mut retry = m;
            retry.new_transaction_id()?;
            r = self.signed(retry).await?;
        }
        ensure!(
            r.typ.class == CLASS_SUCCESS_RESPONSE,
            "TURN {:?} failed {:?}",
            r.typ.method,
            int_error(&r)
        );
        Ok(r)
    }
    async fn allow(&mut self, p: SocketAddr, bind: bool) -> Result<()> {
        let mut m = message(
            if bind {
                METHOD_CHANNEL_BIND
            } else {
                METHOD_CREATE_PERMISSION
            },
            CLASS_REQUEST,
            None,
        );
        add_addr(&mut m, ATTR_XOR_PEER_ADDRESS, p);
        if bind {
            m.add(ATTR_CHANNEL_NUMBER, &[0x40, 1, 0, 0])
        }
        self.request(m).await?;
        Ok(())
    }
    async fn refresh(&mut self, ttl: u32) -> Result<()> {
        let mut m = message(METHOD_REFRESH, CLASS_REQUEST, None);
        m.add(ATTR_LIFETIME, &ttl.to_be_bytes());
        let resp = self.request(m).await?;
        ensure!(
            int(&resp, ATTR_LIFETIME).is_some_and(|x| (x == 0) == (ttl == 0)),
            "wrong lifetime"
        );
        Ok(())
    }
}
fn int_error(r: &Message) -> Option<u16> {
    let b = field(r, ATTR_ERROR_CODE)?;
    Some(*b.get(2)? as u16 * 100 + *b.get(3)? as u16)
}
async fn cycle(
    c: &Config,
    mode: &str,
    packets: u32,
    sid: &str,
    external: bool,
    rate: u32,
) -> Result<()> {
    let mut a = Peer::open(c, mode, sid, "a", external)
        .await
        .context("first endpoint")?;
    let mut b = Peer::open(c, mode, sid, "b", external)
        .await
        .context("second endpoint")?;
    a.allow(b.addr, false).await?;
    b.allow(a.addr, false).await?;
    for src in [true, false] {
        let (p, q) = if src {
            (&mut a, &mut b)
        } else {
            (&mut b, &mut a)
        };
        let mut m = message(METHOD_SEND, CLASS_INDICATION, None);
        add_addr(&mut m, ATTR_XOR_PEER_ADDRESS, q.addr);
        m.add(ATTR_DATA, sid.as_bytes());
        p.link.send(m.raw).await?;
        let response = parse(&q.link.read().await?)?;
        ensure!(
            response.typ.method == METHOD_DATA
                && field(&response, ATTR_DATA) == Some(sid.as_bytes()),
            "Send/Data mismatch"
        );
    }
    a.allow(b.addr, true).await?;
    b.allow(a.addr, true).await?;
    let mut pacing = (rate > 0).then(|| {
        let mut timer = tokio::time::interval(Duration::from_secs_f64(1.0 / f64::from(rate)));
        timer.set_missed_tick_behavior(tokio::time::MissedTickBehavior::Skip);
        timer
    });
    for i in 0..packets {
        if let Some(timer) = pacing.as_mut() {
            timer.tick().await;
        }
        let mut payload = [42u8; 997];
        payload[..4].copy_from_slice(&i.to_be_bytes());
        let frame = channel(0x4001, &payload);
        // A single lost datagram must not stall all clients until the whole workload times out.
        timeout(Duration::from_secs(3), async {
            a.link.send(frame.clone()).await?;
            let got = b.link.read().await?;
            ensure!(unpack(&got) == Some((0x4001, payload.as_slice())), "A to B");
            b.link.send(frame).await?;
            let got = a.link.read().await?;
            ensure!(unpack(&got) == Some((0x4001, payload.as_slice())), "B to A");
            anyhow::Ok(())
        })
        .await
        .with_context(|| format!("{mode} channel timed out at round {i}"))??;
    }
    a.refresh(120).await?;
    b.refresh(120).await?;
    a.refresh(0).await?;
    b.refresh(0).await?;
    Ok(())
}
pub async fn check(c: &Config, mode: &str, packets: u32, external: bool) -> Result<()> {
    check_pair(c, mode, packets, external, 0).await
}
async fn check_pair(c: &Config, mode: &str, packets: u32, external: bool, rate: u32) -> Result<()> {
    let sid = token();
    let scheduled = if rate == 0 { 0 } else { packets.div_ceil(rate) };
    let result = timeout(
        Duration::from_secs(10 + u64::from(scheduled.max(packets / 10))),
        cycle(c, mode, packets, &sid, external, rate),
    )
    .await;
    if !external {
        timeout(
            Duration::from_secs(3),
            api(c, "revoke", Some(json!({"tenant":"probe","session":sid}))),
        )
        .await??;
    }
    result.with_context(|| format!("{mode} probe timeout"))??;
    Ok(())
}
pub async fn run(c: &Config, external: bool, clients: usize, packets: u32) -> Result<()> {
    load(c, external, clients, packets, 0).await
}
pub async fn load(
    c: &Config,
    external: bool,
    clients: usize,
    packets: u32,
    rate: u32,
) -> Result<()> {
    let limit = if external { 120 } else { c.ttl.min(300) };
    ensure!(rate==0 || (!c.production && rate<=1000 && u64::from(packets.div_ceil(rate))+10<limit),"paced probe must fit the existing permission and credential lifetime, 1..1000 round trips/s");
    ensure!(
        (1..=64).contains(&clients) && (1..=100000).contains(&packets),
        "probe limits"
    );
    if external {
        ensure!(
            c.relay_ip == IpAddr::from([127, 0, 0, 1]) && !c.production,
            "external probes are loopback only"
        )
    }
    if c.production {
        ensure!(clients == 1 && packets == 1, "stress test is debug only")
    }
    for mode in ["udp", "tcp", "tls"] {
        if mode == "tls" && c.cert.is_none() {
            continue;
        }
        let started = std::time::Instant::now();
        let mut jobs = tokio::task::JoinSet::new();
        for _ in 0..clients {
            let cfg = c.clone();
            jobs.spawn(async move { check_pair(&cfg, mode, packets, external, rate).await });
        }
        let mut errors = vec![];
        while let Some(result) = jobs.join_next().await {
            if let Err(e) = result? {
                errors.push(format!("{e:#}"));
            }
        }
        let elapsed = started.elapsed().as_secs_f64();
        println!(
            "{}",
            json!({"mode":mode,"pairs":clients,"completed":clients-errors.len(),"failed":errors.len(),"channelRoundTripsPerPair":packets,"targetPerPairPerSec":rate,"elapsedMs":elapsed*1000.0,"acceptance":if c.production{"pending-external"}else{"local-only"},"scope":if c.production{"same-node; external transfer verification required"}else{"loopback"},"external":external})
        );
        ensure!(
            errors.is_empty(),
            "{}",
            errors.first().cloned().unwrap_or_default()
        );
    }
    Ok(())
}

/// Isolated two-ended TURN fixture used by the independent private-network regression.
/// Both endpoints get different short-lived credentials. No arbitrary host forwarding.
pub struct LoopbackPair {
    peers: [Peer; 2],
    session: String,
    config: Config,
}
impl LoopbackPair {
    pub async fn open(cfg: &Config) -> Result<Self> {
        ensure!(
            !cfg.production && cfg.relay_ip.is_loopback(),
            "loopback only"
        );
        let sid = token();
        let open = async {
            let mut a = Peer::open(cfg, "udp", &sid, "a", false).await?;
            let mut b = Peer::open(cfg, "udp", &sid, "b", false).await?;
            a.allow(b.addr, true).await?;
            b.allow(a.addr, true).await?;
            anyhow::Ok([a, b])
        };
        let result = timeout(Duration::from_secs(5), open).await;
        if !matches!(result, Ok(Ok(_))) {
            timeout(
                Duration::from_secs(3),
                api(cfg, "revoke", Some(json!({"tenant":"probe","session":sid}))),
            )
            .await??;
        }
        Ok(Self {
            peers: result??,
            session: sid,
            config: cfg.clone(),
        })
    }
    pub async fn pass(&mut self, src: usize, data: &[u8]) -> Result<Vec<u8>> {
        ensure!(src < 2 && data.len() <= 1600, "invalid datagram");
        self.peers[src].link.send(channel(0x4001, data)).await?;
        let wire = self.peers[1 - src].link.read().await?;
        let (id, bytes) = unpack(&wire).context("missing TURN channel")?;
        ensure!(id == 0x4001 && bytes == data, "channel mismatch");
        Ok(bytes.to_vec())
    }
    pub async fn close(&mut self) -> Result<Value> {
        api(
            &self.config,
            "revoke",
            Some(json!({"tenant":"probe","session":self.session})),
        )
        .await
    }
}

#[cfg(test)]
mod regression;
