"""VS.BK anim 5 front renders of all 11 HARs (repair-cage view, ~1.7x fight scale, arms lowered ~48 deg).

    python3 tools/extraction/extract_vs_front.py [har ...]      # default: all 11

Writes git-ignored reference/local/vs_front/<har>.png (VS.BK palette 0) and <har>.json
({"w","h","x","y","rows"}, same convention as extract_turntable.py: '.' empty, P/S/T colour ranges, '#' fixed)
plus index.json. Sprite index = har_id (anim 5 of VS.BK, see HarStage3D.set_repair_pose).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/extraction"))
sys.path.insert(0, str(ROOT / "tools/blender"))
from extract_local import RAW, write_png  # noqa: E402
from extract_hd_reference import HARS  # noqa: E402
from omf_formats import decode_sprite, read_bk  # noqa: E402
from sprite_ref import channel, indices  # noqa: E402

OUT = ROOT / "reference/local/vs_front"


def main(names: list[str]) -> None:
    bk = read_bk((RAW / "VS.BK").read_bytes())
    anim = bk.anims[5].animation
    pal = bk.palettes[0]
    OUT.mkdir(parents=True, exist_ok=True)
    meta = {}
    for name in names:
        hid = HARS.index(name)
        s = anim.sprites[hid]
        if not s.data or s.w > 320 or s.h > 200:
            print(name, "no sprite")
            continue
        write_png(OUT / f"{name}.png", s.w, s.h, decode_sprite(s, pal))
        rows = ["".join("." if v < 0 else channel(v) for v in r) for r in indices(s)]
        (OUT / f"{name}.json").write_text(json.dumps({"w": s.w, "h": s.h, "x": s.x, "y": s.y, "rows": rows}))
        meta[name] = {"har_id": hid, "w": s.w, "h": s.h, "x": s.x, "y": s.y}
        print(name, s.w, "x", s.h)
    (OUT / "index.json").write_text(json.dumps(meta, indent=1))


if __name__ == "__main__":
    main([a for a in sys.argv[1:] if not a.startswith("-")] or HARS)
