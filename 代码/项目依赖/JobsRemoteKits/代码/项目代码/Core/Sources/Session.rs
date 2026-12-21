//! JobsRemoteKits · per-viewer screen consent and input ordering.
#![no_std]

use core::cell::UnsafeCell;
use core::sync::atomic::{AtomicBool, AtomicU32, Ordering};

const CAPACITY: usize = 256;
const MAX_TTL_MS: f64 = 3_600_000.0;
const LAST_ID: u32 = i32::MAX as u32;

#[derive(Clone, Copy, PartialEq, Eq)]
#[repr(u32)]
enum Phase {
    Idle = 0,
    Viewing = 1,
    Requested = 2,
    Control = 3,
}

struct Session {
    owner: u32,
    phase: Phase,
    grant: u32,
    sequence: u32,
    checked_at: f64,
    expires: f64,
}

impl Session {
    const EMPTY: Self = Self {
        owner: 0,
        phase: Phase::Idle,
        grant: 0,
        sequence: 0,
        checked_at: 0.0,
        expires: 0.0,
    };

    fn reset(&mut self, phase: Phase) {
        *self = Self {
            owner: self.owner,
            phase,
            ..Self::EMPTY
        };
    }

    fn refresh(&mut self, now: f64) {
        if self.phase == Phase::Control {
            // Expiry, invalid clocks and clock rollback all fail closed.
            if now >= self.checked_at && now < self.expires {
                self.checked_at = now;
            } else {
                self.reset(Phase::Viewing);
            }
        }
    }
}

struct Slot {
    in_use: AtomicBool,
    session: UnsafeCell<Session>,
}

// SAFETY: all access to session goes through with(), under its exclusive flag.
unsafe impl Sync for Slot {}

impl Slot {
    const EMPTY: Self = Self {
        in_use: AtomicBool::new(false),
        session: UnsafeCell::new(Session::EMPTY),
    };

    fn with(&self, action: impl FnOnce(&mut Session) -> u32) -> u32 {
        // Only fixed-size updates run inside the guard. Never call the host here.
        while self
            .in_use
            .compare_exchange_weak(false, true, Ordering::Acquire, Ordering::Relaxed)
            .is_err()
        {
            core::hint::spin_loop();
        }
        // SAFETY: the guard above excludes all other readers and writers.
        let result = action(unsafe { &mut *self.session.get() });
        self.in_use.store(false, Ordering::Release);
        result
    }
}

static SLOTS: [Slot; CAPACITY] = [const { Slot::EMPTY }; CAPACITY];
static NEXT_OWNER: AtomicU32 = AtomicU32::new(1);
static NEXT_GRANT: AtomicU32 = AtomicU32::new(1);

// IDs stay positive in JavaScript. Never wrap, including after slot reuse.
fn unique(counter: &AtomicU32) -> u32 {
    counter
        .fetch_update(Ordering::Relaxed, Ordering::Relaxed, |n| {
            (n <= LAST_ID).then_some(n.wrapping_add(1))
        })
        .unwrap_or(0)
}

fn slot(h: u32) -> &'static Slot {
    &SLOTS[h as usize % CAPACITY]
}

fn update(h: u32, action: impl FnOnce(&mut Session) -> u32) -> u32 {
    if h == 0 {
        return 0;
    }
    slot(h).with(|s| if s.owner == h { action(s) } else { 0 })
}

#[unsafe(no_mangle)]
pub extern "C" fn jr_new() -> u32 {
    for _ in 0..CAPACITY {
        let h = unique(&NEXT_OWNER);
        if h == 0 {
            break;
        }
        let allocated = slot(h).with(|s| {
            if s.owner != 0 {
                return 0;
            }
            s.owner = h;
            h
        });
        if allocated != 0 {
            return allocated;
        }
    }
    0
}

#[unsafe(no_mangle)]
pub extern "C" fn jr_free(h: u32) -> u32 {
    update(h, |s| {
        *s = Session::EMPTY;
        1
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn jr_start(h: u32) -> u32 {
    update(h, |s| {
        if s.phase == Phase::Idle {
            s.phase = Phase::Viewing;
        }
        1
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn jr_request(h: u32) -> u32 {
    update(h, |s| {
        if s.phase == Phase::Viewing {
            s.phase = Phase::Requested;
        }
        (s.phase == Phase::Requested) as u32
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn jr_deny(h: u32) -> u32 {
    update(h, |s| {
        if s.phase != Phase::Requested {
            return 0;
        }
        s.reset(Phase::Viewing);
        1
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn jr_grant(h: u32, now: f64, ttl: f64) -> u32 {
    update(h, |s| {
        let expires = now + ttl;
        if s.phase != Phase::Requested
            || !(now >= 0.0
                && ttl > 0.0
                && ttl <= MAX_TTL_MS
                && expires.is_finite()
                && expires > now)
        {
            return 0;
        }
        let grant = unique(&NEXT_GRANT);
        if grant == 0 {
            return 0;
        }
        s.phase = Phase::Control;
        s.grant = grant;
        s.sequence = 0;
        s.checked_at = now;
        s.expires = expires;
        grant
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn jr_revoke(h: u32) -> u32 {
    update(h, |s| {
        if s.phase == Phase::Idle {
            return 0;
        }
        s.reset(Phase::Viewing);
        1
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn jr_state(h: u32, now: f64) -> u32 {
    update(h, |s| {
        s.refresh(now);
        s.phase as u32
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn jr_accept(h: u32, grant: u32, sequence: u32, now: f64) -> u32 {
    update(h, |s| {
        s.refresh(now);
        if s.phase != Phase::Control || grant != s.grant || sequence <= s.sequence {
            return 0;
        }
        s.sequence = sequence;
        1
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn jr_stop(h: u32) -> u32 {
    update(h, |s| {
        s.reset(Phase::Idle);
        1
    })
}
