# Claude Code skills

The skills we use with [Claude Code](https://claude.com/claude-code) to build, benchmark and diagnose ChudLarp. Other builders (and their agents) can reuse them.

- `skills/gta-bench`: benchmarks and A/B tests with screenshots, contact sheets, key macros, stuck detection and an experiment runner. Uses the scripts in [`../bench`](../bench).
- `skills/chudlarp-build`: pulling upstream PRs, porting fork changes, resolving conflicts, building with PGO, versioning.

Install: copy the `skills/*` folders into `~/.claude/skills/` (all projects) or `.claude/skills/` in your project. Set `CHUDLARP_ROOT` (larp runtime folder) and `CHUDLARP_GAME` (path to `game_scarlett_master.exe`) for the bench scripts. Claude picks a skill up when a task matches its description, or ask for it by name.
