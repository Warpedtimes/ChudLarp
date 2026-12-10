"""Summarise in-world performance from one or more CNF (larp) logs.

Usage: python parse.py <log> [<log> ...]
In-world = 5 s report windows with more than 1000 draws per frame.
"""
import re
import statistics as st
import sys

ANSI = re.compile(r"\x1b\[[0-9;]*m")
FPS = re.compile(
    r"host: ([\d.]+) fps, ([\d.]+) ms/frame \(([\d.]+) ms preparing.*?; ([\d.]+) ms on the GPU.*?\), (\d+) draws"
)
PACE = re.compile(r"times between presents over \d+ frames: .*?median ([\d.]+), 95th percentile ([\d.]+), 99th ([\d.]+)")


def summarise(path):
    rows, paces, pending = [], [], None
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            line = ANSI.sub("", line)
            m = PACE.search(line)
            if m:
                pending = tuple(map(float, m.groups()))
                continue
            m = FPS.search(line)
            if m:
                fps, ms, prep, gpu, draws = float(m[1]), float(m[2]), float(m[3]), float(m[4]), int(m[5])
                if draws > 1000:
                    rows.append((fps, ms, prep, gpu, draws))
                    if pending:
                        paces.append(pending)
                pending = None
    if not rows:
        return f"{path}: no in-world windows (never reached the world?)"
    fps = [r[0] for r in rows]
    out = {
        "windows": len(rows),
        "avg_fps": st.mean(fps),
        "median_fps": st.median(fps),
        "low_fps": min(fps),
        "cpu_prep_ms": st.mean(r[2] for r in rows),
        "gpu_ms": st.mean(r[3] for r in rows),
        "draws": st.mean(r[4] for r in rows),
    }
    if paces:
        out["p95_frametime_ms"] = st.mean(p[1] for p in paces)
        out["p99_frametime_ms"] = st.mean(p[2] for p in paces)
    return path.split("\\")[-1].split("/")[-1] + ": " + "  ".join(
        f"{k}={v:.1f}" if isinstance(v, float) else f"{k}={v}" for k, v in out.items()
    )


for p in sys.argv[1:]:
    print(summarise(p))
