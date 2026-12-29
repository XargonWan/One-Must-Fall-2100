"""Fit the nova fin outline (5 vertices y,z + depth x offset) to the sprite fin P mask of views 0/3/5/10 (fan region
rows 0-14, |col-axis|>10), hill climb on the summed IoU.  Prints the best _fp vertices as (YL col, row) pairs.

    uv run -q --no-project --with numpy --with scipy --with pillow python tools/comparison/nova_fin_shape_fit.py [iters]
"""
import math
import re
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import har_chan_metric as H  # noqa: E402

SRC = (H.ROOT / "tools/blender/hars/nova_parts.py").read_text()
ax = float(np.load(H.ROOT / "tools/blender/hars/nova_hull.npz")["ax"])
VIEWS = [0, 3, 5, 10]
refs = {k: H.ref_map(H.ROOT / "reference/local/turntable/nova", k) for k in VIEWS}
M = re.search(r"^_fp = \[.*?\]\n", SRC, re.S | re.M)
COS = math.cos(math.radians(15))
# parametrisation: vertices as (abs sprite col, front row) ; z = FT(row), y = col + 86 - AX (left edge)
P0 = [(22.5 + 86 - 0.0, 2.4), (57.0 + 86, 11.7), (57.0 + 86, 12.5), (40.0 + 86, 7.8), (24.5 + 86, 4.1)]


def build(vs, dx):
    txt = "_fp = [" + ", ".join(f"(YL({c - 86:.3f}), FT({r:.3f}))" for c, r in vs) + "]\n"
    src = SRC[:M.start()] + txt + SRC[M.end():]
    g = {"__file__": str(H.ROOT / "tools/blender/hars/nova_parts.py"), "__name__": "nova_fit"}
    exec(compile(src, "nova_parts_fit", "exec"), g)
    parts = []
    for n, b, (V, F, C) in g["PARTS"]:
        if n.startswith("fin"):
            V = np.asarray(V, float) + np.array([dx, 0, 0])
            parts.append((n, b, (V, F, C)))
    return {"PARTS": parts}


def score(vs, dx, detail=False):
    D2 = build(vs, dx)
    out = []
    for k in VIEWS:
        m, ref = refs[k]
        mod = H.render(D2, ax, k)
        y0 = m["y"]
        cols = np.arange(320)[None, :]
        zone = (np.abs(cols - ax) > 10) & (np.abs(cols - ax) < 52) & (np.arange(200)[:, None] >= y0) & (np.arange(200)[:, None] < y0 + 14)
        s = (ref == 1) & zone
        d = (mod == 1) & zone
        out.append((s & d).sum() / max((s | d).sum(), 1))
    return out if detail else float(np.mean(out))


def main():
    iters = int(sys.argv[1]) if len(sys.argv) > 1 else 120
    rng = np.random.default_rng(1)
    vs, dx = [list(v) for v in P0], 0.0
    best = score(vs, dx)
    print("start", round(best, 3), [round(x, 3) for x in score(vs, dx, True)])
    step = 1.5
    for it in range(iters):
        cand = [list(v) for v in vs]
        d2 = dx
        if rng.random() < 0.15:
            d2 += rng.normal(0, 1.0)
        else:
            i = rng.integers(len(cand))
            cand[i][0] += rng.normal(0, step)
            cand[i][1] += rng.normal(0, step * 0.5)
        s = score(cand, d2)
        if s > best:
            best, vs, dx = s, cand, d2
        if it % 40 == 39:
            step *= 0.7
            print(it, round(best, 3), flush=True)
    print("best", round(best, 3), [round(x, 3) for x in score(vs, dx, True)], "dx", round(dx, 2))
    print("_fp = [" + ", ".join(f"(YL({c - 86:.2f}), FT({r:.2f}))" for c, r in vs) + "]")


main()
