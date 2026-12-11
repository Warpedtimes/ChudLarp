//! A queue of its own for the swap chain (ChudLarp, `LARP_FG_PRESENT_QUEUE=1`).
//!
//! With frame generation evaluated on a compute queue (`LARP_FG_ASYNC=1`,
//! `crate::dlssfg`), the generated picture still had to be put into the
//! window and presented on the graphics queue, which then waited for the
//! generation and stood idle meanwhile (2.6-2.9 ms a frame on an RTX 4060).
//! As Streamline does, the swap chain is made on a direct queue of its own
//! here, and every list of frame generation's (the copy of the title's
//! picture, the pictures into the window) runs on it: the graphics queue
//! never waits for any of it. The present queue waits for the graphics
//! queue's work so far where it reads what that made ([`PresentQueue::after_graphics`]:
//! before frame generation copies the title's picture, and before a plain
//! present).

use std::sync::OnceLock;
use std::sync::atomic::{AtomicU64, Ordering::Relaxed};
use std::time::{Duration, Instant};

use windows::Win32::Graphics::Direct3D12::{
    D3D12_COMMAND_LIST_TYPE_DIRECT, D3D12_COMMAND_QUEUE_DESC, D3D12_COMMAND_QUEUE_PRIORITY_NORMAL, D3D12_FENCE_FLAG_NONE,
    ID3D12CommandQueue, ID3D12Device, ID3D12Fence,
};

use crate::host::Host;

pub(crate) struct PresentQueue {
    pub(crate) queue: ID3D12CommandQueue,
    /// Signalled on the graphics queue, waited for on this one.
    behind: ID3D12Fence,
    behind_value: AtomicU64,
    /// Signalled on this queue, for [`PresentQueue::idle`].
    own: ID3D12Fence,
    own_value: AtomicU64,
    /// Numbers and signals this queue's fence in order.
    signalling: std::sync::Mutex<()>,
}

static PQ: OnceLock<Option<PresentQueue>> = OnceLock::new();

/// Whether the swap chain is to be made on a queue of its own.
pub(crate) fn wanted() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    *ON.get_or_init(|| std::env::var("LARP_FG_PRESENT_QUEUE").is_ok_and(|v| v.trim() == "1"))
}

/// The present queue, made at the first ask (the swap chain's making).
pub(crate) fn make(device: &ID3D12Device) -> Option<&'static PresentQueue> {
    PQ.get_or_init(|| {
        if !wanted() {
            return None;
        }
        let desc = D3D12_COMMAND_QUEUE_DESC {
            Type: D3D12_COMMAND_LIST_TYPE_DIRECT,
            // Normal priority: a high-priority queue owning the swap chain was
            // refused its buffers (the device removed, access denied).
            Priority: D3D12_COMMAND_QUEUE_PRIORITY_NORMAL.0,
            ..Default::default()
        };
        // SAFETY: plain object creation.
        let made = unsafe {
            (|| -> windows::core::Result<PresentQueue> {
                Ok(PresentQueue {
                    queue: device.CreateCommandQueue(&desc)?,
                    behind: device.CreateFence(0, D3D12_FENCE_FLAG_NONE)?,
                    behind_value: AtomicU64::new(0),
                    own: device.CreateFence(0, D3D12_FENCE_FLAG_NONE)?,
                    own_value: AtomicU64::new(0),
                    signalling: std::sync::Mutex::new(()),
                })
            })()
        };
        match made {
            Ok(pq) => {
                tracing::info!("present queue: the swap chain is made on a direct queue of its own (LARP_FG_PRESENT_QUEUE=1)");
                Some(pq)
            }
            Err(e) => {
                tracing::warn!(error = %e, "present queue: not made; the swap chain stays on the graphics queue");
                None
            }
        }
    })
    .as_ref()
}

/// The present queue, if the swap chain was made on it.
pub(crate) fn get() -> Option<&'static PresentQueue> {
    PQ.get().and_then(Option::as_ref)
}

impl PresentQueue {
    /// This queue waits for everything sent to the graphics queue so far.
    pub(crate) fn after_graphics(&self, host: &Host) {
        let value = host.with_queue(crate::queues::GRAPHICS, |q| {
            // Numbered under the graphics queue's lock: signalled in order.
            let value = self.behind_value.fetch_add(1, Relaxed) + 1;
            // SAFETY: our fence on the graphics queue.
            unsafe { q.Signal(&self.behind, value) }.ok().map(|()| value)
        });
        if let Some(value) = value {
            // SAFETY: our fence, at a value the graphics queue signals.
            let _ = unsafe { self.queue.Wait(&self.behind, value) };
        }
    }

    /// This queue's fence: the value reached.
    pub(crate) fn completed(&self) -> u64 {
        // SAFETY: our fence.
        unsafe { self.own.GetCompletedValue() }
    }

    /// Signals this queue's fence behind what was sent to it: the value.
    fn signal(&self) -> Option<u64> {
        let _held = self.signalling.lock().unwrap_or_else(|e| e.into_inner());
        let value = self.own_value.fetch_add(1, Relaxed) + 1;
        // SAFETY: our fence on our queue.
        unsafe { self.queue.Signal(&self.own, value) }.ok().map(|()| value)
    }

    /// Runs `list` (closed; the present's copy into the swap chain's buffer)
    /// on this queue behind the graphics queue's work so far: the fence value
    /// behind it (0 if it did not run).
    pub(crate) fn run(&self, host: &Host, list: &windows::Win32::Graphics::Direct3D12::ID3D12GraphicsCommandList) -> u64 {
        use windows::core::Interface;
        self.after_graphics(host);
        let Ok(list) = list.cast() else { return 0 };
        // SAFETY: a closed list on our queue.
        unsafe { self.queue.ExecuteCommandLists(&[Some(list)]) };
        self.signal().unwrap_or(0)
    }

    /// Waits (at most two seconds) until all sent to this queue has run.
    pub(crate) fn idle(&self) {
        let Some(value) = self.signal() else { return };
        let until = Instant::now() + Duration::from_secs(2);
        // SAFETY: our fence.
        while unsafe { self.own.GetCompletedValue() } < value && Instant::now() < until {
            std::thread::sleep(Duration::from_micros(200));
        }
    }
}
