"""Jaguar (FIGHTR0) true-3D build for the three-quarter view (feat/three-quarter).

Blueprint tracing from the MECHLAB.BK turntable (anim 15): the 20 calibrated views (18 deg steps, camera
~15 deg down) are carved into a visual hull (hars/jaguar_hull.npz; regenerate with
`uv run -q --no-project --with numpy python tools/blender/sculpt_hull.py carve jaguar auto 15 1`), so every
part's outline in every view comes from the sprite pixels, and the paint channels are voted from the
pixels' colour regions. The hull keeps its MECHLAB proportions; the skeleton is re-placed inside it and the
MECHLAB T-pose is the rest pose (sculpt_hull.hull_build_tpose). Fight poses come from the 3D pose library
(fit_pose_library_3d.py) solved with the model yawed like the sprites (data/hars/jaguar/view.json).
"""
import sys as _sys
from pathlib import Path as _Path

_sys.path.insert(0, str(_Path(__file__).resolve().parent if "__file__" in globals() else "tools/blender"))
import sculpt_hull  # noqa: E402


def post_build(rig, info, spec):
    spec.setdefault("har", HAR)  # noqa: F821  (build_har.py global)
    sculpt_hull.hull_build_tpose(rig, info, spec, smooth=12, decimate=0.04, min_faces=300, mesh_vox=1.0)
