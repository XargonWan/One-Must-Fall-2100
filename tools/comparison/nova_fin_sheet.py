"""Nova fin/horn crop sheet: sprite | model (pure-python projection) at 6x for views 0,3,10, rows 0-18.

    python nova_fin_sheet.py out.png [label]
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import har_chan_metric as H  # noqa: E402

Z = 6
COL = {0: (20, 20, 24), 1: (200, 70, 70), 2: (200, 180, 90), 3: (80, 110, 200), 9: (150, 150, 150)}


def panel(arr, x0, x1, y0, y1):
    sub = arr[y0:y1, x0:x1]
    im = np.zeros(sub.shape + (3,), np.uint8)
    for k, c in COL.items():
        im[sub == k] = c
    return Image.fromarray(im).resize(((x1 - x0) * Z, (y1 - y0) * Z), Image.NEAREST)


def main(out):
    ax, D = H.load("nova")
    src = H.ROOT / "reference/local/turntable/nova"
    rows = []
    for k in (0, 3, 10):
        m, ref = H.ref_map(src, k)
        mod = H.render(D, ax, k)
        y0 = m["y"]
        a = panel(ref, 84, 226, y0, y0 + 18)
        b = panel(mod, 84, 226, y0, y0 + 18)
        row = Image.new("RGB", (a.width * 2 + 8, a.height), (255, 255, 255))
        row.paste(a, (0, 0))
        row.paste(b, (a.width + 8, 0))
        rows.append(row)
    sheet = Image.new("RGB", (rows[0].width, sum(r.height + 6 for r in rows)), (255, 255, 255))
    y = 0
    for r in rows:
        sheet.paste(r, (0, y))
        y += r.height + 6
    sheet.save(out)
    print(out, sheet.size)


main(sys.argv[1])
