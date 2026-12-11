# ChudLarp

ChudLarp is a performance-tuned fork of [larpcity/larp](https://github.com/larpcity/larp). It is the build one player has been tuning nightly, with every change benchmarked, plus everything learned along the way: what helped, what did nothing, what broke, and which changes clash.

**Current version: v1.1.0.** It is based on larpcity `main` at `712074e` (2026-12-11). Branch: `chudlarp`. Tags: `chudlarp-vX.Y.Z` (v1.0.0 was tagged `v1.0.0`; upstream larpcity uses plain `vX.Y.Z`). History: [CHANGELOG-CHUDLARP.md](CHANGELOG-CHUDLARP.md).

You can use it in two ways:

- **Play it.** Build it (section 9) and use the launcher in [`chudlarp/config/ChudLarp.bat`](chudlarp/config/ChudLarp.bat).
- **Learn from it.** If you run your own larp build (or have an agent maintaining one), sections 5 to 8 are the useful part. They list what to take, what to skip, and the numbers behind each choice.

---

## 1. Versioning

`MAJOR.MINOR.PATCH`, shown in game as the build label (`LARP_BUILD="ChudLarp vX.Y.Z"`).

| Bump | When |
|---|---|
| MAJOR | Something that forces a full shader-cache rebuild, or changes the launcher, controls or settings format |
| MINOR | An upstream `main` merge, new PRs or ports, or a new feature |
| PATCH | Fixes, settings or launcher tuning, or a rebuild with a fresh PGO profile |

The earlier internal builds (NEXT … NEXT18) are listed in the changelog as 0.x. v1.0.0 is the first public release.

---

## 2. Test machine and method

- **CPU:** Ryzen 7 9800X3D, SMT on.
- **GPU:** RTX 4060 8 GB (Gigabyte; Afterburner +175 core / +1500 mem).
- **RAM:** 32 GB.
- **OS:** Windows 11 23H2.
- **Display:** 1080p 144 Hz.
- **Console mode:** `--console series-s`.
- **Upscaling:** DLSS at 0.58 (balanced, 1120x624 inside), preset M.
- **Frame generation:** DLSS FG 2x, with Reflex on.
- **Streaming:** `--stream-budget 2900`.
- **Discord:** running during play and benchmarks. Its hardware acceleration uses 1.5 to 2.2 GB of VRAM on an 8 GB card, which matters a lot (see the tips).

**Benchmark harness.** The scripts are in [`chudlarp/bench`](chudlarp/bench).

- `bench3.ps1` launches larp with a scripted input file (`LARP_INPUT_SCRIPT`) on a throwaway copy of a save folder (`-Snapshot`). It logs 5-second report windows and stops after N windows spent in the game world.
- `ub.ps1` wraps it with the real play settings (FG 2x, preset M, stream budget 2900, the settings.ini changes below) and runs 36 windows, which is 3 minutes in the world.
- `parse.py` gives avg, median and low fps, CPU prep, GPU ms, draws, and p95/p99 frame time.
- Snapshots are your own `data` folder (saves plus `7952987A\settings.ini`) copied at a known spot. Ours were "city", a dense outdoor night scene at about 5.8k draws, and "prologue", the cutscenes plus the bridge at about 2.7k draws. You need to make your own; save data is not in this repo.

**How to read the numbers.**

- The fps figures are base frames, before frame generation.
- Run-to-run noise is about 1.3% on average fps. Lows and p99 vary much more, so repeat any run that decides something.
- With FG 2x the city scene is **GPU-bound**: the card is 100% busy. CPU-side wins show up in `cpu_prep_ms` and lows, not average fps.
- In real play outside the house (9–11k draws) the CPU side matters again, so don't dismiss CPU wins.

---

## 3. Results across versions (base fps, FG 2x, 3 minutes in the world)

| Build | City avg / median | City GPU ms | City p99 ms | Prologue avg / low |
|---|---|---|---|---|
| 0.5 (NEXT5, larpcity ~v1.3.0 + PRs) | 31.3 / 31.7 | 16.8 | 36.5 | 37.7 / – |
| 0.6 (+ IEEE mul, Parakeet coalescing, memory group) | 33.8 / 34.3 | 14.0 | 32.6 | – |
| 0.7 (+ native f16 and CPU/streaming PRs) | 34.2 / 35.5 | 13.5 | – | 40.7 / 27.1 |
| 0.8 (+ fat LTO + PGO, DXCache trimmer) | 33.8 / 34.6 | – | – | 41.0 / 29.3 |
| 0.9 (+ 16 VODKA replacement shaders) | 34.3 / 35.2 | – | 31.8 | 41.0 |
| 0.14 (NEXT14) | 34.4 / 35.6 | 14.8 | 37.7 | – |
| 0.15 (+ 100 upstream commits) | 34.8 / 35.5 | 14.7 | 31.9 | – |
| 0.16 (+ Parakeet kept, #5694), RT minimum | 34.6 / 35.3 | 13.9 | – | 41.5 / 27.5 |
| 0.16, **RT default** | 34.2 / 35.4 | 14.1 | – | 41.7 / 29.3 |
| 0.17 (+ #5449 + #5693), RT default | 35.0 / 36.5 | 12.8 | 31.6 | 42.0 / 29.7 |
| **1.0.0** (0.17 + fresh PGO), RT default | **35.5 / 36.1** | 12.7 | 31.6 | **42.3 / 30.7** |
| 1.1.0 (+ SUBMIT_AHEAD #5706) | 35.1–35.5 / 35.8–36.0 | 11.6–13.3 | 31.4 | 42.1 / 30.3 |
| VODKA v0.5.2 (same scene, its defaults) | 31.3 / 33.1 | – | 65.7 | – |

From 0.5 to 1.0.0 the city went from 31.3 to 35.5 base fps (+13%). GPU time per frame dropped from 16.8 ms to 12.7 ms, and CPU prep from 4.9 ms to 1.5 ms. This was with ray tracing *back on*: on this build, RT at default costs nothing measurable.

---

## 4. What's in v1.0.0 (v1.1.0 adds: see the changelog)

**Upstream base.** larpcity `main` `712074e`, merged as is, except:

- **#3251 (correctly rounded `v_rcp_f32`) is reverted.** It cost 15% here (28.3 → 24.2 fps; heavy passes +20–57% GPU time). It comes back on many `main` merges, so check after every merge.
- **`heapfeed.rs` is ours (Parakeet), not upstream #936.** See section 6.

**Upstream PRs applied on top (open or since merged):**

- **#5694:** the 4K interface/depth targets are made 1080p on cards under 10 GB with a 1080p output. Saves about 100 MB of VRAM; menus and loading screens checked.
- **#5449:** NVIDIA/Intel mesh shaders run as one wave of 32 instead of 4 host waves. GPU 14.1 → 12.8 ms in the city together with #5693. Screenshots of characters and geometry checked.
- **#5693:** the alias pool is tile-mapped on NVIDIA. About 300 MB less average VRAM (4830 → 4532 MB).
- From earlier builds: #5136 (`LARP_IEEE_MUL`), #4573, #5119, #4834, #5006, #3656 (native f16 on NVIDIA), #3765, #4241, #5018, #4169, #3667, #5104, #4774, #4991, #3236, #3170, #3756, #3629, #3635, #5362, #5305, #5349, #3458, #3459, #3482, #3438, #3072, #3043, #3092, #3700, #3858, #3863 (`LARP_DEFER_LISTS`), #3925, #3953, #3929, #4404, #3640, #3028, #4367, #4283, #3828, #4212, #4426 (point_rounds only), #4448, #4914, #2811, #3326, #3288, #3366, #3362, #3364, #2586, #2890, #2692, #2805, #2960, and #1509/#1967. Many are upstream by now.

**Ports from other forks:**

- **Parakeet (lowtidev/Parakeet) fed-heap copy coalescing** (`LARP_HEAP_COALESCE_GAP=4096`, `LARP_COALESCE_FAST=1`). About 8,500 small heap copies a frame become about 160. CPU prep 4.9 → 1.5 ms, lows 18.9 → 23.1.
- **Parakeet `drivercache.rs`.** It trims NVIDIA's shader-cache working set; the game's working set went from 23.8 GB to 9.3 GB.
- **VODKA (skuza-oss/vodka): 16 hand-written replacement shaders** in `shaders/replace` (post-process 7c649c42, foliage G-buffer, ped meshes, GI and material compute, clouds, DoF). City +0.5 fps, better p99, screenshots identical.
  - Caution: they hard-code view-heap slot 606783, which is correct for the 1,000,000-view heap this PC gets. Check yours.
- **Warp DLSS input colour clamp (`LARP_DLSS_SANITIZE`).** On by default. It found no bad pixels in 3 minutes, so it's cheap insurance.
- **Lynat1k present wait (`LARP_PRESENT_WAIT=1`).** It fixes black or flashing objects (larpcity #433) on this card. Turning it off cost 6%.

**Our own changes:**

- **`LARP_F16_RTZ_NATIVE`:** NVIDIA `legacyF32ToF16` for toward-zero f16, with a NaN payload fix-up. It is bit-exact on the 4060 and WARP but gave no fps gain, so it's off. Upstream PR #5343; it overlaps #3600's `LARP_FP16_FULL`.
- **Build profile `fast`:** fat LTO, codegen-units 1, plus **PGO** trained on the city and prologue runs. The prologue's lows went 27.1 → 29.3 and p99 35.6 → 32.2. Retraining after a 100-commit merge gave another +0.5 fps and lows of 30.7.
- **Keyboard and mouse quality of life** (`controls.ini`; see section 8): Space selects on menus; arrow keys switch tabs on menus; the phone keeps arrow-key navigation; the weapon wheel follows the mouse pointer with scroll inside a slot; F11 soft triggers; L3+R3 chord grace; Ctrl puts the phone away at the wheel.
- **Diagnostics:** `LARP_HUD_LOG=1` logs shown HUD component hashes, which is how you find a screen's hash for `ui_hud`. `LARP_SAVE_TRACE=1` logs save call stacks (groundwork for a quicksave key).

---

## 5. Launcher switches: what each does and what it measured

All of these are set in [`ChudLarp.bat`](chudlarp/config/ChudLarp.bat).

| Switch | Value | Measured effect here |
|---|---|---|
| `LARP_CVV` | `1` | **+13%**, the best single switch. CPU-visible VRAM via NVAPI + ReBAR (Windows 23H2 path; on 24H2+ retest GPU upload heaps) |
| `LARP_TEXTURE_AT_CACHE` + `LARP_COPY_MEMO` | `1` | **+9%** together (less lock contention) |
| `LARP_FRAME_RATE` | `60` | +7% over a 40 cap; 120 made no difference when GPU-bound |
| `LARP_IEEE_MUL` | `1` | **GPU 16.8 → 14.0 ms, +6%**. Differs only for 0×inf/NaN; no artifacts seen |
| `LARP_HEAP_COALESCE_GAP` / `LARP_COALESCE_FAST` | `4096` / `1` | CPU prep 4.9 → 1.5 ms, much better lows |
| `LARP_PRESENT_WAIT` | `1` | Fixes black/flashing objects (#433); `0` was **−6%** here, not faster |
| `LARP_WAIT_SPIN_US` | `50` | `200` was **−6%** |
| `LARP_HOST_FLOAT` | `1` | NVIDIA native FMax/FMin, med3 clamps (#484). Own shader cache |
| `LARP_DEFER_LISTS` | `auto` | Prologue +1.6%, p99 37.8 → 35.9; city neutral |
| `LARP_TRIM_CAP`, `LARP_TRIM_V2`, `LARP_TEXHEAP_FIT`, `LARP_COMMITTED_RT_PLACED_TEST` | `1` | VRAM handling on 8 GB; +0.5 fps, keeps textures from being thrown away every frame |
| `LARP_RT_FAST_BUILD_TLAS` | `1` | Small RT build win (#2814) |
| `LARP_DEFER_DISCARDS` | `1` | Neutral when GPU-bound; harmless |
| `LARP_DSTORAGE_WORKERS` | `6` | Keeps RAM peak down (the game peaks around 20–22 GB) |
| `LARP_PRELOAD_THREADS` | `8` | 12 workers spiked RAM to about 21 GB while compiling |
| `LARP_DLSS_PRESET` | `M` | K is about 1 fps lighter but visibly blurrier |
| `LARP_UPSCALER_SCALE` | `0.58` | 0.5 is about +7% but blurrier; 0.67 with FG pushed the GPU to 100% (18–19 real fps in busy streets) |
| `LARP_FRAME_GENERATION` | `2x` | Smoothest. Off gives the lowest latency; at low base fps FG feels laggy, so judge by feel |
| `LARP_REFLEX` | `on` | `LARP_REFLEX_SLEEP=0` was much worse (29.0 vs 34) |
| `LARP_SKIP_BINK` | **`0`** | **Never set this to 1.** It also skips in-game movies: TVs go green or black and the Feng Shui arcade quest crashes. `LARP_SKIP_INTRO=1` is enough |
| `--stream-budget` | `2900` | Auto (~2400) was always full: blurry textures and millions of refusals a minute. Use 2500–3500 on 8 GB cards; lower it if VRAM runs out |
| `--console` | `series-s` | Series X was −7 to −9% and showed a milky haze over indoor cutscenes |

Things that are already on by default (DLSS sanitize, Parakeet DXCache trim, #5694, #5449, #5693) need no switch.

---

## 6. What did NOT work (so you don't spend time on it)

| Tried | Result |
|---|---|
| #3251 correctly rounded rcp (fixes NVIDIA SSR 4×4 squares) | **−15%**. Reverted. Re-check after every main merge |
| Upstream #936 small-write coalescing *instead of* Parakeet | CPU prep 1.5 → 2.6 ms. Keep Parakeet; don't run both |
| #3746 pager refusal backoff | More >300 ms stalls here; reverted |
| #5697 (FG: the pacer thread presents) | Conflicts by design with upstream #5673 (Present under the graphics-queue lock, an NVIDIA crash fix). Not taken until upstream reconciles them |
| #5707 `LARP_HEAP_DIRECT`/`OBJECT_DIRECT` | Needs Windows 11 24H2 GPU upload heaps; not testable on 23H2 |
| Wave64 lane pairs (`LARP_LANE_PAIRS`) | Doubled GPU time of the heavy programs (0.43 → 0.86 ms); `all` is unsafe |
| `LARP_W32_BARRIER_OPT` (#772) | About 0.03 ms total; not worth a cache rebuild |
| #3887 + #3908 shader opts, #4534/#4536 hoist | City 31.7 = baseline; the hoist bit clashes with #1509 COALESCE (both bit 128) |
| Async compute (`LARP_SUBRENDER_WORKERS=5` + `async_compute_enabled`) | 26.5 vs 28.5; larp runs no title work on a compute queue |
| `LARP_RT_FAST_BUILD_DYNAMIC_BLAS`, `LARP_DESCRIPTOR_STRIPES`, `LARP_FRAME_RATE=120` | No effect (GPU-bound) |
| VODKA `FAST_FP` | Inexact; caused a water bug in VODKA itself |
| `LARP_DLSS_MASK` (Warp) | Does nothing for this title (no transparency/reactive mask in the dispatch) |
| `ssro_sample_count = 1` | No gain over 2 |
| `global_illumination_quality = low` | Light flicker (larpcity #224); keep default |
| SMT off vs on | Equal fps at equal draw load; keep SMT on |
| FSR FG vs DLSS FG | Equal within noise |
| PRs that skip draws to save time (#5350, #3045 wider pop-in, "PIPE_SKIP"/"COMPILE_ASYNC" ideas) | Visible pop-in; rejected on "no quality loss" |
| Thread placement/priority tweaks (bandaid fork's finding too) | Nothing; only *less work* helps |

---

## 7. Settings (settings.ini in `data\7952987A`)

Ray tracing **at default** costs nothing measurable on this build (city 34.6 → 34.2, within noise; prologue 41.5 → 41.7). Interiors get their bounce light back, which should also soften the long bright-to-dark eye adaptation when walking indoors (not yet confirmed in play). Keep RT at default.

The changes from the game's defaults we keep, all for fps without visible loss at 1080p:

```
directional_shadow_quality = low
particle_quality = low
grass_lod = 0.25
lod_scale = 0.75            ; 0.5 made tables and chairs pixelated
small_cull_threshold = 1
lens_flares_screen_res_div_exponent = 2
shadow_particle_shadows = off
tree_tessellation_enabled = off
volumetrics_quality = low
volumetrics_lighting_quality = low
volumetrics_raymarch_resolution_unclamped = off
subsurface_scatter_quality = low
hair_simulation_quality = low
water_simulation_quality = low
water_surface_wave_sim_quality = low
vrs_enabled = on
global_illumination_quality = default   ; low = flicker
```

The fps bundle (lens flares, particle shadows, tree tessellation, small cull) gave cutscene 34.0 → 35.0 avg and p99 44.7 → 39.3 ms, with identical screenshots.

**Blocky sun shadows** (upstream docs workaround): `directional_screen_space_shadow_quality = 0`, `rt_directional_shadows = low`, `shadow_soft_shadows = low`.

---

## 8. Keyboard and mouse (controls.ini)

[`chudlarp/config/controls.ini`](chudlarp/config/controls.ini) is an RDR2-style layout. The local keys only this fork understands:

- **`ui_accept = SPACE`:** Space presses A (select) on menu-like screens (map, pause, shops, the phone, anything listed in `ui_hud`) and jumps in the world.
- **`ui_hud = 0xc44a10d7, …`:** HUD component hashes treated as menu screens. `0xc44a10d7` is the phone. Find more with `LARP_HUD_LOG=1`: open the screen, then look for "hud log: shown HUD components changed" in the log.
- **`ui_lb = LEFT` / `ui_rb = RIGHT`:** the arrow keys switch tabs on a menu's tab bar. After A goes into a list they act as the d-pad (to change values); B goes back to tabs. On the phone the arrows stay the d-pad.
- **Weapon wheel (`LARP_WHEEL_MODE`, default `scroll`):** hold Tab, move the mouse to pick a slot (it holds the slot when the mouse stops), scroll to cycle the options inside it, and left-click to pick. `pointer` and `stick` are the older feels.
- **F11 soft triggers:** the mouse-button triggers ease in and out over 0.5 s, for "release slowly" prompts such as the gym bench. Toggle it off afterwards, since it delays letting go of fire and aim.
- **L3+R3 chord** has a 150 ms grace period on foot (Ctrl+C). **Ctrl puts the phone away** at the wheel (`wheel_phone_back`).
- Upstream added I/J/K/L right-stick keys; we set them to `none` because L is the headlights.

controls.ini has no hot reload: restart the game after editing it.

---

## 9. Building it

**Requirements:** Rust stable (MSVC), Windows SDK, and the larp runtime folder from a larpcity release (for `dlss\`, `streamline\`, `D3D12\`). You also need your own legally obtained game dump; this repo contains no game files.

```sh
# portable build (works on any x86-64-v3 CPU, i.e. Haswell/Zen1 or newer)
RUSTFLAGS="-C target-cpu=x86-64-v3" LARP_BUILD="ChudLarp v1.1.0" cargo build --profile fast -p larp
# tuned for the build machine only (do NOT share this exe)
RUSTFLAGS="-C target-cpu=native" LARP_BUILD="ChudLarp v1.1.0" cargo build --profile fast -p larp
```

The `fast` profile is fat LTO; expect 3–6 minutes. While someone is playing on the same PC, use `-j 2`.

**Install:**

1. Copy a larpcity release's `bin` folder to `bin-chudlarp-1.1.0`.
2. Replace `larp.exe` with `target\fast\larp.exe`.
3. Copy `target\shader-replace` over `bin-chudlarp-1.1.0\shader-replace`.
4. Give each build its own `LARP_CACHE_DIR`. The first start translates and compiles about 60–100k pipelines, which takes 10–30 minutes. After that, starts are quick.

**PGO** (optional, +1–2% and better lows): [`chudlarp/bench/pgo-build.sh`](chudlarp/bench/pgo-build.sh).

1. Run `pgo-build.sh gen` (instrumented build with `--features larp-hle/pgo-gen`, into `target-pgogen`).
2. Run 2–3 benchmark scenes with it, setting `LARP_PGO_STOP_FILE` so larp ends cleanly and writes its profile.
3. Run `pgo-build.sh use`.

Retrain after big merges. The build prints "function control flow change detected (hash mismatch)" warnings when the profile is stale: we had 157 after a 100-commit merge, and 0 after retraining.

**Known test failures (not bugs):**

- larp-hle `example_controls_ini…keyboard_driving` and `lean_keys_keep_their_bindings…` fail because of the local controls.
- larp-shader `interp_p2_f16_clamp_and_omod…` fails because the f16 path emits a rounding op the test doesn't expect.

---

## 10. Tips and tricks

- **Discord:** turn off hardware acceleration, or expect 1.5–2.2 GB less VRAM on an 8 GB card. One run fell to 19.7 fps because of it.
- **NVIDIA DXCache** (`%LOCALAPPDATA%\NVIDIA\DXCache`) grows past 25 GB across rebuilds; clear it now and then. The Parakeet trimmer keeps its *RAM* footprint down, not its disk size.
- **Don't change renderer-rebuild settings mid-game on 8 GB cards** (reflections, RT and the like). It can leave you stuck at about 6 fps (larpcity #1484). Change them, then restart.
- **Frame pacing on 8 GB cards can degrade after about 30 minutes** (#633). A restart fixes it.
- **Disable fullscreen optimizations** for `game_scarlett_master.exe` and `larp.exe`.
- **Closing the game from outside:** WM_CLOSE to the presenter window is ignored. Back up `data\`, then end the process. Saves are versioned commits, so a force-kill keeps the last complete save.
- **Wallpaper Engine** keeps running during the game (about 1% GPU); set it to pause on fullscreen.
- **Benchmarks:** run them in the foreground and keep the PC otherwise idle. The game needs about 22 GB of RAM, and background jobs (including AI agents' background tasks) get killed by low-memory reapers. `bench3.ps1` kills every process named `larp`, so name offline translation exes differently.
- **Ignore the "ms on the GPU" in the fps line for per-pass work:** it includes waiting. Use `LARP_CARD_TIMES=1` (it adds about 1 ms itself) to compare passes.
- **GPU overclock:** +175 core / +1500 mem on this 4060 is applied at logon via Afterburner, but its stability hasn't been fully proven. If you see crashes or artifacts, go back to +150 / +1000.
- **Real play is heavier than any benchmark:** 9–11k draws outside the player's house vs about 5.8k in the city bench. There the CPU side (`cpu_prep`) matters again, so keep CPU wins even when a GPU-bound benchmark shows nothing.

---

## 11. For agents applying this to another larp build

The workflow that worked:

```sh
git fetch origin main && git update-ref refs/remotes/origin/main FETCH_HEAD   # the repo's fetch refspec only covers tags
git merge origin/main                                                         # then check #3251 is still reverted
gh pr diff <N> --repo larpcity/larp | git apply -3                            # one PR at a time, commit each
```

- **Conflict patterns:**
  - Two test modules added at the end of the same file: keep both. Close the first module, then add `#[cfg(test)]` before the second.
  - Locale JSON: take upstream's version.
  - Allocators and heapfeed: pick one design whole, never a mix.
- **One change per benchmark** when the result decides something. Bundle only things already proven.
- **Check screenshots** after anything that touches shaders: characters close up, foliage, water, night lights, menus.
- **Shader changes = cache rebuild.** Plan a 10–30 minute warm-up run before you measure.
- **Take, if you're on an 8 GB NVIDIA card:**
  - the Parakeet coalescing;
  - the #5694, #5693 and #5449 trio;
  - `LARP_IEEE_MUL`, `LARP_CVV`, `LARP_TEXTURE_AT_CACHE` and `LARP_COPY_MEMO`;
  - PGO;
  - RT at default.
- **Skip:** #3251, #3746, and anything that skips draws.
- **Still to do here:** VODKA's translator sprints 3–8 (about −28k DXIL instructions: INT_RANGE, select elimination and more), VODKA's command-list coalescing (152 → 78 lists a frame), and a real quicksave hotkey (the save call chain has been traced; the trigger is still to find).
