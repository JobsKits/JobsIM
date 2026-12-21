//! One monotonic clock and one bounded round-robin queue per relay node.
//! Only authorized media is queued. Control packets never wait behind that queue.
use crate::state::Client;
use serde_json::{json, Value};
use std::{
    collections::{HashMap, VecDeque},
    net::SocketAddr,
    sync::{Arc, Weak},
    time::{Duration, Instant},
};
use tokio::{net::UdpSocket, sync::Notify};

const TOTAL: u32 = 50_000;
const CONTROL: u32 = 4_000;
const NEW: u32 = 2_000;
const DATA: u32 = TOTAL - CONTROL;
const MAX_FRAMES: usize = 2048;
const MAX_BYTES: usize = 4 * 1024 * 1024;
const PER_FLOW: usize = 32;
const FLOW_BYTES: usize = 192 * 1024;
pub(crate) const MAX_WAIT: Duration = Duration::from_millis(100);

struct Window {
    start: Instant,
    data: u32,
    control: u32,
    new: u32,
    refill: Instant,
    credit: u64,
}
const SCALE: u64 = 1_000_000_000;
const BURST: u64 = 184 * SCALE;
impl Window {
    fn new(now: Instant) -> Self {
        Self {
            start: now,
            data: 0,
            control: 0,
            new: 0,
            refill: now,
            credit: BURST,
        }
    }
    fn roll(&mut self, now: Instant) {
        if now.duration_since(self.start) >= Duration::from_secs(1) {
            self.start = now;
            self.data = 0;
            self.control = 0;
            self.new = 0;
        }
    }
    fn control(&mut self, now: Instant, established: bool) -> bool {
        self.roll(now);
        if self.control >= CONTROL || (!established && self.new >= NEW) {
            return false;
        }
        self.control += 1;
        self.new += u32::from(!established);
        true
    }
    fn media(&mut self, now: Instant) -> bool {
        self.roll(now);
        // Smooth out the fixed-window edge without creating a second full bucket at reset.
        let elapsed = now.duration_since(self.refill).min(Duration::from_secs(1));
        self.refill = now;
        self.credit = (self.credit + elapsed.as_nanos() as u64 * (u64::from(DATA) - BURST / SCALE))
            .min(BURST);
        if self.credit < SCALE || self.data >= DATA {
            return false;
        }
        self.credit -= SCALE;
        self.data += 1;
        true
    }
}

pub(crate) struct Frame {
    pub socket: Weak<UdpSocket>,
    pub peer: SocketAddr,
    pub channel: Option<u16>,
    pub data: Vec<u8>,
    pub since: Instant,
}
#[derive(Default)]
struct Flow {
    pending: VecDeque<Frame>,
    bytes: usize,
}
pub(crate) enum Next {
    Empty,
    Wait,
    Packet(Client, Frame),
}
pub(crate) struct Traffic {
    window: Window,
    flows: HashMap<Client, Flow>,
    order: VecDeque<Client>,
    frames: usize,
    bytes: usize,
    max_frames: usize,
    max_bytes: usize,
    pub wake: Arc<Notify>,
}
impl Traffic {
    pub fn new(now: Instant) -> Self {
        Self {
            window: Window::new(now),
            flows: Default::default(),
            order: Default::default(),
            frames: 0,
            bytes: 0,
            max_frames: 0,
            max_bytes: 0,
            wake: Arc::new(Notify::new()),
        }
    }
    pub fn status(&self) -> Value {
        json!({"totalPerSec":TOTAL,"controlPerSec":CONTROL,"mediaPerSec":DATA,
            "frames":self.frames,"bytes":self.bytes,"flows":self.flows.len(),
            "peakFrames":self.max_frames,"peakBytes":self.max_bytes,
            "maxFrames":MAX_FRAMES,"maxBytes":MAX_BYTES,"perFlow":PER_FLOW,
            "perFlowBytes":FLOW_BYTES,"maxWaitMs":MAX_WAIT.as_millis()})
    }
    pub fn control(&mut self, has_allocation: bool) -> bool {
        self.window.control(Instant::now(), has_allocation)
    }
    pub fn immediate(&mut self, now: Instant) -> bool {
        self.frames == 0 && self.window.media(now)
    }
    pub fn push(&mut self, c: Client, frame: Frame) -> bool {
        let size = frame.data.len();
        if self.frames >= MAX_FRAMES || self.bytes + size > MAX_BYTES {
            return false;
        }
        let q = self.flows.entry(c).or_default();
        if q.pending.len() >= PER_FLOW || q.bytes + size > FLOW_BYTES {
            return false;
        }
        if q.pending.is_empty() {
            self.order.push_back(c);
        }
        q.bytes += size;
        q.pending.push_back(frame);
        self.frames += 1;
        self.bytes += size;
        self.max_frames = self.max_frames.max(self.frames);
        self.max_bytes = self.max_bytes.max(self.bytes);
        if self.frames == 1 {
            self.wake.notify_one();
        }
        true
    }
    pub fn next(&mut self, now: Instant) -> Next {
        if self.frames == 0 {
            return Next::Empty;
        }
        if !self.window.media(now) {
            return Next::Wait;
        }
        let c = self.order.pop_front().expect("nonempty schedule");
        let flow = self.flows.get_mut(&c).expect("scheduled flow");
        let frame = flow.pending.pop_front().expect("nonempty flow");
        self.bytes -= frame.data.len();
        self.frames -= 1;
        flow.bytes -= frame.data.len();
        if flow.pending.is_empty() {
            self.flows.remove(&c);
        } else {
            self.order.push_back(c);
        }
        Next::Packet(c, frame)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn client(n: u64) -> Client {
        Client {
            addr: ([127, 0, 0, 1], 3000).into(),
            stream: n,
            transport: "tcp",
        }
    }
    fn frame(seq: u8, len: usize) -> Frame {
        Frame {
            socket: Weak::new(),
            peer: client(0).addr,
            channel: None,
            data: vec![seq; len],
            since: Instant::now(),
        }
    }
    #[test]
    fn one_window_caps_control_and_data_and_protects_existing_flows() {
        let epoch = Instant::now();
        let mut w = Window::new(epoch);
        for _ in 0..NEW {
            assert!(w.control(epoch, false))
        }
        assert!(!w.control(epoch, false));
        for _ in NEW..CONTROL {
            assert!(w.control(epoch, true))
        }
        assert!(!w.control(epoch, true));
        let mut total = 0;
        for us in (0..1_000_000).step_by(200) {
            while w.media(epoch + Duration::from_micros(us)) {
                total += 1;
            }
        }
        assert!(total > 45_000 && total + CONTROL <= TOTAL);
        assert!(w.control(epoch + Duration::from_secs(1), false));
        assert!(w.media(epoch + Duration::from_secs(1)));
        assert_eq!((w.control, w.new, w.data), (1, 1, 1));
    }
    #[test]
    fn round_robin_preserves_order_and_bounds_memory() {
        let epoch = Instant::now();
        let mut t = Traffic::new(epoch);
        for i in 0..PER_FLOW {
            assert!(t.push(client(1), frame(i as u8, 8)));
        }
        assert!(!t.push(client(1), frame(77, 8)));
        assert!(t.push(client(2), frame(88, 9)));
        for (who, seq) in [(1, 0), (2, 88), (1, 1)] {
            let Next::Packet(c, p) = t.next(epoch) else {
                panic!()
            };
            assert_eq!((c.stream, p.data[0]), (who, seq));
        }
        while let Next::Packet(_, _) = t.next(epoch) {}
        assert!(t.flows.is_empty() && t.order.is_empty() && t.frames == 0 && t.bytes == 0);
        for i in 0..64 {
            for _ in 0..PER_FLOW {
                assert!(t.push(client(i), frame(0, 1)));
            }
        }
        assert!(!t.push(client(70), frame(1, 2)));
        assert_eq!(t.frames, MAX_FRAMES);
        let mut t = Traffic::new(epoch);
        for i in 0..64 {
            assert!(t.push(client(i), frame(3, 64 * 1024)));
        }
        assert!(!t.push(client(99), frame(1, 1)));
        assert_eq!(t.bytes, MAX_BYTES);
    }
}
