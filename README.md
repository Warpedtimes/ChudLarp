# ChudLarp

A benchmarked performance fork of [LarpCity `larp`](https://github.com/larpcity/larp) for GTA VI on PC.

Every change in this fork was measured before it went in. Anything that cost fps or picture quality was left out.

**Latest:** v2.3.0 (2026-12-12): v2.0.0 (larpcity `main` cc87ef84) plus #4495, async frame generation and 9 shader replacements from other forks. See the [changelog](CHANGELOG-CHUDLARP.md).

## Results

Measured on an RTX 4060 8 GB with a Ryzen 7 9800X3D at 1080p: DLSS 0.58 preset M, frame generation 2x, ray tracing at default. Figures are base fps (before frame generation) over 3 minutes in the world.

| | City | Prologue | Day save |
|---|---|---|---|
| Starting point (v0.5) | 31.3 fps, GPU 16.8 ms | 37.7 fps | |
| ChudLarp v1.0.0 | 35.5 fps, GPU 12.7 ms | 42.3 fps, lows 30.7 | |
| ChudLarp v1.1.0 | 35.1–35.5 fps, lows 26–29 | 42.1 fps | |
| VODKA v0.5.2 (built from source, same PC and scene) | 31.3 fps, lows 4.7 | | |
| **ChudLarp v2.3.0** | | | **35.2 fps, lows 25.4, GPU 11.5 ms** |

VODKA was measured by us: we built v0.5.2 from source and ran it on the same city scene and PC as ChudLarp v1.1.0. On that run ChudLarp was about 13% faster, with far steadier 1% lows (26–29 vs 4.7). Newer VODKA versions (0.5.3–0.5.5) have not been benchmarked here yet.

### Compared with default larp (estimate)

We never benchmarked stock larpcity larp on the same scenes, so this comparison is an estimate from other people's reports, not a measurement.

| RTX 4060, 1080p | Base fps | Ray tracing | Source |
|---|---|---|---|
| Default larp (larpcity / CNF) | about 24–30 | off | Community self-reports collected by [cnfgta.com](https://cnfgta.com/cnf-larp-rtx-4060-rtx-5090-benchmarks) (DLSS Balanced) |
| Default larp-based build, laptop 140 W | about 30, dips to 18–22 | not stated | [gamegpu](https://en.gamegpu.com/news/igry/grand-theft-auto-vi-protestirovali-na-noutbuke-s-geforce-rtx-4060-v-neofitsialnom-porte) |
| **ChudLarp v2.3.0** (desktop) | **35.2** | **on (default)** | Our day-save runs above |

**Rough estimate:** ChudLarp runs about **15–45% faster than default larp** on an RTX 4060, with ray tracing on instead of off. With frame generation 2x, the fps you see is about double the base figure.

Treat this as a ballpark. The reports use different scenes, CPUs, upscaler settings and builds, the 4060 numbers above include laptops, and our CPU (9800X3D) is faster than most. The fair test is to run both builds on your own PC on the same save.

## What's inside

- Upstream larpcity, plus about 60 hand-picked PRs. Each was benchmarked, and the slow ones were reverted (for example #3251, which cost 15%).
- Ports from other forks:
  - Parakeet's copy coalescing (CPU prep 4.9 → 1.5 ms) and its NVIDIA shader-cache trimmer.
  - VODKA's 16 hand-written shaders.
  - Warp's DLSS colour clamp.
- A fat LTO + PGO build.

## Docs

- **[CHUDLARP.md](CHUDLARP.md)** is the full guide:
  - what's in the build;
  - every launcher switch and setting, with its measured effect;
  - what did *not* work, and why;
  - tips;
  - how to build;
  - a workflow for other builders and their agents to reuse.
- **[CHANGELOG-CHUDLARP.md](CHANGELOG-CHUDLARP.md)** has every version and its numbers.
- **[chudlarp/](chudlarp/)** holds the launcher template, the benchmark scripts and the PGO scripts.
- **[chudlarp/claude/](chudlarp/claude/)** has our Claude Code skills for benchmarking, diagnosing runs (screenshots, contact sheets, key macros, stuck detection) and building, for other builders and their agents.
- Upstream's original README is at [docs/README-larpcity.md](docs/README-larpcity.md).

## Quick start

1. Get the larp runtime folder from a [larpcity release](https://github.com/larpcity/larp/releases), plus your own legally obtained game dump. This repo contains no game files.
2. Replace its `bin\larp.exe` with the one from the ChudLarp release, or build it yourself (see CHUDLARP.md §9).
3. Put [`chudlarp/config/ChudLarp.bat`](chudlarp/config/ChudLarp.bat) in your GTA VI folder, set `LR` in it, and run it.
4. The first start compiles shaders, which takes 10–30 minutes. After that, starts are quick.

## Versioning

Versions are `MAJOR.MINOR.PATCH`:
- **MAJOR:** a shader-cache rebuild, or a change to the launcher or config format.
- **MINOR:** an upstream merge, new PRs, or a new feature.
- **PATCH:** fixes or tuning.

## License

GPL-3.0-or-later, the same as upstream. All credit for larp goes to the LarpCity contributors, and for the ported work to the Parakeet, VODKA and Warp authors.
