"""Dump every sprite of a .BK to PNG: <out>/<BKNAME>/a<anim>_<frame>.png (palette 0, index 0 transparent).

  python3 tools/dev/bk_dump_frames.py END.BK [END1.BK ...] [--out DIR] [--pal N]
Also writes background.png. Uses tools/extraction/omf_formats.py (needs pillow).
"""
import argparse, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "extraction"))
from omf_formats import read_bk, decode_sprite  # noqa: E402
from PIL import Image  # noqa: E402

SRC = Path("/home/xargon/gits/omf-cp-cockpit/assets/original/unlicensed")
ap = argparse.ArgumentParser()
ap.add_argument("files", nargs="+")
ap.add_argument("--out", default=str(Path(__file__).resolve().parents[2] / "reference/local/ending"))
ap.add_argument("--pal", type=int, default=0)
a = ap.parse_args()
for f in a.files:
    p = Path(f) if Path(f).exists() else SRC / f
    bk = read_bk(p.read_bytes())
    pal = bk.palettes[min(a.pal, len(bk.palettes) - 1)]
    d = Path(a.out) / p.stem
    d.mkdir(parents=True, exist_ok=True)
    bg = Image.frombytes("P", (bk.width, bk.height), bk.background)
    bg.putpalette([c for rgb in pal for c in rgb])
    bg.convert("RGB").save(d / "background.png")
    n = 0
    for aid, an in sorted(bk.anims.items()):
        for i, s in enumerate(an.animation.sprites):
            if s.data and s.w and s.h:
                Image.frombytes("RGBA", (s.w, s.h), decode_sprite(s, pal)).save(d / f"a{aid}_{i}.png")
                n += 1
    print(p.name, "anims", len(bk.anims), "palettes", len(bk.palettes), "sprites", n)
