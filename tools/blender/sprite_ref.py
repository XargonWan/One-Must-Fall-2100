"""Paint-channel reference maps from original HAR sprites (stdlib only, local data).

    python3 tools/blender/sprite_ref.py <har_id> [move frame ...]

Player-colour palette ranges (OpenOMF palette_load_player_colors / altpal.c):
index 0x00-0x0F = primary, 0x10-0x1F = secondary, 0x20-0x2F = tertiary
(player 0 slot; player 1 uses +48 in the base palette). Everything else is fixed.
Writes reference/local/hars/<id>/channels/m<move>_f<frame>.json:
{"w","h","x","y","rows": ["..PPSSTT##.."]}  (. empty, P/S/T paint, # fixed)
and prints the ASCII map so joints can be measured by eye.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/extraction"))
from extract_local import RAW, write_png  # noqa: E402
from omf_formats import read_af  # noqa: E402


def channel(idx: int) -> str:
    return "PST"[idx // 16] if idx < 0x30 else "#"


def indices(s) -> list[list[int]]:
    g = [[-1] * s.w for _ in range(s.h)]
    d = s.data or b""
    i = x = y = 0
    while i + 1 < len(d):
        c = d[i] | (d[i + 1] << 8)
        op, val = c % 4, c // 4
        i += 2
        if op == 0:
            x = val
        elif op == 2:
            y = val
        elif op == 1:
            for _ in range(val):
                if 0 <= y < s.h and 0 <= x < s.w:
                    g[y][x] = d[i]
                i += 1
                x += 1
            x = 0
        else:
            break
    return g


def main(har: int, picks: list[tuple[int, int]], quiet: bool = False) -> None:
    af = read_af((RAW / f"FIGHTR{har}.AF").read_bytes())
    out = ROOT / f"reference/local/hars/{har}/channels"
    out.mkdir(parents=True, exist_ok=True)
    # OpenOMF sd_af_postprocess: 'missing' sprites share data by sprite index across all moves (move order)
    table = {}
    for _, m in sorted(af["moves"].items()):
        for sp in m["animation"].sprites:
            if not sp.missing and sp.data:
                table.setdefault(sp.index, sp)
    for move, frame in picks:
        a = af["moves"][move]["animation"]
        s = a.sprites[frame]
        src = table[s.index] if s.missing or not s.data else s
        rows = ["".join("." if v < 0 else channel(v) for v in r) for r in indices(src)]
        (out / f"m{move:02d}_f{frame:02d}.json").write_text(json.dumps(
            {"w": s.w, "h": s.h, "x": s.x, "y": s.y, "rows": rows}))
        col = {".": (0, 0, 0, 0), "P": (200, 60, 50, 255), "S": (220, 210, 190, 255), "T": (90, 110, 140, 255),
               "#": (60, 60, 60, 255)}
        write_png(out / f"m{move:02d}_f{frame:02d}.png", s.w, s.h, b"".join(bytes(col[c]) for r in rows for c in r))
        if not quiet:
            print(f"# har {har} move {move} frame {frame} {s.w}x{s.h} at ({s.x},{s.y})")
            print("    " + "".join(str(i % 10) for i in range(s.w)))
            for y, r in enumerate(rows):
                print(f"{y:3d} {r}")


if __name__ == "__main__":
    args = [int(a) for a in sys.argv[1:]]
    pk = list(zip(args[1::2], args[2::2])) or [(11, 0)]
    main(args[0], pk)
