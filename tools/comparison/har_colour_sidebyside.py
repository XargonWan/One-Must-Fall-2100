"""Side-by-side at 4x: sprite recoloured with a pilot palette | flat-shaded 3D parts projection with the same palette.

    uv run -q --no-project --with numpy --with pillow python tools/comparison/har_colour_sidebyside.py jaguar 9,10,4 out.png [views=0,3]

The right half is the parts_overlay projection (painter's order) filled with the channel's ramp colour (shade 9),
STEEL grey, W white: a flat proxy of the in-game shader (no lighting), not a Godot render.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "extraction"))
from har_chan_metric import ROOT, SS, load, project  # noqa: E402
from omf_formats import Reader, read_palette  # noqa: E402

har, out = sys.argv[1], sys.argv[3]
prim, sec, ter = [int(v) for v in sys.argv[2].split(",")]
views = [int(v) for v in sys.argv[4].split(",")] if len(sys.argv) > 4 else [0, 3]
alt = read_palette(Reader((ROOT / "assets/original/unlicensed/ALTPALS.DAT").read_bytes()))
ramp = {0: ter, 1: sec, 2: prim}
mid = {1: alt[ter * 16 + 9], 2: alt[sec * 16 + 9], 3: alt[prim * 16 + 9], 8: (170, 170, 175), 5: (235, 235, 235), 4: (90, 90, 90)}
ax, D = load(har)
src = ROOT / f"reference/local/turntable/{har}"
rows = []
for k in views:
    ix = json.loads((src / f"f{k:02d}_idx.json").read_text())
    a = np.zeros((200, 320, 3), np.uint8)
    h, w = ix["h"], ix["w"]
    for i, v in enumerate(ix["idx"]):
        if v >= 0:
            a[ix["y"] + i // w, ix["x"] + i % w] = alt[ramp[v // 16] * 16 + v % 16] if v < 48 else (200, 0, 200)
    polys = []
    for _n, _b, (V, F, C) in D["PARTS"]:
        Q = project(np.asarray(V, float), k, ax)
        for f, ch in zip(F, C):
            polys.append((Q[f][:, 2].mean(), Q[f][:, :2], mid.get(int(ch), (200, 0, 200))))
    im = Image.new("RGB", (320 * 4, 200 * 4))
    dr = ImageDraw.Draw(im)
    for _d, p, col in sorted(polys, key=lambda t: t[0]):
        dr.polygon([(float(x) * 4, float(y) * 4) for x, y in p], fill=tuple(col))
    row = Image.new("RGB", (320 * 4 * 2, 200 * 4))
    row.paste(Image.fromarray(a).resize((1280, 800), Image.NEAREST), (0, 0))
    row.paste(im, (1280, 0))
    rows.append(row)
sheet = Image.new("RGB", (2560, 800 * len(rows)))
for i, r in enumerate(rows):
    sheet.paste(r, (0, 800 * i))
sheet.save(out)
