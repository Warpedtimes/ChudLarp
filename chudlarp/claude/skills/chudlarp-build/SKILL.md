---
name: chudlarp-build
description: Apply upstream larpcity PRs or merges, port ideas from other forks, resolve merge conflicts, build and version ChudLarp. Use when pulling new PRs/builds, resolving conflicts, or building larp.exe.
---

# ChudLarp build workflow

Remotes: `origin` = larpcity/larp (upstream), and your own fork. Work on a test branch, never straight on your main branch.

## Pull upstream
- New merges: `git fetch origin main`, then `git log --first-parent --oneline <last merged>..origin/main`.
- Open PRs: `gh pr list --repo larpcity/larp --state open --limit 40 --json number,title,updatedAt`.
- One PR: `git fetch origin pull/N/head:prN`, or `gh pr diff N --repo larpcity/larp > N.diff; git apply -3 N.diff`. One PR per commit.

## Conflicts
- Before resolving, check whether an earlier version of the same upstream PR was already applied (`git log -S`, commit subjects "Apply larpcity PR #N"). Two versions of one feature are often incompatible: revert ours first, then merge.
- A stacked PR series (e.g. #4495's splits) conflicts with splits already applied on their own: compare each conflict with the PR's own commits before picking a side.
- Keep the fork's own features in conflicts (heap coalescing, SUBMIT_AHEAD, VODKA passes off by default, etc.). Take upstream for `shaders/replace/`.
- Then `cargo check -p larp`; tests: `cargo test -p larp-gpu --lib -- <area>` and `-p larp-shader --lib`.

## Build
`RUSTFLAGS="-C target-cpu=native -Cprofile-use=<pgo>/merged.profdata" LARP_BUILD="ChudLarp vX.Y.Z" cargo build --profile fast -p larp`
(about 3.5 minutes on 8 cores). For a build others will run use `-C target-cpu=x86-64-v3` and its own `--target-dir`. PGO retraining: `chudlarp/bench/pgo-build.sh gen|use`.
Install into a new `bin-chudlarp-X.Y.Z\` with larp.exe + a fresh `target\shader-replace\`, then measure with the gta-bench skill before calling anything better.

## Shader cache
- A change to the shader translator (larp-shader sources, the switch list) means a new shader cache: 45–60 minutes of compiling. Host-only changes (larp-gpu, larp-hle) keep the cache.
- Bump MAJOR for a cache rebuild or config change, MINOR for upstream merges, new PRs or features, PATCH for fixes and tuning. Tags are `chudlarp-vX.Y.Z` (upstream owns plain `vX.Y.Z`).

## Publishing
No personal paths, names or emails in public files: use environment variables (`CHUDLARP_ROOT`, `CHUDLARP_GAME`, `CHUDLARP_SRC`, `CHUDLARP_PGO`).
