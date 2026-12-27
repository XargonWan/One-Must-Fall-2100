"""Nova limb thickness: sprite vs model at MECHLAB views 0/5 (sprite c<NN>.png + f<NN>.json vs mechlab_render m<NN>.png)
and at the idle fight frame (m11 f0, area only + leg/arm bands).

    uv run -q --no-project --with numpy --with pillow python tools/comparison/nova_limb_measure.py <mech_dir>

Thickness = median run length of the mask across the limb axis inside a band. Prints a markdown table. Local only.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

T = Path("reference/local/turntable/nova")
MD = Path(sys.argv[1])


def masks(v):
    j = json.load(open(T / f"f{v}.json"))
    sp = np.asarray(Image.open(T / f"c{v}.png").convert("RGBA"))[:, :, 3] > 40
    H, W = 200, 320
    s = np.zeros((H, W), bool)
    s[j["y"]:j["y"] + sp.shape[0], j["x"]:j["x"] + sp.shape[1]] = sp[:H - j["y"], :W - j["x"]] if sp.shape[0] + j["y"] > H else sp
    m = Image.open(MD / f"m{v}.png").convert("RGBA")
    ss = m.size[0] // 320
    ma = np.asarray(m)[:, :, 3] > 127
    ma = ma.reshape(200, ss, 320, ss).mean((1, 3)) > 0.5
    return s, ma


def runs(line):
    out, n = [], 0
    for b in line:
        if b:
            n += 1
        elif n:
            out.append(n)
            n = 0
    if n:
        out.append(n)
    return out


def vthick(mask, c0, c1):   # vertical thickness (arms, horizontal limbs) in column band
    r = [max(runs(mask[:, c]) or [0]) for c in range(c0, c1)]
    r = [x for x in r if x]
    return float(np.median(r)) if r else 0.0


def hthick(mask, r0, r1, c0, c1):  # horizontal width of the widest single run in rows band within cols
    r = [max(runs(mask[y, c0:c1]) or [0]) for y in range(r0, r1)]
    r = [x for x in r if x]
    return float(np.median(r)) if r else 0.0


rows = []
for v, name in (("00", "view 0 (front)"), ("05", "view 5 (side)")):
    s, m = masks(v)
    cols = np.where(s.any(0))[0]
    cx = 155 if v == "00" else None
    if v == "00":
        # arm bands (left half of the image = HAR right arm; frame cols = x 86 + c): upper arm 37-48, elbow 33-36, forearm 12-30, fist 0-7
        for lab, a, b in (("upper arm", 123, 134), ("forearm", 98, 116), ("gauntlet/fist", 86, 94)):
            rows.append((name, lab, vthick(s, a, b), vthick(m, a, b)))
        for lab, r0, r1 in (("thigh", 52, 58), ("shin", 66, 74), ("boot", 86, 90)):
            # left leg only: cols 140-155 (leg centre ~150 = frame col 64)
            rows.append((name, lab, hthick(s, r0, r1, 140, 156), hthick(m, r0, r1, 140, 156)))
    else:
        for lab, r0, r1 in (("thigh depth", 52, 58), ("shin depth", 66, 74), ("boot length", 86, 90)):
            rows.append((name, lab, hthick(s, r0, r1, 100, 230), hthick(m, r0, r1, 100, 230)))
        rows.append((name, "upper arm", vthick(s, 130, 150), vthick(m, 130, 150)))
    rows.append((name, "area px", float(s.sum()), float(m.sum())))
print("| view | part | sprite | model | ratio |\n|---|---|---|---|---|")
for v, l, a, b in rows:
    print(f"| {v} | {l} | {a:.1f} | {b:.1f} | {b / max(a, 1e-6):.2f} |")
