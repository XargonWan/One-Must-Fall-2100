#!/usr/bin/env python3
"""Helpers of tools/dev/regen_showcase.sh (run with: uv run -q --no-project --with pillow python ...).

  showcase_img.py check FILE            exit 0 if the image is a real frame, 3 if blank/uniform
  showcase_img.py stamp FILE            draw the 'WORK IN PROGRESS - NOT FINAL' corner banner (in place)
  showcase_img.py manifest DIR SHA DATE write DIR/manifest.json from the NN_name.png files
  showcase_img.py gallery README DIR    rewrite the block between the showcase markers in README
"""
import json
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

BANNER = "WORK IN PROGRESS - NOT FINAL"
START, END = "<!-- showcase:start -->", "<!-- showcase:end -->"
NOTE = "Work in progress: screenshots are not final and may differ from the game."

CAPTIONS = {
    "01_main_menu": "Main menu: the Jaguar in Crystal's colours",
    "02_har_select": "HAR select (Crystal, Jaguar)",
    "03_vs_screen": "VS screen with pilot quotes",
    "04_fight": "A fight: Jaguar in Crystal's colours",
    "05_tournament": "Tournament select",
    "06_sim_hub": "SIM / mechlab hub",
    "07_hangar_paint": "Hangar tuning and paint job",
    "08_newsroom": "WRDE newsroom",
    "09_plug_report": "Plug report with Dr. Lynn Yarr",
    "10_training": "Training mode",
    "11_pause_movelist": "Pause menu with the move list",
    "12_story": "The story so far",
    "13_configuration": "Configuration",
    "14_touch_fight": "Fight with on-screen touch controls",
    "15_codex": "Codex: every robot in 3D with story and description",
}


def is_blank(img: Image.Image, min_colors: int = 12, min_std: float = 4.0) -> bool:
    """True for a uniform / near-uniform frame (grey clear colour, black, a failed render)."""
    small = img.convert("RGB").resize((96, 54))
    colors = small.getcolors(maxcolors=96 * 54) or []
    if len(colors) < min_colors:
        return True
    px = [small.getpixel((x, y)) for y in range(54) for x in range(96)]
    n = len(px)
    std = 0.0
    for ch in range(3):
        vals = [p[ch] for p in px]
        mean = sum(vals) / n
        std += (sum((v - mean) ** 2 for v in vals) / n) ** 0.5
    return std / 3 < min_std


def stamp(img: Image.Image, text: str = BANNER) -> Image.Image:
    """Discreet banner in the bottom-right corner (semi-transparent bar, small text)."""
    base = img.convert("RGBA")
    w, h = base.size
    size = max(12, h // 54)
    try:
        font = ImageFont.truetype("DejaVuSans-Bold.ttf", size)
    except OSError:
        font = ImageFont.load_default(size)
    layer = Image.new("RGBA", base.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    l, t, r, b = d.textbbox((0, 0), text, font=font)
    tw, th, pad = r - l, b - t, size // 2
    x1, y1 = w - tw - 2 * pad, h - th - 2 * pad
    d.rectangle([x1, y1, w, h], fill=(0, 0, 0, 150))
    d.text((x1 + pad - l, y1 + pad - t), text, font=font, fill=(255, 205, 60, 235))
    return Image.alpha_composite(base, layer).convert("RGB")


def build_manifest(dirp: Path, sha: str, date: str) -> dict:
    return {"commit": sha, "generated": date, "not_final": True, "note": NOTE,
            "images": sorted(p.name for p in dirp.glob("[0-9][0-9]_*.png"))}


def gallery_block(dirp: Path, readme_dir: Path) -> str:
    import os
    rel = os.path.relpath(dirp, readme_dir).replace(os.sep, "/")
    rows = ["| | |", "|---|---|"]
    cells = []
    for p in sorted(dirp.glob("[0-9][0-9]_*.png")):
        cap = CAPTIONS.get(p.stem, p.stem[3:].replace("_", " "))
        cells.append(f'<a href="{rel}/{p.name}"><img src="{rel}/{p.name}" width="480" alt="{cap}"></a><br>{cap}')
    for i in range(0, len(cells), 2):
        pair = cells[i:i + 2] + [""] * (2 - len(cells[i:i + 2]))
        rows.append("| " + " | ".join(pair) + " |")
    return "\n".join([START, "", *rows, "", f"**{NOTE}**", "", END])


def update_readme(readme: Path, block: str) -> None:
    text = readme.read_text(encoding="utf-8")
    if START in text and END in text:
        text = re.sub(re.escape(START) + r".*?" + re.escape(END), lambda _m: block, text, flags=re.S)
    else:  # first run: after the intro (first paragraph + the IMPORTANT note + status), before technical sections
        sec = "## Screenshots\n\n" + block + "\n\n"
        m = re.search(r"^## ", text, flags=re.M)
        text = text[:m.start()] + sec + text[m.start():] if m else text + "\n" + sec
    readme.write_text(text, encoding="utf-8")


def main(argv: list) -> int:
    cmd = argv[1]
    if cmd == "check":
        return 3 if is_blank(Image.open(argv[2])) else 0
    if cmd == "stamp":
        stamp(Image.open(argv[2])).save(argv[2], optimize=True)
        return 0
    if cmd == "manifest":
        d = Path(argv[2])
        (d / "manifest.json").write_text(json.dumps(build_manifest(d, argv[3], argv[4]), indent=2) + "\n")
        return 0
    if cmd == "gallery":
        readme, d = Path(argv[2]), Path(argv[3])
        update_readme(readme, gallery_block(d, readme.parent))
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
