# ChudLarp changelog

Versions are `MAJOR.MINOR.PATCH` (see CHUDLARP.md §1). Benchmarks use base fps with FG 2x and 3 minutes in the world, on a 9800X3D + RTX 4060 8 GB at 1080p with DLSS 0.58 preset M.

## v2.3.0 — 2026-12-12
- **Same shader cache as v2.0.0** (no rebuild). v2.1 and v2.2 were local test builds; their changes are included here.
- From larpcity #4495 (splits #5691 #5692 #5695 #5696 #5697 #5698): frame generation presents on the pacer thread, early copy sends, direct card-memory writes, texture streaming off the render thread, VRAM compaction.
- Present queue + async frame generation (`LARP_FG_PRESENT_QUEUE=1`, `LARP_FG_ASYNC=1`, `LARP_FG_ASYNC_DELAY_MS=11`, on in the launcher template): frame generation off the render queue, steadier lows.
- Upstream #5963 (memory pager freeze fix) and a raw-input mouse thread from MiniXS/VODKA (`LARP_MOUSE_RAW_THREAD=0` for the old path).
- **9 shader replacements ported from other forks**, each timed with `LARP_CARD_TIMES` against our translation (ms per frame, before → after):
  - LarpCeption foliage meshes 89a62261 (1.51 → 0.55) and adc5c689 (0.55 → 0.17), plus fd465200 (0.20 → gone from the top list);
  - Lowtide b0e293b1 (0.36 → 0.10) and 47ec4323; larp-fox 0f875cb8 (0.25 → 0.19), 3084ebdc/41a3abc0 depth-only cutouts, 59b1ba49.
  - All are patched for the NVIDIA stale-root-constant bug (user data read at row + `USER_ZERO`), which is what made VODKA's graphics replacements show black or flashing objects.
  - Tried and dropped because they were slower than the translation: 5a51983c (0.24 → 0.75), a53a7977 (0.28 → 0.49), d9fcb8a4, LarpCeption's foliage pixel pair, and other forks' versions of 2dc364df / 34fb51b8 / 7c649c42.
- Soft triggers back on **Shift+F11**; plain F11 is left to plugins. The optional menu keys (`ui_accept` / `ui_lb` / `ui_rb` / `ui_left` / `ui_right` in controls.ini) are back; all are off unless set.
- Fix: the hospital wheelchair shootout ("Discharged") can be shot with the mouse again. Before, keyboard driving took the wheelchair for a car: left mouse was sent as RB and only W fired. The wheel's keys now apply only while the game runs that seat's gas / brake controls (OpenTurkishLarp c2d1c05d, from larpcity issue #5042). Workaround on older builds: press F5 for the scene.
- Launcher template: `LARP_DRIVER_CACHE_QUIET=1` on. Without it the NVIDIA driver's mapped shader cache held ~9.6 GB of RAM on a 32 GB PC, the game's own memory was paged out and play froze for 0.5-3 s, many times a minute in heavy scenes (larpcity #3977).
- New (opt-in, `smart_throttle = 1` in controls.ini): smart keyboard pedals. Held W/S = full within ~0.25 s; a rhythm of taps = a steady part pedal at the tap rate; let go = zero at once. With `traffic_follow = 1` and the `chudlarp/mods/chudfollow` ViceHook plugin, tapped gas is capped to keep the car ahead's speed and a gap (holding W solid overrides).
- New: `chudlarp/mods/joeydial`, a ViceHook plugin. Press F11 on foot and Joey brings your last car.
- Day save (RTX 4060, settings above, same session): **35.1 / 35.2 fps, 1% low 25.4 / 25.1, GPU 11.5 ms**; v2.2 33.6 / 23.1, GPU 14.1 ms.

## v2.0.0 — 2026-12-11
- **New shader cache (MAJOR):** the first start after upgrading recompiles shaders. Use a fresh cache folder.
- Merged larpcity main cc87ef84 (about 190 commits, 90+ PRs), including:
  - #5460 t252 shift packing and IR passes (replaces our #2692);
  - #5457 RT replacement shaders at -O3, with fp16 and Load4;
  - #1025 finals refresh without O(n²) work; #1485 deduplicated global barriers; #2776 packed descriptor words; #3035 one mip trim per frame;
  - #5193 DLSS-G with letterbox bars; #3372 bounded card waits; the sun-shadow squares fix.
- Added #5655: texture views are made before their readers (ends Xid 109 hangs on NVIDIA).
- Added opt-in #5708 `LARP_DRIVER_CACHE_QUIET=1`: trims NVIDIA's shader-cache working set. Helps with low-memory stops on 16–32 GB PCs.
- From VODKA v0.5.4: DLSS-G's out-of-VRAM warning on 8 GB cards is no longer treated as an error.
- Control changes removed: input is upstream larpcity's again (plus two pending upstream fixes: Tab + Q item-wheel panels at the wheel, uncapped map / pause fps). The custom controls.ini, menu keys (Space / arrows), weapon-wheel mouse modes and F11 soft triggers are gone; use docs/controls.example.ini.
- Day save (RTX 4060, settings below): 35.2 fps, 1% low 25.4. This is a different scene from the city runs above, so the numbers don't compare directly.

## v1.1.0 — 2026-12-11
- Added #5706: the title's submissions go to a worker thread (`LARP_SUBMIT_AHEAD=1`, on in the launcher template). City 35.1–35.5 fps with steadier 1% lows (29.5 vs 25.7 in paired runs). Prologue unchanged at 42.1.
- Added #5124: retries instead of crashing when video memory runs out.
- Added opt-in #5103 (rect geometry-shader cache) and #5531 (`LARP_LDS_MEET_ALL=1`, fixes the NVIDIA RT dark-area glow; slower, so only use it if you see glowing patches).
- Ported VODKA's exact shader passes (INT_RANGE, GUARDS, IDIOMS; `LARP_SHADER_OPT_*`) and prelude coalescing (`LARP_COALESCE_PRELUDES`). All are off by default: INT_RANGE kept the title at its start screen in our runs.
- Same shader cache as v1.0.0, so no rebuild.
- VODKA v0.5.2 built from source and benched on the same scene: 31.3 fps, 1% low 4.7 (ChudLarp 35.1–35.5, lows 26–29).

## v1.0.0 — 2026-12-11 (first public release; internal NEXT18)
- Same code as 0.17.0, rebuilt with a fresh PGO profile (city + prologue). Stale-profile warnings went from 157 to 0.
- City 35.5 / 36.1 fps, GPU 12.7 ms, p99 31.6 ms. Prologue 42.3, lows 30.7.
- Added the guide (CHUDLARP.md), a launcher template, controls.ini, and the benchmark and PGO scripts.

## v0.17.0 — 2026-12-11 (NEXT17)
- Added #5449: mesh shaders run as one wave of 32 on NVIDIA.
- Added #5693: alias pool tile-mapped, about 300 MB less VRAM.
- With RT at default: city 34.2 → 35.0 avg, GPU 14.1 → 12.8 ms. Prologue 42.0.

## v0.16.0 — 2026-12-11 (NEXT16)
- Restored the Parakeet fed-heap coalescing over upstream #936 (city CPU prep 2.6 → 1.7 ms).
- Added #5694: 1080p interface targets on 8 GB cards.
- City GPU 14.7 → 13.9 ms.
- Recommended settings now have ray tracing back at default (measured cost about 0).

## v0.15.0 — 2026-12-11 (NEXT15)
- Merged larpcity main 712074e (100 commits): FG pacing (#5629, #5673), thread-affine allocators (#5573), root SRV flags (#5497), wheel radial panels (#5304), right-stick keys (#5471).
- City p99 37.7 → 31.9 ms.

## v0.14.0 — 2026-12-11 (NEXT14)
- Added F11 soft triggers: mouse-button triggers ease over 0.5 s, for "release slowly" prompts.

## v0.13.0 — 2026-12-10 (NEXT13)
- Merged larpcity main b020a17 (audio fixes, prompt icons, TLS/PE and sprite fixes).

## v0.12.0 — 2026-12-10 (NEXT12)
- Weapon wheel: the mouse moves around the wheel, scroll cycles the options inside a slot, and left-click picks.

## v0.11.0 — 2026-12-10 (NEXT11)
- Merged main d6fd79f (save manifest, DirectStorage fixes).
- Added #5362 (faster warm start), #5305 (3D texture mips) and #5349 (lighter input thread).

## v0.10.0 — 2026-12-10 (NEXT10)
- Wheel follows a mouse pointer.
- Added the `LARP_SAVE_TRACE` diagnostics.

## v0.9.0 — 2026-12-10 (NEXT9)
- Added 16 VODKA hand-written replacement shaders.
- City 33.8 → 34.3, p99 31.8 ms.

## v0.8.0 — 2026-12-10 (NEXT8)
- Fat LTO plus PGO.
- Parakeet NVIDIA shader-cache working-set trimmer (23.8 → 9.3 GB).
- Added own `LARP_F16_RTZ_NATIVE` (off).
- Prologue lows 27.1 → 29.3, p99 35.6 → 32.2 ms.

## v0.7.0 — 2026-12-10 (NEXT7)
- Added #3656 (native f16 on NVIDIA), #3765 (RT shadow rays) and #4241 (texture barriers), plus 11 CPU and streaming PRs.
- City 34.2 / 35.5, GPU 13.5 ms.

## v0.6.0 — 2026-12-10 (NEXT6)
- Added #5136 `LARP_IEEE_MUL` (GPU 16.8 → 14.0 ms), #4573, #5119, #4834 and #5006.
- Added Parakeet copy coalescing (CPU prep 4.9 → 1.5 ms) and the Warp DLSS colour clamp.
- City 31.2 → 33.8.

## v0.5.0 — 2026-12-10 (NEXT5)
- Updated to the larpcity 1.3.0 line plus main 948acdd, with v1.3.1 fixes and #4914.
- City 31.3.

## v0.3.0 / v0.2.0 / v0.1.0 — 2026-12-08..09 (NEXT3 / NEXT2 / NEXT)
- First custom builds on larpcity main: present-wait (#433 fix), #2811, translator PRs, and the menu keyboard controls (Space = select, arrow tabs, phone arrows).
- #3251 found to cost 15% and reverted.
- v0.4.0 (NEXT4) was never run.
