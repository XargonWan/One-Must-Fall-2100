"""Jaguar (FIGHTR0) true-3D build.

CLEAN BUILD (current): hand-authored low-poly parts in hars/jaguar_parts.py (sculpt_clean.writer); the hull
only provides the scale/offset of the hull frame. The traced pipeline below is kept for reference.

Old:, traced over the MECHLAB.BK turntable like blueprints (feat/three-quarter).

The 20 calibrated MECHLAB views (18 deg steps, camera ~15 deg down) are the blueprints. The hull
(hars/jaguar_hull.npz; `uv run -q --no-project --with numpy python tools/blender/sculpt_hull.py carve jaguar auto 15 1`)
only places the skeleton (sculpt_hull.hull_build_tpose: MECHLAB proportions, T-pose = rest) and partitions the
body into per-bone regions; every part's geometry is then traced from the sprite outlines in all views and its
paint from the sprite colour regions (sculpt_trace.py). Fight poses come from the 3D pose library
(fit_pose_library_3d.py, yaw from data/hars/jaguar/view.json).
"""
import sys as _sys
from pathlib import Path as _Path

_sys.path.insert(0, str(_Path(__file__).resolve().parent if "__file__" in globals() else "tools/blender"))
import sculpt_hull  # noqa: E402
import sculpt_trace  # noqa: E402,F401
import sculpt_clean  # noqa: E402

EXTRA = [  # (name, bone, lo, hi[, traced_part opts]) hull-frame boxes (MECHLAB px; x front, y left, z up)
    # shoulder spikes: 1-px blades rising up-out of the shoulders, traced from the front view only (the back
    # view's perspective shifts them and the intersection would erase them), thin in depth, low simplification
    ("spike_l", "chest", (-1.2, 12.0, 41.0), (1.2, 25.0, 51.0), {"eps": 0.35, "views": (0,)}),
    ("spike_r", "chest", (-1.2, -23.0, 41.0), (1.2, -10.0, 51.0), {"eps": 0.35, "views": (0,)}),
]


def post_build(rig, info, spec):
    spec.setdefault("har", HAR)  # noqa: F821  (build_har.py global)
    sculpt_hull.hull_build_tpose(rig, info, spec, writer=sculpt_clean.writer(HAR))  # noqa: F821
