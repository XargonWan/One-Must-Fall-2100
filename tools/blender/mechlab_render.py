"""Render a clean-authored HAR with the EXACT calibrated MECHLAB camera, at MECHLAB frame pixel scale.

    blender -b build/<har>/<har>.blend -P tools/blender/mechlab_render.py -- <out_dir> [supersample=4]

Writes <out_dir>/m<NN>.png (20 views, 320x200 MECHLAB frame x supersample): same projection as
sculpt_hull.project (ortho, 15 deg down, spin about the hull z axis, sign -1, axis column 155.21, row 60 =
hull z 0), so a pixel of the render lands on the same pixel of the turntable sprite (no rescale, no
recentring). Needs rig["hull_s"]/["hull_off"] written by sculpt_clean.writer.
Compare: tools/comparison/parts_overlay.py <har> out.png all 3 --render <out_dir>.
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

ARGS = sys.argv[sys.argv.index("--") + 1:]
# Camera: DEFAULT perspective (the original MECHLAB turntable has slight perspective, fitted on Katana + Jaguar:
# pinhole PERSP_D px from the hull axis plane, principal row PERSP_Y); --ortho = orthographic, --persp D,Y overrides.
PERSP_D, PERSP_Y = 500.0, 30.0
for _i, _a in enumerate(list(ARGS)):
    if _a == "--ortho":
        PERSP_D = 0.0
    elif _a == "--persp" and _i + 1 < len(ARGS) and "," in ARGS[_i + 1]:
        PERSP_D, PERSP_Y = [float(v) for v in ARGS[_i + 1].split(",")]
ARGS = [a for _i, a in enumerate(ARGS) if a not in ("--ortho", "--persp") and not ("," in a and _i and ARGS[_i - 1] == "--persp")]
OUT = Path(ARGS[0]).resolve()
SS = int(ARGS[1]) if len(ARGS) > 1 else 4
OUT.mkdir(parents=True, exist_ok=True)
AX, Y0, PHI, SIGN = 155.21, 60.0, math.radians(15.0), -1.0

rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
if rig.animation_data:
    rig.animation_data_clear()
for pb in rig.pose.bones:
    pb.rotation_mode = "QUATERNION"
    pb.rotation_quaternion = (1, 0, 0, 0)
    pb.location = (0, 0, 0)
s = float(rig["hull_s"])
off = Vector(rig["hull_off"])
pivot = bpy.data.objects.new("mech_pivot", None)
bpy.context.scene.collection.objects.link(pivot)
pivot.location = off
bpy.context.view_layer.update()
rig.parent = pivot
rig.matrix_parent_inverse = pivot.matrix_world.inverted()

scn = bpy.context.scene
cam = bpy.data.objects.new("mech_cam", bpy.data.cameras.new("mech_cam"))
cam.data.sensor_fit = "HORIZONTAL"
cam.data.clip_end = 5000
scn.collection.objects.link(cam)
fwd = Vector((-math.cos(PHI), 0, -math.sin(PHI)))
up = Vector((-math.sin(PHI), 0, math.cos(PHI)))
right = Vector((0, 1, 0))
if PERSP_D:
    # pinhole: scale 1 on the plane through the axis, optical axis through image point (AX, PERSP_Y)
    cam.data.type = "PERSP"
    cam.data.sensor_width = 32.0
    cam.data.lens = PERSP_D / 320.0 * 32.0
    cam.data.shift_x = -(AX - 160) / 320.0
    cam.data.shift_y = (PERSP_Y - 100) / 320.0
    centre = off + s * (up * (Y0 - PERSP_Y))
    cam.location = centre - fwd * PERSP_D * s
else:
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 320 * s
    # image centre (160, 100): qy = 160 - AX, vup = Y0 - 100
    centre = off + s * (right * (160 - AX) + up * (Y0 - 100))
    cam.location = centre - fwd * 200 * s
cam.rotation_euler = (math.pi / 2 - PHI, 0, math.pi / 2)
scn.camera = cam
for rot, e in (((50, 0, 60), 5.0), ((60, 0, 220), 2.0)):
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = e
    sun.rotation_euler = tuple(math.radians(v) for v in rot)
    scn.collection.objects.link(sun)
engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
scn.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in engines else "BLENDER_EEVEE_NEXT"
scn.render.film_transparent = True
scn.render.resolution_x, scn.render.resolution_y = 320 * SS, 200 * SS
scn.render.pixel_aspect_x = scn.render.pixel_aspect_y = 1
for k in range(20):
    pivot.rotation_euler = (0, 0, SIGN * math.radians(18 * k))
    bpy.context.view_layer.update()
    scn.render.filepath = str(OUT / f"m{k:02d}.png")
    bpy.ops.render.render(write_still=True)
print("MECH_OK", OUT)
