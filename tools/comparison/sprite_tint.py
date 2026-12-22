"""Tinted review copy of an original HAR sprite frame: shading from the extracted (grey) frame,
hue from the palette channel map (P/S/T player colours, '#' fixed metal).

    uv run -q --no-project --with pillow python tools/comparison/sprite_tint.py <har_id> <mMM_fFF> <out.png> [scale]

Output contains original art: keep it in build/, never commit.
"""
import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
TINT = {"P": (1.0, 0.25, 0.2), "S": (0.95, 0.9, 0.75), "T": (0.3, 0.45, 0.85), "#": (0.8, 0.8, 0.8)}


def tinted(hid: int, mf: str) -> Image.Image:
    base = ROOT / f"reference/local/hars/{hid}"
    ch = json.loads((base / f"channels/{mf}.json").read_text())
    fr = base / f"frames/{mf}.png"
    grey = Image.open(fr).convert("RGBA") if fr.exists() else None
    img = Image.new("RGBA", (ch["w"], ch["h"]), (0, 0, 0, 0))
    px = img.load()
    for y, row in enumerate(ch["rows"]):
        for x, c in enumerate(row):
            if c == ".":
                continue
            lum = 170
            if grey is not None and x < grey.width and y < grey.height:
                r, g, b, a = grey.getpixel((x, y))
                lum = (r + g + b) // 3 if a else 170
            t = TINT[c]
            k = min(1.0, lum / 200)
            px[x, y] = (int(255 * t[0] * k), int(255 * t[1] * k), int(255 * t[2] * k), 255)
    return img


if __name__ == "__main__":
    hid, mf, out = int(sys.argv[1]), sys.argv[2], sys.argv[3]
    s = int(sys.argv[4]) if len(sys.argv) > 4 else 8
    im = tinted(hid, mf)
    im.resize((im.width * s, im.height * s), Image.NEAREST).save(out)
    print(out)
