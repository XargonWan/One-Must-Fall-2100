"""Render a built HAR in one pose-library pose (format 2) from the yawed in-game camera.

    blender -b <har>.blend -P tools/blender/render_pose3d.py -- <poses.json> <move> <sprite> <out.png> [yaw]

Orthographic side camera (as HarView3D), model turned by yaw (default the library's yaw_deg) toward it.
Output framing: 8 px per sprite px around the sprite frame box, so it overlays the sprite (channels json).
"""
import json
import math
import sys
from pathlib import Path

import bpy
sys.path.insert(0, str(Path(__file__).resolve().parent))
from pose_scale import apply_pose_blender  # noqa: E402
from mathutils import Matrix, Quaternion, Vector

A = sys.argv[sys.argv.index("--") + 1:]
lib = json.loads(Path(A[0]).read_text())
move, spr, out = A[1], A[2], A[3]
yaw = float(A[4]) if len(A) > 4 else float(lib.get("yaw_deg", 0))
PX = 0.05
pose = lib["poses"][move][spr]["b"]
entry = lib["poses"][move][spr]
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
rig.animation_data_clear() if rig.animation_data else None
C = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))  # Blender -> Godot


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
apply_pose_blender(rig, entry, C)
rig.rotation_euler = (0, 0, -math.radians(yaw))
hid = lib["id"]
ch = json.loads(Path(f"reference/local/hars/{hid}/channels/m{int(move):02d}_f{int(spr):02d}.json").read_text())
scn = bpy.context.scene
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.type = "ORTHO"
w, h = ch["w"], ch["h"]
cam.data.ortho_scale = max(w, h) * PX
cx, cz = (ch["x"] + w / 2) * PX, -(ch["y"] + h / 2) * PX
cam.location = (cx, -40, cz)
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
scn.render.resolution_x, scn.render.resolution_y = w * 8, h * 8
cam.data.sensor_fit = "HORIZONTAL" if w >= h else "VERTICAL"
scn.render.filepath = str(Path(out).resolve())
bpy.ops.render.render(write_still=True)
print("POSE3D_OK", out)
