"""Batch version of render_pose3d.py: many pose-library frames in one Blender session.

    blender -b <har>.blend -P tools/blender/render_pose3d_batch.py -- <poses.json> <out_dir> m:f,m:f,... [yaw]

Writes <out_dir>/p3d_m<M>_f<F>.png framed on the sprite box (8 px per sprite px), like render_pose3d.py.
"""
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Quaternion, Vector

A = sys.argv[sys.argv.index("--") + 1:]
lib = json.loads(Path(A[0]).read_text())
odir = Path(A[1]).resolve()
picks = [p.split(":") for p in A[2].split(",")]
yaw = float(A[3]) if len(A) > 3 else float(lib.get("yaw_deg", 0))
PX = 0.05
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
rig.animation_data_clear() if rig.animation_data else None
C = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))  # Blender -> Godot


def depth(pb):
    n = 0
    while pb.parent:
        pb, n = pb.parent, n + 1
    return n


scn = bpy.context.scene
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.type = "ORTHO"
cam.rotation_euler = (math.pi / 2, 0, 0)
scn.collection.objects.link(cam)
scn.camera = cam
for rot, e in (((50, 0, 30), 4.0), ((60, 0, 200), 1.5)):
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = e
    sun.rotation_euler = tuple(math.radians(v) for v in rot)
    scn.collection.objects.link(sun)
engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
scn.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in engines else "BLENDER_EEVEE_NEXT"
scn.render.film_transparent = True
for move, spr in picks:
    p = lib["poses"].get(move, {}).get(spr)
    if p is None:
        print("MISSING", move, spr)
        continue
    pose = p["b"]
    rig.rotation_euler = (0, 0, 0)
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)
    bpy.context.view_layer.update()
    for pb in sorted(rig.pose.bones, key=depth):
        t = pose.get(pb.name)
        if t is None:
            if pb.parent is None:
                continue
            par = pb.parent
            pm = par.matrix @ par.bone.matrix_local.inverted()
            pb.matrix = pm @ pb.bone.matrix_local
        else:
            Rg = Quaternion((t[3], t[0], t[1], t[2])).to_matrix()
            Rb = C.transposed() @ Rg @ C
            d = C.transposed() @ Vector(t[4:7])
            rest = pb.bone.matrix_local
            h = rest.translation
            pb.matrix = Matrix.Translation(h + d) @ Rb.to_4x4() @ Matrix.Translation(-h) @ rest
        bpy.context.view_layer.update()
    rig.rotation_euler = (0, 0, -math.radians(yaw))
    bpy.context.view_layer.update()
    ch = json.loads(Path(f"reference/local/hars/{lib['id']}/channels/m{int(move):02d}_f{int(spr):02d}.json").read_text())
    w, h = ch["w"], ch["h"]
    cam.data.ortho_scale = max(w, h) * PX
    cam.location = ((ch["x"] + w / 2) * PX, -40, -(ch["y"] + h / 2) * PX)
    cam.data.sensor_fit = "HORIZONTAL" if w >= h else "VERTICAL"
    scn.render.resolution_x, scn.render.resolution_y = w * 8, h * 8
    scn.render.filepath = str(odir / f"p3d_m{int(move)}_f{int(spr)}.png")
    bpy.ops.render.render(write_still=True)
print("POSE3D_BATCH_OK", len(picks))
