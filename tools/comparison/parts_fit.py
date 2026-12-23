"""Fit per-part-group translation/scale of <har>_parts.py to all 20 MECHLAB views (truthful projection).

    PARTS_NO_TUNE=1 uv run -q --no-project --with numpy --with pillow python tools/comparison/parts_fit.py <har> [rounds=4] [groups=a,b]

Coordinate descent on mean IoU (each group: dx dy dz sx sy sz; mirrored for *_l), writes
tools/blender/hars/<har>_tune.json (starting from it if present). Shapes stay hand-authored.
"""
import json
import os
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

os.environ["PARTS_NO_TUNE"] = "1"
sys.path.insert(0, str(Path(__file__).resolve().parent))
import parts_eval as pe  # noqa: E402

har = sys.argv[1]
rounds = int(sys.argv[2]) if len(sys.argv) > 2 else 4
only = sys.argv[3].split(",") if len(sys.argv) > 3 else None
ev = pe.Ev(har)
D = ev.D
base = D["PARTS"]
group_of, apply_tune = D["group_of"], D["apply_tune"]
tpath = pe.ROOT / f"tools/blender/hars/{har}_tune.json"
tune = json.loads(tpath.read_text()) if tpath.exists() else {}
groups = sorted({group_of(n) for n, _b, _p in base})
SS = 2


def gmasks(g, t):
    parts = [p for p in base if group_of(p[0]) == g]
    parts = apply_tune(parts, {g: t})
    out = []
    for k in range(20):
        img = Image.new("L", (320 * SS, 200 * SS), 0)
        dr = ImageDraw.Draw(img)
        for _n, _b, (V, F, _C) in parts:
            Q = pe.project(np.asarray(V, float), k) * SS
            for f in F:
                dr.polygon([tuple(p) for p in Q[f].tolist()], fill=255)
        out.append(np.asarray(img.resize((320, 200), Image.BOX)) > 127)
    return np.array(out)


ID = [0, 0, 0, 1, 1, 1]
cur = {g: list(tune.get(g, ID)) for g in groups}
cache = {g: gmasks(g, cur[g]) for g in groups}
MS = np.array(ev.ms)


def score(masks):
    u = np.zeros_like(MS)
    for m in masks.values():
        u |= m
    return float(np.mean([(u[k] & MS[k]).sum() / (u[k] | MS[k]).sum() for k in range(20)]))


best = score(cache)
print("start", round(best, 4), flush=True)
STEP = float(os.environ.get("FIT_STEP", "1"))
steps = [0.5 * STEP, 0.5 * STEP, 0.5 * STEP, 0.04 * STEP, 0.04 * STEP, 0.04 * STEP]
for r in range(rounds):
    for g in groups:
        if only and g not in only:
            continue
        for i in range(6):
            for sgn in (1, -1):
                improved = True
                while improved:
                    improved = False
                    t = list(cur[g]); t[i] += sgn * steps[i]
                    if i >= 3 and not 0.6 <= t[i] <= 1.6:
                        break
                    if i < 3 and abs(t[i]) > 6:
                        break
                    m = gmasks(g, t)
                    trial = dict(cache); trial[g] = m
                    s = score(trial)
                    if s > best + 1e-4:
                        best, cur[g], cache = s, t, trial
                        improved = True
        print("round", r, g, round(best, 4), [round(v, 2) for v in cur[g]], flush=True)
    tpath.write_text(json.dumps({g: [round(v, 3) for v in t] for g, t in cur.items() if t != ID}, indent=1))
print("final", round(best, 4))
