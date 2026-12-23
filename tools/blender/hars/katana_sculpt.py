"""Katana (FIGHTR5) true-3D build hook, exec'd into build_har.py globals.

CLEAN BUILD: hand-authored low-poly parts in hars/katana_parts.py (sculpt_clean.writer), measured on the
MECHLAB.BK turntable (anim 20) and fitted per part on all 20 views (katana_tune.json via parts_fit.py).
The hull (hars/katana_hull.npz, `sculpt_hull.py carve katana auto 15 1`) only gives the hull->model scale/offset.
The older sculpt_kit lofts (crown/spike hooks) are superseded by the parts file.
"""
import sys as _sys
from pathlib import Path as _Path

_sys.path.insert(0, str(_Path(__file__).resolve().parent if "__file__" in globals() else "tools/blender"))
import sculpt_hull  # noqa: E402
import sculpt_clean  # noqa: E402


def post_build(rig, info, spec):
    spec.setdefault("har", HAR)  # noqa: F821  (build_har.py global)
    # the torso-derived scale gave 64.3 px (idle renders ~0.84x the fight sprite height): set it explicitly
    sculpt_hull.hull_build_tpose(rig, info, spec, height_px=76.5, writer=sculpt_clean.writer(HAR))  # noqa: F821
