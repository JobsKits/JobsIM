//! Bounded same-allocation test. It deliberately never reconnects or re-allocates on failure.
use super::*;
use std::time::Instant;
use tokio::time::{interval, MissedTickBehavior};

async fn hold(c: &Config, mode: &str, sid: &str, seconds: u64) -> Result<Value> {
    let mut a = Peer::open(c, mode, sid, "a", false).await?;
    let mut b = Peer::open(c, mode, sid, "b", false).await?;
    // Force a signed stale-nonce response before the first refresh.
    a.nonce = b"expired-probe-nonce".to_vec();
    let mut clock = interval(Duration::from_millis(200));
    clock.set_missed_tick_behavior(MissedTickBehavior::Skip);
    let start = Instant::now();
    let mut renew = Duration::ZERO;
    let mut rounds = 0u64;
    let mut samples = Vec::new();
    let mut max_gap = 0;
    let mut previous = start;
    let mut count = 0u64;
    loop {
        clock.tick().await;
        if start.elapsed() >= renew {
            a.refresh(120).await?;
            a.allow(b.addr, true).await?;
            b.refresh(120).await?;
            b.allow(a.addr, true).await?;
            renew = start.elapsed() + Duration::from_secs(45);
            count += 1;
        }
        let mut data = [42u8; 997];
        data[..8].copy_from_slice(&rounds.to_be_bytes());
        let frame = channel(0x4001, &data);
        let stamp = Instant::now();
        a.link.send(frame.clone()).await?;
        ensure!(
            unpack(&b.link.read().await?) == Some((0x4001, data.as_slice())),
            "outbound payload mismatch"
        );
        b.link.send(frame).await?;
        ensure!(
            unpack(&a.link.read().await?) == Some((0x4001, data.as_slice())),
            "echo payload mismatch"
        );
        let end = Instant::now();
        let gap = end.duration_since(previous);
        max_gap = max_gap.max(gap.as_micros());
        ensure!(
            gap < Duration::from_secs(3),
            "continuity gap exceeded 3 seconds"
        );
        previous = end;
        samples.push(end.duration_since(stamp).as_micros());
        rounds += 1;
        if start.elapsed().as_secs() >= seconds {
            break;
        }
    }
    a.refresh(0).await?;
    b.refresh(0).await?;
    samples.sort_unstable();
    let at = |p: usize| samples[(p * samples.len()).div_ceil(100) - 1];
    Ok(
        json!({"transport":mode,"elapsedMs":start.elapsed().as_millis(),"channelRoundTrips":rounds,
        "bindAndRefreshCycles":count,"maxSampleGapUs":max_gap,
        "rttUs":{"p50":at(50),"p95":at(95),"p99":at(99),"max":at(100)}}),
    )
}

async fn exercise(c: Config, mode: &str, seconds: u64) -> Result<Value> {
    let sid = token();
    let result = timeout(
        Duration::from_secs(seconds + 10),
        hold(&c, mode, &sid, seconds),
    )
    .await;
    timeout(
        Duration::from_secs(3),
        api(&c, "revoke", Some(json!({"tenant":"probe","session":sid}))),
    )
    .await??;
    result
        .with_context(|| format!("{mode} sustain timeout"))?
        .with_context(|| format!("{mode} sustain"))
}

pub async fn sustain(c: &Config, seconds: u64) -> Result<()> {
    ensure!(
        !c.production
            && c.relay_ip.is_loopback()
            && c.public_ip.is_loopback()
            && (1..=c.ttl.saturating_sub(15)).contains(&seconds),
        "require isolated debug node and 1..TTL-15 seconds"
    );
    let initial = soak::sample(c).await?;
    let mut tasks = tokio::task::JoinSet::new();
    for mode in ["udp", "tcp", "tls"] {
        if mode == "tls" && c.cert.is_none() {
            continue;
        }
        tasks.spawn(exercise(c.clone(), mode, seconds));
    }
    let mut reports = Vec::new();
    let mut errors = Vec::new();
    while let Some(result) = tasks.join_next().await {
        match result? {
            Ok(v) => reports.push(v),
            Err(e) => errors.push(format!("{e:#}")),
        }
    }
    let stats = soak::sample(c).await?;
    ensure!(errors.is_empty(), "continuity check failed: {errors:?}");
    let delta = |k: &str| -> Result<u64> {
        stats[k]
            .as_u64()
            .context("missing counter")?
            .checked_sub(initial[k].as_u64().context("missing baseline")?)
            .context("node restarted")
    };
    let allocated = delta("allocated")?;
    let released = delta("released")?;
    let drops = delta("drops")?;
    let errors = delta("io_errors")?;
    let refreshes = delta("refreshes")?;
    let expected: u64 = reports
        .iter()
        .map(|v| v["bindAndRefreshCycles"].as_u64().unwrap_or_default() * 2)
        .sum();
    let ok = allocated == reports.len() as u64 * 2
        && allocated == released
        && refreshes == expected
        && drops == 0
        && errors == 0;
    reports.sort_by_key(|v| v["transport"].as_str().unwrap_or_default().to_owned());
    println!(
        "{}",
        json!({"scope":"loopback-same-allocations","ok":ok,"requestedSeconds":seconds,"samples":reports,
        "allocated":allocated,"released":released,"refreshes":refreshes,"drops":drops,"ioErrors":errors,
        "grants":0,"active":0,"reserved":0})
    );
    ensure!(ok, "unbalanced counters or data loss");
    Ok(())
}
