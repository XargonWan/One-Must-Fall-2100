"""Large side-by-side of MECHLAB colour frames vs turntable renders, for clean hand-authored models.

    uv run -q --no-project --with pillow python tools/comparison/clean_sheet.py <har> <render_dir> <out.png> [frames=0,3,5,10] [scale=4]

Per frame: sprite (colour) | model render | blend overlay (50/50) | silhouette diff (yellow both, red sprite
only, green model only). Scaled like turntable_compare (bbox height, bottom-centre). Contains originals: keep local.
"""
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

har, rdir, out = sys.argv[1], Path(sys.argv[2]), sys.argv[3]
frames = [int(v) for v in (sys.argv[4] if len(sys.argv) > 4 else "0,3,5,10").split(",")]
S = int(sys.argv[5]) if len(sys.argv) > 5 else 4
src = Path(f"reference/local/turntable/{har}")


def crop(im):
    a = im.split()[-1].point(lambda v: 255 if v > 40 else 0)
    bb = a.getbbox()
    return im.crop(bb)


tiles = []
for k in frames:
    sp = crop(Image.open(src / f"c{k:02d}.png").convert("RGBA"))
    rr = crop(Image.open(rdir / f"t{k:02d}.png").convert("RGBA"))
    rw = max(1, round(rr.width * sp.height / rr.height))
    rr = rr.resize((rw, sp.height), Image.LANCZOS)
    W, H = max(sp.width, rw), sp.height
    bg = (40, 40, 46, 255)
    a, b = Image.new("RGBA", (W, H), bg), Image.new("RGBA", (W, H), bg)
    a.alpha_composite(sp, ((W - sp.width) // 2, 0))
    b.alpha_composite(rr, ((W - rw) // 2, 0))
    ma, mb = Image.new("L", (W, H)), Image.new("L", (W, H))
    ma.paste(sp.split()[-1].point(lambda v: 255 if v > 40 else 0), ((W - sp.width) // 2, 0))
    mb.paste(rr.split()[-1].point(lambda v: 255 if v > 40 else 0), ((W - rw) // 2, 0))
    diff = Image.merge("RGB", (ImageChops.lighter(ma, mb).point(lambda v: 220 if v else 0),
                               ma.point(lambda v: 200 if v else 0), Image.new("L", (W, H))))
    diff.paste((40, 200, 60), mask=ImageChops.subtract(mb, ma))
    t = Image.new("RGB", (W * 4 + 12, H + 12), (20, 20, 24))
    for i, im in enumerate((a, b, Image.blend(a, b, 0.5), diff.convert("RGBA"))):
        t.paste(im.convert("RGB"), (i * (W + 4), 12))
    ImageDraw.Draw(t).text((2, 0), f"f{k:02d} {k * 18} deg", fill=(255, 255, 0))
    tiles.append(t.resize((t.width * S, t.height * S), Image.NEAREST))
sheet = Image.new("RGB", (max(t.width for t in tiles), sum(t.height for t in tiles)), (10, 10, 12))
y = 0
for t in tiles:
    sheet.paste(t, (0, y))
    y += t.height
sheet.save(out)
print("sheet", out, sheet.size)
