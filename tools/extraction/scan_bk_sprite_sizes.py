"""Table of the largest sprites per original BK file (survey helper for 'is any HAR drawn larger anywhere?').

    python3 tools/extraction/scan_bk_sprite_sizes.py [min_height=100]

Prints, per BK, the anims that have sprites taller than min_height (anim id, count, max w x h, sprite sizes).
"""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/extraction"))
from extract_local import RAW  # noqa: E402
from omf_formats import read_bk  # noqa: E402


def main(min_h: int) -> None:
    print(f"{'file':14} {'anim':>4} {'n>=h':>4} {'n':>3}  max WxH   sizes")
    for f in sorted(RAW.glob("*.BK")):
        try:
            bk = read_bk(f.read_bytes())
        except Exception as e:  # noqa: BLE001
            print(f.name, "parse error", e)
            continue
        for aid, a in sorted(bk.anims.items()):
            sp = [s for s in a.animation.sprites if s.data and 0 < s.w <= 320 and 0 < s.h <= 200]
            big = [s for s in sp if s.h >= min_h]
            if big:
                m = max(big, key=lambda s: s.w * s.h)
                sizes = sorted({(s.w, s.h) for s in big})[:5]
                print(f"{f.name:14} {aid:4} {len(big):4} {len(sp):3}  {m.w}x{m.h}  {sizes}")


if __name__ == "__main__":
    main(int(sys.argv[1]) if len(sys.argv) > 1 else 100)
