"""Draw art_source/portraits/_guide.png: the portrait standard as a drawing overlay
(docs/design/PORTRAIT_STANDARD.md). Values come from build_pilot_portraits.py.

    uv run -q --no-project --with pillow python tools/conversion/make_portrait_guide.py
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).parent))
import build_pilot_portraits as b  # noqa: E402

N = b.STD
img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
top, eye, chin = b.HEAD_TOP * N, b.EYE_Y * N, b.HEAD_BOTTOM * N
hh = chin - top
# head ellipse guide (width ~0.8 x head height), centre line, eye line, top/chin lines
d.ellipse((N / 2 - 0.4 * hh, top, N / 2 + 0.4 * hh, chin), outline=(0, 255, 140, 200), width=4)
d.line((N / 2, 0, N / 2, N), fill=(0, 200, 255, 160), width=3)
for y, c, t in ((top, (255, 60, 60, 220), "TOP OF HAIR"), (eye, (255, 230, 0, 220), "EYE LINE 40%"),
                (chin, (255, 60, 60, 220), "CHIN")):
    d.line((0, y, N, y), fill=c, width=4)
    d.text((12, y + 6), t, fill=c)
# shoulders reach the bottom edge
d.line((N / 2 - 0.9 * hh, N - 2, N / 2 + 0.9 * hh, N - 2), fill=(0, 255, 140, 200), width=6)
d.text((12, N - 30), "SHOULDERS TO THE BOTTOM EDGE - FACE 3/4 TOWARDS THE RIGHT - TRANSPARENT BG", fill=(0, 255, 140, 220))
# crop kinds, as derived by std_crop (thin boxes)
for kind, (w, h, _) in b.TARGETS.items():
    f, m = b.KIND_BOX[kind]
    ch = b.HEAD_H * N / f
    cw = ch * w / h
    y0 = top - m * ch
    d.rectangle((N / 2 - cw / 2, y0, N / 2 + cw / 2, y0 + ch), outline=(160, 160, 255, 110), width=2)
    d.text((N / 2 - cw / 2 + 6, y0 + 4), kind, fill=(160, 160, 255, 200))
img.save(b.SRC / "_guide.png", optimize=True)
print("wrote", b.SRC / "_guide.png")
