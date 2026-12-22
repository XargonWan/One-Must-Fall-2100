"""MECHLAB.BK HAR turntable frames (BK anim 15 + har_id, 360-degree rotation) as multi-view reference.

    python3 tools/extraction/extract_turntable.py <har_id> <har_name>

Writes git-ignored reference/local/turntable/<har>/f<NN>.png (BK palette) and f<NN>.json
({"w","h","x","y","rows"}: '.' empty, P/S/T player-colour ranges 0x00-0x2F, '#' fixed) plus index.json.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/extraction"))
sys.path.insert(0, str(ROOT / "tools/blender"))
from extract_local import RAW, write_png  # noqa: E402
from omf_formats import decode_sprite, read_bk  # noqa: E402
from sprite_ref import channel, indices  # noqa: E402


def main(har_id: int, name: str) -> None:
    bk = read_bk((RAW / "MECHLAB.BK").read_bytes())
    anim = bk.anims[15 + har_id].animation
    out = ROOT / f"reference/local/turntable/{name}"
    out.mkdir(parents=True, exist_ok=True)
    pal = bk.palettes[0]
    meta = []
    for k, s in enumerate(anim.sprites):
        if not s.data or s.w > 320 or s.h > 200:
            continue
        write_png(out / f"f{k:02d}.png", s.w, s.h, decode_sprite(s, pal))
        g = indices(s)
        rows = ["".join("." if v < 0 else channel(v) for v in r) for r in g]
        (out / f"f{k:02d}.json").write_text(json.dumps({"w": s.w, "h": s.h, "x": s.x, "y": s.y, "rows": rows}))
        meta.append({"frame": k, "x": s.x, "y": s.y, "w": s.w, "h": s.h})
    (out / "index.json").write_text(json.dumps({"har_id": har_id, "anim": 15 + har_id, "string": anim.anim_string,
                                                "frames": meta}, indent=1))
    print(name, len(meta), "frames", anim.anim_string[:80])


if __name__ == "__main__":
    main(int(sys.argv[1]), sys.argv[2])
