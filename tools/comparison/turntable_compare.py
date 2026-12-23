"""Compare turntable renders with MECHLAB.BK turntable frames (silhouette IoU per frame + contact sheet).

    uv run -q --no-project --with pillow python tools/comparison/turntable_compare.py <har> <render_dir> <out.png> [--best-shift N]

Both silhouettes are cropped to their alpha bbox and scaled to the sprite's bbox height (bottom-centre
aligned; the MECHLAB scale differs from the fight scale). The sheet contains original frames: keep local.
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

har, rdir, out = sys.argv[1], Path(sys.argv[2]), sys.argv[3]
src = Path(f"reference/local/turntable/{har}")
frames = json.loads((src / "index.json").read_text())["frames"]


def crop(im):
    a = im.split()[-1].point(lambda v: 255 if v > 40 else 0)
    bb = a.getbbox()
    return im.crop(bb), a.crop(bb)


S = 3
SHIFT = int(sys.argv[sys.argv.index("--best-shift") + 1]) if "--best-shift" in sys.argv else 0
shifted = []
rows = []
ious = []
for f in frames:
    k = f["frame"]
    sp = Image.open(src / f"f{k:02d}.png").convert("RGBA")
    sp_c, sp_a = crop(sp)
    rp = rdir / f"t{k:02d}.png"
    if not rp.exists():
        continue
    rr_c, rr_a = crop(Image.open(rp).convert("RGBA"))
    sc = sp_a.height / rr_a.height
    rw = max(1, round(rr_a.width * sc))
    rr_c, rr_a = rr_c.resize((rw, sp_a.height), Image.LANCZOS), rr_a.resize((rw, sp_a.height), Image.NEAREST)
    W = max(sp_a.width, rw)
    ma, mb = Image.new("L", (W, sp_a.height)), Image.new("L", (W, sp_a.height))
    ma.paste(sp_a, ((W - sp_a.width) // 2, 0))
    mb.paste(rr_a, ((W - rw) // 2, 0))
    A, B = ma.load(), mb.load()
    inter = uni = 0
    ov = Image.new("RGB", (W, sp_a.height))
    O = ov.load()
    for y in range(sp_a.height):
        for x in range(W):
            a, b = A[x, y] > 0, B[x, y] > 0
            inter += a and b
            uni += a or b
            O[x, y] = (255, 220, 0) if a and b else (220, 40, 40) if a else (40, 200, 60) if b else (0, 0, 0)
    iou = inter / max(uni, 1)
    if SHIFT:  # optional: best horizontal shift (bbox centring is thrown off by thin protrusions)
        best = iou
        for dx in range(-SHIFT, SHIFT + 1):
            i2 = u2 = 0
            for y in range(sp_a.height):
                for x in range(W):
                    a, xb = A[x, y] > 0, x - dx
                    b = 0 <= xb < W and B[xb, y] > 0
                    i2 += a and b
                    u2 += a or b
            best = max(best, i2 / max(u2, 1))
        shifted.append(best)
    ious.append((k, iou))
    tile = Image.new("RGB", (W * 3 + 8, sp_a.height + 10), (25, 25, 30))
    tile.paste(sp_c, ((W - sp_a.width) // 2, 10), sp_c)
    tile.paste(rr_c, (W + 4 + (W - rw) // 2, 10), rr_c)
    tile.paste(ov, (2 * W + 8, 10))
    ImageDraw.Draw(tile).text((1, 0), f"f{k:02d} {iou:.2f}", fill=(255, 255, 0))
    rows.append(tile.resize((tile.width * S // 2, tile.height * S // 2), Image.NEAREST))
cols = 5
tw, th = max(t.width for t in rows), max(t.height for t in rows)
sheet = Image.new("RGB", (cols * tw, ((len(rows) + cols - 1) // cols) * th), (10, 10, 12))
for i, t in enumerate(rows):
    sheet.paste(t, ((i % cols) * tw, (i // cols) * th))
sheet.save(out)
print(" ".join(f"f{k:02d}:{v:.2f}" for k, v in ious))
print(f"turntable mean IoU {sum(v for _, v in ious) / len(ious):.3f}")
if shifted:
    print(f"turntable mean IoU (best shift +-{SHIFT} px) {sum(shifted) / len(shifted):.3f}")
