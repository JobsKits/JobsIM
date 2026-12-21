//! Path candidates supplied by the transport. Missing telemetry is not a successful probe.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Path {
    Direct,
    Relay,
}
#[derive(Clone, Copy, Debug)]
pub struct Sample {
    pub ms: u32,
    pub loss_per_mille: u16,
    pub jitter_ms: u32,
    pub age_ms: u32,
    pub allowed: bool,
}

impl Sample {
    fn cost(self) -> Option<u64> {
        (self.age_ms <= 3000 && self.allowed && self.loss_per_mille < 500)
            .then_some(self.ms as u64 + 2 * self.jitter_ms as u64 + self.loss_per_mille as u64)
    }
}

#[derive(Default)]
pub struct Selector {
    current: Option<Path>,
    streak: u8,
    last_change: u64,
}

impl Selector {
    pub fn update(
        &mut self,
        at_ms: u64,
        direct: Option<Sample>,
        relay: Option<Sample>,
    ) -> Option<Path> {
        let (a, b) = (direct.and_then(Sample::cost), relay.and_then(Sample::cost));
        let next = match (a, b) {
            (None, None) => None,
            (None, Some(_)) => Some(Path::Relay),
            (Some(_), None) => Some(Path::Direct),
            (Some(a), Some(b)) => {
                let best = if a <= b { Path::Direct } else { Path::Relay };
                match self.current {
                    Some(path)
                        if path != best
                            && a.abs_diff(b) >= 10
                            && at_ms.saturating_sub(self.last_change) >= 2000 =>
                    {
                        self.streak += 1;
                        if self.streak < 3 {
                            return Some(path);
                        }
                        Some(best)
                    }
                    Some(path) => Some(path),
                    None => Some(best),
                }
            }
        };
        self.streak = 0;
        if next != self.current {
            self.last_change = at_ms;
            self.current = next;
        }
        next
    }
}
