---
name: gta-bench
description: Benchmark, A/B test and visually check GTA VI larp / ChudLarp / fork builds on this PC, with screenshots and key macros. Use whenever a build, switch, PR or fork needs measuring, a shader cache needs warming, or a run needs diagnosing (stuck, corrupted picture, crash).
---

# GTA VI benchmarking and diagnosis (ChudLarp)

Tools live in `chudlarp/bench/` of the ChudLarp repo. Set these first:
- `CHUDLARP_ROOT`: the larp runtime folder (holds `bin-*`, `cache-*`, `data-snapshot-*`, `controls.ini`).
- `CHUDLARP_GAME`: full path to `game_scarlett_master.exe`.

## Rules
- Never bench while the user is playing. Ask first; never close their game.
- A bench is 3 minutes in the world. Report numbers with their run-to-run noise (about ±0.6 fps) and run at least 2 runs per side.
- Never trade picture quality or input latency for fps (no lower DLSS scale, keep ray tracing at default) unless asked.
- Don't compile (cargo) during measured runs: it steals CPU and RAM.
- Look at the screenshots after any change to shaders, submission or memory (Read the PNGs). A faster build with a broken picture is a failure.

## Tools
- `wb.ps1` (use by default): warms the cache, then does `-Runs N` measured runs and prints a SUMMARY line.
  - `.\wb.ps1 -Name test1 -Bin bin-chudlarp-2.0.0 -Cache cache-chudlarp-2 -Runs 2`
  - `-Extra @{LARP_X='1'}` adds switches to the standard ChudLarp set; `-NoStd` drops it (use for other forks).
  - `-Snapshot data-snapshot-<name>`: a copy of a save folder to load (make one by copying `data` after saving where you want to test). Every run uses a throwaway copy, so the save never changes.
  - Before measuring, a preload run (`LARP_PRELOAD=1`) compiles every listed pipeline at full speed and exits. `-NoPreload` skips it.
- `ub.ps1`: one run (wb.ps1 calls it). FG 2x, DLSS preset M, stream budget 2900, RT default.
- `bench3.ps1`: the engine. It launches larp with the snapshot, plays an input script, and takes a screenshot every 60 s to `logs\<name>-shotNN.png`. It stops after 36 in-world windows.
  - **Stuck detection:** if the run is stuck before the world (nothing compiling, under 100 draws) it presses unstick key macros (Enter, Space, F, Esc…) through `keys.ps1`, screenshots each try (`logs\<name>-stuckN.png`, `UNSTICK` lines), and only reports `STALL` when all fail.
- `parse.py logs\<name>.log.err`: re-parse a run's numbers (avg / median / low fps, CPU prep, GPU ms, p99 frame time).
- `shot.ps1 [-Out file.png]`: screenshot the larp window at any time (half size, for quick viewing).
- `keys.ps1 Enter` / `keys.ps1 Space,Enter` / `keys.ps1 F -HoldMs 200`: press keys in the game window. Use it to get past prompts, pickers and menus, and to drive the game while diagnosing.
- `sheet.ps1 -Name <run>`: a numbered contact sheet of a run's screenshots in one JPG: the quickest way to see what happened over a whole run.
- `*.script`: input macros the runs play (keys and mouse over time). Write new ones for new routes. `play2v.script` also clicks through VODKA's account picker.
- `exp.sh NAME RUNS "@{LARP_X='1'}" [BIN]` and `expmon.sh NAME`: a one-line experiment runner that logs to `exp.log`, and a monitor that streams its progress every 90 s.

## Diagnosing a run
1. Run `sheet.ps1 -Name <run>` and read the sheet: did it reach the world, is the picture right, did it freeze?
2. Stuck: read the `stuckN.png` shots and the `UNSTICK` lines, then press keys yourself with `keys.ps1` and check with `shot.ps1` until you know what screen it's on. Write the fix into the script or the unstick list.
3. Slow or hitching: `LARP_CARD_TIMES=1` logs GPU time by kind of work (costs about 1.5 fps). Compare `cpu_prep_ms` and `gpu_ms` to see which side is the limit.
4. Crash or hang: the last lines of `logs\<name>.log.err` and the larp log usually name it (device removed / Xid, out of memory).

## Practical notes
- A cold shader cache needs a preload (45–60 minutes for about 84k pipelines) or 2–4 warm runs. Give each fork its own cache folder.
- A run takes 4–10 minutes. Run it in the background and give the user a short status line every minute or two; never go silent.
- larp peaks around 19–23 GB of RAM. If the tool wrapper is killed for low memory, larp keeps running: wait for larp.exe to exit and go on; don't restart from scratch.
- Bin folders: `CHUDLARP_ROOT\bin-*` holds `larp.exe` + `shader-replace\` (from the same build's `target\shader-replace`) + `D3D12`, `dlss`, `streamline`. A fork whose exe has another name is copied in as `larp.exe`.
