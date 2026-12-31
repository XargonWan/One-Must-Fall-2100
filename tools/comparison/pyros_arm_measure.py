"""Pyros arm+hand measure + review: hand-region IoU vs the MECHLAB turntable and the sprite | before | after 8x crops.

    uv run -q --no-project --with numpy --with pillow python tools/comparison/pyros_arm_measure.py \
        [--before <old pyros_parts.py>] [--views 0,3,5,10] [--out review.png]

Hand region per view = the pixels within 2 px of the projected `fist` part of the CURRENT model (both arms), i.e. where
the hand is (union of before and after fists); IoU of the sprite alpha vs the model silhouette inside that region (the same region for before/after). Local only (reads reference/local).
"""
import argparse
import runpy
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import har_chan_metric as M  # noqa: E402

ROOT = M.ROOT
sys.path.insert(0, str(ROOT / "tools/blender"))


def dil(m, r):
    o = m.copy()
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            o |= np.roll(np.roll(m, dy, 0), dx, 1)
    return o


def parts(path):
    return runpy.run_path(str(path))


def fist_mask(D, ax, k):
    names = [p[0] for p in D["PARTS"]]
    idx = np.zeros((200, 320), int)
    buf = M.render(D, ax, k, by_part=True)
    sel = [i + 1 for i, n in enumerate(names) if (n in ("rod", "cuff") or n.startswith("blade"))]
    return np.isin(buf, sel)


def measure(D, Dref, ax, k, Dref2=None):
    _m, ref = M.ref_map(ROOT / "reference/local/turntable/pyros", k)
    fm = fist_mask(Dref, ax, k)
    if Dref2 is not None:
        fm = fm | fist_mask(Dref2, ax, k)
    region = dil(fm, 2)
    sp = ref > 0
    mo = M.render(D, ax, k) > 0
    a, b = (sp & region), (mo & region)
    return (a & b).sum() / max((a | b).sum(), 1), region, sp, mo


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--before")
    ap.add_argument("--views", default="0,3,5,10")
    ap.add_argument("--out")
    a = ap.parse_args()
    views = [int(v) for v in a.views.split(",")]
    ax = 155.31
    cur = parts(ROOT / "tools/blender/hars/pyros_parts.py")
    old = parts(a.before) if a.before else None
    rows = []
    for k in views:
        i1, region, sp, mo = measure(cur, cur, ax, k, old)
        s = f"view {k}: hand-region IoU after {i1:.3f}"
        if old:
            i0, *_ = measure(old, cur, ax, k, old)
            s = f"view {k}: hand-region IoU before {i0:.3f} after {i1:.3f}"
        print(s)
        rows.append((k, region, sp, mo))
    # thickness/length table, front view 0, image-left arm (rows 10-30, columns left of the body): sprite vs model
    _m, ref = M.ref_map(ROOT / "reference/local/turntable/pyros", 0)
    for tag, D in [("after", cur)] + ([("before", old)] if old else []):
        mod = M.render(D, ax, 0)
        sub = lambda b, ch: b[8:32, : _m["x"] + (29 if ch == 1 else 57)]
        out = []
        for nm, ch in (("upper arm S", 2), ("hand P", 1)):
            vals = []
            for b in (ref, mod):
                mk = sub(b, ch) == ch
                cols = np.where(mk.any(0))[0]
                if not len(cols):
                    vals.append((0, 0))
                    continue
                th = np.median([mk[:, c].sum() for c in range(cols.min(), cols.max() + 1) if mk[:, c].any()])
                vals.append((th, cols.max() - cols.min() + 1))
            (t0, l0), (t1, l1) = vals
            rt = lambda x, y: x / y if y else 0
            fl = lambda r: " FLAG" if r > 1.10 or r < 0.90 else ""
            out.append(f"{nm}: sprite {t0:.1f}x{l0} model {t1:.1f}x{l1} ratio thick {rt(t1, t0):.2f}{fl(rt(t1, t0))} len {rt(l1, l0):.2f}{fl(rt(l1, l0))}")
        print(f"[{tag}] front view 0 | " + " | ".join(out))
    if a.out:
        bg = (30, 30, 36)
        tiles = []
        for k, region, sp, mo in rows:
            m = np.argwhere(region)
            # one crop per connected blob (columns clustered by gaps > 6 px; the arms of one view)
            xs = np.unique(m[:, 1])
            groups, cur_g = [], [xs[0]]
            for c in xs[1:]:
                if c - cur_g[-1] > 6:
                    groups.append(cur_g)
                    cur_g = []
                cur_g.append(c)
            groups.append(cur_g)
            for side, g in enumerate(groups):
                sel = m[(m[:, 1] >= g[0]) & (m[:, 1] <= g[-1])]
                if not len(sel):
                    continue
                y0, x0 = sel.min(0) - 6
                y1, x1 = sel.max(0) + 7
                y1, x1 = min(y1, y0 + 24), min(x1, x0 + 28)
                y0, x0 = max(y0, 0), max(x0, 0)
                cell = []
                for D in [None, old, cur] if old else [None, cur]:
                    if D is None:
                        im = np.zeros((200, 320, 3), np.uint8) + np.array(bg, np.uint8)
                        _m, ref = M.ref_map(ROOT / "reference/local/turntable/pyros", k)
                        sp_img = Image.open(ROOT / f"reference/local/turntable/pyros/c{k:02d}.png").convert("RGBA")
                        canvas = Image.new("RGBA", (320, 200), bg + (255,))
                        canvas.alpha_composite(sp_img, (_m["x"], _m["y"]))
                        im = np.asarray(canvas.convert("RGB"))
                    else:
                        buf = M.render(D, ax, k)
                        col = {0: bg, 1: (230, 190, 70), 2: (200, 70, 70), 3: (70, 110, 220), 9: (190, 190, 190)}
                        im = np.zeros((200, 320, 3), np.uint8)
                        for v, c in col.items():
                            im[buf == v] = c
                        im[buf == 0] = bg
                    c = Image.fromarray(im).crop((x0, y0, x1, y1))
                    cell.append(c.resize((c.width * 8, c.height * 8), Image.NEAREST))
                tiles.append((f"view {k} {'LR'[side] if len(groups) == 2 else side}", cell))
        cw = max(c.width for _, cl in tiles for c in cl)
        ch = max(c.height for _, cl in tiles for c in cl)
        n = len(tiles[0][1])
        W = (cw + 8) * n
        img = Image.new("RGB", (W, (ch + 24) * len(tiles)), (20, 20, 24))
        d = ImageDraw.Draw(img)
        lab = ["sprite", "before", "after"] if old else ["sprite", "after"]
        for r, (t, cl) in enumerate(tiles):
            for j, c in enumerate(cl):
                img.paste(c, (j * (cw + 8), r * (ch + 24) + 20))
                d.text((j * (cw + 8) + 4, r * (ch + 24) + 4), f"{t} {lab[j]}", fill=(230, 230, 230))
        img.save(a.out)
        print(a.out, img.size)


main()
