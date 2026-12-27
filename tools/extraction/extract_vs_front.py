"""VS.BK anim 5 front views of all 11 HARs (repair-cage view), CLEANED.

    python3 tools/extraction/extract_vs_front.py [har ...]      # default: all 11

What the raw sprite really is (decoded + cross-checked with OpenOMF vs.c and the Remastered HD scene-VS):
  * VS.BK anim 5, sprite = har_id, drawn at screen (160 + x, y) over the VS.BK background. It is a cut-out of the HAR
    seen through the cage: the sprite already contains the cage's yellow hazard stripes (indices 0x70-0x7f) and dark cage
    greys (0x80-0x9f), because they lie in front of / behind the robot.
  * Three horizontal gantry BARS (screen rows 36-45, 72-81, 108-119, same in every sprite) cross the robot IN FRONT of it.
    The sprite keeps only the robot pixels visible through the bars' perforations: that is the 'text band' (it reads like
    letters but is the bar's teeth). The chest/abdomen/hip pixels behind the bars do not exist in the data.
  * The HAR itself uses ONLY palette indices 0-47 (0-15 = range 0, 16-31 = range 1, 32-47 = range 2: the player colour
    ramps, palette_load_player_colors in OpenOMF; with ALTPALS ids primary -> 32-47, secondary -> 16-31, tertiary -> 0-15).
    VS.BK palette 0 holds grey in 0-47, which is why the old render was grey with yellow specks and the text band.

Outputs (git-ignored, reference/local/vs_front/):
  <har>.png          clean, default colours (primary 5 blue, secondary 13 gold, tertiary 1 red), bar gaps filled
  <har>_nofill.png   same, only pixels that exist in the data
  <har>_player.png   clean with other player colours (ALTPALS 5/11/8), bar gaps filled
  <har>_lum.png      luminance of <har>.png
  <har>_dirty.png    raw render with VS.BK palette 0 (what the old tool wrote: cage stripes, bar teeth, grey)
  <har>.json         {"w","h","x","y","rows"}: P/S/T ranges 0-15/16-31/32-47, only HAR pixels, '.' elsewhere,
                     lower-case = bar-gap filled (not original data)
  index.json
Bar-gap fill: per column in a bar band, if HAR pixels sit directly above and below, the gap takes the nearest side's value
(upper half from above, lower half from below); the dark bar teeth themselves are replaced too. Reading aid, not original data; surfaces behind bars are still unknown.
Needs assets/original/unlicensed/ALTPALS.DAT (extract_local.py) and reference/omf2097-data/_raw/VS.BK.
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
from omf_formats import Reader, decode_sprite, read_bk, read_palette  # noqa: E402
from sprite_ref import indices  # noqa: E402

OUT = ROOT / "reference/local/vs_front"
ALT = ROOT / "assets/original/unlicensed/ALTPALS.DAT"
BARS = [(36, 45), (72, 81), (108, 119)]  # screen rows of the three gantry bars (VS.BK background)
DEFAULT = (5, 13, 1)  # primary, secondary, tertiary ALTPALS ids (blue/gold/red like the HD scene-VS)
PLAYER = (5, 11, 8)


def recolour(g, alt, cols):
    w = len(g[0])
    ramp = {0: cols[2], 1: cols[1], 2: cols[0]}
    out = bytearray(w * len(g) * 4)
    for y, row in enumerate(g):
        for x, v in enumerate(row):
            if 0 <= v < 48:
                p = (y * w + x) * 4
                out[p:p + 4] = bytes((*alt[ramp[v // 16] * 16 + v % 16], 255))
    return bytes(out)


def har_only(g):
    return [[v if 0 <= v < 48 else -1 for v in r] for r in g]


def fill_bars(g, sy):
    h, w = len(g), len(g[0])
    out = [r[:] for r in g]
    filled = [[False] * w for _ in range(h)]
    for a, b in BARS:
        r0, r1 = a - sy, b - sy
        if r0 < 1 or r1 >= h - 1:
            continue
        mid = (r0 + r1) / 2
        for x in range(w):
            up = next((g[y][x] for y in range(r0 - 1, max(r0 - 4, -1), -1) if g[y][x] >= 0), -1)
            dn = next((g[y][x] for y in range(r1 + 1, min(r1 + 4, h)) if g[y][x] >= 0), -1)
            if up < 0 or dn < 0:
                continue
            for y in range(r0, r1 + 1):  # bar rows: even surviving pixels are dark bar teeth, so replace all
                out[y][x] = up if y <= mid else dn
                filled[y][x] = True
        for x in range(w):  # no HAR on both sides: the bar rows there are only bar teeth, drop them
            if not filled[r0][x]:
                for y in range(r0, r1 + 1):
                    out[y][x] = -1
    return out, filled


def main(names: list[str]) -> None:
    bk = read_bk((RAW / "VS.BK").read_bytes())
    anim = bk.anims[5].animation
    pal = bk.palettes[0]
    alt = read_palette(Reader(ALT.read_bytes()))
    OUT.mkdir(parents=True, exist_ok=True)
    meta = {}
    for name in names:
        hid = HARS.index(name)
        s = anim.sprites[hid]
        if not s.data or s.w > 320 or s.h > 200:
            print(name, "no sprite")
            continue
        write_png(OUT / f"{name}_dirty.png", s.w, s.h, decode_sprite(s, pal))
        g = har_only(indices(s))
        gf, filled = fill_bars(g, s.y)
        write_png(OUT / f"{name}_nofill.png", s.w, s.h, recolour(g, alt, DEFAULT))
        rgba = recolour(gf, alt, DEFAULT)
        write_png(OUT / f"{name}.png", s.w, s.h, rgba)
        write_png(OUT / f"{name}_player.png", s.w, s.h, recolour(gf, alt, PLAYER))
        lum = bytearray(rgba)
        for p in range(0, len(lum), 4):
            if lum[p + 3]:
                lum[p] = lum[p + 1] = lum[p + 2] = int(0.299 * lum[p] + 0.587 * lum[p + 1] + 0.114 * lum[p + 2])
        write_png(OUT / f"{name}_lum.png", s.w, s.h, bytes(lum))
        rows = ["".join("." if v < 0 else ("pst" if filled[y][x] else "PST")[v // 16] for x, v in enumerate(r))
                for y, r in enumerate(gf)]
        (OUT / f"{name}.json").write_text(json.dumps({"w": s.w, "h": s.h, "x": s.x, "y": s.y, "rows": rows}))
        meta[name] = {"har_id": hid, "w": s.w, "h": s.h, "x": s.x, "y": s.y}
        print(name, s.w, "x", s.h)
    (OUT / "index.json").write_text(json.dumps(meta, indent=1))


if __name__ == "__main__":
    main([a for a in sys.argv[1:] if not a.startswith("-")] or HARS)
