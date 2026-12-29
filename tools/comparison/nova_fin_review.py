"""Review image for the Nova fin/horn pass: sprite c00 | before | after (in-game idle tile) + fin numbers caption.

    python nova_fin_review.py before_strip.png after_strip.png before_nums.txt after_nums.txt out.png
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
bs, as_, bn, an, out = sys.argv[1:6]
spr = Image.open(ROOT / "reference/local/turntable/nova/c00.png").convert("RGBA")
bg = Image.new("RGBA", spr.size, (34, 34, 40, 255))
bg.alpha_composite(spr)
spr = bg.convert("RGB").resize((spr.width * 4, spr.height * 4), Image.NEAREST)
box = (30, 40, 450, 400)
tiles = [Image.open(p).convert("RGB").crop(box) for p in (bs, as_)]
tiles = [t.resize((t.width * 3 // 2 + 120, t.height * 3 // 2), Image.LANCZOS) for t in tiles]
H = max(spr.height, tiles[0].height)
W = spr.width + sum(t.width for t in tiles) + 20
img = Image.new("RGB", (W, H + 130), (20, 20, 24))
x = 0
for im in [spr] + tiles:
    img.paste(im, (x, 0))
    x += im.width + 10
d = ImageDraw.Draw(img)
lines = ["sprite (turntable c00, 4x)  |  BEFORE (in-game idle f0)  |  AFTER (thicker fins x +-1.1/1.6, wider horns)",
         "BEFORE: " + open(bn).read().strip().replace("\n", "   "),
         "AFTER : " + open(an).read().strip().replace("\n", "   ")]
for i, t in enumerate(lines):
    d.text((8, H + 8 + 38 * i), t, fill=(230, 230, 230))
img.save(out)
print(out, img.size)
