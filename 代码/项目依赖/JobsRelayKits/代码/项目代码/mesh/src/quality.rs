//! Measurements from one path and one probe round. Never reuse a previous path's observations.
use crate::paths::Sample;
use serde::Serialize;
use std::time::Duration;

#[derive(Clone, Debug, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ProbeStats {
    pub attempts: usize,
    pub replies: usize,
    pub mean_rtt_us: Option<u64>,
    pub jitter_us: Option<u64>,
    pub loss_per_mille: Option<u16>,
}

impl ProbeStats {
    /// Entries are in send order. None means a missed deadline, never a zero-latency response.
    pub fn measure(round: &[Option<Duration>]) -> Self {
        let mut previous = None;
        let mut total = 0_u128;
        let mut changes = 0_u128;
        let mut replies = 0_usize;
        for delay in round.iter().flatten() {
            let us = delay.as_micros().min(u64::MAX as u128) as u64;
            if let Some(last) = previous {
                changes += us.abs_diff(last) as u128;
            }
            previous = Some(us);
            total += us as u128;
            replies += 1;
        }
        let attempts = round.len();
        Self {
            attempts,
            replies,
            mean_rtt_us: (replies != 0).then(|| (total / replies as u128) as u64),
            jitter_us: (replies > 1).then(|| (changes / (replies - 1) as u128) as u64),
            loss_per_mille: (attempts != 0)
                .then(|| ((attempts - replies) as u128 * 1000 / attempts as u128) as u16),
        }
    }

    /// Age starts at the last verified response. Two replies are required to measure jitter.
    pub fn sample(&self, age: Duration, allowed: bool) -> Option<Sample> {
        let millis = |us: u64| (us / 1000).min(u32::MAX as u64) as u32;
        Some(Sample {
            ms: millis(self.mean_rtt_us?),
            loss_per_mille: self.loss_per_mille?,
            jitter_ms: millis(self.jitter_us?),
            age_ms: age.as_millis().min(u32::MAX as u128) as u32,
            allowed,
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::paths::{Path, Selector};
    fn delay(ms: u64) -> Option<Duration> {
        Some(Duration::from_millis(ms))
    }

    #[test]
    fn missing_data_is_not_a_fast_path() {
        let empty = ProbeStats::measure(&[]);
        assert_eq!(empty.loss_per_mille, None);
        let failed = ProbeStats::measure(&[None; 3]);
        assert_eq!(failed.loss_per_mille, Some(1000));
        assert_eq!(failed.mean_rtt_us, None);
        let one = ProbeStats::measure(&[None, delay(10), None]);
        for stats in [empty, failed, one] {
            assert!(stats.sample(Duration::ZERO, true).is_none());
        }
    }

    #[test]
    fn gaps_count_as_loss_and_variation_costs_latency() {
        let raw = ProbeStats::measure(&[delay(15), None, delay(6), delay(9)]);
        assert_eq!(raw.loss_per_mille, Some(250));
        assert_eq!(raw.mean_rtt_us, Some(10_000));
        assert_eq!(raw.jitter_us, Some(6_000));
        let stable = ProbeStats::measure(&[delay(25); 3]);
        let relay = stable.sample(Duration::ZERO, true);
        let direct = raw.sample(Duration::ZERO, true);
        let mut s = Selector::default();
        assert_eq!(s.update(0, direct, relay), Some(Path::Relay));
        let revoked = stable.sample(Duration::ZERO, false);
        let stale = stable.sample(Duration::from_millis(3001), true);
        assert_eq!(s.update(1, stale, revoked), None);
    }

    #[test]
    fn half_loss_is_unusable_even_if_latency_is_good() {
        let half = ProbeStats::measure(&[delay(1), delay(1), None, None]);
        let sample = half.sample(Duration::ZERO, true);
        assert_eq!(sample.unwrap().loss_per_mille, 500);
        assert_eq!(Selector::default().update(0, sample, None), None);
    }
}
