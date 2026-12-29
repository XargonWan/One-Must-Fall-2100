"""Convert the five owner scenes and the two guests missing from the VS roster.
Pass an alternate art_source directory as argv[1] for a linked worktree.
"""
import sys
from pathlib import Path
from PIL import Image
import build_pilot_portraits as portraits
from build_story import ROOT, convert_image


def main():
    src = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "art_source"
    for i in range(1, 6):
        convert_image(src / f"campaign/story/N{i:02}.png", ROOT / f"assets/ui/story/N{i:02}.webp")
    for name in ("Plug McEllis", "Lynn_neutral"):
        raw = Image.open(src / f"portraits/{name}.png").convert("RGBA")
        img = portraits.remove_solid_background(raw)
        slug = portraits.slug(name)
        w, h, _ = portraits.TARGETS["vs"]
        crop = portraits.std_crop(portraits.normalize(img), w, h, "vs", slug,
                                  portraits.backdrop_colour(raw), None, portraits.source_right(img))
        crop.save(portraits.DST / f"{slug}_vs.png", optimize=True)


if __name__ == "__main__":
    main()
