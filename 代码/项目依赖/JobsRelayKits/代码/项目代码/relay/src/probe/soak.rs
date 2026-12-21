use super::*;
use std::time::Instant;
use tokio::time::{interval, MissedTickBehavior};

pub(super) async fn sample(c: &Config) -> Result<Value> {
    let state = timeout(Duration::from_secs(3), api(c, "status", None)).await??;
    ensure!(
        state["production"] == false
            && state["draining"] == false
            && state["reserved"] == 0
            && state["active"] == 0
            && state["grants"] == 0,
        "need an idle isolated debug instance"
    );
    Ok(state["stats"].clone())
}

/// Long-running turnover test for an isolated node. Every second opens new sessions on all transports.
pub async fn soak(c: &Config, seconds: u64, clients: usize, packets: u32) -> Result<()> {
    ensure!(
        !c.production
            && c.relay_ip.is_loopback()
            && (1..=86400).contains(&seconds)
            && (1..=8).contains(&clients)
            && (1..=1000).contains(&packets),
        "debug only, 1..86400 seconds, 1..8 pairs per transport, 1..1000 packets"
    );
    let modes = if c.cert.is_some() {
        &["udp", "tcp", "tls"][..]
    } else {
        &["udp", "tcp"][..]
    };
    let initial = sample(c).await?;
    let mut ticks = interval(Duration::from_secs(1));
    ticks.set_missed_tick_behavior(MissedTickBehavior::Skip);
    let start = Instant::now();
    let mut rounds = 0_u64;
    let mut durations = Vec::new();
    loop {
        ticks.tick().await;
        if start.elapsed().as_secs() >= seconds {
            break;
        }
        let mut tasks = tokio::task::JoinSet::new();
        let stamp = Instant::now();
        for &mode in modes {
            for _ in 0..clients {
                let cfg = c.clone();
                tasks.spawn(async move { check(&cfg, mode, packets, false).await });
            }
        }
        let mut errors = Vec::new();
        while let Some(result) = tasks.join_next().await {
            if let Err(err) = result? {
                errors.push(format!("{err:#}"));
            }
        }
        ensure!(
            errors.is_empty(),
            "failed at round {}: {:?}",
            rounds + 1,
            errors.first()
        );
        durations.push(stamp.elapsed().as_micros() as u64);
        rounds += 1;
        if rounds.is_multiple_of(30) || rounds == 1 {
            sample(c).await?;
            println!(
                "{}",
                json!({"event":"progress","rounds":rounds,"elapsedSec":start.elapsed().as_secs(),"active":0,"grants":0})
            );
        }
    }
    ensure!(rounds > 0, "no complete samples");
    let stats = sample(c).await?;
    let delta = |k: &str| -> Result<u64> {
        stats[k]
            .as_u64()
            .context("missing final counter")?
            .checked_sub(initial[k].as_u64().context("missing initial counter")?)
            .context("node counters reset")
    };
    let pairs = rounds * clients as u64 * modes.len() as u64;
    durations.sort_unstable();
    let at = |percent: usize| durations[(durations.len() * percent).div_ceil(100) - 1];
    let created = delta("allocated")?;
    let released = delta("released")?;
    let drops = delta("drops")?;
    let errors = delta("io_errors")?;
    let success = created == pairs * 2 && released == created && errors == 0 && drops == 0;
    println!(
        "{}",
        json!({"event":"summary","scope":"loopback-session-turnover","elapsedMs":start.elapsed().as_millis(),
        "transports":modes,"rounds":rounds,"pairsPerTransport":clients,"pairs":pairs,"channelRoundTrips":pairs*packets as u64,
        "roundMicroseconds":{"p50":at(50),"p95":at(95),"p99":at(99),"max":at(100)},
        "allocated":created,"released":released,"active":0,"grants":0,"drops":drops,"ioErrors":errors,
        "toPeer":delta("to_peer")?,"fromPeer":delta("from_peer")?,"ok":success})
    );
    ensure!(
        success,
        "turnover counters do not balance, check isolation and service health"
    );
    Ok(())
}
