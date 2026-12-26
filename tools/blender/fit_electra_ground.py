"""Electra ground contact: shift every pose frame vertically so the lowest foot/claw's lowest pixel row equals the original
sprite's lowest row (sprite y + h, relative to the ground point).

    godot ... -s tools/dev/pose_ground.gd -- --har=electra --out=<dir>     (measures the in-game render)
    python3 tools/blender/fit_electra_ground.py <dir>/ground_electra.json [--apply]

Only frames whose measured offset is within +-MAXD px are touched (airborne/tumbling/flipped frames carry
sprite flip/rotation tags that this flat measurement cannot judge). Idempotent: re-measure after applying.
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MAXD = 4.5   # larger offsets are kicks/effects/short-legged frames where the lowest pixel is not the planted foot; shifting them wrecked IoU (m41 f2/f3: 0.53 -> 0.33)
g = json.loads(Path(sys.argv[1]).read_text())
an = json.loads((ROOT / "reference/local/hars/4/animations.json").read_text())["moves"]
pf = ROOT / "data/hars/electra/poses.json"
lib = json.loads(pf.read_text())
px = lib["px"]
n = 0
worst = 0.0
for mv, frames in g.items():
    for fr, bottom in frames.items():
        s = an[mv]["frames"][int(fr)]
        delta = (s["y"] + s["h"]) - bottom   # >0: model must move down
        if abs(delta) < 0.4 or abs(delta) > MAXD:
            continue
        worst = max(worst, abs(delta))
        pose = lib["poses"][mv][fr]
        for b in pose["b"].values():
            b[5] = round(b[5] - delta * px, 4)
        n += 1
print("frames shifted", n, "max", worst)
if "--apply" in sys.argv:
    pf.write_text(json.dumps(lib, separators=(",", ":")))
    print("wrote", pf)
