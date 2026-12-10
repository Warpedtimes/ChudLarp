"""Summarise in-world performance only after the game has been running a while.

Usage: python parse_after.py <skip_seconds>[-<until_seconds>] <log.err> [<log.err> ...]
Time is counted from the log's first line (larp starting). Only 5 s report windows
that end at or after <skip_seconds> and have more than 1000 draws per frame count.
"""
import re
import statistics as st
import sys
from datetime import datetime

ANSI = re.compile(r"\x1b\[[0-9;]*m")
STAMP = re.compile(r"^(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d+)Z")
FPS = re.compile(
    r"host: ([\d.]+) fps, ([\d.]+) ms/frame \(([\d.]+) ms preparing.*?; ([\d.]+) ms on the GPU.*?\), (\d+) draws"
)
PACE = re.compile(r"times between presents over \d+ frames: .*?median ([\d.]+), 95th percentile ([\d.]+), 99th ([\d.]+)")


def when(line):
    m = STAMP.match(line)
    return datetime.fromisoformat(m[1][:26]) if m else None


def summarise(path, skip, until=float("inf")):
    start, world_at, rows, paces, pending = None, None, [], [], None
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            line = ANSI.sub("", line)
            t = when(line)
            if t is None:
                continue
            start = start or t
            secs = (t - start).total_seconds()
            m = PACE.search(line)
            if m:
                pending = tuple(map(float, m.groups()))
                continue
            m = FPS.search(line)
            if not m:
                continue
            fps, prep, gpu, draws = float(m[1]), float(m[3]), float(m[4]), int(m[5])
            if draws > 1000 and world_at is None:
                world_at = secs
            if draws > 1000 and skip <= secs < until:
                rows.append((fps, prep, gpu, draws))
                if pending:
                    paces.append(pending)
            pending = None
    name = path.replace("\\", "/").split("/")[-1].replace(".log.err", "")
    if not rows:
        return f"{name}: no in-world windows after {skip} s"
    fps = [r[0] for r in rows]
    out = [
        f"in world at {world_at:.0f}s",
        f"windows={len(rows)}",
        f"avg_fps={st.mean(fps):.1f}",
        f"median={st.median(fps):.1f}",
        f"low={min(fps):.1f}",
        f"gpu_ms={st.mean(r[2] for r in rows):.1f}",
        f"cpu_prep_ms={st.mean(r[1] for r in rows):.1f}",
        f"draws={st.mean(r[3] for r in rows):.0f}",
    ]
    if paces:
        out.append(f"p95_ms={st.mean(p[1] for p in paces):.1f}")
        out.append(f"p99_ms={st.mean(p[2] for p in paces):.1f}")
    return f"{name}: " + "  ".join(out)


span = sys.argv[1].split("-")
skip = float(span[0])
until = float(span[1]) if len(span) > 1 else float("inf")
for p in sys.argv[2:]:
    print(summarise(p, skip, until))
