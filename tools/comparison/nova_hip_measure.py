"""Nova hip measure + review: hip-region IoU vs the MECHLAB turntable and sprite | before | after 8x crops.

    uv run -q --no-project --with numpy --with pillow python tools/comparison/nova_hip_measure.py \
        [--before <old nova_parts.py>] [--views 0,3,5,10] [--out review.png]

Hip region per view = the pixel rows spanned by the projected hip parts (skirt, groin, hip balls, belt) of the CURRENT and the
BEFORE model, +-2 rows (the same band for before/after), over the whole sprite width. IoU of sprite alpha vs model silhouette
inside the band. Local only (reads reference/local).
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
HIP = ("skirt", "groin", "hip_ball", "belt")
AX = 155.20


def band(D, k):
    names = [p[0] for p in D["PARTS"]]
    buf = M.render(D, AX, k, by_part=True)
    sel = [i + 1 for i, n in enumerate(names) if n.startswith(HIP)]
    rows = np.where(np.isin(buf, sel).any(1))[0]
    return rows.min(), rows.max()


def measure(D, lo, hi, k):
    _m, ref = M.ref_map(ROOT / "reference/local/turntable/nova", k)
    reg = np.zeros(ref.shape, bool)
    reg[lo:hi + 1] = True
    sp, mo = ref > 0, M.render(D, AX, k) > 0
    a, b = sp & reg, mo & reg
    return (a & b).sum() / max((a | b).sum(), 1), sp, mo


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--before")
    ap.add_argument("--views", default="0,3,5,10")
    ap.add_argument("--out")
    a = ap.parse_args()
    cur = runpy.run_path(str(ROOT / "tools/blender/hars/nova_parts.py"))
    old = runpy.run_path(a.before) if a.before else None
    bands = {}
    for k in [int(v) for v in a.views.split(",")]:
        b1 = band(cur, k)
        b0 = band(old, k) if old else b1
        lo, hi = min(b0[0], b1[0]) - 2, max(b0[1], b1[1]) + 2
        bands[k] = (lo, hi)
        i1 = measure(cur, lo, hi, k)[0]
        s = f"view {k}: rows {lo}-{hi} hip-region IoU after {i1:.3f}"
        if old:
            s = f"view {k}: rows {lo}-{hi} hip-region IoU before {measure(old, lo, hi, k)[0]:.3f} after {i1:.3f}"
        print(s)
    if a.out:
        bg = (30, 30, 36)
        col = {1: (230, 190, 70), 2: (200, 70, 70), 3: (70, 110, 220), 9: (190, 190, 190)}
        rows = []
        for k, (lo, hi) in bands.items():
            cell = []
            for D in [None, old, cur] if old else [None, cur]:
                if D is None:
                    m, _ref = M.ref_map(ROOT / "reference/local/turntable/nova", k)
                    sp = Image.open(ROOT / f"reference/local/turntable/nova/c{k:02d}.png").convert("RGBA")
                    cv = Image.new("RGBA", (320, 200), bg + (255,))
                    cv.alpha_composite(sp, (m["x"], m["y"]))
                    im = np.asarray(cv.convert("RGB"))
                else:
                    buf = M.render(D, AX, k)
                    im = np.zeros((200, 320, 3), np.uint8)
                    for v, c in col.items():
                        im[buf == v] = c
                    im[buf == 0] = bg
                cell.append(im)
            xs = np.where((np.asarray(cell[-1]) != bg).any(2)[lo:hi + 1].any(0))[0]
            x0, x1 = max(xs.min() - 6, 0), min(xs.max() + 7, 320)
            rows.append((k, [Image.fromarray(c).crop((x0, max(lo - 3, 0), x1, hi + 4)) for c in cell]))
        lab = ["sprite", "before", "after"] if old else ["sprite", "after"]
        cw = max(c.width for _, cl in rows for c in cl) * 8
        ch = max(c.height for _, cl in rows for c in cl) * 8
        img = Image.new("RGB", ((cw + 8) * len(lab), (ch + 20) * len(rows)), (20, 20, 24))
        d = ImageDraw.Draw(img)
        for r, (k, cl) in enumerate(rows):
            for j, c in enumerate(cl):
                img.paste(c.resize((c.width * 8, c.height * 8), Image.NEAREST), (j * (cw + 8), r * (ch + 20) + 18))
                d.text((j * (cw + 8) + 4, r * (ch + 20) + 4), f"view {k} {lab[j]}", fill=(230, 230, 230))
        img.save(a.out)
        print(a.out, img.size)


main()
