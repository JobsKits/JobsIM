//! Send the same authenticated flow across a socket loss, TURN fallback and port change.
use anyhow::{ensure, Context, Result};
use jobs_mesh::{
    authority::Registry,
    device::Keys,
    paths::{Path, Selector},
    quality::ProbeStats,
    transport::{now, Endpoint},
};
use jobs_relay::{config::Config, probe::LoopbackPair};
use std::{
    collections::VecDeque,
    net::SocketAddr,
    path::PathBuf,
    time::{Duration, Instant},
};
use tokio::{
    net::UdpSocket,
    time::{sleep, timeout},
};

fn join(db: &mut Registry, name: &str) -> Result<Keys> {
    let keys = Keys::new()?;
    let t = now();
    let proof = keys.enroll(name, &db.invite(1, name, t)?)?;
    db.enroll(&proof, t)?;
    db.approve(name, t)?;
    for op in ["publish", "approve-route", "install"] {
        db.route(name, op, &[], t)?;
    }
    Ok(keys)
}
async fn direct(links: &[UdpSocket; 2], src: usize, d: &[u8]) -> Result<Vec<u8>> {
    deliver(links, src, links[1 - src].local_addr()?, d).await
}
async fn deliver(
    links: &[UdpSocket; 2],
    src: usize,
    target: SocketAddr,
    d: &[u8],
) -> Result<Vec<u8>> {
    let mut buf = [0; 2048];
    let dst = 1 - src;
    links[src].send_to(d, target).await?;
    let (n, from) = links[dst].recv_from(&mut buf).await?;
    ensure!(
        from == links[src].local_addr()? && buf[..n] == *d,
        "wrong direct response"
    );
    Ok(buf[..n].to_vec())
}
async fn echo(
    via: Path,
    links: &[UdpSocket; 2],
    turn: &mut LoopbackPair,
    db: &Registry,
    ep: &mut [Endpoint; 2],
    payload: &[u8],
) -> Result<()> {
    let mut queue = VecDeque::from([(0, ep[0].request(db, 56001, payload)?)]);
    let mut seen = [false; 2];
    for _ in 0..16 {
        let Some((src, encrypted)) = queue.pop_front() else {
            break;
        };
        let bytes = match via {
            Path::Direct => direct(links, src, &encrypted).await?,
            Path::Relay => turn.pass(src, &encrypted).await?,
        };
        let dst = 1 - src;
        let received = ep[dst].receive(db, &bytes, "127.0.0.1".parse()?)?;
        if let Some(frame) = received.frame {
            ensure!(!seen[dst] && frame.bytes == payload, "wrong echo");
            seen[dst] = true;
        }
        queue.extend(received.wire.into_iter().map(|data| (dst, data)));
    }
    ensure!(
        seen == [true, true] && queue.is_empty(),
        "missing application echo"
    );
    Ok(())
}
// Apply the timeout to each round trip. Mismatched responses are errors, not packet loss.
async fn measure(mut ping: impl AsyncFnMut(u8) -> Result<()>) -> Result<(ProbeStats, Instant)> {
    let mut attempts = [None; 3];
    let mut last = Instant::now();
    for (index, delay) in attempts.iter_mut().enumerate() {
        let stamp = Instant::now();
        if let Ok(response) = timeout(Duration::from_millis(100), ping(index as u8)).await {
            response?;
            last = Instant::now();
            *delay = Some(last.duration_since(stamp));
        }
    }
    Ok((ProbeStats::measure(&attempts), last))
}

async fn lab(relay: &mut LoopbackPair, samples: &mut Vec<serde_json::Value>) -> Result<()> {
    let mut db = Registry::memory()?;
    let a = join(&mut db, "alpha")?;
    let b = join(&mut db, "beta")?;
    db.policy("alpha", "beta", 8123, true, now())?;
    let grant = db.permit("alpha", "beta", 8123, now())?;
    let mut ep = [
        Endpoint::new(&a, &grant, true)?,
        Endpoint::new(&b, &grant, false)?,
    ];
    let mut links = [
        UdpSocket::bind("127.0.0.1:0").await?,
        UdpSocket::bind("127.0.0.1:0").await?,
    ];
    let mut selector = Selector::default();
    let start = Instant::now();
    let mut selected = vec![];
    for n in 0..6 {
        // The peer changes ports at round 1. Its previous address remains in the candidate list for one round.
        let target = links[1].local_addr()?;
        if n == 1 {
            links[1] = UdpSocket::bind("127.0.0.1:0").await?;
        }
        if n == 2 {
            sleep(Duration::from_millis(2050)).await;
        }
        let (direct_probe, relay_probe) = tokio::try_join!(
            measure(async |index| {
                let request = [0x44, n, index];
                let data = deliver(&links, 0, target, &request).await?;
                direct(&links, 1, &data).await?;
                Ok(())
            }),
            measure(async |index| {
                // Delay only the measured relay probe, never application frames.
                let data = relay.pass(0, &[0x52, n, index]).await?;
                sleep(Duration::from_millis(20)).await;
                relay.pass(1, &data).await?;
                Ok(())
            })
        )?;
        let (primary_stats, primary_at) = direct_probe;
        let (fallback_stats, fallback_at) = relay_probe;
        let primary = primary_stats.sample(primary_at.elapsed(), true);
        let fallback = fallback_stats.sample(fallback_at.elapsed(), true);
        ensure!(
            primary_stats.replies == if n == 1 { 0 } else { 3 },
            "unexpected direct probe result"
        );
        ensure!(fallback_stats.replies == 3, "unexpected TURN probe failure");
        let via = selector
            .update(start.elapsed().as_millis() as u64, primary, fallback)
            .context("no path")?;
        let reason = match (selected.last(), via, primary) {
            (None, _, _) => "initial lower cost",
            (_, Path::Relay, None) => "direct probe timeout",
            (Some(Path::Relay), Path::Relay, Some(_)) => "direct recovery pending",
            (Some(Path::Relay), Path::Direct, _) => "three stable probes after cooldown",
            _ => "current path healthy",
        };
        samples.push(serde_json::json!({
            "timeMs": start.elapsed().as_millis(),
            "directMs": primary.map(|s|s.ms),
            "relayMs": fallback.map(|s|s.ms),
            "direct": primary_stats,
            "relay": fallback_stats,
            "path":format!("{via:?}"),
            "reason":reason
        }));
        selected.push(via);
        echo(via, &links, relay, &db, &mut ep, &[n; 256]).await?;
    }
    ensure!(
        selected
            == [
                Path::Direct,
                Path::Relay,
                Path::Relay,
                Path::Relay,
                Path::Direct,
                Path::Direct
            ],
        "unexpected path sequence {selected:?}"
    );
    db.revoke("alpha", now())?;
    ensure!(
        ep[0].request(&db, 56001, b"stop").is_err(),
        "revoked flow still active"
    );
    Ok(())
}
#[tokio::main]
async fn main() -> Result<()> {
    let file = PathBuf::from(
        std::env::args_os()
            .nth(1)
            .context("provide test node config")?,
    );
    let c = Config::load(&file)?;
    ensure!(!c.production, "debug only");
    let mut relay = LoopbackPair::open(&c).await?;
    let mut samples = Vec::new();
    let result = timeout(Duration::from_secs(15), lab(&mut relay, &mut samples)).await;
    let closed = timeout(Duration::from_secs(3), relay.close()).await;
    let count = closed
        .as_ref()
        .ok()
        .and_then(|v| v.as_ref().ok())
        .and_then(|v| v["closed"].as_u64());
    let passed = matches!(result, Ok(Ok(()))) && count == Some(2);
    println!(
        "{}",
        serde_json::json!({"ok":passed,"parallelProbes":true,"probeTimeoutMs":100,"samples":samples,
        "echoes":if passed{Some(6)}else{None},"injectedRelayDelayMs":20,"socketChange":samples.len()>=2,
        "wireguardPeers":2,"revoked":matches!(result,Ok(Ok(()))),"allocationsClosed":count})
    );
    result??;
    ensure!(closed??["closed"] == 2, "outstanding allocation");
    Ok(())
}
