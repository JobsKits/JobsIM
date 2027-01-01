//! Independent, nonprivileged fixture. The relay sees only WireGuard datagrams.
use crate::{
    authority::Registry,
    device::Keys,
    paths::{Path, Sample, Selector},
    transport::{Endpoint, now},
};
use anyhow::{Result, bail, ensure};
use serde_json::{Value, json};
use std::{
    collections::VecDeque,
    net::{SocketAddr, UdpSocket},
    time::{Duration, Instant},
};

fn socket() -> Result<UdpSocket> {
    let sock = UdpSocket::bind("127.0.0.1:0")?;
    sock.set_read_timeout(Some(Duration::from_secs(1)))?;
    Ok(sock)
}

struct Loopback {
    peers: [UdpSocket; 2],
    relay: UdpSocket,
    hops: usize,
}

fn recv(sock: &UdpSocket, from: SocketAddr) -> Result<Vec<u8>> {
    let mut bytes = [0u8; 2048];
    let (n, addr) = sock.recv_from(&mut bytes)?;
    ensure!(addr == from, "unexpected endpoint");
    Ok(bytes[..n].to_vec())
}

impl Loopback {
    fn send(&mut self, path: Path, source: usize, data: &[u8]) -> Result<(Vec<u8>, SocketAddr)> {
        let (sender, receiver) = (&self.peers[source], &self.peers[1 - source]);
        let addr = receiver.local_addr()?;
        let last = match path {
            Path::Direct => {
                sender.send_to(data, addr)?;
                sender
            }
            Path::Relay => {
                sender.send_to(data, self.relay.local_addr()?)?;
                let encrypted = recv(&self.relay, sender.local_addr()?)?;
                self.relay.send_to(&encrypted, addr)?;
                self.hops += 1;
                &self.relay
            }
        }
        .local_addr()?;
        Ok((recv(receiver, last)?, last))
    }
}

fn member(db: &mut Registry, id: &str, net: u8) -> Result<Keys> {
    let keys = Keys::new()?;
    let t = now();
    let proof = keys.enroll(id, &db.invite(net, id, t)?)?;
    db.enroll(&proof, t)?;
    ensure!(
        db.enroll(&proof, t).is_err() && db.node(id, t).is_err(),
        "pending identity accepted"
    );
    let addr = db.approve(id, t)?;
    for op in ["publish", "approve-route", "install"] {
        db.route(id, op, &[], t)?;
    }
    ensure!(db.node(id, t)?.ip == addr, "lease changed");
    Ok(keys)
}

pub fn run(count: usize) -> Result<Value> {
    ensure!((3..=100_000).contains(&count), "rounds must be 3..100000");
    let mut db = Registry::memory()?;
    let a = member(&mut db, "alice", 1)?;
    let b = member(&mut db, "bob", 1)?;
    let _c = member(&mut db, "charlie", 1)?;
    let _d = member(&mut db, "dora", 2)?;
    let port = 8123;
    db.policy("alice", "bob", port, true, now())?;
    ensure!(
        db.policy("dora", "bob", port, true, now()).is_err(),
        "cross-network permission accepted"
    );
    for (src, dst, p) in [
        ("alice", "bob", 8124),
        ("bob", "alice", port),
        ("charlie", "bob", port),
        ("dora", "bob", port),
    ] {
        ensure!(db.permit(src, dst, p, now()).is_err(), "unexpected grant");
    }
    let grant = db.permit("alice", "bob", port, now())?;
    let mut endpoints = [
        Endpoint::new(&a, &grant, true)?,
        Endpoint::new(&b, &grant, false)?,
    ];
    let mut net = Loopback {
        peers: [socket()?, socket()?],
        relay: socket()?,
        hops: 0,
    };
    let mut selector = Selector::default();
    let (mut direct, mut relay) = (0, 0);
    let mut latency = Vec::with_capacity(count);
    let start = Instant::now();
    let good = Sample {
        ms: 10,
        loss_per_mille: 0,
        jitter_ms: 0,
        age_ms: 0,
        allowed: true,
    };
    let backup = Sample { ms: 50, ..good };
    for n in 0..count {
        let first = n == count / 3;
        let last = n == 2 * count / 3;
        if first || last {
            net.peers[0] = socket()?
        }
        // Injected path telemetry. Data transfer always uses real UDP sockets.
        let path = if n >= count / 3 && n < 2 * count / 3 {
            selector.update(1000, None, Some(backup))
        } else {
            if last {
                for tick in [4000, 4200] {
                    selector.update(tick, Some(good), Some(backup));
                }
            }
            selector.update(if n == 0 { 0 } else { 4400 }, Some(good), Some(backup))
        }
        .ok_or_else(|| anyhow::anyhow!("no path"))?;
        if path == Path::Direct {
            direct += 1
        } else {
            relay += 1
        }
        let ts = Instant::now();
        let mut payload = [0x5au8; 256];
        payload[..8].copy_from_slice(&(n as u64).to_be_bytes());
        let request = endpoints[0].request(&db, 56001, &payload)?;
        let mut queue = VecDeque::from([(0, request)]);
        let mut received = [false, false];
        for _ in 0..12 {
            let Some((src, packet)) = queue.pop_front() else {
                break;
            };
            let (data, sender) = net.send(path, src, &packet)?;
            let dst = 1 - src;
            let output = endpoints[dst].receive(&db, &data, sender.ip())?;
            if let Some(frame) = output.frame {
                ensure!(!received[dst] && frame.bytes == payload, "invalid echo");
                received[dst] = true;
                if n == 0 {
                    ensure!(
                        endpoints[dst].receive(&db, &data, sender.ip()).is_err(),
                        "replay accepted"
                    );
                }
            }
            queue.extend(output.wire.into_iter().map(|p| (dst, p)));
        }
        if received != [true, true] || !queue.is_empty() {
            bail!("missing echo")
        }
        latency.push(ts.elapsed().as_micros() as u64);
    }
    let elapsed = start.elapsed();
    ensure!(direct > 0 && relay > 0 && net.hops > 0, "missing relay");
    db.policy("alice", "bob", port, false, now())?;
    ensure!(
        endpoints[0].request(&db, 56001, b"stop").is_err(),
        "existing flow not stopped"
    );
    db.policy("alice", "bob", port, true, now())?;
    ensure!(db.check(&grant, now()).is_err(), "stale grant restored");
    db.revoke("alice", now())?;
    ensure!(
        db.permit("alice", "bob", port, now()).is_err(),
        "revoked device admitted"
    );
    latency.sort_unstable();
    Ok(
        json!({"ok":true,"transport":"wireguard-udp-loopback","payload_bytes":256,
        "echoes":count,"direct_echoes":direct,"relay_echoes":relay,"forwarded_datagrams":net.hops,
        "relay":"local-datagram-fixture","path_samples":"injected","elapsed_us":elapsed.as_micros() as u64,
        "p50_us":latency[count/2],"p95_us":latency[count*95/100],"p99_us":latency[count*99/100],
        "revoked":true,"replay_rejected":true,"post":db.status(now())?}),
    )
}
