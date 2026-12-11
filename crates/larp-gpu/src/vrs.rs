//! Variable-rate shading for chosen pixel programs (ChudLarp, `LARP_VRS`).
//!
//! The card is the limit on an 8 GB card at 1440p with ray tracing on, and
//! much of its time goes to pixel programs whose result changes slowly across
//! the screen (fog, smoke, sky, the full-screen passes behind them). D3D12's
//! variable-rate shading runs such a program once for a block of pixels
//! (2x2: a quarter of the invocations) while coverage and depth stay at full
//! rate: edges stay sharp, only the shading inside them is shared.
//!
//! `LARP_VRS` names the pixel programs by their 16-hex-digit hash, each with
//! an optional rate: `LARP_VRS=6539386abadf88c7=2x2,7c649c422f6208e4=2x1`
//! (2x2 when none is given; 1x2, 2x1, 2x2, 2x4, 4x2, 4x4 are known). A
//! pipeline whose pixel program is named draws at that rate; every other one
//! draws at 1x1, as before. Nothing changes without the variable.
//!
//! The rate is set on the host list only when it changes from one draw to the
//! next ([`HostList::vrs_now`], cleared when the list is cleared for reuse; a
//! reset list starts at 1x1).

use std::sync::OnceLock;
use std::sync::atomic::Ordering::Relaxed;

use windows::Win32::Graphics::Direct3D12::{
    D3D12_FEATURE_D3D12_OPTIONS6, D3D12_FEATURE_DATA_D3D12_OPTIONS6, D3D12_SHADING_RATE,
    D3D12_SHADING_RATE_COMBINER, D3D12_SHADING_RATE_COMBINER_PASSTHROUGH, D3D12_VARIABLE_SHADING_RATE_TIER_1,
    D3D12_VARIABLE_SHADING_RATE_TIER_2,
};

use crate::host::HostList;
use crate::pipeline::host::HostPipeline;

struct Rates {
    by_hash: Vec<(String, u8)>,
    tier2: bool,
}

/// The D3D12 value of a rate written `AxB` (0 for 1x1).
fn parse_rate(s: &str) -> Option<u8> {
    Some(match s.trim().to_ascii_lowercase().as_str() {
        "1x1" => 0x0,
        "1x2" => 0x1,
        "2x1" => 0x4,
        "2x2" => 0x5,
        "2x4" => 0x6,
        "4x2" => 0x9,
        "4x4" => 0xA,
        _ => return None,
    })
}

fn parse(v: &str) -> Vec<(String, u8)> {
    v.split(',')
        .filter_map(|e| {
            let e = e.trim();
            if e.is_empty() {
                return None;
            }
            let (h, r) = match e.split_once('=') {
                Some((h, r)) => (h, parse_rate(r)?),
                None => (e, 0x5),
            };
            let h = h.trim().trim_start_matches("0x").to_ascii_lowercase();
            (h.len() == 16 && h.chars().all(|c| c.is_ascii_hexdigit())).then_some((h, r))
        })
        .collect()
}

fn rates() -> Option<&'static Rates> {
    static R: OnceLock<Option<Rates>> = OnceLock::new();
    R.get_or_init(|| {
        let v = std::env::var("LARP_VRS").ok()?;
        let by_hash = parse(&v);
        if by_hash.is_empty() {
            return None;
        }
        let host = crate::host::host()?;
        let mut o = D3D12_FEATURE_DATA_D3D12_OPTIONS6::default();
        // SAFETY: a plain query into our own structure.
        let asked = unsafe {
            host.device.CheckFeatureSupport(D3D12_FEATURE_D3D12_OPTIONS6, (&raw mut o).cast(), size_of_val(&o) as u32)
        };
        let tier = o.VariableShadingRateTier;
        if asked.is_err() || tier.0 < D3D12_VARIABLE_SHADING_RATE_TIER_1.0 {
            tracing::warn!("variable-rate shading (LARP_VRS): the card has none; off");
            return None;
        }
        let tier2 = tier.0 >= D3D12_VARIABLE_SHADING_RATE_TIER_2.0;
        // Tier 1 has no 2x4, 4x2 or 4x4 without the additional rates; keep to 2x2 there.
        let by_hash = if tier2 || o.AdditionalShadingRatesSupported.as_bool() {
            by_hash
        } else {
            by_hash.into_iter().map(|(h, r)| (h, r.min(0x5))).collect()
        };
        tracing::info!(programs = by_hash.len(), tier2, "variable-rate shading (LARP_VRS) on for the named pixel programs");
        Some(Rates { by_hash, tier2 })
    })
    .as_ref()
}

/// The rate a pipeline draws at: its pixel program's in `LARP_VRS`, else 1x1.
fn rate_for(r: &Rates, p: &HostPipeline) -> u8 {
    p.stages
        .iter()
        .find(|s| s.shader.stage == "pixel")
        .and_then(|s| r.by_hash.iter().find(|(h, _)| s.shader.hash.eq_ignore_ascii_case(h)))
        .map_or(0, |&(_, rate)| rate)
}

/// Before a draw with `p` on `list`: the list's shading rate made the
/// pipeline's ([`rate_for`]), set only when it changes.
pub(crate) fn apply(list: &HostList, p: &HostPipeline) {
    let Some(r) = rates() else {
        return;
    };
    let want = *p.vrs.get_or_init(|| rate_for(r, p));
    if list.vrs_now.swap(want, Relaxed) == want {
        return;
    }
    let combiners: [D3D12_SHADING_RATE_COMBINER; 2] = [D3D12_SHADING_RATE_COMBINER_PASSTHROUGH; 2];
    // SAFETY: an open graphics list; tier 2 takes the combiners, tier 1 none.
    unsafe {
        list.list7.RSSetShadingRate(
            D3D12_SHADING_RATE(i32::from(want)),
            if r.tier2 { Some(combiners.as_ptr()) } else { None },
        );
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rates_are_read_by_hash_with_2x2_by_default() {
        let v = parse("6539386ABADF88C7, 0x7c649c422f6208e4=2x1,bad,1234=2x2,25ebc92075b62822=4x4,ffffffffffffffff=3x3");
        assert_eq!(
            v,
            vec![
                ("6539386abadf88c7".to_owned(), 0x5),
                ("7c649c422f6208e4".to_owned(), 0x4),
                ("25ebc92075b62822".to_owned(), 0xA)
            ]
        );
    }
}
