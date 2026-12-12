//! Local (ChudLarp): smart keyboard pedals and traffic follow at the wheel.
//!
//! `smart_throttle = 1` in `controls.ini` (or `LARP_SMART_THROTTLE=1`), off by
//! default. A key is on or off, but how it is pressed says how much pedal is
//! wanted, so W / S are read by their timing instead of passed as 0 or 1:
//!
//! - Held: almost straight to full (a short first step of [`FIRST_STEP`] for
//!   [`FIRST_STEP_FOR`], up to full by [`FULL_BY`]), so holding feels as stock.
//! - Tapped in a rhythm (presses shorter than [`TAP_MAX`]): the pedal settles
//!   at the share of time the key is down (smoothed over [`DUTY_TAU`]) and
//!   holds it through the gaps between taps (up to [`GRACE`]), like a foot
//!   kept part way down: slow taps a little gas, fast taps more.
//! - Let go after a hold, or no tap for [`GRACE`]: zero at once, no coasting lag.
//! - From tapping, holding past [`SOLID`] goes to full (kick-down).
//!
//! Traffic follow (`traffic_follow = 1` / `LARP_TRAFFIC_FOLLOW=1`, needs the
//! ChudFollow ViceHook plugin): the plugin reads the car's speed and the car
//! ahead in the lane and writes a gas cap (0..1) to a small shared block
//! ([`FOLLOW_MAP`]); while the gas is tapped (not held solid) the gas is capped
//! to it, so the car keeps the leader's speed and a gap. Holding W solid
//! overrides it. A cap older than [`FOLLOW_STALE_MS`] is ignored.

use std::sync::Mutex;
use std::sync::atomic::{AtomicBool, Ordering};
use std::time::{Duration, Instant};

pub const FIRST_STEP: f32 = 0.45;
pub const FIRST_STEP_FOR: Duration = Duration::from_millis(110);
pub const FULL_BY: Duration = Duration::from_millis(240);
pub const TAP_MAX: Duration = Duration::from_millis(300);
pub const SOLID: Duration = Duration::from_millis(450);
pub const GRACE: Duration = Duration::from_millis(280);
pub const DUTY_TAU: f32 = 0.40;
/// The least pedal a tapping rhythm gives.
pub const TAP_FLOOR: f32 = 0.18;

pub const FOLLOW_MAP: &str = "Local\\ChudLarpFollow";
pub const FOLLOW_MAGIC: u32 = 0x574C_4F46; // "FOLW"
pub const FOLLOW_STALE_MS: u64 = 400;

static SMART: AtomicBool = AtomicBool::new(false);
static FOLLOW: AtomicBool = AtomicBool::new(false);

pub fn set_enabled(smart: bool, follow: bool) {
    SMART.store(smart, Ordering::Relaxed);
    FOLLOW.store(follow, Ordering::Relaxed);
}

pub fn smart_on() -> bool {
    SMART.load(Ordering::Relaxed)
}

/// One pedal key read by its timing.
#[derive(Clone, Copy, Debug, Default)]
pub struct Pedal {
    held: bool,
    /// The last press or release.
    edge: Option<Instant>,
    last: Option<Instant>,
    duty: f32,
    /// The last press was a tap (and a rhythm may be under way).
    tapping: bool,
}

impl Pedal {
    pub fn reset(&mut self) {
        *self = Pedal::default();
    }

    fn level(&self) -> f32 {
        (0.10 + self.duty * 1.15).clamp(TAP_FLOOR, 1.0)
    }

    /// Whether the key is held solid now (held past [`SOLID`], or held with no
    /// rhythm before it): the driver asks for everything.
    pub fn solid(&self, now: Instant) -> bool {
        self.held && (!self.tapping || self.edge.is_none_or(|e| now.duration_since(e) >= SOLID))
    }

    pub fn step(&mut self, held: bool, now: Instant) -> f32 {
        let dt = self.last.map_or(0.0, |t| now.duration_since(t).as_secs_f32().min(0.1));
        self.last = Some(now);
        let h = if held { 1.0 } else { 0.0 };
        self.duty += (h - self.duty) * (1.0 - (-dt / DUTY_TAU).exp());
        if held != self.held {
            if !held {
                // A release: was that press a tap?
                self.tapping = self.edge.is_some_and(|e| now.duration_since(e) < TAP_MAX);
            }
            self.edge = Some(now);
            self.held = held;
        }
        let since = self.edge.map_or(Duration::ZERO, |e| now.duration_since(e));
        if held {
            if self.tapping && since < SOLID {
                return self.level().max(FIRST_STEP.min(self.level() + 0.1));
            }
            self.tapping = self.tapping && since < SOLID;
            if since < FIRST_STEP_FOR {
                return FIRST_STEP;
            }
            if since < FULL_BY {
                let k = (since - FIRST_STEP_FOR).as_secs_f32() / (FULL_BY - FIRST_STEP_FOR).as_secs_f32();
                return FIRST_STEP + (1.0 - FIRST_STEP) * k;
            }
            1.0
        } else if self.tapping && since < GRACE {
            self.level()
        } else {
            0.0
        }
    }
}

struct State {
    gas: Pedal,
    brake: Pedal,
}

static STATE: Mutex<State> = Mutex::new(State {
    gas: Pedal { held: false, edge: None, last: None, duty: 0.0, tapping: false },
    brake: Pedal { held: false, edge: None, last: None, duty: 0.0, tapping: false },
});

/// At the wheel (driver's seat, gameplay camera, wheel closed): the gas and
/// brake keys' states in, the (gas, brake) pedal levels out.
pub fn pedals(gas_key: bool, brake_key: bool) -> (f32, f32) {
    let now = Instant::now();
    let mut st = STATE.lock().unwrap_or_else(|e| e.into_inner());
    let mut gas = st.gas.step(gas_key, now);
    let brake = st.brake.step(brake_key, now);
    if FOLLOW.load(Ordering::Relaxed)
        && gas > 0.0
        && !st.gas.solid(now)
        && !brake_key
        && let Some(cap) = follow_cap()
    {
        gas = gas.min(cap);
    }
    (gas, brake)
}

/// Off the wheel: forget the pedals so a rhythm does not carry into the next drive.
pub fn idle() {
    let mut st = STATE.lock().unwrap_or_else(|e| e.into_inner());
    st.gas.reset();
    st.brake.reset();
}

#[repr(C)]
struct FollowBlock {
    magic: u32,
    _pad: u32,
    tick_ms: u64,
    cap: f32,
    lead_m: f32,
}

static VIEW: Mutex<(usize, Option<Instant>)> = Mutex::new((0, None));

fn follow_cap() -> Option<f32> {
    let mut v = VIEW.lock().unwrap_or_else(|e| e.into_inner());
    if v.0 == 0 {
        // Look for the plugin's block at most once a second.
        let now = Instant::now();
        if v.1.is_some_and(|t| now.duration_since(t) < Duration::from_secs(1)) {
            return None;
        }
        v.1 = Some(now);
        v.0 = open_view();
        if v.0 == 0 {
            return None;
        }
        tracing::info!("smart driving: traffic follow block found (ChudFollow plugin)");
    }
    // SAFETY: a view of size_of::<FollowBlock>() made by `open_view`, never unmapped;
    // the plugin writes it whole each tick, a torn read only gives one stale cap.
    let b = unsafe { std::ptr::read_volatile(v.0 as *const FollowBlock) };
    if b.magic != FOLLOW_MAGIC || !b.cap.is_finite() {
        return None;
    }
    // SAFETY: plain call.
    let now = unsafe { windows_sys::Win32::System::SystemInformation::GetTickCount64() };
    if now.saturating_sub(b.tick_ms) > FOLLOW_STALE_MS || b.cap >= 1.0 {
        return None;
    }
    Some(b.cap.clamp(0.0, 1.0))
}

fn open_view() -> usize {
    use windows_sys::Win32::System::Memory::{FILE_MAP_READ, MapViewOfFile, OpenFileMappingW};
    let name: Vec<u16> = FOLLOW_MAP.encode_utf16().chain(std::iter::once(0)).collect();
    // SAFETY: a NUL-terminated name; a null handle is checked.
    unsafe {
        let h = OpenFileMappingW(FILE_MAP_READ, 0, name.as_ptr());
        if h.is_null() {
            return 0;
        }
        let view = MapViewOfFile(h, FILE_MAP_READ, 0, 0, std::mem::size_of::<FollowBlock>());
        view.Value as usize
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn ms(n: u64) -> Duration {
        Duration::from_millis(n)
    }

    #[test]
    fn a_hold_goes_to_full_quickly() {
        let t0 = Instant::now();
        let mut p = Pedal::default();
        assert_eq!(p.step(true, t0), FIRST_STEP);
        assert!(p.step(true, t0 + ms(170)) > FIRST_STEP);
        assert_eq!(p.step(true, t0 + ms(260)), 1.0);
        assert!(p.solid(t0 + ms(260)));
        // Let go after a hold: zero at once.
        assert_eq!(p.step(false, t0 + ms(400)), 0.0);
    }

    #[test]
    fn a_rhythm_of_taps_holds_a_part_pedal_through_the_gaps() {
        let t0 = Instant::now();
        let mut p = Pedal::default();
        let mut t = t0;
        let mut outs = Vec::new();
        // 100 ms down, 200 ms up, for 3 s, sampled every 10 ms.
        for i in 0..300u64 {
            t = t0 + ms(i * 10);
            let held = (i * 10) % 300 < 100;
            outs.push(p.step(held, t));
        }
        let tail = &outs[200..];
        let min = tail.iter().cloned().fold(1.0, f32::min);
        let max = tail.iter().cloned().fold(0.0, f32::max);
        assert!(min > 0.15, "gap kept the pedal: {min}");
        assert!(max < 0.75, "taps stay part way: {max}");
        assert!(!p.solid(t));
        // No tap for longer than the grace: zero.
        assert_eq!(p.step(false, t + ms(400)), 0.0);
    }

    #[test]
    fn faster_taps_give_more_pedal() {
        let run = |down: u64, period: u64| {
            let t0 = Instant::now();
            let mut p = Pedal::default();
            let mut sum = 0.0;
            for i in 0..400u64 {
                let held = (i * 10) % period < down;
                let o = p.step(held, t0 + ms(i * 10));
                if i >= 200 {
                    sum += o;
                }
            }
            sum / 200.0
        };
        assert!(run(120, 200) > run(60, 260) + 0.15);
    }

    #[test]
    fn holding_from_a_rhythm_kicks_down_to_full() {
        let t0 = Instant::now();
        let mut p = Pedal::default();
        p.step(true, t0);
        p.step(false, t0 + ms(100));
        p.step(true, t0 + ms(250));
        assert!(!p.solid(t0 + ms(300)));
        assert_eq!(p.step(true, t0 + ms(800)), 1.0);
        assert!(p.solid(t0 + ms(800)));
    }
}
