"""Before/after limb sheet: sprite | old 3D | new 3D | blend(sprite over new), one row per frame.

    uv run -q --no-project --with numpy --with pillow python tools/comparison/limb_sheet.py <har_id> <old_dir> <new_dir> <out.png> m:f,m:f,...

Renders come from render_pose3d_batch.py. Prints per-frame IoU (old, new). Contains original sprites: keep local.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

hid, od, nd, out, picks = sys.argv[1:6]
chd = Path(f"reference/local/hars/{hid}/channels")
S = int(__import__("os").environ.get("LS_SCALE","3"))
rows = []
for p in picks.split(","):
    m, f = (int(v) for v in p.split(":"))
    sp = Image.open(chd / f"m{m:02d}_f{f:02d}.png").convert("RGBA")
    w, h = sp.size
    tiles, ious = [], []
    for d in (od, nd):
        md = Image.open(Path(d) / f"p3d_m{m}_f{f}.png").convert("RGBA").resize((w, h), Image.BOX)
        a, b = np.asarray(sp)[:, :, 3] > 40, np.asarray(md)[:, :, 3] > 127
        ious.append(float((a & b).sum() / max((a | b).sum(), 1)))
        tiles.append(md)
    bg = Image.new("RGBA", (w, h), (40, 40, 48, 255))
    bl = Image.alpha_composite(bg, tiles[1])
    bl = Image.blend(bl, Image.alpha_composite(bg, sp), 0.5)
    ims = [Image.alpha_composite(bg, sp), Image.alpha_composite(bg, tiles[0]), Image.alpha_composite(bg, tiles[1]), bl]
    ims = [i.resize((w * S, h * S), Image.NEAREST) for i in ims]
    row = Image.new("RGB", (4 * w * S + 50, h * S + 14), (20, 20, 20))
    for i, im in enumerate(ims):
        row.paste(im.convert("RGB"), (i * (w * S + 10), 14))
    ImageDraw.Draw(row).text((2, 1), f"m{m} f{f}  sprite | old {ious[0]:.2f} | new {ious[1]:.2f} | blend(new)", fill=(255, 255, 0))
    rows.append(row)
    print(p, "iou old %.3f new %.3f" % tuple(ious))
W = max(r.width for r in rows)
sheet = Image.new("RGB", (W, sum(r.height for r in rows)), (20, 20, 20))
y = 0
for r in rows:
    sheet.paste(r, (0, y))
    y += r.height
sheet.save(out)
print("wrote", out, sheet.size)
