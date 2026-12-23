"""Fight-frame overlay sheet for one move: sprite | yawed model | 55% sprite over model | diff, every frame.

    uv run -q --no-project --with numpy --with pillow python tools/comparison/anim_sheet.py <har> <har_id> <move> <render_dir> <out.png> [frames=all]

Renders come from render_pose3d_batch.py (8 px per sprite px on the sprite box, same scale as the sprite).
Diff: yellow both, red sprite only, green model only. Prints per-frame IoU. Contains originals: keep local.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

har, hid, move, rdir, out = sys.argv[1:6]
chd = Path(f"reference/local/hars/{hid}/channels")
frames = sorted(int(p.stem.split("_f")[1]) for p in chd.glob(f"m{int(move):02d}_f*.png"))
if len(sys.argv) > 6 and sys.argv[6] != "all":
    frames = [int(v) for v in sys.argv[6].split(",")]
S = 3
tiles, ious = [], []
for f in frames:
    rp = Path(rdir) / f"p3d_m{int(move)}_f{f}.png"
    if not rp.exists():
        continue
    sp = Image.open(chd / f"m{int(move):02d}_f{f:02d}.png").convert("RGBA")
    w, h = sp.size
    md = Image.open(rp).convert("RGBA").resize((w, h), Image.BOX)
    ms, mm = np.asarray(sp)[:, :, 3] > 40, np.asarray(md)[:, :, 3] > 127
    iou = float((ms & mm).sum() / max((ms | mm).sum(), 1))
    ious.append((f, iou))
    bg = Image.new("RGBA", (w, h), (36, 36, 42, 255))
    a = bg.copy(); a.alpha_composite(sp)
    b = bg.copy(); b.alpha_composite(md)
    o = b.copy(); s2 = sp.copy(); s2.putalpha(s2.getchannel("A").point(lambda v: v * 55 // 100)); o.alpha_composite(s2)
    d = np.zeros((h, w, 3), np.uint8); d[:] = (28, 28, 32)
    d[ms & mm] = (230, 210, 40); d[ms & ~mm] = (220, 40, 40); d[mm & ~ms] = (40, 200, 60)
    t = Image.new("RGB", (4 * w + 12, h + 10), (16, 16, 20))
    for i, im in enumerate((a, b, o, Image.fromarray(d))):
        t.paste(im.convert("RGB"), (i * (w + 4), 10))
    ImageDraw.Draw(t).text((1, 0), f"m{move} f{f} {iou:.2f}", fill=(255, 255, 0))
    tiles.append(t.resize((t.width * S, t.height * S), Image.NEAREST))
cols = 1 if len(tiles) <= 3 else 2
per = -(-len(tiles) // cols)
cw = max(t.width for t in tiles)
H = max(sum(t.height for t in tiles[c * per:(c + 1) * per]) for c in range(cols))
sheet = Image.new("RGB", (cw * cols + 8 * (cols - 1), H), (8, 8, 10))
for c in range(cols):
    y = 0
    for t in tiles[c * per:(c + 1) * per]:
        sheet.paste(t, (c * (cw + 8), y)); y += t.height
if sheet.width > 1600 or sheet.height > 2400:
    k = min(1600 / sheet.width, 2400 / sheet.height)
    sheet = sheet.resize((int(sheet.width * k), int(sheet.height * k)), Image.LANCZOS)
sheet.save(out)
print("IOU", move, " ".join(f"f{f}:{v:.2f}" for f, v in ious), "mean", round(sum(v for _f, v in ious) / max(len(ious), 1), 3))
