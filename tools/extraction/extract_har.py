"""Extract a HAR's animation data + sprite frames for reference (local only).

    python3 tools/extraction/extract_har.py 0   # 0 = Jaguar (FIGHTR0.AF)

Writes reference/local/hars/<id>/: frames/*.png, animations.json, contact sheets.
Palette: ARENA0.BK palette 0 (HAR colours use the player-colour ranges, so
this is the arena default, not the final player colours).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from extract_local import RAW, ROOT, write_png  # noqa: E402
from omf_formats import decode_sprite, read_af, read_bk  # noqa: E402


def main(har: int) -> None:
    af = read_af((RAW / f"FIGHTR{har}.AF").read_bytes())
    pal = read_bk((RAW / "ARENA0.BK").read_bytes()).palettes[0]
    out = ROOT / f"reference/local/hars/{har}"
    meta = {k: v for k, v in af.items() if k != "moves"}
    meta["moves"] = {}
    for no, m in sorted(af["moves"].items()):
        a = m.pop("animation")
        frames = []
        for fi, s in enumerate(a.sprites):
            src = s if s.data else (a.sprites[s.index] if s.index < len(a.sprites) else s)
            entry = {"x": s.x, "y": s.y, "w": s.w, "h": s.h, "missing": s.missing, "index": s.index}
            if src.data and s.w and s.h:
                fn = f"m{no:02d}_f{fi:02d}.png"
                write_png(out / "frames" / fn, s.w, s.h, decode_sprite(src, pal))
                entry["file"] = fn
            frames.append(entry)
        m["anim_string"] = a.anim_string
        m["extra_strings"] = a.extra_strings
        m["start"] = [a.start_x, a.start_y]
        m["coords"] = [vars(c) for c in a.coords]
        m["frames"] = frames
        meta["moves"][no] = m
    (out / "animations.json").write_text(json.dumps(meta, indent=1))
    print(f"FIGHTR{har}.AF: {len(meta['moves'])} moves, health {meta['health']}, "
          f"frames {sum(len(m['frames']) for m in meta['moves'].values())}")


if __name__ == "__main__":
    main(int(sys.argv[1]) if len(sys.argv) > 1 else 0)
