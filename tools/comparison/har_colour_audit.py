"""Colour audit of a clean HAR vs the sprite on a pilot's palette: per part, the sprite palette range under it and the
model channel, plus a recoloured-sprite sheet.

    uv run -q --no-project --with numpy --with pillow python tools/comparison/har_colour_audit.py jaguar 4,10,9 out.png [views=0,3]

colours = ALTPALS ids primary,secondary,tertiary (Raven = 9,10,4). SpriteCache: primary -> palette 32-47,
secondary -> 16-31, tertiary -> 0-15 (the mask letters P/S/T are the ranges 0-15 / 16-31 / 32-47).
"""
import collections
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "extraction"))
from har_chan_metric import ROOT, load, render  # noqa: E402
from omf_formats import Reader, read_palette  # noqa: E402

har = sys.argv[1]
prim, sec, ter = [int(v) for v in sys.argv[2].split(",")]
out = sys.argv[3]
views = [int(v) for v in sys.argv[4].split(",")] if len(sys.argv) > 4 else [0, 3]
alt = read_palette(Reader((ROOT / "assets/original/unlicensed/ALTPALS.DAT").read_bytes()))
ramp = {0: ter, 1: sec, 2: prim}  # range index (idx // 16) -> ALTPALS colour id
RN = {0: "0-15", 1: "16-31", 2: "32-47"}
CH = {1: "P(0-15)", 2: "S(16-31)", 3: "T(32-47)", 8: "STEEL", 5: "W", 4: "F"}
ax, D = load(har)
src = ROOT / f"reference/local/turntable/{har}"
stat = collections.defaultdict(lambda: collections.defaultdict(collections.Counter))
sheets = []
for k in views:
    ix = json.loads((src / f"f{k:02d}_idx.json").read_text())
    ref = np.full((200, 320), -1)
    h, w = ix["h"], ix["w"]
    ref[ix["y"]:ix["y"] + h, ix["x"]:ix["x"] + w] = np.array(ix["idx"]).reshape(h, w)
    pid = render(D, ax, k, by_part=True)
    for pi, (name, _b, (_V, F, C)) in enumerate(D["PARTS"]):
        sel = (pid == pi + 1) & (ref >= 0)
        for v in ref[sel]:
            stat[name][k][int(v) // 16] += 1
    img = np.zeros((200, 320, 3), np.uint8)
    for yy in range(200):
        for xx in range(320):
            v = ref[yy, xx]
            if v >= 0:
                img[yy, xx] = alt[ramp[v // 16] * 16 + v % 16] if v < 48 else (200, 0, 200)
    sheets.append(Image.fromarray(img).resize((1280, 800), Image.NEAREST))
Image.new("RGB", (1280 * len(sheets), 800)).save(out)
canvas = Image.new("RGB", (1280 * len(sheets), 800))
for i, s in enumerate(sheets):
    canvas.paste(s, (1280 * i, 0))
canvas.save(out)
chan = {n: C[0] if len(C) else 0 for n, _b, (_V, _F, C) in D["PARTS"]}
print("part | model channel(s) | sprite range under it (px, views " + ",".join(map(str, views)) + ")")
for pi, (name, _b, (_V, F, C)) in enumerate(D["PARTS"]):
    cc = collections.Counter(CH.get(int(c), str(c)) for c in C)
    rng = collections.Counter()
    for k in views:
        rng.update(stat[name][k])
    tot = sum(rng.values()) or 1
    print(f"{name} | {dict(cc)} | " + ", ".join(f"{RN.get(r, 'fixed>=48')}:{100 * n // tot}%" for r, n in rng.most_common()))
