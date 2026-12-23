"""Export a 3D point proxy of a built HAR for the 3D pose fitter (fit_pose_library_3d.py).

    blender -b art_source/blender/<har>.blend -P tools/blender/export_pose_proxy.py -- <out.npz-json>

Rest pose, Blender world metres (X right/facing, Y depth, -Y towards the side camera, Z up).
Surface points are sampled per triangle (spacing ~SPACING m) and assigned to the bone with the largest
vertex weight. Output JSON: {"bones": [..FK order..], "parent": {bone: parent}, "head": {bone: [x,y,z]},
"points": {bone: [[x,y,z], ...]}} (own work, derived from the model only).
"""
import json
import random
import sys
from pathlib import Path

import bpy
from mathutils import Vector

OUT = Path(sys.argv[sys.argv.index("--") + 1])
SPACING = 0.022
random.seed(1)
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
rig.data.pose_position = "REST"
bpy.context.view_layer.update()
deps = bpy.context.evaluated_depsgraph_get()
pts = {}
pch = {}  # paint channel per point (face attribute "ch": 1 P joints, 2 S emblem/eyes, 3 T armour)
for o in bpy.data.objects:
    if o.type != "MESH":
        continue
    groups = {g.index: g.name for g in o.vertex_groups}
    ev = o.evaluated_get(deps)
    me = ev.to_mesh()
    me.calc_loop_triangles()
    mw = o.matrix_world
    cha = me.attributes.get("ch")
    cha = [d.value for d in cha.data] if cha is not None and cha.domain == "FACE" else None

    def bone_of(v, o=o):
        best = max(((groups.get(g.group), g.weight) for g in me.vertices[v].groups if g.group in groups),
                   key=lambda t: t[1], default=(None, 0))
        if best[0] is None and o.parent_type == "BONE":
            return o.parent_bone
        return best[0]

    for t in me.loop_triangles:
        b = bone_of(t.vertices[0])
        if b is None or b not in rig.data.bones:
            continue
        a, c, d = (mw @ me.vertices[i].co for i in t.vertices)
        n = 1 + int(t.area * mw.median_scale ** 2 / SPACING ** 2)
        lst = pts.setdefault(b, [])
        cl = pch.setdefault(b, [])
        chv = cha[t.polygon_index] if cha else 3
        for _ in range(n):
            u, w = random.random(), random.random()
            if u + w > 1:
                u, w = 1 - u, 1 - w
            p = a + (c - a) * u + (d - a) * w
            lst.append([round(p.x, 4), round(p.y, 4), round(p.z, 4)])
            cl.append(chv)
    ev.to_mesh_clear()


def depth(b):
    n = 0
    while b.parent:
        b, n = b.parent, n + 1
    return n


bones = sorted(rig.data.bones, key=depth)
OUT.parent.mkdir(parents=True, exist_ok=True)
OUT.write_text(json.dumps({
    "bones": [b.name for b in bones],
    "parent": {b.name: (b.parent.name if b.parent else None) for b in bones},
    "head": {b.name: [round(v, 5) for v in (rig.matrix_world @ b.head_local)] for b in bones},
    "points": pts, "pch": pch}))
print("PROXY_OK", OUT, sum(len(v) for v in pts.values()))
