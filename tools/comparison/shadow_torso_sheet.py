"""Shadow torso re-reading: per view sprite lum | channel map | ours | diff at 8x, plus per-row width profile.
    base.sh tools/comparison/shadow_torso_sheet.py <out_prefix> [views=0,2,3,5,8,10,15] [r0=10 r1=58 (frame rows)]
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
import har_chan_metric as M

COL = {0: (20, 20, 20), 1: (230, 190, 40), 2: (225, 50, 50), 3: (60, 100, 235), 9: (240, 240, 240)}


def rgb(a):
    o = np.zeros(a.shape + (3,), np.uint8)
    for k, c in COL.items():
        o[a == k] = c
    return o


def runs(mask):
    xs = np.nonzero(mask)[0]
    if not len(xs):
        return "-"
    out, s, p = [], xs[0], xs[0]
    for x in xs[1:]:
        if x != p + 1:
            out.append((s, p)); s = x
        p = x
    out.append((s, p))
    return " ".join(f"{a}-{b}" for a, b in out)


def main():
    pre = sys.argv[1]
    views = [int(v) for v in sys.argv[2].split(",")] if len(sys.argv) > 2 else [0, 2, 3, 5, 8, 10, 15]
    r0, r1 = (int(sys.argv[3]), int(sys.argv[4])) if len(sys.argv) > 4 else (10, 58)
    ax, D = M.load("shadow")
    src = M.ROOT / "reference/local/turntable/shadow"
    X0, X1 = int(ax) - 48, int(ax) + 48
    for k in views:
        m, ref = M.ref_map(src, k)
        mod = M.render(D, ax, k)
        lum = np.zeros((200, 320), np.uint8)
        im = Image.open(src / f"f{k:02d}.png").convert("L")
        lum[m["y"]:m["y"] + im.height, m["x"]:m["x"] + im.width] = np.asarray(im)
        sl = (ref > 0)
        ml = (mod > 0)
        diff = np.zeros((200, 320, 3), np.uint8)
        diff[sl & ml] = (200, 200, 60)
        diff[sl & ~ml] = (230, 40, 40)
        diff[~sl & ml] = (40, 200, 60)
        crops = [np.stack([lum] * 3, -1), rgb(ref), rgb(mod), diff]
        y0 = m["y"] + r0
        y1 = m["y"] + r1
        tiles = [Image.fromarray(c[y0:y1, X0:X1]).resize(((X1 - X0) * 8, (y1 - y0) * 8), Image.NEAREST) for c in crops]
        W = sum(t.width for t in tiles) + 12
        sheet = Image.new("RGB", (W, tiles[0].height), (60, 60, 60))
        x = 0
        for t in tiles:
            sheet.paste(t, (x, 0)); x += t.width + 4
        sheet.save(f"{pre}_v{k:02d}.png")
        both = sl & ml
        print(f"== view {k}: IoU {both.sum() / max((sl | ml).sum(), 1):.3f}  (cols rel. to axis {ax:.1f}; rows rel. frame y={m['y']})")
        print("row | sprite runs | ours runs")
        for r in range(r0, r1, 2):
            yy = m["y"] + r
            print(f"{r:3d} | {runs(sl[yy]) :40s} | {runs(ml[yy])}")
        sheet.close()


if __name__ == "__main__":
    main()
