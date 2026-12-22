"""Side-by-side: original sprite (shaded + channels) next to the 8x Blender render, per reference pose.

    uv run -q --no-project --with pillow python tools/blender/sbs.py <har> <out.png>   (local only: contains originals)
"""
import glob
import json
import re
import sys

from PIL import Image

har, out = sys.argv[1], sys.argv[2]
hid = json.load(open(f"tools/blender/hars/{har}.json"))["id"]
cols = []
for r in sorted(glob.glob(f"build/{har}/{har}_*_m*_f*.png")):
    mf = re.search(r"(m\d+_f\d+)", r).group(1)
    ims = [Image.open(f"reference/local/hars/{hid}/{k}/{mf}.png").convert("RGBA") for k in ("frames", "channels")]
    ims = [i.resize((i.width * 4, i.height * 4), Image.NEAREST) for i in ims]
    rr = Image.open(r).convert("RGBA")
    rr = rr.resize((rr.width // 2, rr.height // 2), Image.LANCZOS)
    cols.append(ims + [rr])
W = sum(sum(i.width for i in c) for c in cols)
H = max(i.height for c in cols for i in c)
o = Image.new("RGB", (W, H), (50, 55, 65))
x = 0
for c in cols:
    for i in c:
        o.paste(i, (x, 0), i)
        x += i.width
o.save(out)
