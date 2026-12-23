"""Suggest/apply lateral section depths ("d") from the MECHLAB turntable front view (frame 0).

    python3 tools/blender/turntable_widths.py <har> [--apply] [--scale 1.0]

For every lofted part of the head/torso/pelvis/leg components, each section's height is mapped from the
idle sprite (head_top -> top row, mean ankle -> ankle row of the front frame, linear) to the front
frame, and the width of the silhouette run under the part's lateral centre is measured (torso parts:
the central run; leg parts: the run on the leg's side). Arms are skipped (horizontal in the T-pose).
Needs reference/local/turntable/<har>/f00.json (tools/extraction/extract_turntable.py).
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/blender"))
import har_model as hm  # noqa: E402

har = sys.argv[1]
APPLY = "--apply" in sys.argv
SCALE = float(sys.argv[sys.argv.index("--scale") + 1]) if "--scale" in sys.argv else 1.0
spec = hm.load(har)
raw = json.loads((ROOT / f"tools/blender/hars/{har}.json").read_text())
fr = json.loads((ROOT / f"reference/local/turntable/{har}/f00.json").read_text())
rows = fr["rows"]
H = len(rows)
cx = None
# body centre column: median of the filled columns over the bottom half (legs) of the frame
cols = [x for r in rows[H // 2:] for x, c in enumerate(r) if c != "."]
cx = sorted(cols)[len(cols) // 2]


def runs(y):
    r = rows[max(0, min(H - 1, y))]
    out, s = [], None
    for x, c in enumerate(r + "."):
        if c != "." and s is None:
            s = x
        if c == "." and s is not None:
            out.append((s - cx, x - 1 - cx))
            s = None
    return out


Jraw = raw["joints"]
top_y = Jraw["head_top"][1]
ank_y = (Jraw["ankle_l"][1] + Jraw["ankle_r"][1]) / 2
# ankle row in the front frame: last row where the two legs are still separate runs, minus the foot
ank_row = H - 1
for y in range(H - 1, H // 2, -1):
    if len(runs(y)) >= 2:
        ank_row = y - 3
        break


def row_of(y_sprite):
    return round((y_sprite - top_y) / (ank_y - top_y) * ank_row)


def width_at(y_sprite, lateral):
    """Narrowest run under `lateral` over rows r-1..r+1 (row mapping is approximate); runs wider than
    half the frame height are arms in the T-pose and are ignored."""
    ws = []
    r0 = row_of(y_sprite)
    for r in (r0 - 1, r0, r0 + 1):
        for a, b in runs(r):
            if a - 1 <= lateral <= b + 1 and b - a + 1 <= H * 0.5:
                ws.append(b - a + 1)
    return min(ws) if ws else None


MAIN = ("helmet", "neck", "chest_plate", "waist", "abdomen", "hip_skirt", "thigh_l", "thigh_r", "shin_l",
        "shin_r", "foot_l", "foot_r")


changed = []
for part in raw["parts"]:
    if part["name"] not in MAIN or "sections" not in part:
        continue
    if part["name"] in raw.get("turntable_widths_skip", []):
        continue
    a, b = Jraw[part["a"]], Jraw[part["b"]]
    lat = 0.0
    if part["component"].startswith("leg"):
        side = part["component"][-1]
        lat = (raw.get("side_depth", {}).get(side, 6 if side == "l" else -6) if len(a) < 3 else a[2])
        # camera at +X looking at the HAR's front: image right = +Y = the HAR's left side
    new = []
    for sec in part["sections"]:
        t = sec[0]
        y = a[1] + (b[1] - a[1]) * t
        w = width_at(y, lat if part["component"].startswith("leg") else 0)
        new.append(round(w * SCALE, 1) if w else sec[2])
    old = [s[2] for s in part["sections"]]
    if new != old:
        changed.append((part["name"], old, new))
        if APPLY:
            for s, v in zip(part["sections"], new):
                s[2] = v
for n, o, w in changed:
    print(f"{n:16s} {o} -> {w}")
if APPLY:
    (ROOT / f"tools/blender/hars/{har}.json").write_text(json.dumps(raw, indent=1) + "\n")
    print("applied", len(changed))
