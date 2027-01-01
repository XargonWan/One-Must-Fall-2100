"""Nova body audit sheet: per pose [original sprite x4 | HD bay | HD turntable | our render], same row height.

    uv run -q --no-project --with pillow python tools/comparison/nova_body_sheet.py <render_dir> <out.png>
render_dir from render_pose3d_batch.py (p3d_m11_f0 ...). Local only (reads reference/local).
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

R = Path(__file__).resolve().parents[2]
POSES = [("idle m11f0", 11, 0, 0), ("punch m41f1", 41, 1, 3), ("kick m42f2", 42, 2, 5), ("jump m9f8", 9, 8, 10)]
H = 420
d, out = Path(sys.argv[1]), sys.argv[2]


def fit(im, bg=(30, 30, 38)):
    im = im.convert("RGBA")
    bb = im.getchannel("A").getbbox()
    if bb:
        im = im.crop(bb)
    w = max(1, im.width * H // im.height) if im.height else 1
    im = im.resize((w, H), Image.NEAREST if im.height < H else Image.LANCZOS)
    c = Image.new("RGB", (w + 6, H + 6), bg)
    c.paste(im, (3, 3), im)
    return c


rows = []
bay = Image.open(R / "reference/local/vs_front/nova.png")
for name, m, f, tv in POSES:
    sp = Image.open(R / f"reference/local/hars/10/frames/m{m:02d}_f{f:02d}.png")
    ours = Image.open(d / f"p3d_m{m}_f{f}.png")
    tt = Image.open(R / f"reference/local/hd/nova/turntable/f{tv:02d}.png")
    cells = [fit(sp), fit(bay), fit(tt), fit(ours)]
    rows.append((name, cells))
W = max(sum(c.width + 8 for c in cs) for _, cs in rows)
sheet = Image.new("RGB", (W, (H + 30) * len(rows)), (12, 12, 14))
dr = ImageDraw.Draw(sheet)
for i, (name, cs) in enumerate(rows):
    x = 0
    for lab, c in zip(("sprite", "HD bay (front T)", "HD turntable", "ours"), cs):
        sheet.paste(c, (x, i * (H + 30) + 22))
        dr.text((x + 4, i * (H + 30) + 6), f"{name} {lab}", fill=(255, 255, 0))
        x += c.width + 8
sheet.save(out)
print(out, sheet.size)
