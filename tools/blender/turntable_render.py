"""Turntable validation: render a built HAR in the MECHLAB T-pose from 20 angles (18 deg steps).

    blender -b build/<har>/<har>.blend -P tools/blender/turntable_render.py -- <out_dir> [sign]

Bones are aimed to a T-pose (arms along depth, legs down, spine up; head/feet/x_* bones follow their
parent), then the model spins about Z with an orthographic camera in front (frame 0 = facing camera,
like MECHLAB.BK anim 15+har_id). Compare with tools/comparison/turntable_compare.py.
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = Path(ARGS[0]).resolve()
SIGN = float(ARGS[1]) if len(ARGS) > 1 else 1.0
# optional MECHLAB camera emulation (defaults keep the original ortho, level camera):
#   ELEV = camera elevation in degrees, DIST = perspective camera distance in model heights (0 = ortho)
ELEV = float(ARGS[2]) if len(ARGS) > 2 else 0.0
DIST = float(ARGS[3]) if len(ARGS) > 3 else 0.0
OUT.mkdir(parents=True, exist_ok=True)

rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
rig.animation_data_clear() if rig.animation_data else None
AIM = {"pelvis": (0, 0, 1), "spine": (0, 0, 1), "chest": (0, 0, 1), "neck": (0, 0, 1), "head": (0, 0, 1)}
for s, dy in (("l", 1), ("r", -1)):
    for b in ("upperarm", "forearm", "hand"):
        AIM[f"{b}_{s}"] = (0, dy, 0)
    AIM[f"shoulder_{s}"] = (0, dy, -0.35)  # shoulders sit below the neck joint
    AIM[f"thigh_{s}"] = (0, 0.08 * dy, -1)
    AIM[f"shin_{s}"] = (0, 0, -1)
    AIM[f"foot_{s}"] = (1, 0, -0.25)
# weapon blades carried at the wrists stand upright in the MECHLAB T-pose (Katana)
for b in rig.pose.bones:
    if b.name.startswith("x_") and "blade" in b.name:
        AIM[b.name] = (0, 0, 1)
# per-HAR overrides: tools/blender/hars/<har>.json "turntable_aim": {bone: [x, y, z]} (e.g. Thorn's
# forearms hang down in its MECHLAB pose)
_spec = Path(__file__).resolve().parent / "hars" / f"{rig.name.removesuffix('_rig')}.json"
import json

if _spec.exists():
    for k, v in json.loads(_spec.read_text()).get("turntable_aim", {}).items():
        if v is None:  # null: keep the rest orientation relative to the parent (e.g. Flail's level body)
            AIM.pop(k, None)
        else:
            AIM[k] = tuple(v)


def depth(pb):
    n = 0
    while pb.parent:
        pb, n = pb.parent, n + 1
    return n


for pb in rig.pose.bones:
    pb.rotation_mode = "QUATERNION"
    pb.rotation_quaternion = (1, 0, 0, 0)
    pb.location = (0, 0, 0)
bpy.context.view_layer.update()
for pb in sorted(rig.pose.bones, key=depth):
    if pb.name not in AIM:
        continue
    cur = pb.matrix.copy()
    d_now = (cur.to_3x3() @ Vector((0, 1, 0))).normalized()
    q = d_now.rotation_difference(Vector(AIM[pb.name]).normalized())
    m = Matrix.Translation(cur.translation) @ q.to_matrix().to_4x4() @ Matrix.Translation(-cur.translation) @ cur
    pb.matrix = m
    bpy.context.view_layer.update()

# per-HAR "turntable_shift": {bone: [dx, dy, dz]} in sprite px (x forward, y depth, z up), applied after aiming:
# the fight rig is fitted to 3/4 drawings, so limbs that sit side by side in the MECHLAB pose (hips, shoulders)
# can be spread along X in the rest pose.
SHIFT = json.loads(_spec.read_text()).get("turntable_shift", {}) if _spec.exists() else {}
for name, (dx, dy, dz) in SHIFT.items():
    pb = rig.pose.bones.get(name)
    if pb is None:
        continue
    m = pb.matrix.copy()
    m.translation += rig.matrix_world.inverted().to_3x3() @ (Vector((dx, dy, dz)) * 0.05)
    pb.matrix = m
    bpy.context.view_layer.update()
meshes = [o for o in bpy.data.objects if o.type == "MESH"]
deps = bpy.context.evaluated_depsgraph_get()
pts = []
for o in meshes:
    ev = o.evaluated_get(deps)
    me = ev.to_mesh()
    pts += [o.matrix_world @ v.co for v in me.vertices]
    ev.to_mesh_clear()
lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
ctr = (lo + hi) / 2
pivot = bpy.data.objects.new("tt_pivot", None)
bpy.context.scene.collection.objects.link(pivot)
pivot.location = (ctr.x, ctr.y, 0)
rig.parent = pivot
rig.matrix_parent_inverse = pivot.matrix_world.inverted()

scn = bpy.context.scene
cam = bpy.data.objects.new("tt_cam", bpy.data.cameras.new("tt_cam"))
size = max(hi.z - lo.z, (hi - lo).length * 0.8) * 1.05
scn.collection.objects.link(cam)
e = math.radians(ELEV)
if DIST > 0:
    cam.data.type = "PERSP"
    dist = DIST * (hi.z - lo.z)
    cam.data.angle = 2 * math.atan(size * 0.6 / dist)
else:
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = size
    dist = 30
cam.location = (ctr.x + dist * math.cos(e), ctr.y, ctr.z + dist * math.sin(e))
cam.rotation_euler = (math.pi / 2 - e, 0, math.pi / 2)  # looks along -X at the model's front
scn.camera = cam
for rot, e in (((50, 0, 60), 5.0), ((60, 0, 220), 2.0)):
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = e
    sun.rotation_euler = tuple(math.radians(v) for v in rot)
    scn.collection.objects.link(sun)
engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
scn.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in engines else "BLENDER_EEVEE_NEXT"
scn.render.film_transparent = True
scn.render.resolution_x = scn.render.resolution_y = 512
for k in range(20):
    pivot.rotation_euler = (0, 0, SIGN * math.radians(18 * k))
    bpy.context.view_layer.update()
    scn.render.filepath = str(OUT / f"t{k:02d}.png")
    bpy.ops.render.render(write_still=True)
print("TT_OK", OUT)
