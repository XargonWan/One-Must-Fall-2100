"""Truthful same-scale overlay of hand-authored parts (<har>_parts.py) on the MECHLAB turntable frames.

    uv run -q --no-project --with numpy --with pillow python tools/comparison/parts_overlay.py <har> <out.png> [views=all] [scale=3] [--render <mechlab_render dir>] [--persp [D,Y] | --ortho]

The parts are in the hull frame (MECHLAB px) and are projected with the calibrated MECHLAB camera
(sculpt_hull.project: ortho, 15 deg down, axis column ax), straight into the 320x200 MECHLAB frame: no
rescale, no recentring. Per view: sprite | model (flat paint, painter's order) | 55% sprite over model |
diff (yellow both, red sprite only, green model only). Prints the per-view IoU. Contains originals: keep local.
"""
import json
import math
import runpy
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/blender"))
RENDER = None
if "--render" in sys.argv:
    i = sys.argv.index("--render")
    RENDER = Path(sys.argv[i + 1])
    del sys.argv[i:i + 2]
# Turntable camera: the ORIGINAL MECHLAB turntable has slight perspective (silhouettes shift ~4-5 px sideways
# in views 1-4/6-9, ~sin(2*angle)); --persp (DEFAULT) = pinhole at distance PERSP_D px, principal row PERSP_Y,
# --persp D,Y overrides, --ortho = old orthographic projection.
PERSP_D, PERSP_Y = 500.0, 30.0   # fitted defaults, see docs/comparison/KATANA_DETAILS.md
if "--ortho" in sys.argv:
    PERSP_D = 0.0
    sys.argv.remove("--ortho")
if "--persp" in sys.argv:
    i = sys.argv.index("--persp")
    if i + 1 < len(sys.argv) and "," in sys.argv[i + 1]:
        PERSP_D, PERSP_Y = [float(v) for v in sys.argv[i + 1].split(",")]
        del sys.argv[i:i + 2]
    else:
        del sys.argv[i]
ZOOM = None  # --zoom r0,r1[,c0,c1]: crop every view to absolute MECHLAB rows (and columns), for close-ups
if "--zoom" in sys.argv:
    i = sys.argv.index("--zoom")
    ZOOM = [int(v) for v in sys.argv[i + 1].split(",")]
    del sys.argv[i:i + 2]
har, out = sys.argv[1], sys.argv[2]
views = list(range(20)) if len(sys.argv) <= 3 or sys.argv[3] == "all" else [int(v) for v in sys.argv[3].split(",")]
S = int(sys.argv[4]) if len(sys.argv) > 4 else 3
SS = 4  # supersampling of the model raster
AX, PHI, Y0, SIGN = 155.21, math.radians(15.0), 60.0, -1.0
_hull = ROOT / f"tools/blender/hars/{har}_hull.npz"  # per-HAR turntable axis column (jaguar 155.21, katana 155.50)
if _hull.exists():
    AX = float(np.load(_hull)["ax"])
src = ROOT / f"reference/local/turntable/{har}"
D = runpy.run_path(str(ROOT / f"tools/blender/hars/{har}_parts.py"))
COL = {1: (200, 50, 40), 2: (230, 200, 60), 3: (60, 90, 200), 4: (150, 150, 150)}


def project(P, k):
    th = SIGN * math.radians(18 * k)
    c, s = math.cos(th), math.sin(th)
    qx = c * P[:, 0] - s * P[:, 1]
    qy = s * P[:, 0] + c * P[:, 1]
    X, Yy = qy + AX, Y0 - (P[:, 2] * math.cos(PHI) - qx * math.sin(PHI))
    Z = qx * math.cos(PHI) + P[:, 2] * math.sin(PHI)  # depth towards the camera
    if PERSP_D:
        f = PERSP_D / (PERSP_D - Z)
        X, Yy = AX + (X - AX) * f, PERSP_Y + (Yy - PERSP_Y) * f
    return np.stack([X, Yy, Z], 1)


def render(k, W, H):
    polys = []
    for _n, _b, (V, F, C) in D["PARTS"]:
        Q = project(np.asarray(V, float), k)
        for f, ch in zip(F, C):
            q = Q[f]
            a = q[:, :2]
            nz = np.cross(np.r_[a[1] - a[0], 0], np.r_[a[2] - a[0], 0])[2]
            # shade from the 3D normal
            p3 = np.asarray(V, float)[f]
            n = np.cross(p3[1] - p3[0], p3[2] - p3[0])
            n = n / (np.linalg.norm(n) + 1e-9)
            polys.append((q[:, 2].mean(), a, ch, n))
    img = Image.new("RGBA", (W * SS, H * SS), (0, 0, 0, 0))
    dr = ImageDraw.Draw(img)
    L = np.array([0.6, -0.3, 0.75])
    for d, a, ch, n in sorted(polys, key=lambda t: t[0]):
        sh = 0.55 + 0.45 * abs(float(n @ L / np.linalg.norm(L)))
        c = tuple(int(v * sh) for v in COL.get(ch, COL[4])) + (255,)
        dr.polygon([(float(x) * SS, float(y) * SS) for x, y in a], fill=c)
    return img.resize((W, H), Image.BOX)


rows, ious = [], {}
for k in views:
    meta = json.loads((src / f"f{k:02d}.json").read_text())
    sp = Image.open(src / f"c{k:02d}.png").convert("RGBA")
    x0, y0 = meta["x"] - 30, meta["y"] - 6
    W, H = sp.width + 60, sp.height + 12
    if RENDER:  # Blender render with the exact MECHLAB camera (mechlab_render.py), supersampled
        full = Image.open(RENDER / f"m{k:02d}.png").convert("RGBA").resize((320, 200), Image.BOX)
    else:
        full = render(k, 320, 200)
    md = full.crop((x0, y0, x0 + W, y0 + H))
    sa = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sa.alpha_composite(sp, (30, 6))
    if ZOOM:  # region close-up: absolute MECHLAB rows [r0, r1), columns = union bbox of that band + 3 px
        r0, r1 = ZOOM[0] - y0, ZOOM[1] - y0
        band = (np.asarray(sa)[r0:r1, :, 3] > 40) | (np.asarray(md)[r0:r1, :, 3] > 127)
        cs = np.nonzero(band.any(0))[0]
        c0, c1 = (max(int(cs.min()) - 3, 0), min(int(cs.max()) + 4, W)) if len(cs) else (0, W)
        if len(ZOOM) > 2:  # optional absolute column window (left/right leg, etc.)
            c0, c1 = max(c0, ZOOM[2] - x0), min(c1, ZOOM[3] - x0)
        sa, md = sa.crop((c0, r0, c1, r1)), md.crop((c0, r0, c1, r1))
        W, H = sa.size
    ms = np.asarray(sa)[:, :, 3] > 40
    mm = np.asarray(md)[:, :, 3] > 127
    iou = (ms & mm).sum() / max((ms | mm).sum(), 1)
    ious[k] = round(float(iou), 3)
    bg = Image.new("RGBA", (W, H), (40, 40, 46, 255))
    a = bg.copy(); a.alpha_composite(sa)
    b = bg.copy(); b.alpha_composite(md)
    o = b.copy(); s2 = sa.copy(); s2.putalpha(Image.fromarray((np.asarray(sa)[:, :, 3] * 0.55).astype(np.uint8)))
    o.alpha_composite(s2)
    dif = np.zeros((H, W, 3), np.uint8); dif[:] = (30, 30, 34)
    dif[ms & mm] = (230, 210, 40); dif[ms & ~mm] = (220, 40, 40); dif[mm & ~ms] = (40, 200, 60)
    t = Image.new("RGB", (W * 4 + 12, H + 10), (20, 20, 24))
    for i, im in enumerate((a, b, o, Image.fromarray(dif))):
        t.paste(im.convert("RGB"), (i * (W + 4), 10))
    ImageDraw.Draw(t).text((2, 0), f"f{k:02d} {k * 18}deg IoU {iou:.3f}", fill=(255, 255, 0))
    rows.append(t)
# two columns of views
cols = 2 if len(rows) > 4 else 1
per = math.ceil(len(rows) / cols)
cw = max(r.width for r in rows)
colh = [sum(r.height for r in rows[c * per:(c + 1) * per]) for c in range(cols)]
sheet = Image.new("RGB", (cw * cols + 6 * (cols - 1), max(colh)), (10, 10, 12))
for c in range(cols):
    y = 0
    for r in rows[c * per:(c + 1) * per]:
        sheet.paste(r, (c * (cw + 6), y)); y += r.height
sheet = sheet.resize((sheet.width * S, sheet.height * S), Image.NEAREST)
if sheet.width > 1600:
    sheet = sheet.resize((1600, round(sheet.height * 1600 / sheet.width)), Image.LANCZOS)
sheet.save(out)
print("IOU", json.dumps(ious), "mean", round(sum(ious.values()) / len(ious), 3))
