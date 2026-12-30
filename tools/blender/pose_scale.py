"""Per-frame optional limb stretch for the Blender-side pose appliers (mirror of HarView3D.apply_stretch).

A pose entry may carry `"scale": {bone: s}`: bone `s` is scaled along its own posed axis (toward its longest rest
child); every child/descendant is shifted by the added length with its own basis untouched (boots, knee blocks keep
their size). Missing/1.0 = no-op, so poses without `scale` render byte-identically.

    from pose_scale import apply_pose_blender
    apply_pose_blender(rig, p["poses"][m][f], C)   # replaces the per-bone matrix loop
"""
from mathutils import Matrix, Quaternion, Vector


def _depth(pb):
    n = 0
    while pb.parent:
        pb, n = pb.parent, n + 1
    return n


def _axis(pb):
    """Rest axis (armature space) toward the longest child, else the bone's own Y."""
    best = None
    for c in pb.children:
        d = c.bone.head_local - pb.bone.head_local
        if best is None or d.length_squared > best.length_squared:
            best = d
    if best is None or best.length_squared < 1e-10:
        return (pb.bone.matrix_local.to_3x3() @ Vector((0, 1, 0))).normalized()
    return best.normalized()


def apply_pose_blender(rig, entry, C):
    pose, scale = entry["b"], entry.get("scale") or {}
    if scale:
        # a stretched parent would hand a NON-UNIFORM scale to its children; Blender cannot store the resulting shear
        # in the child's local basis, so pb.matrix came back skewed (Shadow walk: shin off its foot by ~20 deg).
        # The armature-space matrices below are absolute, so children must not inherit the parent's scale.
        for pb in rig.pose.bones:
            pb.bone.inherit_scale = "NONE"
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)
    import bpy
    bpy.context.view_layer.update()
    um, sh = {}, {}  # unscaled (shifted) matrix and cumulative shift per bone
    for pb in sorted(rig.pose.bones, key=_depth):
        par = pb.parent
        ext = Vector((0, 0, 0))
        if par is not None:
            sp = float(scale.get(par.name, 1.0))
            if abs(sp - 1.0) > 1e-6:
                ax = _axis(par)
                posed = (um[par.name].to_3x3() @ par.bone.matrix_local.to_3x3().inverted() @ ax).normalized()
                along = (pb.bone.head_local - par.bone.head_local).dot(ax)
                ext = posed * (sp - 1.0) * along
        sh[pb.name] = (sh[par.name] if par is not None else Vector((0, 0, 0))) + ext
        t = pose.get(pb.name)
        if t is None:
            if par is None:
                um[pb.name] = pb.matrix.copy()
                continue
            pm = um[par.name] @ par.bone.matrix_local.inverted()
            M = Matrix.Translation(ext) @ (pm @ pb.bone.matrix_local)
        else:
            Rg = Quaternion((t[3], t[0], t[1], t[2])).to_matrix()
            Rb = C.transposed() @ Rg @ C
            d = C.transposed() @ Vector(t[4:7])
            rest = pb.bone.matrix_local
            h = rest.translation
            M = Matrix.Translation(sh[pb.name]) @ Matrix.Translation(h + d) @ Rb.to_4x4() @ Matrix.Translation(-h) @ rest
        um[pb.name] = M
        s = float(scale.get(pb.name, 1.0))
        if abs(s - 1.0) > 1e-6:
            a = (M.to_3x3() @ pb.bone.matrix_local.to_3x3().inverted() @ _axis(pb)).normalized()
            S = Matrix.Identity(3)
            for i in range(3):
                for j in range(3):
                    S[i][j] += (s - 1.0) * a[i] * a[j]
            M = Matrix.Translation(M.translation) @ (S @ M.to_3x3()).to_4x4()
        pb.matrix = M
        bpy.context.view_layer.update()
