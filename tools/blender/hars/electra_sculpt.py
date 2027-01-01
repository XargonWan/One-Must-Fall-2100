"""Electra (FIGHTR4) true-3D build hook, exec'd into build_har.py globals.

CLEAN BUILD: hand-authored low-poly parts in hars/electra_parts.py (sculpt_clean.writer), measured on the
MECHLAB.BK turntable (anim 19). The hull (hars/electra_hull.npz, `sculpt_hull.py carve electra auto 15 1`) only
gives the hull->model scale/offset. The older sculpt_kit hook is superseded.
"""
import sys as _sys
from pathlib import Path as _Path

_sys.path.insert(0, str(_Path(__file__).resolve().parent if "__file__" in globals() else "tools/blender"))
import sculpt_hull  # noqa: E402
import sculpt_clean  # noqa: E402


# explicit standing height in fight px (torso-derived default gave 78; idle sprite 82-83 px)
HEIGHT_PX = 82.0


def post_build(rig, info, spec):
    spec.setdefault("har", HAR)  # noqa: F821  (build_har.py global)
    sculpt_hull.hull_build_tpose(rig, info, spec, height_px=HEIGHT_PX, writer=_write_crystals)  # noqa: F821


def _write_crystals(rig, info, ctx):
    """Keep the old articulation inside the twelve continuous shells."""
    import bpy
    from mathutils import Vector

    sculpt_clean.writer(HAR)(rig, info, ctx)
    offset, scale = Vector(ctx['off']), float(ctx['s'])
    for comp, ci in info.items():
        ci['parts'] = [p['name'] for p in sculpt_clean.PART_TABLE.values() if p['component'] == comp]
        ob = bpy.data.objects[ci['mesh']]
        if not ci['parts']:
            ci['faces_per_channel'] = {}
            continue
        for v in ob.data.vertices:
            group = ob.vertex_groups[v.groups[0].group]
            bone, _, side = group.name.partition('_')
            _, y, z = (v.co - offset) / scale
            target = None
            if bone == 'upperarm' and abs(y) < 10:
                target = 'shoulder_' + side
            elif bone == 'forearm' and abs(y) > 48:
                target = 'hand_' + side
            elif bone == 'shin' and v.co.z < rig.data.bones['foot_' + side].head_local.z:
                target = 'foot_' + side
            elif bone == 'chest' and z < 5:
                target = 'pelvis'
            if target:
                group.remove([v.index])
                dest = ob.vertex_groups.get(target) or ob.vertex_groups.new(name=target)
                dest.add([v.index], 1.0, 'REPLACE')
