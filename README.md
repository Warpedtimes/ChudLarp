# ChudLarp

A benchmarked performance fork of [LarpCity `larp`](https://github.com/larpcity/larp) for GTA VI on PC.

Every change in this fork was measured before it went in. Anything that cost fps or picture quality was left out.

**Latest:** v2.0.0, based on larpcity `main` cc87ef84 (2026-12-10). See the [changelog](CHANGELOG-CHUDLARP.md).

## Results

Measured on an RTX 4060 8 GB with a Ryzen 7 9800X3D at 1080p: DLSS 0.58 preset M, frame generation 2x, ray tracing at default. Figures are base fps over 3 minutes in the world.

| | City | Prologue |
|---|---|---|
| Starting point (v0.5) | 31.3 fps, GPU 16.8 ms | 37.7 fps |
| **ChudLarp v1.0.0** | **35.5 fps, GPU 12.7 ms** | **42.3 fps, lows 30.7** |

## What's inside

- Upstream larpcity, plus about 60 hand-picked PRs. Each was benchmarked, and the slow ones were reverted (for example #3251, which cost 15%).
- Ports from other forks:
  - Parakeet's copy coalescing (CPU prep 4.9 → 1.5 ms) and its NVIDIA shader-cache trimmer.
  - VODKA's 16 hand-written shaders.
  - Warp's DLSS colour clamp.
- A fat LTO + PGO build.
- Keyboard and mouse quality of life:
  - Space selects in menus, the arrow keys switch tabs, and A / D press D-pad Left / Right (Jason / Lucia, map options).
  - The weapon wheel follows the mouse; scroll picks options inside a slot.
  - F11 soft triggers.

## Docs

- **[CHUDLARP.md](CHUDLARP.md)** is the full guide:
  - what's in the build;
  - every launcher switch and setting, with its measured effect;
  - what did *not* work, and why;
  - tips;
  - how to build;
  - a workflow for other builders and their agents to reuse.
- **[CHANGELOG-CHUDLARP.md](CHANGELOG-CHUDLARP.md)** has every version and its numbers.
- **[chudlarp/](chudlarp/)** holds the launcher template, `controls.ini`, the benchmark scripts and the PGO scripts.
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
