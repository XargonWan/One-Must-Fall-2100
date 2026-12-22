"""Bootstrap a HAR parameter file from hand-measured joints (stdlib only).

    python3 tools/blender/new_har.py <har> <id> '<joints json>' [punch_move punch_frame kick_move kick_frame]

Creates tools/blender/hars/<har>.json with the standard component layout (helmet,
neck, chest plate, waist, abdomen, hip skirt, shoulder pads, upper/fore arms, hands,
thighs, shins, feet, hinge joints). Section widths are measured on the idle sprite
mask perpendicular to each bone axis (capped per part), so the result is a first
fit to the original silhouette; HAR-specific plates/extra bones are then added by
hand and `tune_har.py <har> tune` refines within bounds.
"""
import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import har_model as hm  # noqa: E402

# name, component, bone, a, b, [(t, cap_w, depth, chamfer)], dy
TEMPLATE = [
    ("helmet", "head", "head", "head", "head_top", [(0.0, 16, 10), (0.5, 18, 11), (0.95, 16, 9)], 0, 0.45),
    ("neck", "head", "neck", "neck", "head", [(-0.3, 7, 6), (1.2, 7, 6)], 0, 0.3),
    ("chest_plate", "torso", "chest", "chest", "neck", [(-0.1, 26, 12), (0.4, 30, 13), (0.8, 30, 13), (1.0, 22, 10)], 0, 0.4),
    ("waist", "torso", "spine", "spine", "chest", [(-0.1, 16, 9), (0.6, 18, 10), (1.0, 22, 11)], 0, 0.3),
    ("abdomen", "pelvis", "pelvis", "pelvis", "spine", [(0.0, 16, 9), (1.0, 16, 9)], 0, 0.35),
    ("hip_skirt", "pelvis", "pelvis", "pelvis", "spine", [(-0.9, 22, 12), (-0.4, 20, 12), (0.05, 16, 11)], 0, 0.4),
]
for s in ("r", "l"):
    TEMPLATE += [
        (f"shoulder_pad_{s}", f"arm_{s}", f"upperarm_{s}", f"shoulder_{s}", f"elbow_{s}",
         [(-0.3, 10, 10), (0.1, 13, 11), (0.45, 11, 10)], -1 if s == "r" else 0, 0.45),
        (f"upperarm_{s}", f"arm_{s}", f"upperarm_{s}", f"shoulder_{s}", f"elbow_{s}", [(0.3, 9, 7), (1.0, 8, 6)], 0, 0.35),
        (f"elbow_{s}", f"arm_{s}", f"forearm_{s}", f"elbow_{s}", None, 3, 7, None),
        (f"forearm_{s}", f"arm_{s}", f"forearm_{s}", f"elbow_{s}", f"wrist_{s}", [(0.05, 9, 6), (0.5, 11, 7), (1.0, 9, 6)], 0, 0.4),
        (f"hand_{s}", f"arm_{s}", f"hand_{s}", f"wrist_{s}", f"hand_end_{s}", [(-0.1, 8, 5), (0.5, 9, 6), (1.1, 7, 5)], 0, 0.3),
        (f"hip_{s}", f"leg_{s}", f"thigh_{s}", f"hip_{s}", None, 3, 8, None),
        (f"thigh_{s}", f"leg_{s}", f"thigh_{s}", f"hip_{s}", f"knee_{s}", [(0.0, 12, 9), (0.45, 13, 10), (1.0, 10, 8)], 0, 0.4),
        (f"knee_{s}", f"leg_{s}", f"shin_{s}", f"knee_{s}", None, 3.2, 8.5, None),
        (f"shin_{s}", f"leg_{s}", f"shin_{s}", f"knee_{s}", f"ankle_{s}", [(0.0, 10, 8), (0.25, 12, 9), (0.8, 10, 8), (1.0, 9, 7)], 0, 0.4),
        (f"foot_{s}", f"leg_{s}", f"foot_{s}", f"ankle_{s}", f"toe_{s}", [(-0.25, 7, 7), (0.4, 7, 8), (1.05, 4, 6)], 0, 0.3),
    ]


def measure(spec, a, b, t, cap):
    """Contiguous sprite width through the axis point, perpendicular to a->b; returns (width, offset)."""
    ch = spec["idle_map"]
    pa, pb = spec["J"][a], spec["J"][b]
    dx, dz = pb[0] - pa[0], pb[2] - pa[2]
    ln = math.hypot(dx, dz) or 1.0
    dx, dz = dx / ln, dz / ln
    nx, nz = -dz, dx
    cx, cz = pa[0] + dx * t * ln, pa[2] + dz * t * ln

    def filled(k):
        x, z = cx + nx * k, cz + nz * k
        px, py = int(math.floor(x - ch["x"])), int(math.floor(-z - ch["y"]))
        return 0 <= py < ch["h"] and 0 <= px < ch["w"] and ch["rows"][py][px] != "."
    lo = hi = 0.0
    while hi < cap / 2 + 2 and filled(hi + 0.5):
        hi += 0.5
    while -lo < cap / 2 + 2 and filled(lo - 0.5):
        lo -= 0.5
    w = min(cap, max(3.0, hi - lo + 1))
    off = max(-2.0, min(2.0, (hi + lo) / 2))
    return round(w * 2) / 2, round(off * 2) / 2


def main(har, hid, joints, poses):
    path = hm.ROOT / f"tools/blender/hars/{har}.json"
    raw = {"har": har, "id": hid, "idle": [11, 0], "poses": poses, "side_depth": {"l": 6, "r": -6},
           "joints": joints, "extra_bones": {}, "parts": []}
    path.write_text(json.dumps(raw))
    spec = hm.load(har)
    for name, comp, bone, a, b, secs, dy, ch in TEMPLATE:
        if b is None:
            raw["parts"].append({"name": name, "component": comp, "bone": bone, "shape": "hinge", "a": a, "r": secs, "d": dy})
            continue
        out = []
        for t, cap, d in secs:
            w, o = measure(spec, a, b, min(max(t, 0.0), 1.0) if name not in ("hip_skirt",) else t, cap)
            out.append([t, w, d, o] if o else [t, w, d])
        p = {"name": name, "component": comp, "bone": bone, "a": a, "b": b, "chamfer": ch, "sections": out}
        if dy:
            p["dy"] = dy
        raw["parts"].append(p)
    import tune_har
    path.write_text(tune_har.dump(raw))
    print("wrote", path)


if __name__ == "__main__":
    a = sys.argv
    poses = {}
    if len(a) > 7:
        poses = {"punch": [int(a[4]), int(a[5])], "kick": [int(a[6]), int(a[7])]}
    main(a[1], int(a[2]), json.loads(a[3]), poses)
