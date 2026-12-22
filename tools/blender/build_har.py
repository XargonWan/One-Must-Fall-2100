"""Generic data-driven HAR model builder (Blender 4.x/5.x, headless).

    blender -b -P tools/blender/build_har.py -- <har> <out_dir>

Reads tools/blender/hars/<har>.json (joints measured on the original idle sprite,
lofted armour parts) and reference/local/hars/<id>/channels/*.json (palette
channel maps from tools/blender/sprite_ref.py), then builds:
  * one skinned mesh object per component (head, torso, pelvis, arm_l, ...), every
    vertex weighted 1.0 to exactly one bone (rigid binding, swappable at runtime),
  * the common base skeleton + x_<har>_* extra bones, rest pose = idle sprite,
  * socket_<component> empties at the joint pivots,
  * a `paint` vertex colour mask: R/G/B = primary/secondary/tertiary player-colour
    channels sampled from the original sprite's palette ranges (0x00-0x2F), black = fixed metal,
  * reference pose actions (idle, punch, kick) fitted to original frames by
    har_model.fit_pose, orthographic renders at 8x sprite scale for silhouette_compare,
  * <out>/<har>.glb, <out>/<har>.blend, <out>/components.json, <out>/poses.json.
"""
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import har_model as hm  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
HAR = ARGS[0] if ARGS else "jaguar"
OUT = Path(ARGS[1] if len(ARGS) > 1 else f"build/{HAR}").resolve()
OUT.mkdir(parents=True, exist_ok=True)
NOFIT = "--nofit" in ARGS
SPEC = hm.load(HAR)
PX = hm.PX
CH_RGBA = {"P": (1, 0, 0, 1), "S": (0, 1, 0, 1), "T": (0, 0, 1, 1), "#": (0, 0, 0, 1)}
# Preview only (distinct per channel for review); the runtime shader substitutes the player colours.
PREVIEW = SPEC.get("preview_colors", {"P": [0.50, 0.08, 0.06], "S": [0.72, 0.66, 0.52], "T": [0.12, 0.18, 0.36],
                                      "#": [0.30, 0.30, 0.32]})


def J(name: str) -> Vector:
    return Vector(hm.joint_m(SPEC, name))


# ------------------------------------------------------------------ rig
def make_rig() -> bpy.types.Object:
    arm = bpy.data.armatures.new(f"{HAR}_rig")
    obj = bpy.data.objects.new(f"{HAR}_rig", arm)
    bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    for name in hm.bone_order(SPEC):
        h, t, parent = SPEC["bones"][name]
        b = arm.edit_bones.new(name)
        b.head, b.tail = J(h), J(t)
        if (b.tail - b.head).length < 0.02:
            b.tail = b.head + Vector((0, 0, 0.1))
        b.roll = 0.0
        if parent:
            b.parent = arm.edit_bones[parent]
            b.use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    return obj


# ------------------------------------------------------------------ geometry
def ring(center: Vector, n2: Vector, w: float, d: float, ch: float) -> list[Vector]:
    """Chamfered rectangle (octagon) cross-section: width along n2 (screen plane), depth along Y."""
    y = Vector((0, 1, 0))
    c = min(w, d) * 0.5 * ch
    hw, hd = w / 2, d / 2
    pts2 = [(hw, hd - c), (hw - c, hd), (-hw + c, hd), (-hw, hd - c), (-hw, -hd + c), (-hw + c, -hd), (hw - c, -hd),
            (hw, -hd + c)]
    return [center + n2 * u + y * v for u, v in pts2]


def build_loft(bm, part) -> list:
    (ax, az), (dx, dz), (nx, nz), ln = hm.section_frame(SPEC, part)
    yd = hm.part_depth(SPEC, part)
    n2 = Vector((nx, 0, nz))
    ch = part.get("chamfer", 0.35)
    rings = []
    for s in part["sections"]:
        t, w, d = s[0], s[1], s[2]
        o = s[3] if len(s) > 3 else 0.0
        oy = s[4] if len(s) > 4 else 0.0
        c = Vector(((ax + dx * t * ln + nx * o) * PX, (yd + oy) * PX, (az + dz * t * ln + nz * o) * PX))
        rings.append([bm.verts.new(p) for p in ring(c, n2, w * PX, d * PX, ch)])
    faces = []
    for r0, r1 in zip(rings, rings[1:]):
        for i in range(8):
            faces.append(bm.faces.new((r0[i], r0[(i + 1) % 8], r1[(i + 1) % 8], r1[i])))
    faces.append(bm.faces.new(list(reversed(rings[0]))))
    faces.append(bm.faces.new(rings[-1]))
    # subdivide so the palette-channel mask is sampled at ~2-3 sprite px resolution
    span = max(max(s[1] for s in part["sections"]), (part["sections"][-1][0] - part["sections"][0][0]) * ln)
    cuts = 0 if span < 6 else 1 if span < 14 else 2
    if cuts:
        edges = list({e for f in faces for e in f.edges})
        new = bmesh.ops.subdivide_edges(bm, edges=edges, cuts=cuts, use_grid_fill=True)
        faces = list({f for f in faces if f.is_valid} | {f for f in new["geom"] if isinstance(f, bmesh.types.BMFace)})
        faces = list({f for v in {v for f in faces for v in f.verts} for f in v.link_faces})
    return faces


def build_round(bm, part) -> list:
    c3 = SPEC["J"][part["a"]]
    ox, oz = part.get("off", [0, 0])
    c = Vector(((c3[0] + ox) * PX, (c3[1] + part.get("dy", 0.0)) * PX, (c3[2] + oz) * PX))
    r = part["r"] * PX
    if part["shape"] == "ball":
        ret = bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=r, matrix=Matrix.Translation(c))
    else:  # hinge: cylinder along depth axis with a hub
        mat = Matrix.Translation(c) @ Matrix.Rotation(math.pi / 2, 4, "X")
        ret = bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=r, radius2=r,
                                    depth=part.get("d", 8) * PX, matrix=mat)
        hub = bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=r * 0.45, radius2=r * 0.45,
                                    depth=(part.get("d", 8) + 1.5) * PX, matrix=mat)
        ret["verts"] += hub["verts"]
    vs = set(ret["verts"])
    return [f for f in bm.faces if all(v in vs for v in f.verts)]


# ------------------------------------------------------------------ paint sampling
def ownership():
    """Frontmost part per idle-sprite pixel (lower Y depth = nearer the camera)."""
    ch = SPEC["idle_map"]
    owner = [[-1] * ch["w"] for _ in range(ch["h"])]
    depth = [[1e9] * ch["w"] for _ in range(ch["h"])]
    for i, part in enumerate(SPEC["parts"]):
        dpt = hm.part_depth(SPEC, part) - (0.5 if part.get("shape") in ("hinge", "ball") else 0)
        m = hm.raster(hm.outline2d(SPEC, part), ch["x"], ch["y"], ch["w"], ch["h"])
        for y, row in enumerate(m):
            for x, v in enumerate(row):
                if v and dpt < depth[y][x]:
                    depth[y][x], owner[y][x] = dpt, i
    return owner


def part_default(i: int, part: dict, owner) -> str:
    if "paint" in part:
        return part["paint"]
    if part.get("shape") in ("hinge", "ball"):
        return "#"
    rows = SPEC["idle_map"]["rows"]
    cnt = {}
    for y, r in enumerate(owner):
        for x, o in enumerate(r):
            if o == i and rows[y][x] != ".":
                cnt[rows[y][x]] = cnt.get(rows[y][x], 0) + 1
    return max(cnt, key=cnt.get) if cnt else "T"


def sample(i: int, part: dict, owner, default: str, p: Vector) -> str:
    if "paint" in part or part.get("shape") in ("hinge", "ball") or part.get("uniform"):
        return default
    ch = SPEC["idle_map"]
    px, py = int(math.floor(p.x / PX - ch["x"])), int(math.floor(-p.z / PX - ch["y"]))
    cnt = {}
    for yy in range(py - 2, py + 3):  # 5x5 majority of the pixels this part owns: smooth, no speckle
        for xx in range(px - 2, px + 3):
            if 0 <= yy < ch["h"] and 0 <= xx < ch["w"] and owner[yy][xx] == i and ch["rows"][yy][xx] != ".":
                c = ch["rows"][yy][xx]
                # fixed-palette pixels are mostly effects (sparks, arcs) drawn over armour: low weight
                cnt[c] = cnt.get(c, 0) + (3 if abs(yy - py) + abs(xx - px) <= 1 else 1) * (0.25 if c == "#" else 1)
    if cnt:
        return max(cnt, key=cnt.get)
    return default


# ------------------------------------------------------------------ material
def make_material(name: str) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    vc = nt.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "paint"
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(vc.outputs["Color"], sep.inputs["Color"])
    # base = metal + sum(channel * (preview - metal)); runtime shader replaces previews with player colours
    acc = nt.nodes.new("ShaderNodeRGB")
    acc.outputs[0].default_value = (*PREVIEW["#"], 1)
    cur = acc.outputs[0]
    for k, key in enumerate("PST"):
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        nt.links.new(sep.outputs[k], mix.inputs["Factor"])
        nt.links.new(cur, mix.inputs[6])
        mix.inputs[7].default_value = (*PREVIEW[key], 1)
        cur = mix.outputs[2]
    nt.links.new(cur, bsdf.inputs["Base Color"])
    bsdf.inputs["Metallic"].default_value = 0.4
    bsdf.inputs["Roughness"].default_value = 0.42
    mat["omf_paint_channels"] = "vertex colour 'paint': R=primary G=secondary B=tertiary, black=fixed metal"
    return mat


# ------------------------------------------------------------------ components
def build_components(rig) -> dict:
    owner = ownership()
    comps = {}
    for i, part in enumerate(SPEC["parts"]):
        comps.setdefault(part["component"], []).append((i, part))
    info = {}
    for comp, parts in comps.items():
        mesh = bpy.data.meshes.new(f"{HAR}_{comp}")
        bm = bmesh.new()
        bone_l = bm.verts.layers.int.new("bone")
        ch_l = bm.faces.layers.int.new("ch")
        bone_names = []
        for i, part in parts:
            faces = build_round(bm, part) if part.get("shape") in ("hinge", "ball") else build_loft(bm, part)
            default = part_default(i, part, owner)
            if part["bone"] not in bone_names:
                bone_names.append(part["bone"])
            bi = bone_names.index(part["bone"])
            for f in faces:
                f[ch_l] = "PST#".index(sample(i, part, owner, default, f.calc_center_median())) + 1
                for v in f.verts:
                    v[bone_l] = bi
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        col = bm.loops.layers.color.new("paint")
        face_ch = {}
        for f in bm.faces:
            c = "PST#"[max(f[ch_l], 1) - 1]
            face_ch[f.index] = c
            for lp in f.loops:
                lp[col] = CH_RGBA[c]
        vg_of = {v.index: bone_names[v[bone_l]] for v in bm.verts}
        bm.to_mesh(mesh)
        bm.free()
        mesh.color_attributes.active_color_name = "paint"
        mesh.color_attributes.render_color_index = mesh.color_attributes.find("paint")
        for poly in mesh.polygons:
            poly.use_smooth = False
        obj = bpy.data.objects.new(f"{HAR}_{comp}", mesh)
        bpy.context.scene.collection.objects.link(obj)
        for vi, b in vg_of.items():
            vg = obj.vertex_groups.get(b) or obj.vertex_groups.new(name=b)
            vg.add([vi], 1.0, "REPLACE")
        mod = obj.modifiers.new("rig", "ARMATURE")
        mod.object = rig
        obj.parent = rig
        obj.data.materials.append(make_material(f"{HAR}_{comp}_paint"))
        obj["omf_component"] = comp
        cnt = {}
        for c in face_ch.values():
            cnt[hm.CHANNELS[c]] = cnt.get(hm.CHANNELS[c], 0) + 1
        bones = sorted({p["bone"] for _, p in parts})
        sock_bone = hm.SOCKETS.get(comp, bones[0])
        if sock_bone not in rig.data.bones:
            sock_bone = bones[0]
        emp = bpy.data.objects.new(f"socket_{comp}", None)
        emp.empty_display_size = 0.1
        bpy.context.scene.collection.objects.link(emp)
        emp.parent, emp.parent_type, emp.parent_bone = rig, "BONE", sock_bone
        bl = rig.data.bones[sock_bone]
        emp.matrix_world = rig.matrix_world @ bl.matrix_local
        info[comp] = {"mesh": obj.name, "socket": emp.name, "socket_bone": sock_bone, "bones": bones,
                      "parts": [p["name"] for _, p in parts], "faces_per_channel": cnt,
                      "material": f"{HAR}_{comp}_paint", "stats": {}}
    return info


# ------------------------------------------------------------------ poses / renders
AXIS = Vector((0, -1, 0))  # CCW as seen from the camera (camera at -Y looking +Y)


def apply_pose(rig, angles: dict, offset) -> None:
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)
    for name, a in angles.items():
        pb = rig.pose.bones[name]
        local_axis = pb.bone.matrix_local.to_3x3().inverted() @ AXIS
        pb.rotation_quaternion = Quaternion(local_axis, a)
    root = rig.pose.bones["root"]
    root.location = root.bone.matrix_local.to_3x3().inverted() @ Vector((offset[0] * PX, 0, offset[1] * PX))
    bpy.context.view_layer.update()


def setup_scene():
    scn = bpy.context.scene
    cam_data = bpy.data.cameras.new("ref_cam")
    cam_data.type = "ORTHO"
    cam_data.sensor_fit = "VERTICAL"
    cam = bpy.data.objects.new("ref_cam", cam_data)
    scn.collection.objects.link(cam)
    cam.rotation_euler = (math.pi / 2, 0, 0)
    scn.camera = cam
    for rot, e in (((50, 0, -30), 4.0), ((60, 0, 140), 1.5)):
        sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
        sun.data.energy = e
        sun.rotation_euler = tuple(math.radians(v) for v in rot)
        scn.collection.objects.link(sun)
    scn.world = bpy.data.worlds.new("w")
    scn.world.color = (0.08, 0.08, 0.09)
    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    scn.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in engines else "BLENDER_EEVEE_NEXT"
    scn.render.film_transparent = True
    return cam


def render_frame(cam, ch: dict, path: Path) -> None:
    scn = bpy.context.scene
    scn.render.resolution_x, scn.render.resolution_y = ch["w"] * 8, ch["h"] * 8
    cam.data.ortho_scale = ch["h"] * PX
    cam.location = Vector(((ch["x"] + ch["w"] / 2) * PX, -20, -(ch["y"] + ch["h"] / 2) * PX))
    scn.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def main() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rig = make_rig()
    info = build_components(rig)
    cam = setup_scene()
    poses = {"idle": {"frame": SPEC["idle"], "angles": {}, "offset": [0, 0]}}
    for tag, (mv, fr) in SPEC.get("poses", {}).items():
        ch = hm.load_channels(SPEC, mv, fr)
        if NOFIT and (OUT / "poses.json").exists():
            poses[tag] = json.loads((OUT / "poses.json").read_text())[tag]
            continue
        ang, off, sc = hm.fit_pose(SPEC, ch)
        poses[tag] = {"frame": [mv, fr], "angles": ang, "offset": list(off), "fit_iou_2d": round(sc, 3)}
    rig.animation_data_create()
    results = {}
    for tag, p in poses.items():
        mv, fr = p["frame"]
        ch = SPEC["idle_map"] if tag == "idle" else hm.load_channels(SPEC, mv, fr)
        p["iou_2d"] = round(hm.frame_iou(SPEC, ch, p["angles"], p["offset"]), 3)
        apply_pose(rig, p["angles"], p["offset"])
        act = bpy.data.actions.new(f"ref_{tag}")
        rig.animation_data.action = act
        for pb in rig.pose.bones:
            pb.keyframe_insert("rotation_quaternion", frame=1)
            pb.keyframe_insert("location", frame=1)
        act.use_fake_user = True
        render_frame(cam, ch, OUT / f"{HAR}_{tag}_m{mv:02d}_f{fr:02d}.png")
        results[tag] = p
    apply_pose(rig, {}, (0, 0))
    rig.animation_data.action = None
    (OUT / "poses.json").write_text(json.dumps(results, indent=1))
    for o in list(bpy.data.objects):
        if o.type in ("CAMERA", "LIGHT"):
            bpy.data.objects.remove(o)
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / f"{HAR}.blend"), compress=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{HAR}.glb"), export_format="GLB", export_animations=True,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    comp = {"har": HAR, "har_id": SPEC["id"], "px_to_m": PX, "facing": "+X", "up": "+Z (Blender) / +Y (glTF)",
            "paint": {"attribute": "COLOR_0 (Blender 'paint')", "R": "primary", "G": "secondary", "B": "tertiary",
                      "black": "fixed metal/joints", "source": "original sprite palette indices 0x00-0x0F/0x10-0x1F/0x20-0x2F"},
            "bones": {k: v[2] for k, v in SPEC["bones"].items()},
            "components": info,
            "reference_poses": {k: {"frame": v["frame"], "iou_2d": v["iou_2d"]} for k, v in results.items()}}
    (OUT / "components.json").write_text(json.dumps(comp, indent=1))
    print("HAR_BUILD_OK", HAR, {k: v["iou_2d"] for k, v in results.items()})


main()
