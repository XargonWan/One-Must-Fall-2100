"""Nova idle-frame limb thickness: perpendicular run of the mask through points along the target segments
(tools/blender/nova_kick_targets.json, sprite px), sprite channel mask vs model render.

    uv run -q --no-project --with numpy --with pillow python tools/comparison/nova_limb_idle.py <render_dir> [m:f]
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

rd = Path(sys.argv[1])
mf = sys.argv[2] if len(sys.argv) > 2 else "11:0"
m, f = (int(v) for v in mf.split(":"))
tg = json.load(open("tools/blender/nova_kick_targets.json"))[f"{m}:{f}"]
sp = Image.open(f"reference/local/hars/10/channels/m{m:02d}_f{f:02d}.png").convert("RGBA")
w, h = sp.size
A = np.asarray(sp)[:, :, 3] > 40
md = Image.open(rd / f"p3d_m{m}_f{f}.png").convert("RGBA").resize((w, h), Image.BOX)
B = np.asarray(md)[:, :, 3] > 127


def thick(mask, p, q, t0=0.2, t1=0.8, n=9):
    p, q = np.array(p, float), np.array(q, float)
    d = q - p
    L = np.linalg.norm(d)
    if L < 3:
        return 0.0
    u = d / L
    nv = np.array([-u[1], u[0]])
    out = []
    for t in np.linspace(t0, t1, n):
        c = p + d * t
        tot = 0
        for sg in (1, -1):
            k = 0
            while k < 25:
                x, y = np.rint(c + sg * nv * (k + 0.5)).astype(int)
                if not (0 <= x < w and 0 <= y < h and mask[y, x]):
                    break
                k += 1
            tot += k
        out.append(tot)
    return float(np.median(out))


rows = []
for i, lg in enumerate(tg["legs"]):
    s = "L" if i == 0 else "R"
    rows += [(f"thigh {s}", lg["hip"], lg["knee"]), (f"shin {s}", lg["knee"], lg["ankle"]), (f"boot {s}", lg["ankle"], lg["toe"])]
for i, ar in enumerate(tg["arms"]):
    s = "L" if i == 0 else "R"
    rows += [(f"forearm {s}", ar["elbow"], ar["hand"])]
print(f"m{m} f{f}: area sprite {int(A.sum())} model {int(B.sum())} ratio {B.sum() / A.sum():.2f}")
print("| part | sprite px | model px | ratio |\n|---|---|---|---|")
for nm, a, b in rows:
    ts, tm = thick(A, a, b), thick(B, a, b)
    print(f"| {nm} | {ts:.1f} | {tm:.1f} | {tm / max(ts, 0.1):.2f} |")
