use super::{
    config::{internet_peer, now},
    state::*,
    traffic::{Frame, Next, MAX_WAIT},
    wire::*,
};
use anyhow::Result;
use std::{
    collections::HashMap,
    net::SocketAddr,
    sync::{Arc, Mutex, Weak},
    time::{Duration, Instant},
};
use stun::{attributes::*, integrity::MessageIntegrity, message::*};
use subtle::ConstantTimeEq;
use tokio::net::UdpSocket;

type Delivery = (Sink, Vec<u8>);
type Owner = Weak<Mutex<Core>>;
const MAX_DATA: usize = 65000;

pub async fn dispatch(shared: &Shared, c: Client, sink: Sink, d: &[u8]) {
    let job = {
        let mut core = shared.lock().unwrap();
        let result = core.handle(Arc::downgrade(shared), c, sink, d);
        match result {
            Ok(v) => v,
            Err(_) => {
                core.stats.invalid += 1;
                None
            }
        }
    };
    if let Some((dest, packet)) = job {
        if !dest.send(packet).await {
            shared.lock().unwrap().stats.drops += 1
        }
    }
}
// Only one pump per node. It sleeps when idle and never waits with the node lock held.
pub(crate) async fn pump(shared: &Shared) {
    let wake = shared.lock().unwrap().traffic.wake.clone();
    let mut batch = 0;
    loop {
        let step = shared.lock().unwrap().traffic.next(Instant::now());
        match step {
            Next::Empty => {
                wake.notified().await;
                batch = 0;
            }
            Next::Wait => {
                tokio::time::sleep(Duration::from_micros(500)).await;
                batch = 0;
            }
            Next::Packet(c, frame) => {
                let job = shared.lock().unwrap().flush_frame(c, frame, Instant::now());
                if let Some((sink, data)) = job {
                    if !sink.send(data).await {
                        shared.lock().unwrap().stats.drops += 1;
                    }
                }
                batch += 1;
                if batch >= 64 {
                    tokio::task::yield_now().await;
                    batch = 0;
                }
            }
        }
    }
}

async fn receive_peer(owner: Owner, c: Client, s: Arc<UdpSocket>) {
    let mut b = vec![0; 65536];
    let mut failures = 0;
    loop {
        let (n, peer) = match s.recv_from(&mut b).await {
            Ok(packet) => packet,
            Err(e) => {
                let Some(core) = owner.upgrade() else { break };
                if crate::server::backoff(&mut failures, e, &core)
                    .await
                    .is_err()
                {
                    let mut state = core.lock().unwrap();
                    if state
                        .allocations
                        .get(&c)
                        .is_some_and(|a| Arc::ptr_eq(&a.socket, &s))
                    {
                        state.allocations.remove(&c);
                        state.stats.released += 1;
                    }
                    break;
                }
                continue;
            }
        };
        failures = 0;
        let Some(core) = owner.upgrade() else { break };
        let action = {
            let mut state = core.lock().unwrap();
            let t = now();
            // A local allocation behind one-to-one NAT sends from the bound address.
            // Restore its advertised identity before permission and channel checks.
            let peer = if peer.ip() == state.cfg.relay_ip {
                SocketAddr::new(state.cfg.public_ip, peer.port())
            } else {
                peer
            };
            if !state.authorized_peer(c, peer) {
                state.stats.denied_peers += 1;
                continue;
            }
            let Core {
                allocations,
                diagnostics,
                ..
            } = &mut *state;
            let Some(a) = allocations.get_mut(&c) else {
                break;
            };
            if !Arc::ptr_eq(&s, &a.socket) {
                break;
            }
            if n > MAX_DATA || !a.allowed(peer, t) || !a.traffic.take(n + 1) {
                state.stats.drops += 1;
                continue;
            }
            let packet = if let Some((&id, _)) = a
                .channels
                .iter()
                .find(|(_, (p, exp))| *p == peer && *exp > t)
            {
                channel(id, &b[..n])
            } else {
                let mut r = message(METHOD_DATA, CLASS_INDICATION, None);
                add_addr(&mut r, ATTR_XOR_PEER_ADDRESS, peer);
                r.add(ATTR_DATA, &b[..n]);
                r.raw
            };
            let sink = a.sink.clone();
            if let Some(slot) = diagnostics.get_mut(&a.username) {
                slot.received += 1;
            }
            state.stats.from_peer += n as u64;
            (sink, packet)
        };
        if !action.0.send(action.1).await {
            core.lock().unwrap().stats.drops += 1
        }
    }
}
fn request_lifetime(m: &Message) -> Option<u64> {
    if m.contains(ATTR_LIFETIME) {
        Some(int(m, ATTR_LIFETIME)?.min(3600) as u64)
    } else {
        Some(600)
    }
}
impl Core {
    fn authorized_peer(&self, c: Client, p: SocketAddr) -> bool {
        if p.ip().is_ipv4() != self.cfg.relay_ip.is_ipv4() {
            return false;
        }
        if !self.cfg.production || p.ip() == self.cfg.public_ip || p.ip() == self.cfg.relay_ip {
            // Never let a debug relay become a generic localhost proxy.
            let Some(own) = self
                .allocations
                .get(&c)
                .and_then(|a| self.grants.get(&a.username))
            else {
                return false;
            };
            return self.allocations.values().any(|a| {
                a.public == p
                    && (own.kind != GrantKind::Diagnostic
                        || self.grants.get(&a.username).is_some_and(|g| {
                            g.kind == GrantKind::Diagnostic && g.subject != own.subject
                        }))
                    && a.expires > now()
                    && self
                        .grants
                        .get(&a.username)
                        .is_some_and(|g| g.tenant == own.tenant && g.session == own.session)
            });
        }
        self.allocations
            .get(&c)
            .and_then(|a| self.grants.get(&a.username))
            .is_some_and(|g| g.kind == GrantKind::Native)
            && internet_peer(p.ip())
    }
    fn enqueue(
        &mut self,
        c: Client,
        peer: SocketAddr,
        id: Option<u16>,
        payload: &[u8],
        t: u64,
    ) -> Option<Delivery> {
        let stamp = Instant::now();
        if payload.len() > MAX_DATA || !self.authorized_peer(c, peer) {
            self.stats.denied_peers += 1;
            return None;
        }
        let a = self.allocations.get_mut(&c)?;
        if !a.allowed(peer, t) || !a.traffic.take(payload.len() + 1) {
            self.stats.drops += 1;
            return None;
        }
        if self.traffic.immediate(stamp) {
            return self.forward(c, peer, payload.to_vec());
        }
        let frame = Frame {
            socket: Arc::downgrade(&a.socket),
            peer,
            channel: id,
            data: payload.to_vec(),
            since: stamp,
        };
        if self.traffic.push(c, frame) {
            self.stats.media_queued += 1;
        } else {
            self.stats.ingress_limited += 1;
            self.stats.queue_overflow += 1;
            self.stats.drops += 1;
        }
        None
    }
    fn flush_frame(&mut self, c: Client, frame: Frame, stamp: Instant) -> Option<Delivery> {
        let wait = stamp.saturating_duration_since(frame.since);
        self.stats.queue_max_wait_us = self.stats.queue_max_wait_us.max(wait.as_micros() as u64);
        if wait >= MAX_WAIT {
            self.stats.queue_expired += 1;
            self.stats.ingress_limited += 1;
            self.stats.drops += 1;
            return None;
        }
        // The same address may now belong to a new grant. Never hold a closed socket alive.
        let t = now();
        let live = self.allocations.get(&c).is_some_and(|a| {
            Weak::ptr_eq(&frame.socket, &Arc::downgrade(&a.socket))
                && a.allowed(frame.peer, t)
                && frame.channel.is_none_or(|id| {
                    a.channels
                        .get(&id)
                        .is_some_and(|(p, e)| *p == frame.peer && *e > t)
                })
        });
        if !live || !self.authorized_peer(c, frame.peer) {
            self.stats.queue_cancelled += 1;
            self.stats.drops += 1;
            return None;
        }
        self.stats.media_dequeued += 1;
        self.forward(c, frame.peer, frame.data)
    }
    fn forward(&mut self, c: Client, peer: SocketAddr, data: Vec<u8>) -> Option<Delivery> {
        let a = self.allocations.get(&c)?;
        if let Some(slot) = self.diagnostics.get_mut(&a.username) {
            slot.sent += 1;
        }
        self.stats.to_peer += data.len() as u64;
        // Forward between authorized local allocations without requiring NAT hairpinning.
        let target = if peer.ip() == self.cfg.public_ip {
            SocketAddr::new(self.cfg.relay_ip, peer.port())
        } else {
            peer
        };
        Some((Sink::Udp(a.socket.clone(), target), data))
    }
    fn handle(
        &mut self,
        owner: Owner,
        c: Client,
        sink: Sink,
        d: &[u8],
    ) -> Result<Option<Delivery>> {
        let t = now();
        if let Some((id, payload)) = unpack(d) {
            if let Some(&(peer, exp)) = self.allocations.get(&c).and_then(|a| a.channels.get(&id)) {
                if exp > t {
                    return Ok(self.enqueue(c, peer, Some(id), payload, t));
                }
            }
            self.stats.drops += 1;
            return Ok(None);
        }
        let established = self.allocations.get(&c).is_some_and(|a| a.expires > t);
        // A TURN Send indication on an existing allocation consumes media capacity.
        let data_indication = established && d.starts_with(&[0x00, 0x16]);
        if !data_indication && !self.traffic.control(established) {
            self.stats.ingress_limited += 1;
            self.stats.drops += 1;
            return Ok(None);
        }
        let mut req = parse(d)?;
        let method = req.typ.method;
        if req.typ.class == CLASS_INDICATION && method == METHOD_SEND {
            if let (Some(peers), Some(payload)) =
                (addrs(&req, ATTR_XOR_PEER_ADDRESS), field(&req, ATTR_DATA))
            {
                if peers.len() == 1 {
                    return Ok(self.enqueue(c, peers[0], None, payload, t));
                }
            }
            return Ok(None);
        }
        if req.typ.class != CLASS_REQUEST {
            return Ok(None);
        }
        let ip = c.addr.ip();
        // An established flow has its own control budget. Renewing existing allocations
        // must not consume the shared admission budget of other devices behind a NAT.
        if let Some(a) = self.allocations.get_mut(&c) {
            if !a.control.take(1) {
                self.stats.control_limited += 1;
                self.stats.drops += 1;
                return Ok(None);
            }
        } else if (!self.source.contains_key(&ip) && self.source.len() >= 4096)
            || !self
                .source
                .entry(ip)
                .or_insert_with(|| Budget::new(1024))
                .take(1)
        {
            self.stats.drops += 1;
            self.stats.admission_limited += 1;
            return Ok(None);
        }
        let mut resp = message(method, CLASS_SUCCESS_RESPONSE, Some(&req));
        if method == METHOD_BINDING {
            add_addr(&mut resp, ATTR_XORMAPPED_ADDRESS, c.addr);
            self.stats.bindings += 1;
            return Ok(Some((sink, encode(resp, None)?)));
        }
        let user = field(&req, ATTR_USERNAME)
            .and_then(|b| std::str::from_utf8(b).ok())
            .unwrap_or("")
            .to_owned();
        let grant = self
            .grants
            .get(&user)
            .filter(|g| {
                matches!(g.kind, GrantKind::Native | GrantKind::Diagnostic) && g.expires > t
            })
            .cloned();
        let key = grant.as_ref().map(|g| {
            MessageIntegrity::new_long_term_integrity(
                user.clone(),
                self.cfg.realm.clone(),
                g.password.clone(),
            )
        });
        let valid = field(&req, ATTR_REALM) == Some(self.cfg.realm.as_bytes())
            && key.as_ref().is_some_and(|k| k.check(&mut req).is_ok());
        let current = self.nonce(c, t / 600);
        let nonce = field(&req, ATTR_NONCE).unwrap_or_default();
        if !valid
            || !(bool::from(nonce.ct_eq(current.as_bytes()))
                || bool::from(nonce.ct_eq(self.nonce(c, (t / 600).saturating_sub(1)).as_bytes())))
        {
            if !user.is_empty() && !valid {
                self.stats.auth_denied += 1
            }
            self.stats.challenges += 1;
            let mut msg = error(&req, if valid { 438 } else { 401 });
            msg.add(ATTR_REALM, self.cfg.realm.as_bytes());
            msg.add(ATTR_NONCE, current.as_bytes());
            return Ok(Some((
                sink,
                encode(msg, if valid { key.as_ref() } else { None })?,
            )));
        }
        let unknown: Vec<_> = req
            .attributes
            .0
            .iter()
            .map(|a| a.typ)
            .filter(|x| {
                x.0 < 0x8000
                    && !matches!(
                        *x,
                        ATTR_USERNAME
                            | ATTR_MESSAGE_INTEGRITY
                            | ATTR_REALM
                            | ATTR_NONCE
                            | ATTR_CHANNEL_NUMBER
                            | ATTR_LIFETIME
                            | ATTR_XOR_PEER_ADDRESS
                            | ATTR_REQUESTED_TRANSPORT
                            | ATTR_REQUESTED_ADDRESS_FAMILY
                    )
            })
            .flat_map(|x| x.0.to_be_bytes())
            .collect();
        if !unknown.is_empty() {
            resp = error(&req, 420);
            resp.add(ATTR_UNKNOWN_ATTRIBUTES, &unknown)
        } else if let Err(code) = self.apply(
            owner,
            c,
            &sink,
            &req,
            &mut resp,
            &user,
            grant.as_ref().unwrap(),
            t,
        ) {
            resp = error(&req, code);
        }
        Ok(Some((sink, encode(resp, key.as_ref())?)))
    }
    #[allow(clippy::too_many_arguments)]
    fn apply(
        &mut self,
        owner: Owner,
        c: Client,
        sink: &Sink,
        req: &Message,
        resp: &mut Message,
        user: &str,
        g: &Grant,
        t: u64,
    ) -> Result<(), u16> {
        if self.allocations.get(&c).is_some_and(|a| a.expires <= t) {
            self.allocations.remove(&c);
            self.stats.expired += 1
        }
        if let Some(a) = self.allocations.get(&c) {
            if a.username != user {
                return Err(441);
            }
        }
        match req.typ.method {
            METHOD_ALLOCATE => {
                if int(req, ATTR_REQUESTED_TRANSPORT).ok_or(400u16)? >> 24 != 17 {
                    return Err(442);
                }
                let family = if self.cfg.public_ip.is_ipv4() { 1 } else { 2 };
                if let Some(f) = field(req, ATTR_REQUESTED_ADDRESS_FAMILY) {
                    if f.len() != 4 || f[0] != family {
                        return Err(440);
                    }
                } else if family == 2 {
                    return Err(440);
                }
                let ttl = request_lifetime(req).ok_or(400u16)?.min(g.expires - t);
                if ttl == 0 {
                    return Err(400);
                }
                if let Some(a) = self.allocations.get(&c) {
                    if a.tx != req.transaction_id.0 {
                        return Err(437);
                    }
                } else {
                    let own_seat = g.kind == GrantKind::Diagnostic || self.seats.contains_key(user);
                    let seats = self.reserved().saturating_sub(usize::from(own_seat));
                    if self.draining
                        || self.allocations.len() + seats >= self.cfg.effective_capacity()
                    {
                        return Err(508);
                    }
                    if !self.quota_available(&g.tenant, &g.subject, Some(user)) {
                        self.stats.quota_denied += 1;
                        return Err(486);
                    }
                    let (socket, public) = if g.kind == GrantKind::Diagnostic {
                        let slot = self.diagnostics.get_mut(user).ok_or(403u16)?;
                        if slot.transport != c.transport {
                            return Err(403);
                        }
                        let socket = slot.socket.take().ok_or(403u16)?;
                        slot.source = Some(c.addr.ip());
                        (socket, slot.public)
                    } else if let Some(slot) = self.seats.remove(user) {
                        slot
                    } else {
                        self.bind_peer().ok_or(508u16)?
                    };
                    let receiver = tokio::spawn(receive_peer(owner, c, socket.clone()));
                    self.allocations.insert(
                        c,
                        Allocation {
                            socket,
                            public,
                            sink: sink.clone(),
                            username: user.to_owned(),
                            tenant: g.tenant.clone(),
                            subject: g.subject.clone(),
                            tx: req.transaction_id.0,
                            expires: t + ttl,
                            permissions: HashMap::new(),
                            channels: HashMap::new(),
                            receiver,
                            control: Budget::new(64),
                            traffic: Budget::new(if g.kind == GrantKind::Diagnostic {
                                16 * 1024
                            } else {
                                16 * 1024 * 1024
                            }),
                        },
                    );
                    self.stats.allocated += 1;
                }
                let a = &self.allocations[&c];
                add_addr(resp, ATTR_XOR_RELAYED_ADDRESS, a.public);
                add_addr(resp, ATTR_XORMAPPED_ADDRESS, c.addr);
                resp.add(ATTR_LIFETIME, &((a.expires - t) as u32).to_be_bytes());
            }
            METHOD_REFRESH => {
                let ttl = request_lifetime(req).ok_or(400u16)?.min(g.expires - t);
                if ttl == 0 {
                    if self.allocations.remove(&c).is_some() {
                        self.stats.released += 1
                    }
                } else {
                    self.allocations.get_mut(&c).ok_or(437u16)?.expires = t + ttl;
                    self.stats.refreshes += 1
                }
                resp.add(ATTR_LIFETIME, &(ttl as u32).to_be_bytes());
            }
            METHOD_CREATE_PERMISSION | METHOD_CHANNEL_BIND => {
                let peers = addrs(req, ATTR_XOR_PEER_ADDRESS).ok_or(400u16)?;
                if g.kind == GrantKind::Diagnostic {
                    // A listens first. B can send only after A has installed its channel to B.
                    if req.typ.method != METHOD_CHANNEL_BIND || peers.len() != 1 {
                        return Err(403);
                    }
                    let local = self.allocations.get(&c).ok_or(437u16)?.public;
                    if !self.authorized_peer(c, peers[0])
                        || (g.subject == "B"
                            && !self.allocations.values().any(|a| {
                                a.public == peers[0]
                                    && a.channels
                                        .get(&0x4001)
                                        .is_some_and(|(p, end)| *p == local && *end > t)
                            }))
                    {
                        return Err(403);
                    }
                } else if peers.iter().any(|p| !self.authorized_peer(c, *p)) {
                    self.stats.denied_peers += 1;
                    return Err(403);
                }
                let a = self.allocations.get_mut(&c).ok_or(437u16)?;
                if a.permissions.len()
                    + peers
                        .iter()
                        .filter(|p| !a.permissions.contains_key(&p.ip()))
                        .count()
                    > 128
                {
                    return Err(508);
                }
                if req.typ.method == METHOD_CHANNEL_BIND {
                    let id = (int(req, ATTR_CHANNEL_NUMBER).ok_or(400u16)? >> 16) as u16;
                    if !(0x4000..=0x7fff).contains(&id) || peers.len() != 1 {
                        return Err(400);
                    }
                    let peer = peers[0];
                    if a.channels
                        .iter()
                        .any(|(&other, &(p, end))| end > t && ((other == id) != (p == peer)))
                    {
                        return Err(400);
                    }
                    if a.channels.len() >= 128 && !a.channels.contains_key(&id) {
                        return Err(508);
                    }
                    a.channels.insert(id, (peer, t + 600));
                    self.stats.channel_binds += 1;
                }
                for peer in peers {
                    a.permissions.insert(peer.ip(), t + 300);
                    self.stats.permission_grants += 1
                }
            }
            _ => return Err(400),
        }
        Ok(())
    }
    pub(crate) fn bind_peer(&mut self) -> Option<(Arc<UdpSocket>, SocketAddr)> {
        for _ in 0..=(self.cfg.max_port - self.cfg.min_port).min(255) {
            let port = self.next_port;
            self.next_port = if port == self.cfg.max_port {
                self.cfg.min_port
            } else {
                port + 1
            };
            let Ok(sock) = std::net::UdpSocket::bind((self.cfg.relay_ip, port)) else {
                continue;
            };
            sock.set_nonblocking(true).ok()?;
            return Some((
                Arc::new(UdpSocket::from_std(sock).ok()?),
                SocketAddr::new(self.cfg.public_ip, port),
            ));
        }
        None
    }
}

#[cfg(test)]
mod scheduled {
    use super::*;
    use crate::config::Config;
    fn client(stream: u64) -> Client {
        Client {
            stream,
            addr: ([127, 0, 0, 1], 42000).into(),
            transport: "tcp",
        }
    }
    async fn attach(core: &mut Core, source: Client) -> Result<SocketAddr> {
        let socket = Arc::new(UdpSocket::bind(("127.0.0.1", 0)).await?);
        let public = socket.local_addr()?;
        let expires = now() + 90;
        let username = source.stream.to_string();
        let grant = Grant {
            tenant: "lab".into(),
            subject: username.clone(),
            session: "demo".into(),
            expires,
            password: crate::config::token(),
            kind: GrantKind::Native,
        };
        core.grants.insert(username.clone(), grant);
        core.allocations.insert(
            source,
            Allocation {
                sink: Sink::Udp(socket.clone(), public),
                socket,
                public,
                username: username.clone(),
                tx: [1; 12],
                tenant: "lab".into(),
                subject: username,
                expires,
                permissions: HashMap::from([(public.ip(), expires)]),
                channels: HashMap::new(),
                receiver: tokio::spawn(std::future::pending()),
                traffic: Budget::new(1 << 20),
                control: Budget::new(64),
            },
        );
        Ok(public)
    }
    #[tokio::test]
    async fn queued_frames_recheck_grants_sockets_deadlines_and_channels() -> Result<()> {
        let mut core = Core::new(Config::init(false)?);
        let a = client(1);
        let b = client(2);
        attach(&mut core, a).await?;
        let p = attach(&mut core, b).await?;
        let stamp = Instant::now();
        let frame = |core: &Core| Frame {
            socket: Arc::downgrade(&core.allocations[&a].socket),
            peer: p,
            channel: Some(0x4001),
            data: vec![1, 2, 3],
            since: stamp,
        };
        let bind = |core: &mut Core| {
            core.allocations
                .get_mut(&a)
                .unwrap()
                .channels
                .insert(0x4001, (p, now() + 30));
        };
        assert!(core.flush_frame(a, frame(&core), stamp).is_none());
        bind(&mut core);
        assert!(core
            .flush_frame(a, frame(&core), stamp + MAX_WAIT)
            .is_none());
        assert!(core.flush_frame(a, frame(&core), stamp).is_some());
        let held = frame(&core);
        attach(&mut core, a).await?;
        bind(&mut core);
        assert!(core.flush_frame(a, held, stamp).is_none());
        let held = frame(&core);
        core.revoke("lab", "demo");
        assert!(core.flush_frame(a, held, stamp).is_none());
        assert_eq!(core.stats.queue_cancelled, 3);
        assert_eq!(core.stats.queue_expired, 1);
        assert_eq!(core.stats.media_dequeued, 1);
        assert_eq!(core.stats.to_peer, 3);
        Ok(())
    }
    #[tokio::test]
    async fn backlogged_media_does_not_consume_the_reserved_control_budget() -> Result<()> {
        let mut core = Core::new(Config::init(false)?);
        let a = client(1);
        let b = client(2);
        attach(&mut core, a).await?;
        let p = attach(&mut core, b).await?;
        let held = Frame {
            socket: Arc::downgrade(&core.allocations[&a].socket),
            peer: p,
            channel: None,
            data: vec![1],
            since: Instant::now(),
        };
        assert!(core.traffic.push(a, held));
        for _ in 0..33 {
            assert!(core.enqueue(a, p, None, &[1; 997], now()).is_none());
        }
        assert_eq!(core.stats.queue_overflow, 2);
        assert_eq!(core.stats.ingress_limited, 2);
        let sink = core.allocations[&a].sink.clone();
        let bind = message(METHOD_BINDING, CLASS_REQUEST, None);
        assert!(core.handle(Weak::new(), a, sink, &bind.raw)?.is_some());
        core.revoke("lab", "demo");
        let stamp = Instant::now();
        while let Next::Packet(c, f) = core.traffic.next(stamp) {
            assert!(core.flush_frame(c, f, stamp).is_none());
        }
        assert_eq!(core.stats.to_peer, 0);
        assert_eq!(core.traffic.status()["frames"], 0);
        Ok(())
    }
}
