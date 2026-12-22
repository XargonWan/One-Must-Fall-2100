"""Jaguar blockout generator (Blender 4.x/5.x, run headless):

    blender -b -P tools/blender/build_jaguar_blockout.py -- <out_dir>

Builds separable components (one mesh object per part, rigid-bound to one bone),
an armature whose rest pose is the original idle frame (FIGHTR0.AF move 11 frame 0),
paint-channel vertex colours, then exports GLB + .blend and renders an orthographic
side view at 1 px = 1 sprite pixel for comparison with the original sprite.

Joint positions are measured on the 49x84 idle sprite (x right, y down).
"""
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = Path(ARGS[0] if ARGS else "build/jaguar")
OUT.mkdir(parents=True, exist_ok=True)

PX = 0.05           # metres per sprite pixel
SPRITE_W, SPRITE_H = 49, 84
ORIGIN_X = 25       # sprite x of the ground-centre


def P(x: float, y: float, depth: float = 0.0) -> Vector:
    """Sprite pixel -> Blender (X right, Z up, Y depth; -Y towards camera)."""
    return Vector(((x - ORIGIN_X) * PX, depth * PX, (SPRITE_H - y) * PX))


# Joints in sprite px. Depth: front limbs towards camera (negative), back limbs away.
J = {
    "root": (25, 84), "pelvis": (25, 43), "spine": (25, 29), "chest": (26, 12), "neck": (28, 11),
    "head_top": (28, 0),
    "shoulder_r": (34, 15), "elbow_r": (36, 28), "hand_r": (44, 29), "fist_r": (48, 30),
    "fin_base": (36, 14), "fin_tip": (47, 7), "crest_base": (29, 3), "crest_tip": (36, 2),
    "shoulder_l": (19, 14), "elbow_l": (12, 19), "hand_l": (5, 25), "fist_l": (2, 27),
    "hip_r": (30, 42), "knee_r": (32, 59), "ankle_r": (34, 77), "toe_r": (46, 82),
    "hip_l": (22, 42), "knee_l": (17, 58), "ankle_l": (6, 76), "toe_l": (0, 81),
}
DEPTH = {"r": -6.0, "l": 6.0}

# bone: (head joint, tail joint, parent)
BONES = {
    "root": ("root", "pelvis", None),
    "pelvis": ("pelvis", "spine", "root"),
    "spine": ("spine", "chest", "pelvis"),
    "neck": ("neck", "head_top", "spine"),
}
for s in ("l", "r"):
    BONES |= {
        f"upperarm_{s}": (f"shoulder_{s}", f"elbow_{s}", "spine"),
        f"forearm_{s}": (f"elbow_{s}", f"hand_{s}", f"upperarm_{s}"),
        f"hand_{s}": (f"hand_{s}", f"fist_{s}", f"forearm_{s}"),
        f"thigh_{s}": (f"hip_{s}", f"knee_{s}", "pelvis"),
        f"shin_{s}": (f"knee_{s}", f"ankle_{s}", f"thigh_{s}"),
        f"foot_{s}": (f"ankle_{s}", f"toe_{s}", f"shin_{s}"),
    }

# Paint channels (vertex colour R/G/B = primary/secondary/tertiary, black = fixed metal).
PRIMARY, SECONDARY, TERTIARY, FIXED = (1, 0, 0, 1), (0, 1, 0, 1), (0, 0, 1, 1), (0, 0, 0, 1)

# component: (bone, kind, a, b, width px, depth px, paint)
PARTS = {
    "head": ("neck", "box", "neck", "head_top", 10, 9, PRIMARY),
    "torso": ("spine", "box", "spine", "chest", 20, 14, PRIMARY),
    "fin": ("spine", "box", "fin_base", "fin_tip", 2, 3, SECONDARY),
    "crest": ("neck", "box", "crest_base", "crest_tip", 4, 3, SECONDARY),
    "pelvis": ("pelvis", "box", "pelvis", "spine", 10, 10, SECONDARY),
}
for s in ("l", "r"):
    PARTS |= {
        f"upperarm_{s}": (f"upperarm_{s}", "box", f"shoulder_{s}", f"elbow_{s}", 6 if s == "r" else 9, 7, PRIMARY),
        f"forearm_{s}": (f"forearm_{s}", "box", f"elbow_{s}", f"hand_{s}", 5 if s == "r" else 10, 8, PRIMARY),
        f"hand_{s}": (f"hand_{s}", "box", f"hand_{s}", f"fist_{s}", 4 if s == "r" else 7, 7, TERTIARY),
        f"thigh_{s}": (f"thigh_{s}", "box", f"hip_{s}", f"knee_{s}", 8, 9, PRIMARY),
        f"shin_{s}": (f"shin_{s}", "box", f"knee_{s}", f"ankle_{s}", 7, 8, PRIMARY),
        f"foot_{s}": (f"foot_{s}", "box", f"ankle_{s}", f"toe_{s}", 6, 8, SECONDARY),
        f"joint_knee_{s}": (f"shin_{s}", "sphere", f"knee_{s}", f"knee_{s}", 6, 6, FIXED),
        f"joint_elbow_{s}": (f"forearm_{s}", "sphere", f"elbow_{s}", f"elbow_{s}", 6, 6, FIXED),
    }
COMPONENT_OF = {  # which separable component each mesh belongs to (Tournament Mode swaps)
    "head": "head", "crest": "head", "torso": "torso", "fin": "torso", "pelvis": "pelvis",
    **{f"{p}_{s}": f"{'arm' if p in ('upperarm', 'forearm', 'hand', 'joint_elbow') else 'leg'}_{s}"
       for s in ("l", "r") for p in ("upperarm", "forearm", "hand", "thigh", "shin", "foot", "joint_knee", "joint_elbow")},
}


def joint(name: str) -> Vector:
    x, y = J[name]
    side = name.rsplit("_", 1)[-1]
    return P(x, y, DEPTH.get(side, 0.0) if "_" in name and side in DEPTH else 0.0)


def reset() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_armature() -> bpy.types.Object:
    arm = bpy.data.armatures.new("jaguar_rig")
    obj = bpy.data.objects.new("jaguar_rig", arm)
    bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (h, t, parent) in BONES.items():
        b = arm.edit_bones.new(name)
        b.head, b.tail = joint(h), joint(t)
        if (b.tail - b.head).length < 1e-4:
            b.tail = b.head + Vector((0, 0, 0.05))
        if parent:
            b.parent = arm.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return obj


def paint(obj: bpy.types.Object, rgba: tuple) -> None:
    mesh = obj.data
    attr = mesh.color_attributes.new("paint", "BYTE_COLOR", "CORNER")
    for d in attr.data:
        d.color = rgba


def make_part(name: str, spec: tuple, rig: bpy.types.Object, mat: bpy.types.Material) -> bpy.types.Object:
    bone, kind, a, b, w, d, rgba = spec
    pa, pb = joint(a), joint(b)
    mid = (pa + pb) / 2
    if kind == "sphere":
        bpy.ops.mesh.primitive_uv_sphere_add(radius=w * PX / 2, location=mid, segments=12, ring_count=8)
        obj = bpy.context.active_object
    else:
        length = max((pb - pa).length, PX)
        bpy.ops.mesh.primitive_cube_add(size=1, location=mid)
        obj = bpy.context.active_object
        obj.scale = (w * PX, d * PX, length)
        direction = (pb - pa).normalized() if (pb - pa).length > 1e-5 else Vector((0, 0, 1))
        obj.rotation_mode = "QUATERNION"
        obj.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(direction)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        bev = obj.modifiers.new("bevel", "BEVEL")
        bev.width, bev.segments = PX * 1.2, 2
        bpy.ops.object.modifier_apply(modifier="bevel")
    obj.name = f"{COMPONENT_OF.get(name, name)}__{name}"
    obj.data.materials.append(mat)
    paint(obj, rgba)
    # Rigid binding: parent to bone (no skin weights across component borders).
    obj.parent = rig
    obj.parent_type = "BONE"
    obj.parent_bone = bone
    pbone = rig.data.bones[bone]
    obj.matrix_parent_inverse = (rig.matrix_world @ pbone.matrix_local @
                                 __import__("mathutils").Matrix.Translation((0, pbone.length, 0))).inverted()
    obj["omf_component"] = COMPONENT_OF.get(name, name)
    return obj


def make_material() -> bpy.types.Material:
    mat = bpy.data.materials.new("har_paint")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    vc = nt.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "paint"
    # Preview only: primary grey-blue, secondary dark, tertiary light. Runtime shader recolours.
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(vc.outputs["Color"], sep.inputs["Color"])
    mix = nt.nodes.new("ShaderNodeCombineColor")
    nt.links.new(sep.outputs[0], mix.inputs[0])
    nt.links.new(sep.outputs[1], mix.inputs[1])
    nt.links.new(sep.outputs[2], mix.inputs[2])
    nt.links.new(mix.outputs[0], bsdf.inputs["Base Color"])
    bsdf.inputs["Metallic"].default_value = 0.6
    bsdf.inputs["Roughness"].default_value = 0.45
    return mat


def render_side(path: Path) -> None:
    scn = bpy.context.scene
    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = SPRITE_H * PX
    cam = bpy.data.objects.new("cam", cam_data)
    scn.collection.objects.link(cam)
    cam.location = Vector(((SPRITE_W / 2 - ORIGIN_X) * PX, -20, SPRITE_H / 2 * PX))
    cam.rotation_euler = (math.pi / 2, 0, 0)
    scn.camera = cam
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 4
    sun.rotation_euler = (math.radians(50), 0, math.radians(-30))
    scn.collection.objects.link(sun)
    scn.world = bpy.data.worlds.new("w")
    scn.world.color = (0.05, 0.05, 0.05)
    scn.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in [e.identifier for e in
                        bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_WORKBENCH"
    scn.render.resolution_x = SPRITE_W * 8
    scn.render.resolution_y = SPRITE_H * 8
    scn.render.film_transparent = True
    cam_data.sensor_fit = "VERTICAL"
    scn.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def main() -> None:
    reset()
    rig = make_armature()
    mat = make_material()
    for name, spec in PARTS.items():
        make_part(name, spec, rig, mat)
    bpy.ops.wm.save_as_mainfile(filepath=str((OUT / "jaguar_blockout.blend").resolve()))
    bpy.ops.export_scene.gltf(filepath=str(OUT / "jaguar.glb"), export_format="GLB",
                              export_vertex_color="ACTIVE" if hasattr(bpy.types, "Mesh") else "MATERIAL")
    render_side(OUT / "jaguar_side.png")
    (OUT / "components.json").write_text(json.dumps(
        {"har": "jaguar", "px_to_m": PX, "bones": {k: v[2] for k, v in BONES.items()},
         "components": sorted(set(COMPONENT_OF.values())),
         "meshes": {n: {"component": COMPONENT_OF.get(n, n), "bone": s[0]} for n, s in PARTS.items()}}, indent=1))
    print("JAGUAR_BLOCKOUT_OK", OUT)


main()
