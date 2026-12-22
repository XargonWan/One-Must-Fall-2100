"""Side-by-side review sheet: original sprite frame (shaded) above the 3D render of the same pose.

    uv run -q --no-project --with pillow python tools/comparison/side_by_side.py <har> <out.png>

Reads build/<har>/<har>_<tag>_m<MM>_f<FF>.png renders (from build_and_compare.sh) and the matching
reference/local/hars/<id>/frames/ sprites. Output contains original art: keep it in build/, never commit.
"""
import json
import re
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
har, out = sys.argv[1], sys.argv[2]
hid = json.loads((ROOT / f"tools/blender/hars/{har}.json").read_text())["id"]
cols = []
for r in sorted((ROOT / f"build/{har}").glob(f"{har}_*_m*_f*.png")):
    m = re.search(r"_(m\d+_f\d+)\.png$", r.name)
    spr = ROOT / f"reference/local/hars/{hid}/frames/{m.group(1)}.png"
    if not spr.exists():
        spr = ROOT / f"reference/local/hars/{hid}/channels/{m.group(1)}.png"
    a = Image.open(spr).convert("RGBA")
    a = a.resize((a.width * 8, a.height * 8), Image.NEAREST)
    b = Image.open(r).convert("RGBA")
    cols.append((a, b))
S = 0.5
W = int(sum(max(a.width, b.width) * S + 10 for a, b in cols))
H = int(max(a.height + b.height for a, b in cols) * S + 10)
sheet = Image.new("RGB", (W, H), (40, 60, 90))
x = 0
for a, b in cols:
    a = a.resize((int(a.width * S), int(a.height * S)), Image.NEAREST)
    b = b.resize((int(b.width * S), int(b.height * S)), Image.LANCZOS)
    sheet.paste(a, (x, 0), a)
    sheet.paste(b, (x, a.height + 10), b)
    x += max(a.width, b.width) + 10
sheet.save(out)
print(out, sheet.size)
