"""Paint-channel mismatch + silhouette IoU of a clean-authored HAR vs the MECHLAB turntable channel maps.

    uv run -q --no-project --with numpy --with pillow python tools/comparison/har_chan_metric.py <har> [views=0,3,5,10]

Projects <har>_parts.py with the parts_overlay camera (painter's order, supersampled channel buffer), compares the
channel id (P/S/T) with the sprite rows of reference/local/turntable/<har>/fNN.json inside the shared silhouette.
Prints per view: IoU, mismatch % (of shared pixels whose P/S/T differs), and the mismatch per band of rows.
"""
import json
import math
import runpy
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
PHI, Y0, SIGN, SS = math.radians(15.0), 60.0, -1.0, 4
PERSP_D, PERSP_Y = 500.0, 30.0  # same fitted turntable perspective as parts_overlay.py (--ortho = off)
if "--ortho" in sys.argv:
    PERSP_D = 0.0
    sys.argv.remove("--ortho")
ID = {".": 0, "P": 1, "S": 2, "T": 3}


def load(har):
    ax = 155.21
    h = ROOT / f"tools/blender/hars/{har}_hull.npz"
    if h.exists():
        ax = float(np.load(h)["ax"])
    return ax, runpy.run_path(str(ROOT / f"tools/blender/hars/{har}_parts.py"))


def project(P, k, ax):
    th = SIGN * math.radians(18 * k)
    c, s = math.cos(th), math.sin(th)
    qx = c * P[:, 0] - s * P[:, 1]
    qy = s * P[:, 0] + c * P[:, 1]
    X, Yy = qy + ax, Y0 - (P[:, 2] * math.cos(PHI) - qx * math.sin(PHI))
    Z = qx * math.cos(PHI) + P[:, 2] * math.sin(PHI)
    if PERSP_D:
        f = PERSP_D / (PERSP_D - Z)
        X, Yy = ax + (X - ax) * f, PERSP_Y + (Yy - PERSP_Y) * f
    return np.stack([X, Yy, Z], 1)


def render(D, ax, k, by_part=False):
    """Channel buffer (default) or, with by_part, a buffer of 1-based part indices into D['PARTS']."""
    polys = []
    for pi, (_n, _b, (V, F, C)) in enumerate(D["PARTS"]):
        Q = project(np.asarray(V, float), k, ax)
        for f, ch in zip(F, C):
            polys.append((Q[f][:, 2].mean(), Q[f][:, :2], pi + 1 if by_part else (int(ch) if ch in (1, 2, 3) else 9)))
    img = Image.new("I" if by_part else "L", (320 * SS, 200 * SS), 0)
    dr = ImageDraw.Draw(img)
    for _d, a, v in sorted(polys, key=lambda t: t[0]):
        dr.polygon([(float(x) * SS, float(y) * SS) for x, y in a], fill=v)
    return np.asarray(img)[SS // 2::SS, SS // 2::SS]  # nearest at pixel centre


def ref_map(src, k):
    m = json.loads((src / f"f{k:02d}.json").read_text())
    ref = np.zeros((200, 320), int)
    for r, row in enumerate(m["rows"]):
        for c, ch in enumerate(row):
            if ch in "PST":
                ref[m["y"] + r, m["x"] + c] = ID[ch]
            elif ch != ".":
                ref[m["y"] + r, m["x"] + c] = 9
    return m, ref


def metric(har, views):
    """Print the per-view metric; returns [(iou, mismatch %)]."""
    ax, D = load(har)
    src = ROOT / f"reference/local/turntable/{har}"
    tot = []
    for k in views:
        m, ref = ref_map(src, k)
        mod = render(D, ax, k)
        ms, mm = ref > 0, mod > 0
        iou = (ms & mm).sum() / max((ms | mm).sum(), 1)
        both = ms & mm & (ref < 9) & (mod < 9)
        bad = both & (ref != mod)
        pct = 100.0 * bad.sum() / max(both.sum(), 1)
        bands = []
        for a, b in ((0, 13), (13, 24), (24, 45), (45, 73), (73, 92)):
            r0 = m["y"] + a
            bb = both[r0:m["y"] + b]
            bands.append(f"{a}-{b}:{100.0 * (bad[r0:m['y'] + b]).sum() / max(bb.sum(), 1):.0f}%")
        tot.append((iou, pct))
        print(f"view {k}: IoU {iou:.3f} chan-mismatch {pct:.1f}%  bands " + " ".join(bands))
    print(f"mean IoU {np.mean([t[0] for t in tot]):.3f} mean mismatch {np.mean([t[1] for t in tot]):.1f}%")
    return tot


if __name__ == "__main__":
    metric(sys.argv[1], [int(v) for v in sys.argv[2].split(",")] if len(sys.argv) > 2 else [0, 3, 5, 10])
