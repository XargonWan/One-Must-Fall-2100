"""Pose lint for Gargoyle: limbs through the head/torso and crooked hands/feet, for every (move, frame).

    uv run -q --no-project --with numpy python tools/blender/gargoyle_pose_lint.py [--moves 11,41] [--list]

Reads data/hars/gargoyle/poses.json (format 2) and the point proxy build/gargoyle/proxy.json (rest points per bone, the
same geometry as tools/blender/hars/gargoyle_parts.py; bone heads = its BONES). Every bone's points are posed
(p' = R(q)(p - pivot) + pivot + d, Godot frame), then:
  * HEAD: sphere (centre/radius from the head bone's rest points). Penetration = share of forearm/hand/shin/foot
    points inside 0.85*radius of the centre (a limb tip crossing the helmet).
  * TORSO: capsule spine-head -> neck-head, radius from rest chest/spine points. Same test for forearm/hand/shin/foot
    (upper arms/thighs excluded: they attach inside the capsule). Share >= MIN_SHARE of points = violation.
  * ROLL: rotation angle between hand and forearm (wrist) / foot and shin (ankle) beyond MAX_ROLL deg.
Effect-like moves 12, 14, 56 are ignored. Exit code 1 when violations remain.
"""
import json, sys
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
C = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)  # Blender (x, y, z) -> Godot (x, z, -y)
IGNORE = {"12", "14", "56"}
TIPS = ["forearm_l", "forearm_r", "hand_l", "hand_r", "shin_l", "shin_r", "foot_l", "foot_r"]
MIN_SHARE = 0.04   # share of a bone's points inside a body volume
MAX_ROLL = 75.0    # deg of wrist/ankle rotation relative to the limb
HEAD_K, TORSO_K = 0.85, 0.80
WINGS = [f"{b}_{s}" for s in "lr" for b in ("x_gargoyle_wing", "wing_mid", "wing_tip")]
WING_SHARE = 0.08


def q2R(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def seg_dist(P, a, b):
    d = b - a
    t = np.clip(((P - a) @ d) / (d @ d), 0, 1)
    return np.linalg.norm(P - (a + t[:, None] * d), axis=1)


def load():
    proxy = json.loads((ROOT / "build/gargoyle/proxy.json").read_text())
    lib = json.loads((ROOT / "data/hars/gargoyle/poses.json").read_text())
    H = {b: C @ np.array(v, float) for b, v in proxy["head"].items()}
    pts = {b: (C @ np.array(p, float).T).T for b, p in proxy["points"].items()}
    for b in pts:  # subsample
        pts[b] = pts[b][:: max(1, len(pts[b]) // 600)]
    return lib, H, pts


def analyse(lib, H, pts, only=None):
    hp = pts["head"]; hc = hp.mean(0); hr = np.linalg.norm(hp - hc, axis=1).max()
    tp = np.concatenate([pts["chest"], pts["spine"]])
    ta, tb = H["spine"], H["neck"]
    tr = float(np.percentile(seg_dist(tp, ta, tb), 80))
    out = []
    for m, frames in lib["poses"].items():
        if m in IGNORE or (only and int(m) not in only):
            continue
        for f, ent in frames.items():
            e = ent["b"]
            R, D = {}, {}
            for b in H:
                v = e.get(b)
                R[b] = q2R(v[:4]) if v else np.eye(3)
                D[b] = np.array(v[4:]) if v else np.zeros(3)
            posed = {b: (pts[b] - H[b]) @ R[b].T + H[b] + D[b] for b in pts}
            hcen = (hc - H["head"]) @ R["head"].T + H["head"] + D["head"]
            ta_, tb_ = H["spine"] + D["spine"], H["neck"] + D["neck"]
            issues = []
            for b in TIPS:
                P = posed[b]
                inh = float((np.linalg.norm(P - hcen, axis=1) < HEAD_K * hr).mean())
                int_ = float((seg_dist(P, ta_, tb_) < TORSO_K * tr).mean())
                if inh >= MIN_SHARE:
                    issues.append(("head", b, round(inh, 2)))
                if int_ >= MIN_SHARE:
                    issues.append(("torso", b, round(int_, 2)))
            for b in WINGS:  # wing membranes through the head (wings sweep behind it)
                if b in posed:
                    inh = float((np.linalg.norm(posed[b] - hcen, axis=1) < HEAD_K * hr).mean())
                    if inh >= WING_SHARE:
                        issues.append(("head", b, round(inh, 2)))
            for hand, par in (("hand_l", "forearm_l"), ("hand_r", "forearm_r"), ("foot_l", "shin_l"), ("foot_r", "shin_r")):
                rel = R[par].T @ R[hand]
                ang = np.degrees(np.arccos(np.clip((np.trace(rel) - 1) / 2, -1, 1)))
                if ang > MAX_ROLL:
                    issues.append(("roll", hand, round(float(ang))))
            if issues:
                score = sum(i[2] if i[0] != "roll" else (i[2] - MAX_ROLL) / 100 for i in issues)
                out.append((int(m), int(f), score, issues))
    return sorted(out, key=lambda r: -r[2])


if __name__ == "__main__":
    only = None
    if "--moves" in sys.argv:
        only = {int(x) for x in sys.argv[sys.argv.index("--moves") + 1].split(",")}
    lib, H, pts = load()
    res = analyse(lib, H, pts, only)
    for m, f, s, iss in sorted(res):
        print(f"m{m} f{f}: " + "; ".join(f"{k} {b} {v}" for k, b, v in iss))
    print(f"{len(res)} violating (move, frame); worst: " + ", ".join(f"m{m}f{f}" for m, f, _, _ in res[:8]))
    sys.exit(1 if res else 0)
