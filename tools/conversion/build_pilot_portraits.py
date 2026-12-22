"""Resize the owner-made pilot portraits (art_source/portraits, project-licensed)
into runtime copies at assets/pilots/portraits/<id>.png.

    uv run -q --no-project --with pillow python tools/conversion/build_pilot_portraits.py
"""
import re
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art_source/portraits"
DST = ROOT / "assets/pilots/portraits"
SIZE = 256


def slug(name: str) -> str:
    return re.sub(r"[^a-z0-9]+", "_", name.lower()).strip("_")


def main() -> None:
    DST.mkdir(parents=True, exist_ok=True)
    for f in sorted(SRC.glob("*.png")):
        img = Image.open(f).convert("RGBA")
        img.thumbnail((SIZE, SIZE), Image.Resampling.LANCZOS)
        img.save(DST / f"{slug(f.stem)}.png", optimize=True)
        print(f.name, "->", slug(f.stem))


if __name__ == "__main__":
    main()
