"""Contact sheet of chosen sprite frames, upscaled, for visual reference (local only).

    uv run -q --no-project --with pillow python tools/comparison/contact.py <har_id> <out.png> m11_f00 m42_f02 ...
"""
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
har, out, names = sys.argv[1], sys.argv[2], sys.argv[3:]
ims = [Image.open(ROOT / f"reference/local/hars/{har}/channels/{n}.png").convert("RGBA") for n in names]
S = 5
W = sum(i.width * S + 10 for i in ims)
H = max(i.height for i in ims) * S
sheet = Image.new("RGB", (W, H), (40, 60, 90))
x = 0
for i in ims:
    big = i.resize((i.width * S, i.height * S), Image.NEAREST)
    sheet.paste(big, (x, H - big.height), big)
    x += big.width + 10
sheet.save(out)
