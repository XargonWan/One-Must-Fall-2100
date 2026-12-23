"""Build runtime OMF:2100 Tournament art from the owner-made sources (project-licensed).

    uv run -q --no-project --with pillow python tools/conversion/build_tournament_art.py

  art_source/Tournaments/<Name>.png      -> assets/tournament/logos/<id>.png (wide banners, 1200 px wide)
  art_source/new_plug_lynn/Lynn_<m>.png  -> assets/tournament/lynn/lynn_<m>.png (black backdrop made
                                            transparent like the pilot portraits, 640x640)
Ids come from data/tournaments/omf2100_tournaments.json ("logo_source"). Godot imports them as
lossy WebP (compress/mode=1) to keep the AppImage under 50 MB.
"""
import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/conversion"))
from build_pilot_portraits import remove_solid_background  # noqa: E402

LOGO_W = 1200
LYNN_SIZE = 640


def main() -> None:
    data = json.loads((ROOT / "data/tournaments/omf2100_tournaments.json").read_text())
    logos = ROOT / "assets/tournament/logos"
    logos.mkdir(parents=True, exist_ok=True)
    for t in data["tournaments"]:
        src = t.get("logo_source")
        if not src:
            continue
        img = Image.open(ROOT / src).convert("RGB")
        img = img.resize((LOGO_W, round(img.height * LOGO_W / img.width)), Image.Resampling.LANCZOS)
        img.save(logos / f"{t['id']}.png", optimize=True)
        print(src, "->", t["id"])
    lynn = ROOT / "assets/tournament/lynn"
    lynn.mkdir(parents=True, exist_ok=True)
    for mood in ("happy", "neutral", "unimpressed"):
        img = remove_solid_background(Image.open(ROOT / f"art_source/new_plug_lynn/Lynn_{mood}.png").convert("RGBA"))
        img.resize((LYNN_SIZE, LYNN_SIZE), Image.Resampling.LANCZOS).save(lynn / f"lynn_{mood}.png", optimize=True)
        print("lynn", mood)


if __name__ == "__main__":
    main()
