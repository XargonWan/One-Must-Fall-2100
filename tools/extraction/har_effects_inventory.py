#!/usr/bin/env python3
"""Inventory of HAR effect/projectile objects: which AF moves spawn which child animations ('m<n>' tags).

Usage: python3 tools/extraction/har_effects_inventory.py [--json out.json]
Reads the user's local FIGHTR<n>.AF (git-ignored assets/original/unlicensed or reference/omf2097-data/_raw)
and prints a markdown table per HAR. Effect sprites using palette indices 0..47 are recoloured by the
player's colours in the original (palette_load_player_colors), reported as `pcol` (fraction of such pixels).
"""
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import omf_formats as F  # noqa: E402

HARS = ["jaguar", "shadow", "thorn", "pyros", "electra", "katana", "shredder", "flail", "gargoyle", "chronos", "nova"]
ROOT = Path(__file__).resolve().parents[2]
TABLE = dict((n, int(v)) for n, v in re.findall(r'\["([a-z]+)", (\d)\]',
                                               (ROOT / "src/simulation/script_tag.gd").read_text()))


def spawn_tags(text: str) -> list[int]:
    """'m<n>' values, tokenised like AnimScript._decode (greedy tags up to 3 chars)."""
    out, p, n = [], 0, len(text)
    val = re.compile(r"[+-]?\d*")
    while p < n:
        c = text[p]
        if c.isupper():
            p = val.match(text, p + 1).end() + 1
            continue
        if c.islower():
            for ln in range(min(3, n - p), 0, -1):
                name = text[p:p + ln]
                if name not in TABLE:
                    continue
                nxt = text[p + ln] if p + ln < n else ""
                if not TABLE[name] and (nxt.isdigit() or nxt in "+-"):
                    continue
                p += ln
                if TABLE[name]:
                    m = val.match(text, p)
                    if name == "m" and m.group(0).lstrip("+-"):
                        out.append(int(m.group(0)))
                    p = m.end()
                break
            else:
                p += 1
            continue
        p += 1
    return out


def af_path(i: int) -> Path:
    for d in ("assets/original/unlicensed", "reference/omf2097-data/_raw"):
        p = ROOT / d / f"FIGHTR{i}.AF"
        if p.exists():
            return p
    raise FileNotFoundError(f"FIGHTR{i}.AF")


def pcol(anim) -> float:
    """Fraction of opaque pixels in the player-colour range (0..47) over all sprites with data."""
    pal = [(i, 0, 0) for i in range(256)]
    tot = hit = 0
    for s in anim.sprites:
        if s.data is None or s.w > 320 or s.h > 200:
            continue
        px = F.decode_sprite(s, pal)
        for k in range(0, len(px), 4):
            if px[k + 3]:
                tot += 1
                hit += px[k] < 48
    return hit / tot if tot else 0.0


def main() -> None:
    out = {}
    for i, har in enumerate(HARS):
        af = F.read_af(af_path(i).read_bytes())
        mv = af["moves"]
        rows = []
        for no in sorted(mv):
            s = mv[no]["animation"].anim_string
            kids = sorted({k for k in spawn_tags(s) if k in mv and k != no})
            for k in kids:
                ka = mv[k]["animation"]
                sz = [(sp.w, sp.h) for sp in ka.sprites if sp.w <= 320]
                rows.append({"anim": no, "input": mv[no]["move_string"], "cat": mv[no]["category"], "spawns": k,
                             "child_cat": mv[k]["category"], "child_frames": len(ka.sprites),
                             "child_max": [max((w for w, _ in sz), default=0), max((h for _, h in sz), default=0)],
                             "child_string": ka.anim_string[:70], "pcol": round(pcol(ka), 2)})
        out[har] = rows
    if "--json" in sys.argv:
        Path(sys.argv[sys.argv.index("--json") + 1]).write_text(json.dumps(out, indent=1))
    for har, rows in out.items():
        print(f"\n## {har}\n\n| anim | input | spawns | child frames | max size | pcol | child string |\n|---|---|---|---|---|---|---|")
        for r in rows:
            print(f"| {r['anim']} | `{r['input']}` | {r['spawns']} | {r['child_frames']} | {r['child_max'][0]}x{r['child_max'][1]} "
                  f"| {r['pcol']} | `{r['child_string']}` |")


if __name__ == "__main__":
    main()
