"""Audit sheet: sprite | 3D | 50% blend per frame, tiles in rows with ids drawn on them.

    uv run -q --no-project --with numpy --with pillow python tools/comparison/audit_sheet.py <har_id> <render_dir> <out.png> m:f,m:f,... [cols]

Renders come from render_pose3d_batch.py (p3d_m<M>_f<F>.png). Prints per-frame IoU. Contains original sprites: keep local.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

hid, rd, out, picks = sys.argv[1:5]
cols = int(sys.argv[5]) if len(sys.argv) > 5 else 2
chd = Path(f"reference/local/hars/{hid}/channels")
import os
S = int(os.environ.get("SCALE", 3))
tiles = []
for p in picks.split(","):
    m, f = (int(v) for v in p.split(":"))
    sp = Image.open(chd / f"m{m:02d}_f{f:02d}.png").convert("RGBA")
    w, h = sp.size
    md = Image.open(Path(rd) / f"p3d_m{m}_f{f}.png").convert("RGBA").resize((w, h), Image.BOX)
    a, b = np.asarray(sp)[:, :, 3] > 40, np.asarray(md)[:, :, 3] > 127
    iou = float((a & b).sum() / max((a | b).sum(), 1))
    bg = Image.new("RGBA", (w, h), (40, 40, 48, 255))
    spb, mdb = Image.alpha_composite(bg, sp), Image.alpha_composite(bg, md)
    ims = [spb, mdb, Image.blend(mdb, spb, 0.5)]
    ims = [i.resize((w * S, h * S), Image.NEAREST) for i in ims]
    t = Image.new("RGB", (3 * w * S + 20, h * S + 14), (20, 20, 20))
    for i, im in enumerate(ims):
        t.paste(im.convert("RGB"), (i * (w * S + 10), 14))
    ImageDraw.Draw(t).text((2, 1), f"m{m} f{f} iou {iou:.2f}  sprite | 3D | blend", fill=(255, 255, 0))
    tiles.append(t)
    print(p, "iou %.3f" % iou)
cw = max(t.width for t in tiles)
rh = [max(t.height for t in tiles[i:i + cols]) for i in range(0, len(tiles), cols)]
sheet = Image.new("RGB", (cols * (cw + 6), sum(rh)), (20, 20, 20))
y = 0
for r, i in enumerate(range(0, len(tiles), cols)):
    for c, t in enumerate(tiles[i:i + cols]):
        sheet.paste(t, (c * (cw + 6), y))
    y += rh[r]
sheet.save(out)
print("wrote", out, sheet.size)
