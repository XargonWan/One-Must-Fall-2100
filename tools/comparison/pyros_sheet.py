"""Pyros v3 sheet: ORIGINAL sprite | HD remaster | in-game 3D | 50% blend (sprite over 3D), ground-aligned.

    uv run -q --no-project --with pillow --with numpy python tools/comparison/pyros_sheet.py <render_dir> <out.png> m:f,m:f,...
render_dir = pose_ground.gd --dump output (110x120 sprite px crop at 4x, ground point at row 100). Local only (original art).
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
rd, out, spec = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
anim = json.load(open(ROOT / "reference/local/hars/3/animations.json"))["moves"]
S, W, H = 4, 110, 120
rows = []
for item in spec.split(","):
    m, f = item.split(":")
    fr = anim[m]["frames"][int(f)]
    tile = []
    ground = (W // 2 * S, 100 * S)
    for kind in ("sprite", "hd", "r3d"):
        c = Image.new("RGBA", (W * S, H * S), (30, 30, 36, 255))
        if kind == "r3d":
            p = rd / f"m{m}_f{f}.png"
            if p.exists():
                c.alpha_composite(Image.open(p).convert("RGBA"))
        else:
            p = ROOT / ("reference/local/hars/3/channels/m%02d_f%02d.png" % (int(m), int(f))) if kind == "sprite" else \
                ROOT / ("reference/local/hd/pyros/fight/m%02d_f%02d.png" % (int(m), int(f)))
            if p.exists():
                im = Image.open(p).convert("RGBA")
                if kind == "sprite":
                    im = im.resize((im.width * S, im.height * S), Image.NEAREST)
                c.alpha_composite(im, (ground[0] + fr["x"] * S, ground[1] + fr["y"] * S))
        tile.append(c)
    a, b = tile[0], tile[2]
    bl = Image.blend(a, b, 0.5)
    tile.append(bl)
    row = Image.new("RGBA", (W * S * 4, H * S))
    for i, t in enumerate(tile):
        row.paste(t, (i * W * S, 0))
    d = ImageDraw.Draw(row)
    for i in range(4):
        d.line([(i * W * S, 100 * S), ((i + 1) * W * S, 100 * S)], fill=(0, 255, 0, 255), width=1)
    d.text((4, 4), f"m{m} f{f}", fill=(255, 255, 255, 255))
    rows.append(row)
sheet = Image.new("RGBA", (rows[0].width, sum(r.height for r in rows)))
y = 0
for r in rows:
    sheet.paste(r, (0, y)); y += r.height
if "--full" not in sys.argv:
    sheet = sheet.resize((sheet.width // 2, sheet.height // 2), Image.LANCZOS)
sheet.convert("RGB").save(out)
