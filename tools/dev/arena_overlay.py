"""Overlay check for 3D arenas: compares the 2D magenta guides (--arena-guides) with the cyan 3D markers
(--arena3d=on --arena3d-markers) in two screenshots of the same window size.

usage: uv run -q --no-project --with pillow --with numpy python tools/dev/arena_overlay.py ref2d.png shot3d.png out_overlay.png [WxH]
The 320x200 logical frame sits centred at scale min(W/320, H/200) (the default WxH is the shot size; 1280x800 = 4 px per
logical px). The 2D reference is letterboxed, the 3D shot fills the window: both must put every guide on the same pixels.
Prints the per-guide offset in LOGICAL pixels and PASS/FAIL (<= 1 px)."""
import sys
import numpy as np
from PIL import Image

SCALE = 4.0
ORG = (0.0, 0.0)
# guide rects (logical px) = ArenaView3D.GUIDE_RECTS
RECTS = {"wall_L": (20, 10, 1, 181), "wall_R": (300, 10, 1, 181), "floor": (20, 190, 281, 1),
         "corner_TL": (2, 26, 4, 4), "corner_TR": (314, 26, 4, 4), "corner_BL": (2, 194, 4, 4), "corner_BR": (314, 194, 4, 4)}


def mask(img, rgb, tol=70):
    a = np.asarray(img.convert("RGB")).astype(int)
    d = np.abs(a - np.array(rgb)).sum(axis=2)
    return d < tol


def centroid(m, r):
    x, y, w, h = r
    x, y = int(x * SCALE + ORG[0]), int(y * SCALE + ORG[1])
    w, h = int(round(w * SCALE)), int(round(h * SCALE))
    pad = int(3 * SCALE)
    x0, y0 = max(0, x - pad), max(0, y - pad)
    sub = m[y0:y + h + pad, x0:x + w + pad]
    ys, xs = np.nonzero(sub)
    if len(xs) == 0:
        return None
    return (xs.mean() + x0 - ORG[0]) / SCALE, (ys.mean() + y0 - ORG[1]) / SCALE, len(xs)


def main():
    global SCALE, ORG
    ref, s3, out = sys.argv[1:4]
    ir, i3 = Image.open(ref), Image.open(s3)
    w, h = i3.size
    if len(sys.argv) > 4:
        w, h = [int(v) for v in sys.argv[4].split("x")]
    SCALE = min(w / 320.0, h / 200.0)
    ORG = ((w - 320 * SCALE) / 2.0, (h - 200 * SCALE) / 2.0)
    mr, m3 = mask(ir, (255, 0, 255)), mask(i3, (0, 255, 255))
    worst = 0.0
    for name, r in RECTS.items():
        a, b = centroid(mr, r), centroid(m3, r)
        if a is None or b is None:
            print(name, "MISSING", a, b)
            worst = 99
            continue
        dx, dy = b[0] - a[0], b[1] - a[1]
        if name.startswith("wall"):
            dy = 0.0 # vertical lines: only x is meaningful (the floor line shares the search window)
        elif name == "floor":
            dx = 0.0
        worst = max(worst, abs(dx), abs(dy))
        print("%-10s 2D (%.2f, %.2f)  3D (%.2f, %.2f)  d=(%+.2f, %+.2f) px" % (name, a[0], a[1], b[0], b[1], dx, dy))
    print("worst offset %.2f logical px -> %s" % (worst, "PASS" if worst <= 1.0 else "FAIL"))
    ov = np.asarray(i3.convert("RGB")).copy() // 2 + 40
    ov[mr] = (255, 0, 255)
    ov[m3] = (0, 255, 255)
    both = mr & m3
    ov[both] = (255, 255, 255)
    Image.fromarray(ov.astype(np.uint8)).save(out)


main()
