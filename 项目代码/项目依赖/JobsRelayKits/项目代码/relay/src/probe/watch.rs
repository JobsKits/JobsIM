//! Observer-only, out-of-process monitor. Output contains lifecycle events, never raw API replies.
use super::*;
use serde::Deserialize;
use std::path::Path;
use tokio::time::{interval, Instant, MissedTickBehavior};

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Observer {
    api_port: u16,
    observer_token: String,
    production: bool,
}
#[derive(Deserialize)]
struct Counters {
    io_errors: u64,
    drops: u64,
    ingress_limited: u64,
    quota_denied: u64,
}
#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Sample {
    instance: String,
    role: String,
    production: bool,
    sample_at: u64,
    active: u64,
    reserved: u64,
    capacity: u64,
    draining: bool,
    stats: Counters,
}

pub fn export(c: &Config, path: &Path) -> Result<()> {
    witness::store(
        path,
        &json!({"api_port":c.api_port,"observer_token":c.observer_token,"production":c.production}),
    )
}

#[derive(Default)]
struct Health {
    previous: Option<Sample>,
    current: &'static str,
    since: u64,
    healthy_streak: usize,
    repeats: u64,
}
impl Health {
    fn assess(&mut self, point: Option<Sample>, at: u64, production: bool) -> &'static str {
        let Some(s) = point else { return "unreachable" };
        if s.role != "observer"
            || s.production != production
            || s.capacity == 0
            || s.active.saturating_add(s.reserved) > s.capacity
            || s.instance.is_empty()
        {
            return "invalid";
        }
        if s.sample_at.abs_diff(at) > 5 {
            return "stale";
        }
        let last = self.previous.replace(s);
        let s = self.previous.as_ref().unwrap();
        if let Some(old) = last {
            if old.instance != s.instance {
                return "restarted";
            }
            if s.stats.io_errors > old.stats.io_errors {
                return "io-fault";
            }
            if s.stats.ingress_limited > old.stats.ingress_limited
                || s.stats.quota_denied > old.stats.quota_denied
            {
                return "limited";
            }
            if s.stats.drops > old.stats.drops {
                return "dropping";
            }
        }
        if s.draining {
            return "draining";
        }
        if (s.active + s.reserved).saturating_mul(10) >= s.capacity.saturating_mul(9) {
            return "overloaded";
        }
        "healthy"
    }
    fn update(&mut self, sample: Option<Sample>, at: u64, production: bool) -> Option<Value> {
        let next = self.assess(sample, at, production);
        if next == "healthy" && !matches!(self.current, "" | "healthy") {
            self.healthy_streak += 1;
            if self.healthy_streak < 2 {
                return None;
            }
        } else {
            self.healthy_streak = 0;
        }
        if next == self.current {
            self.repeats += 1;
            return None;
        }
        let previous = self.current;
        let event = if previous.is_empty() && next == "healthy" {
            "initial"
        } else if next == "healthy" {
            "recovered"
        } else {
            "alert"
        };
        let result = json!({"event":event,"at":at,"state":next,
            "previous":if previous.is_empty(){None}else{Some(previous)},
            "previousSince":if previous.is_empty(){None}else{Some(self.since)},"suppressed":self.repeats});
        self.current = next;
        self.since = at;
        self.repeats = 0;
        Some(result)
    }
}
pub async fn run(path: &Path, seconds: u64, production: bool) -> Result<()> {
    let spec: Observer = serde_json::from_slice(&witness::read(path)?).map_err(|_| {
        anyhow::anyhow!("require independent observer file, not node configuration")
    })?;
    ensure!(
        spec.production == production && spec.api_port > 0 && spec.observer_token.len() >= 32,
        "observer configuration or mode mismatch"
    );
    ensure!((1..=86400).contains(&seconds), "duration must be 1..86400s");
    let start = Instant::now();
    let mut ticks = interval(Duration::from_secs(1));
    ticks.set_missed_tick_behavior(MissedTickBehavior::Skip);
    let mut health = Health::default();
    let mut count = 0;
    let mut incidents = 0;
    loop {
        ticks.tick().await;
        if start.elapsed().as_secs() >= seconds {
            break;
        }
        let response = timeout(
            Duration::from_secs(2),
            local_api(spec.api_port, &spec.observer_token, "status", None),
        )
        .await;
        let point = response
            .ok()
            .and_then(Result::ok)
            .and_then(|v| serde_json::from_value(v).ok());
        count += 1;
        if let Some(event) = health.update(point, now(), production) {
            if event["event"] == "alert" {
                incidents += 1;
            }
            println!("{event}");
        }
    }
    println!(
        "{}",
        json!({"event":"summary","samples":count,"alerts":incidents,
        "state":health.current,"since":health.since,"suppressed":health.repeats,"at":now()})
    );
    ensure!(
        health.current == "healthy",
        "node did not return to healthy status"
    );
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    fn point(at: u64, active: u64, errors: u64) -> Option<Sample> {
        Some(Sample {
            role: "observer".into(),
            instance: "one".into(),
            production: false,
            active,
            reserved: 0,
            capacity: 10,
            sample_at: at,
            draining: false,
            stats: Counters {
                io_errors: errors,
                drops: 0,
                quota_denied: 0,
                ingress_limited: 0,
            },
        })
    }
    #[test]
    fn stale_samples_failures_restarts_and_recovery_are_distinct() {
        let mut h = Health::default();
        assert_eq!(
            h.update(point(1, 0, 0), 10, false).unwrap()["state"],
            "stale"
        );
        assert_eq!(h.update(None, 11, false).unwrap()["state"], "unreachable");
        assert!(h.update(None, 12, false).is_none());
        let busy = h.update(point(13, 9, 0), 13, false).unwrap();
        assert_eq!(busy["suppressed"], 1);
        assert_eq!(busy["state"], "overloaded");
        assert_eq!(
            h.update(point(14, 0, 1), 14, false).unwrap()["state"],
            "io-fault"
        );
        assert!(h.update(point(15, 0, 1), 15, false).is_none());
        assert_eq!(
            h.update(point(16, 0, 1), 16, false).unwrap()["event"],
            "recovered"
        );
        let mut restart = point(17, 0, 0).unwrap();
        restart.instance = "two".into();
        assert_eq!(
            h.update(Some(restart), 17, false).unwrap()["state"],
            "restarted"
        );
        assert_eq!(
            h.update(point(18, 0, 0), 18, true).unwrap()["state"],
            "invalid"
        );
    }
}
