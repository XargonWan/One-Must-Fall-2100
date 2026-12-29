"""Nova head rows 0-14: sprite vs model per-row runs + red blade / horn metrics.
uv run -q --no-project --with numpy --with scipy --with pillow python tools/comparison/nova_head_rows.py [views] [--img out.png]
"""
import sys
from pathlib import Path
import numpy as np
from scipy import ndimage as ndi
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import har_chan_metric as H  # noqa

CH = {0: ".", 1: "P", 2: "S", 3: "T", 9: "W"}
args = [a for a in sys.argv[1:]]
img_out = None
if "--img" in args:
    i = args.index("--img"); img_out = args[i + 1]; del args[i:i + 2]
views = [int(v) for v in args[0].split(",")] if args else [0, 3, 5, 10]


def runs(row):
    out, c = [], 0
    while c < 320:
        if row[c]:
            s = c
            while c < 320 and row[c] == row[s]:
                c += 1
            out.append(f"{CH[int(row[s])]}{s}-{c - 1}")
        else:
            c += 1
    return " ".join(out)


def helmet(row, ax):
    c = np.nonzero(np.isin(row, (2, 3)) & (np.abs(np.arange(320) - ax) <= 12))[0]
    return (int(c.min()), int(c.max()), int(c.max() - c.min() + 1)) if len(c) else None


def blades(buf, y0, ax):
    """red P pixels rows 0-14, |dx|>8 (outside the helmet), per side."""
    res = {}
    P = np.zeros_like(buf, bool)
    P[y0:y0 + 15] = buf[y0:y0 + 15] == 1
    cols = np.arange(320)[None, :]
    for side, sel in (("L", cols < ax - 8), ("R", cols > ax + 8)):
        m = P & sel
        lab, n = ndi.label(m, structure=np.ones((3, 3)))
        if n == 0:
            res[side] = None; continue
        big = 1 + int(np.argmax(ndi.sum(m, lab, range(1, n + 1))))
        ys, xs = np.nonzero(lab == big)
        area = len(ys)
        ri = np.lexsort((np.abs(xs - ax), -ys))[0]  # lowest row, nearest axis
        ry, rx = ys[ri], xs[ri]
        d = (ys - ry) ** 2 + (xs - rx) ** 2
        ti = int(np.argmax(d)); ty, tx = ys[ti], xs[ti]
        L = float(np.hypot(ty - ry, tx - rx))
        ang = float(np.degrees(np.arctan2(abs(tx - rx), ry - ty)))
        # thickness at 3 stations: pixels within perpendicular strip (+-0.5px along axis) -> count along perpendicular
        th = []
        u = np.array([tx - rx, ty - ry], float); u /= max(np.linalg.norm(u), 1e-9)
        for f in (0.25, 0.5, 0.75):
            cx, cy = rx + u[0] * L * f, ry + u[1] * L * f
            t = (xs - cx) * u[0] + (ys - cy) * u[1]
            sel2 = np.abs(t) <= 0.75
            th.append(int(sel2.sum()))
        res[side] = dict(root=(int(ry - y0), int(rx)), tip=(int(ty - y0), int(tx)), len=round(L, 1), ang=round(ang, 1),
                         thick=th, area=area)
    return res


def horns(buf, y0, ax):
    out = {}
    for side, lo, hi in (("L", ax - 16, ax - 4), ("R", ax + 4, ax + 16)):
        best = None
        for r in range(y0, y0 + 8):
            c = [x for x in range(int(lo), int(hi) + 1) if buf[r, x] in (2, 3, 9)]
            if c:
                best = (r - y0, min(c, key=lambda x: abs(x - ax)) if False else (min(c) if side == "L" else max(c))); break
        out[side] = best
    return out


ax, D = H.load("nova")
print("parts (channel by majority of faces):")
for n, b, (V, F, C) in D["PARTS"]:
    if n.startswith(("head", "crest", "horn", "eye", "ear", "jaw", "fin", "neck", "visor", "cheek")):
        vals, cnt = np.unique(np.asarray(C), return_counts=True)
        print(f"  {n:10s} bone={b:12s} faces={len(F)} ch=" + ",".join(f"{CH.get(int(v), '?')}:{c}" for v, c in zip(vals, cnt)))
src = H.ROOT / "reference/local/turntable/nova"
data = {}
for k in views:
    m, ref = H.ref_map(src, k)
    mod = H.render(D, ax, k)
    y0 = m["y"]
    data[k] = (m, ref, mod)
    print(f"\n=== view {k} (y0={y0}, ax={ax}) ===")
    for r in range(15):
        hs, hm = helmet(ref[y0 + r], ax), helmet(mod[y0 + r], ax)
        print(f" row {r:2d} helmet(S/T) sprite {hs} model {hm}")
        print(f"        sprite {runs(ref[y0 + r])}")
        print(f"        model  {runs(mod[y0 + r])}")
    bs, bm = blades(ref, y0, ax), blades(mod, y0, ax)
    for s in "LR":
        print(f" blade {s}: sprite {bs[s]}\n          model  {bm[s]}")
    print(f" horns top (row,col): sprite {horns(ref, y0, ax)} model {horns(mod, y0, ax)}")
    print(f" P px rows0-14: sprite {int((ref[y0:y0+15] == 1).sum())} model {int((mod[y0:y0+15] == 1).sum())}")

if img_out:
    COL = {0: (0, 0, 0), 1: (220, 60, 60), 2: (232, 200, 60), 3: (60, 120, 230), 9: (240, 240, 240)}
    tiles = []
    for k in (0, 3):
        if k not in data:
            continue
        m, ref, mod = data[k]
        y0 = m["y"]
        c0, c1 = int(ax) - 40, int(ax) + 40
        for buf in (ref, mod):
            crop = buf[y0:y0 + 17, c0:c1]
            a = np.zeros(crop.shape + (3,), np.uint8)
            for v, c in COL.items():
                a[crop == v] = c
            tiles.append(Image.fromarray(a).resize(((c1 - c0) * 8, 17 * 8), Image.NEAREST))
    W = sum(t.width for t in tiles[:2]) + 10
    out = Image.new("RGB", (W, tiles[0].height * 2 + 10), (40, 40, 40))
    for i, t in enumerate(tiles):
        out.paste(t, ((i % 2) * (t.width + 10), (i // 2) * (t.height + 10)))
    Path(img_out).parent.mkdir(parents=True, exist_ok=True)
    out.save(img_out)
    print("REVIEW_IMAGES:", img_out)
