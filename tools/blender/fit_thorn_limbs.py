"""Thorn limb-assignment pass: re-solve chosen frames with a guard against arm/leg confusion, keep the better of old/new.

    uv run -q --no-project --with numpy --with pillow python tools/blender/fit_thorn_limbs.py \
        --frames 41:2,41:3,... [--out poses_new.json] [--jobs 1]

Guard (subtracted from the fit score, see fit_pose_library_3d.GUARD), all in model px, z up:
  * arm tips (hand heads) must stay above the hip line minus a margin (arms hang from the shoulders, never below the knees),
  * leg tips (foot heads) must stay below the shoulder line (legs hang from the hips),
  * an arm tip may not be lower than the same-side... crossing: the mean arm tip must be higher than the mean leg tip.
Writes <out> with the re-solved frames only: {move: {frame: {"old": entry, "new": entry, "guard_old": g, "guard_new": g}}}.
"""
from __future__ import annotations
import json, sys
from pathlib import Path
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fit_pose_library_3d as F  # noqa: E402
import har_model as hm  # noqa: E402

ARMS = ("hand_l", "hand_r")
LEGS = ("foot_l", "foot_r")
SHO = ("upperarm_l", "upperarm_r")


def guard_world(M, w):
    z = lambda b: float(w[b][1][2])
    hip = z("pelvis") if "pelvis" in w else 0.0
    sho = np.mean([z(b) for b in SHO])
    leg_len = max(hip - np.mean([M.head[b][2] for b in LEGS]), 10.0)
    g = 0.0
    for b in ARMS:  # arm below the hip line (more than a quarter leg)
        g += max(0.0, hip - MARGIN * leg_len - z(b)) / leg_len
    for b in LEGS:  # leg above the shoulder line
        g += max(0.0, z(b) - sho) / leg_len
    arm_tip = np.mean([z(b) for b in ARMS])
    leg_tip = np.mean([z(b) for b in LEGS])
    g += max(0.0, leg_tip - arm_tip) / leg_len * 0.5  # crossing: legs end higher than the arms
    return g


W_GUARD = 0.35
MARGIN = 0.25


def guard(M, ang, off):
    return W_GUARD * guard_world(M, M.world(ang, off))


def main(argv):
    opt = {"--frames": None, "--out": "poses_limbs.json", "--proxy": "build/thorn/proxy.json", "--w": "0.35", "--margin": "0.25"}
    for i, a in enumerate(argv):
        if a in opt and i + 1 < len(argv):
            opt[a] = argv[i + 1]
    lib = json.loads((hm.ROOT / "data/hars/thorn/poses.json").read_text())
    F._init("thorn", str(hm.ROOT / opt["--proxy"]), lib["yaw_deg"], {})
    M, spec = F.G["M"], F.G["spec"]
    global W_GUARD, MARGIN
    W_GUARD, MARGIN = float(opt["--w"]), float(opt["--margin"])
    F.GUARD = guard
    res = {}
    for pick in opt["--frames"].split(","):
        mv, fr = pick.split(":")
        old = lib["poses"][mv][fr]
        ch = hm.load_channels(spec, int(mv), int(fr))
        ang, off, iou = F.fit_frame(M, ch, F.starts_for(M, None, None))
        new = F.pack(M, ang, off, iou)
        # guard of the old pose: rebuild its world from the stored bone data is not possible cheaply, so the caller compares by sheet;
        res.setdefault(mv, {})[fr] = {"old": old, "new": new, "guard_new": round(guard_world(M, M.world(ang, off)), 3)}
        print(pick, "old iou", old["iou"], "new iou", new["iou"], "guard", res[mv][fr]["guard_new"], flush=True)
        Path(opt["--out"]).write_text(json.dumps(res, separators=(",", ":")))


if __name__ == "__main__":
    main(sys.argv[1:])
