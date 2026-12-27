"""Katana T-pose arm measurement (right arm = image left) on the MECHLAB channel maps f00/f10 (and f05 depth).
Prints per-column row extent + channel string, and the thickness of each arm section; same for the model parts
projected by parts_overlay's helpers is NOT done here (model numbers come from katana_parts.py geometry)."""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def col_ext(rows, c, r0=8, r1=30):
    rs = [r for r in range(r0, min(r1, len(rows))) if c < len(rows[r]) and rows[r][c] not in " ."]
    return (rs[0], rs[-1], "".join(rows[r][c] for r in range(rs[0], rs[-1] + 1))) if rs else None


def main():
    for f in ("f00", "f10"):
        d = json.loads((ROOT / f"reference/local/turntable/katana/{f}.json").read_text())
        rows = d["rows"]
        print(f, "x", d["x"], "y", d.get("y"), "w", d["w"], "h", d["h"])
        for c in list(range(8, 64, 2)):
            e = col_ext(rows, c)
            if e:
                print(f"  col {c:3d} rows {e[0]:2d}-{e[1]:2d} (t {e[1]-e[0]+1:2d}) {e[2]}")
    d = json.loads((ROOT / "reference/local/turntable/katana/f05.json").read_text())
    print("f05 x", d["x"], "w", d["w"], "h", d["h"])
    for r in range(10, 26):
        print("  row", r, d["rows"][r])


main()
