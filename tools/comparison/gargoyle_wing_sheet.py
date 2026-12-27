"""Gargoyle wing crops: sprite channel map | model channel map at 8x for turntable views + wing numbers.

    uv run -q --no-project --with numpy --with pillow python tools/comparison/gargoyle_wing_sheet.py out.png [views]
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
import har_chan_metric as M

COL = {0: (20, 20, 20), 1: (230, 190, 40), 2: (220, 40, 40), 3: (50, 90, 230), 9: (240, 240, 240)}


def img(a, y0, y1):
    o = np.zeros(a.shape + (3,), np.uint8)
    for k, c in COL.items():
        o[a == k] = c
    return Image.fromarray(o[y0:y1]).resize((320 * 3, (y1 - y0) * 3), Image.NEAREST)


def stats(a, name):
    ys, xs = np.nonzero(a > 0)
    return name


def main():
    out = sys.argv[1]
    views = [int(v) for v in sys.argv[2].split(",")] if len(sys.argv) > 2 else [0, 3, 5, 10, 15]
    ax, D = M.load("gargoyle")
    src = M.ROOT / "reference/local/turntable/gargoyle"
    rows = []
    for k in views:
        m, ref = M.ref_map(src, k)
        mod = M.render(D, ax, k)
        y0 = m["y"]
        a, b = img(ref, y0, y0 + 50), img(mod, y0, y0 + 50)
        row = Image.new("RGB", (a.width * 2 + 6, a.height), (80, 80, 80))
        row.paste(a, (0, 0))
        row.paste(b, (a.width + 6, 0))
        rows.append(row)
        # wing numbers: span of non-body wing region is read by eye; print colour pixel counts in rows 0-45
        for nm, arr in (("sprite", ref), ("model", mod)):
            sub = arr[y0:y0 + 45]
            xs = np.nonzero((sub > 0).any(0))[0]
            print(f"view {k} {nm}: width {xs.max() - xs.min() + 1}px  px by ch " +
                  " ".join(f"{n}:{int((sub == v).sum())}" for n, v in (("P", 1), ("S", 2), ("T", 3), ("W", 9))))
    H = sum(r.height for r in rows)
    sheet = Image.new("RGB", (rows[0].width, H))
    y = 0
    for r in rows:
        sheet.paste(r, (0, y))
        y += r.height
    sheet.save(out)


main()
