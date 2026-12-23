"""Gargoyle (FIGHTR8) sculpt: visual hull of the MECHLAB.BK turntable (anim 23), see sculpt_hull.py.

The 20 turntable silhouettes are carved into a voxel hull (hars/gargoyle_hull.npz, regenerate with
`uv run -q --no-project --with numpy python tools/blender/sculpt_hull.py carve gargoyle 156 15`), split
per bone on the T-posed skeleton and moved back into the rest (idle sprite) pose. The bat wings, which
spread sideways above the arms in the MECHLAB pose, go to the wing bones; everything else to the nearest
bone segment. Paint channels are voted from the turntable pixels.
"""
import sys as _sys
from pathlib import Path as _Path

_sys.path.insert(0, str(_Path(__file__).resolve().parent if "__file__" in globals() else "tools/blender"))
import numpy as _np  # noqa: E402
import sculpt_hull  # noqa: E402


def _classify(Ph, J):
    out = _np.full(len(Ph), "", dtype=object)
    sh_z = J["_arm_z"]
    lat = _np.abs(Ph[:, 1])
    behind = (Ph[:, 0] < J["chest"][0] - 6) & (Ph[:, 2] > J["spine"][2])
    wing = ((lat > 10) & (Ph[:, 2] > sh_z + 4)) | behind
    out[wing & (Ph[:, 1] >= 0)] = "x_gargoyle_wing_l"
    out[wing & (Ph[:, 1] < 0)] = "x_gargoyle_wing_r"
    return out


def post_build(rig, info, spec):
    spec.setdefault("har", HAR)  # noqa: F821  (build_har.py global)
    sculpt_hull.hull_build(rig, info, spec, classify=_classify, scale="fit", idle_carve=2, idle_carve_skip=_WINGS + ("thigh_l", "thigh_r", "shin_l", "shin_r", "foot_l", "foot_r"),
                           joint_balls={"shin_l": 3.0, "shin_r": 3.0, "foot_l": 2.2, "foot_r": 2.2,
                                        "forearm_l": 2.2, "forearm_r": 2.2}, sheet=_WINGS, sheet_px=2.0, leg_fit=True, decimate=0.02, min_faces=0)


_WINGS = ("x_gargoyle_wing_l", "x_gargoyle_wing_r")
