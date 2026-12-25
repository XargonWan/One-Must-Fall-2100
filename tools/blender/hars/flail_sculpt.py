"""Flail (FIGHTR7) true-3D build hook, exec'd into build_har.py globals.

CLEAN BUILD: hand-authored low-poly parts in hars/flail_parts.py (sculpt_clean.writer), measured on the
MECHLAB.BK turntable (anim 22). The hull (hars/flail_hull.npz, `sculpt_hull.py carve flail auto 15 1`) only
gives the hull->model scale/offset. The older sculpt_kit hook is superseded.
"""
import sys as _sys
from pathlib import Path as _Path

_sys.path.insert(0, str(_Path(__file__).resolve().parent if "__file__" in globals() else "tools/blender"))
import sculpt_hull  # noqa: E402
import sculpt_clean  # noqa: E402




# the torso-derived default scale is degenerate for Flail (dome body, wheels): standing height in fight px
HEIGHT_PX = 80.0


def post_build(rig, info, spec):
    spec.setdefault("har", HAR)  # noqa: F821  (build_har.py global)
    sculpt_hull.hull_build_tpose(rig, info, spec, height_px=HEIGHT_PX, writer=sculpt_clean.writer(HAR))  # noqa: F821
