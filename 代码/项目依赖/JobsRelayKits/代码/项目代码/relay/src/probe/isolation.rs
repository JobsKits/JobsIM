//! Two authorized pairs on a dedicated debug node. Deliberate loss is confined to one stream.
use super::*;
use std::time::Instant;
use tokio::time::sleep;

const BATCHES: usize = 32;
const FRAMES: usize = 512;
const QUIET_ROUNDS: u32 = 80;

async fn pair(c: &Config, mode: &str, sid: &str) -> Result<(Peer, Peer)> {
    let mut a = Peer::open(c, mode, sid, "a", false).await?;
    let mut b = Peer::open(c, mode, sid, "b", false).await?;
    a.allow(b.addr, true).await?;
    b.allow(a.addr, true).await?;
    Ok((a, b))
}
async fn revoke(c: &Config, sid: &str) -> Result<Value> {
    timeout(
        Duration::from_secs(3),
        api(c, "revoke", Some(json!({"tenant":"probe","session":sid}))),
    )
    .await?
}

async fn run(c: &Config, busy: &str, quiet: &str) -> Result<Value> {
    let (mut source, mut target) = pair(c, "tcp", busy).await?;
    let (mut a, mut b) = pair(c, "udp", quiet).await?;
    let (done, finished) = tokio::sync::oneshot::channel();
    let start = Instant::now();
    let sender = async {
        let batch = channel(0x4001, &[0x41; 64]).repeat(FRAMES);
        for index in 0..BATCHES {
            source.link.send(batch.clone()).await?;
            if index % 4 == 3 {
                source.refresh(60).await?;
            }
            sleep(Duration::from_millis(5)).await;
        }
        let elapsed = start.elapsed();
        let stamp = Instant::now();
        let closed = revoke(c, busy).await?;
        let revoke_us = stamp.elapsed().as_micros();
        ensure!(
            closed["closed"] == 2,
            "failed to revoke both busy allocations"
        );
        // Markers differ from all authorized test data, including frames already in flight.
        source.link.send(channel(0x4001, &[0x79; 64])).await?;
        sleep(Duration::from_millis(250)).await;
        let _ = done.send(());
        anyhow::Ok((elapsed, revoke_us, closed["closed"].clone()))
    };
    let receiver = async {
        let mut count = 0;
        let mut finished = finished;
        loop {
            let data = tokio::select! {
                _=&mut finished=>break,
                packet=target.link.read()=>packet?,
            };
            ensure!(
                unpack(&data) == Some((0x4001, &[0x41; 64][..])),
                "unexpected payload after revocation"
            );
            count += 1;
        }
        anyhow::Ok(count)
    };
    let neighbor = async {
        let mut timings = Vec::new();
        let mut samples = Vec::new();
        for seq in 0..QUIET_ROUNDS {
            let data = seq.to_be_bytes();
            let wire = channel(0x4001, &data);
            let begin = Instant::now();
            a.link.send(wire.clone()).await?;
            ensure!(
                unpack(&b.link.read().await?) == Some((0x4001, &data[..])),
                "neighbor outbound data mismatch"
            );
            b.link.send(wire).await?;
            ensure!(
                unpack(&a.link.read().await?) == Some((0x4001, &data[..])),
                "neighbor echo mismatch"
            );
            timings.push(begin.elapsed().as_micros());
            samples.push(start.elapsed());
            if seq % 10 == 3 {
                a.refresh(60).await?;
            }
            sleep(Duration::from_millis(5)).await;
        }
        anyhow::Ok((timings, samples))
    };
    let ((window, revoke_us, closed), received, (mut delays, samples)) =
        tokio::try_join!(sender, receiver, neighbor)?;
    let overlap = samples.iter().filter(|s| **s < window).count();
    ensure!(
        overlap >= 2 && received > 0,
        "inconclusive concurrent sample"
    );
    let after = api(c, "status", None).await?;
    ensure!(
        after["active"] == 2 && after["grants"] == 2,
        "neighbor did not retain its own allocations"
    );
    a.refresh(0).await?;
    b.refresh(0).await?;
    delays.sort_unstable();
    Ok(
        json!({"busyFramesOffered":BATCHES*FRAMES,"busyFramesReceived":received,
        "busyWindowMs":window.as_millis(),"neighborRoundTrips":delays.len(),"duringBusyWindow":overlap,
        "neighborP95Us":delays[(delays.len()*95).div_ceil(100)-1],
        "neighborMaxUs":delays.last(),"revocationUs":revoke_us,"revokedAllocations":closed,
        "postRevokeMarkerObserved":false,"observationMs":250}),
    )
}

pub async fn isolation(c: &Config) -> Result<()> {
    ensure!(
        !c.production && c.relay_ip.is_loopback() && c.public_ip.is_loopback() && c.capacity >= 4,
        "isolated loopback debug node required"
    );
    let before = soak::sample(c).await?;
    let busy = token();
    let quiet = token();
    let result = timeout(Duration::from_secs(15), run(c, &busy, &quiet)).await;
    let (first, second) = tokio::join!(revoke(c, &busy), revoke(c, &quiet));
    first?;
    second?;
    let mut report = result.context("neighbor traffic timed out")??;
    let after = soak::sample(c).await?;
    let delta = |key: &str| -> Result<u64> {
        after[key]
            .as_u64()
            .context("missing final counter")?
            .checked_sub(before[key].as_u64().context("missing initial counter")?)
            .context("counters reset")
    };
    for name in [
        "allocated",
        "released",
        "revoked",
        "drops",
        "queue_overflow",
        "queue_expired",
        "queue_cancelled",
        "media_queued",
        "media_dequeued",
        "io_errors",
    ] {
        report[name] = json!(delta(name)?);
    }
    let ok = delta("allocated")? == 4
        && delta("released")? == 2
        && delta("revoked")? == 2
        && delta("io_errors")? == 0
        && delta("queue_overflow")? > 0
        && delta("queue_expired")? == 0
        && delta("media_queued")? == delta("media_dequeued")? + delta("queue_cancelled")?;
    report["ok"] = json!(ok);
    report["scope"] = json!("loopback-overload-isolation");
    println!("{report}");
    ensure!(
        ok,
        "expected bounded pressure and balanced cleanup were not observed"
    );
    Ok(())
}
