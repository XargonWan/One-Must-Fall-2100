"""Blueprint tracing over the MECHLAB.BK turntable sprites (owner's method: model like over blueprints).

Every MECHLAB frame is a calibrated reference view (sculpt_hull.project: 18 deg steps, camera looking down
`elev`, rotation axis column `ax`). A part is built the way a modeler traces blueprints:

1. part region: the hull voxels the skeleton assigns to a bone (nearest bone segment), boxed (AABB in the
   hull frame) - or an explicit box from the HAR's sculpt hook (ears, spikes, claws ...);
2. per view: the sprite mask inside the box's projected rectangle is traced into polygon loops (pixel
   boundary chained, Douglas-Peucker simplified: the OUTLINE, holes included) and extruded along that view's
   camera ray into a prism;
3. part = box INTERSECT all prisms (exact boolean): crisp planar faces where the sprite has straight edges,
   the part's outline matches the sprite in every traced view;
4. surface: limited dissolve into few large flat facets, flat shading / hard edges everywhere (the 1994
   pre-renders are low-poly faceted plates: no subdivision, no smoothing), optional tiny highlight bevel;
5. paint (INTERNAL edges): faces are refined adaptively where the colour regions of the sprite change
   (panel/colour boundaries, emblem, joints), each face takes the channel (P/S/T/#) of the pixel it projects
   to in the most frontal unoccluded view (z-buffer from the hull), then same-channel coplanar faces are
   merged again.

Used from a <har>_sculpt.py hook:
    sculpt_hull.hull_build_tpose(rig, info, spec, writer=sculpt_trace.writer(har, extra_parts=..., ...))
"""
from __future__ import annotations

import math

import numpy as np

import sculpt_hull as H

CH_RGBA = {1: (1, 0, 0, 1), 2: (0, 1, 0, 1), 3: (0, 0, 1, 1), 4: (0, 0, 0, 1), 0: (0, 0, 0, 1), 5: (1, 1, 1, 1),
           6: (0.5, 1, 0, 1),  # 6 = glow (crystal/eyes): secondary hue + glow flag (r 0.5)
           7: (0.35, 0.35, 0.35, 1)}  # 7 = BORE: dark hollow interior (nozzles), grey ~0.1 after the glTF export
CH_RGBA[9] = (0.62, 0, 0, 1)  # 9 = RED: fixed dark glossy red (Nova head fins), r ~0.34 after the glTF export, g = b = 0
CH_RGBA[10] = (0, 0, 0.62, 1)  # 10 = NAVY: fixed dark navy (Nova pods/spikes), b ~0.34 after the glTF export, r = g = 0
CH_RGBA[11] = (0.55, 0.45, 0.72, 1)  # 11 = VIOLET: fixed steel-violet (Nova dome), ~(0.26,0.17,0.48) after the glTF export
CH_RGBA[8] = (0.62, 0.62, 0.62, 1)  # 8 = STEEL: fixed light metal (joint balls), grey ~0.34 after the glTF export


# ---------------------------------------------------------------- 2D: outline tracing
def trace_loops(mask):
    """Pixel-boundary loops of a boolean mask (corner coordinates x=col, y=row); interior on one side,
    holes come out with the opposite winding."""
    h, w = mask.shape
    m = np.pad(mask, 1)
    nxt = {}
    rs, cs = np.nonzero(mask)
    for r, c in zip(rs, cs):
        R, C = r + 1, c + 1
        if not m[R - 1, C]:
            nxt.setdefault((c + 1, r), []).append((c, r))
        if not m[R + 1, C]:
            nxt.setdefault((c, r + 1), []).append((c + 1, r + 1))
        if not m[R, C - 1]:
            nxt.setdefault((c, r), []).append((c, r + 1))
        if not m[R, C + 1]:
            nxt.setdefault((c + 1, r + 1), []).append((c + 1, r))
    loops = []
    while nxt:
        start = next(iter(nxt))
        loop = [start]
        cur = start
        while True:
            outs = nxt.get(cur)
            if not outs:
                break
            nx = outs.pop()
            if not outs:
                del nxt[cur]
            if nx == start:
                break
            loop.append(nx)
            cur = nx
        if len(loop) >= 4:
            loops.append(np.array(loop, float))
    return loops


def _dp(pts, eps):
    if len(pts) < 3:
        return pts
    a, b = pts[0], pts[-1]
    ab = b - a
    n = np.linalg.norm(ab)
    if n < 1e-9:
        d = np.linalg.norm(pts - a, axis=1)
    else:
        d = np.abs(ab[0] * (pts[:, 1] - a[1]) - ab[1] * (pts[:, 0] - a[0])) / n
    i = int(d.argmax())
    if d[i] > eps:
        return np.vstack([_dp(pts[:i + 1], eps)[:-1], _dp(pts[i:], eps)])
    return np.vstack([a, b])


def simplify(loop, eps=0.55):
    """Closed-loop Douglas-Peucker (pixel staircases -> straight/diagonal blueprint edges)."""
    i0 = 0
    i1 = int(np.linalg.norm(loop - loop[0], axis=1).argmax())
    p1 = _dp(loop[i0:i1 + 1], eps)
    p2 = _dp(np.vstack([loop[i1:], loop[:1]]), eps)
    out = np.vstack([p1[:-1], p2[:-1]])
    return out if len(out) >= 3 else loop


def signed_area(p):
    x, y = p[:, 0], p[:, 1]
    return 0.5 * float(np.sum(x * np.roll(y, -1) - np.roll(x, -1) * y))


# ---------------------------------------------------------------- camera (inverse of sculpt_hull.project)
def unproject(u, v, depth, k, ax, phi, Y0=60.0):
    th = H.SIGN * math.radians(18 * k)
    c, s = math.cos(th), math.sin(th)
    qy = u - ax
    vup = Y0 - v
    qx = depth * math.cos(phi) - vup * math.sin(phi)
    z = vup * math.cos(phi) + depth * math.sin(phi)
    return np.stack([c * qx + s * qy, -s * qx + c * qy, z], -1)


def view_dir(k, phi):
    th = H.SIGN * math.radians(18 * k)
    c, s = math.cos(th), math.sin(th)
    return np.array([c * math.cos(phi), -s * math.cos(phi), math.sin(phi)])


class Views:
    def __init__(self, har, Ph):
        d = np.load(H.ROOT / f"tools/blender/hars/{har}_hull.npz")
        self.ax, self.phi = float(d["ax"]), math.radians(float(d["elev"]))
        self.views = H.load_views(har)
        self.zbuf = []
        for k, x0, y0, m in self.views:  # frontmost hull depth per pixel (occlusion test for painting)
            u, v, dd = H.project(Ph, k, self.ax, self.phi)
            cu, cv = np.floor(u - x0).astype(int), np.floor(v - y0).astype(int)
            ok = (cu >= 0) & (cu < m.shape[1]) & (cv >= 0) & (cv < m.shape[0])
            zb = np.full(m.shape, -1e9)
            np.maximum.at(zb, (cv[ok], cu[ok]), dd[ok])
            self.zbuf.append(zb)
        self.dirs = np.array([view_dir(k, self.phi) for k, *_ in self.views])

    def channels(self, P, N):
        """Channels of hull-frame points P (n,3) with normals N (n,3): per point the most frontal unoccluded
        view that covers it (0 = none)."""
        P, N = np.asarray(P, float), np.asarray(N, float)
        out = np.zeros(len(P), np.int64)
        dots = N @ self.dirs.T
        order = np.argsort(-dots, 1)
        rows = np.arange(len(P))
        for rank in range(6):
            todo = out == 0
            if not todo.any():
                break
            vi = order[:, rank]
            for i in np.unique(vi[todo]):
                sel = todo & (vi == i) & (dots[rows, i] > 0.05)
                if not sel.any():
                    continue
                k, x0, y0, m = self.views[i]
                u, v, dd = H.project(P[sel], k, self.ax, self.phi)
                cu, cv = np.floor(u - x0).astype(int), np.floor(v - y0).astype(int)
                ok = (cu >= 0) & (cu < m.shape[1]) & (cv >= 0) & (cv < m.shape[0])
                ok[ok] &= dd[ok] >= self.zbuf[i][cv[ok], cu[ok]] - 2.0
                ch = np.zeros(sel.sum(), np.int64)
                ch[ok] = m[cv[ok], cu[ok]]
                out[np.nonzero(sel)[0]] = ch
        return out


# ---------------------------------------------------------------- Blender: prisms + boolean
def _prism_mesh(name, loops_uv, k, ax, phi, D=90.0):
    import bpy
    verts, faces = [], []
    for lp in loops_uv:
        n = len(lp)
        b = len(verts)
        near = unproject(lp[:, 0], lp[:, 1], np.full(n, D), k, ax, phi)
        far = unproject(lp[:, 0], lp[:, 1], np.full(n, -D), k, ax, phi)
        verts += [tuple(p) for p in near] + [tuple(p) for p in far]
        faces.append(tuple(b + i for i in range(n)))
        faces.append(tuple(b + n + i for i in reversed(range(n))))
        for i in range(n):
            j = (i + 1) % n
            faces.append((b + j, b + i, b + n + i, b + n + j))
    V = np.array(verts)
    vol = 0.0
    for f in faces:  # signed volume -> consistent outward normals
        a = V[f[0]]
        for i in range(1, len(f) - 1):
            vol += np.dot(a, np.cross(V[f[i]], V[f[i + 1]]))
    if vol < 0:
        faces = [tuple(reversed(f)) for f in faces]
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.validate()
    ob = bpy.data.objects.new(name, me)
    return ob


def _box(name, lo, hi):
    import bpy
    x0, y0, z0 = lo
    x1, y1, z1 = hi
    v = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    me = bpy.data.meshes.new(name)
    me.from_pydata(v, [], f)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def traced_part(name, V, lo, hi, eps=0.55, views=None, dilate=0, soft=1):
    """Box [lo, hi] (hull frame) intersected with the extruded traced outline of every view.
    soft: extra mask dilation of the oblique views, so they only chamfer the corners left by the
    front/side/back blueprints instead of chewing facets from pixel inconsistencies."""
    import bpy
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    corners = np.array([[x, y, z] for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])])
    coll = bpy.data.collections.new(name + "_prisms")
    for k, x0, y0, m in V.views:
        if views is not None and k not in views:
            continue
        u, v, _ = H.project(corners, k, V.ax, V.phi)
        c0, c1 = int(math.floor(u.min() - x0)) - 2, int(math.ceil(u.max() - x0)) + 2
        r0, r1 = int(math.floor(v.min() - y0)) - 2, int(math.ceil(v.max() - y0)) + 2
        crop = np.zeros((r1 - r0, c1 - c0), bool)
        rr0, rr1, cc0, cc1 = max(r0, 0), min(r1, m.shape[0]), max(c0, 0), min(c1, m.shape[1])
        if rr1 <= rr0 or cc1 <= cc0:
            continue
        crop[rr0 - r0:rr1 - r0, cc0 - c0:cc1 - c0] = m[rr0:rr1, cc0:cc1] > 0
        for _ in range(dilate if k in (0, 5, 10, 15) else dilate + soft):
            g = crop.copy()
            g[1:] |= crop[:-1]; g[:-1] |= crop[1:]; g[:, 1:] |= crop[:, :-1]; g[:, :-1] |= crop[:, 1:]
            crop = g
        if crop.all():
            continue
        if not crop.any():
            return None
        loops = [simplify(lp, eps) for lp in trace_loops(crop)]
        loops = [lp for lp in loops if abs(signed_area(lp)) > 0.6]
        if not loops:
            return None
        uv = [np.stack([lp[:, 0] + x0 + c0, lp[:, 1] + y0 + r0], 1) for lp in loops]
        coll.objects.link(_prism_mesh(f"{name}_v{k:02d}", uv, k, V.ax, V.phi))
    ob = _box(name, lo, hi)
    if coll.objects:
        mod = ob.modifiers.new("trace", "BOOLEAN")
        mod.operation, mod.operand_type, mod.collection, mod.solver = "INTERSECT", "COLLECTION", coll, "EXACT"
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.modifier_apply(modifier="trace")
    for o in list(coll.objects):
        bpy.data.meshes.remove(o.data)
    bpy.data.collections.remove(coll)
    if len(ob.data.polygons) < 4:
        bpy.data.objects.remove(ob)
        return None
    return ob


def finish_part(ob, V, bevel=0.0, refine=3, min_area=0.3):
    """Clean metal surface + paint traced from the sprite colour regions. Returns per-face channels."""
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.02)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(8), verts=bm.verts, edges=bm.edges)
    if bevel > 0:
        sharp = [e for e in bm.edges if e.is_manifold and e.calc_face_angle(0) > math.radians(40)]
        try:
            bmesh.ops.bevel(bm, geom=sharp, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True,
                            profile=0.5)
        except Exception as ex:  # boolean topology can defeat the bevel: keep the crisp part
            print("TRACE bevel skipped", ob.name, ex)
    bmesh.ops.triangulate(bm, faces=bm.faces)

    def samp_all(faces):
        P, N, own = [], [], []
        for j, f in enumerate(faces):
            n = np.array(f.normal)
            c = np.array(f.calc_center_median())
            for p in [c] + [c + 0.7 * (np.array(v.co) - c) for v in f.verts]:
                P.append(p)
                N.append(n)
                own.append(j)
        ch = V.channels(P, N) if P else []
        res = [[] for _ in faces]
        for j, c in zip(own, ch):
            res[j].append(int(c))
        return res
    for _ in range(refine):
        fs = list(bm.faces)
        todo = [f for f, c in zip(fs, samp_all(fs)) if f.calc_area() > min_area and len(set(c)) > 1]
        if not todo:
            break
        edges = list({e for f in todo for e in f.edges})
        bmesh.ops.subdivide_edges(bm, edges=edges, cuts=1, use_grid_fill=True)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    fs = list(bm.faces)
    for f, cs in zip(fs, samp_all(fs)):
        cs = [c for c in cs if c] or [0]
        f.material_index = max(set(cs), key=cs.count)
    # unpainted (no view saw it): take the neighbours' majority
    for _ in range(3):
        for f in bm.faces:
            if f.material_index == 0:
                nb = [g.material_index for e in f.edges for g in e.link_faces if g is not f and g.material_index]
                if nb:
                    f.material_index = max(set(nb), key=nb.count)
    for f in bm.faces:  # isolated speckles
        nb = [g.material_index for e in f.edges for g in e.link_faces if g is not f]
        if nb and f.material_index not in nb and nb.count(nb[0]) == len(nb):
            f.material_index = nb[0]
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(1), verts=bm.verts, edges=bm.edges,
                             delimit={"MATERIAL"})
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bm.to_mesh(ob.data)
    bm.free()
    return [p.material_index or 3 for p in ob.data.polygons]


def append_part(rig, info, comp, bone, ob, chs, s, off, sharp_deg=35, smooth=False, pid=0):
    """Move a finished hull-frame part into the model frame and append it to its component mesh."""
    import bmesh
    import bpy
    from mathutils import Vector
    tgt = bpy.data.objects[info[comp]["mesh"]]
    bm = bmesh.new()
    bm.from_mesh(tgt.data)
    col = (bm.loops.layers.color.get("paint") or bm.loops.layers.float_color.get("paint")
           or bm.loops.layers.color.new("paint"))
    chl = bm.faces.layers.int.get("ch") or bm.faces.layers.int.new("ch")
    dl = bm.verts.layers.deform.verify()
    vg = tgt.vertex_groups.get(bone) or tgt.vertex_groups.new(name=bone)
    vm = []
    for v in ob.data.vertices:
        nv = bm.verts.new(Vector(np.array(v.co) * s + off))
        nv[dl][vg.index] = 1.0
        vm.append(nv)
    new_faces = []
    for p, c in zip(ob.data.polygons, chs):
        try:
            f = bm.faces.new([vm[i] for i in p.vertices])
        except ValueError:
            continue
        f.smooth = bool(smooth)  # smooth=True: smooth shading, edges folding > sharp_deg stay crisp
        f[chl] = c
        for lp in f.loops:
            r_, g_, b_, _a = CH_RGBA[c]
            lp[col] = (r_, g_, b_, pid / 255.0 if pid else _a)  # alpha = part id / 255 (docs/design/HAR_MATERIALS.md)
        new_faces.append(f)
    bm.normal_update()
    for f in new_faces:
        for e in f.edges:
            if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(sharp_deg):
                e.smooth = False
    bm.to_mesh(tgt.data)
    bm.free()
    tgt.data.color_attributes.active_color_name = "paint"
    tgt.data.color_attributes.render_color_index = tgt.data.color_attributes.find("paint")
    if bone not in info[comp]["bones"]:
        info[comp]["bones"] = sorted(set(info[comp]["bones"]) | {bone})
    bpy.data.objects.remove(ob)


def writer(har, extra_parts=(), skip=(), pad=0.6, eps=0.8, bevel=0.0, box_override=None,
           views=(0, 5, 10, 15, 3, 8, 13, 18), square_arms=True):
    """sculpt_hull.hull_build_tpose writer: one traced part per bone (box = AABB of the bone's hull voxels,
    optionally overridden {bone: (lo, hi)}), plus extra traced parts [(name, bone, lo, hi)] for details the
    per-bone boxes would merge (ears, spikes, claws). Boxes are in the hull frame (MECHLAB px, z up)."""
    def run(rig, info, ctx):
        import bpy
        Ph, asg, s, off = ctx["Ph"], ctx["asg"], ctx["s"], ctx["off"]
        b2c = {b: comp for comp, ci in info.items() for b in ci["bones"]}
        for comp, ci in info.items():  # wipe generic geometry
            me = bpy.data.objects[ci["mesh"]].data
            me.clear_geometry()
        for pb in rig.pose.bones:
            pb.rotation_quaternion = (1, 0, 0, 0)
            pb.location = (0, 0, 0)
        bpy.context.view_layer.update()
        V = Views(har, Ph)
        J = {k: [(np.asarray(v[0]) - off) / s, (np.asarray(v[1]) - off) / s] for k, v in ctx["J"].items()}
        parents = {pb.name: (pb.parent.name if pb.parent else None) for pb in rig.pose.bones}
        has_child = {p for c, p in parents.items() if p and not c.startswith("x_")}
        sh_y = min(abs(J[f"upperarm_{x}"][0][1]) for x in "lr") if "upperarm_l" in J else 1e9
        parts = []
        for b in sorted(set(asg)):
            if b in skip or b not in b2c or b.startswith("x_"):
                continue
            Q = Ph[asg == b]
            if len(Q) < 8:
                continue
            lo, hi = Q.min(0) - pad, Q.max(0) + pad
            # clip the box to the bone's joint slab along its main axis, so parts do not swallow their
            # neighbours' volume (the free end of a chain keeps the voxel extent)
            h, t = J[b]
            a = int(np.argmax(np.abs(t - h)))
            s0, s1 = sorted((h[a], t[a]))
            free_hi = (t[a] >= h[a]) and b not in has_child
            free_lo = (t[a] < h[a]) and b not in has_child
            if not free_lo:
                lo[a] = max(lo[a], s0 - pad)
            if not free_hi:
                hi[a] = min(hi[a], s1 + pad)
            if a == 2 and b.split("_")[0] in ("pelvis", "spine", "chest", "neck", "head"):
                lo[1], hi[1] = max(lo[1], -sh_y - pad), min(hi[1], sh_y + pad)
            opts = {}
            if square_arms and b.split("_")[0] in ("upperarm", "forearm", "hand"):
                # T-pose arms run along Y: the side views see them end-on through the perspective lens and
                # shave them; trace the front/back outline and make the depth equal to the traced height
                # (round arm), obliques only chamfer the corners
                cx, hz = float(Q[:, 0].mean()), 0.6 * (hi[2] - lo[2]) / 2  # oval: shallower than tall
                lo[0], hi[0] = cx - hz, cx + hz
                opts = {"views": (0, 10, 3, 8, 13, 18), "soft": 2}
            if box_override and b in box_override:
                lo, hi = box_override[b]
            parts.append((f"tr_{b}", b, lo, hi, opts))
        parts += list(extra_parts)
        stats = {}
        for part in parts:
            name, b, lo, hi = part[:4]
            opts = dict(eps=eps, views=views)
            opts.update(part[4] if len(part) > 4 else {})
            print("TRACE part", name, flush=True)
            ob = traced_part(name, V, lo, hi, **opts)
            if ob is None:
                print("TRACE empty", name)
                continue
            chs = finish_part(ob, V, bevel=bevel)
            stats[name] = len(chs)
            append_part(rig, info, b2c.get(b, next(iter(info))), b, ob, chs, s, off)
        for comp, ci in info.items():
            ob = bpy.data.objects[ci["mesh"]]
            at = ob.data.attributes.get("ch")
            if at is not None:
                names = {1: "primary", 2: "secondary", 3: "tertiary", 4: "fixed"}
                cnt = {}
                for d in at.data:
                    k = names.get(d.value, "fixed")
                    cnt[k] = cnt.get(k, 0) + 1
                ci["faces_per_channel"] = cnt
        print("TRACE parts", len(stats), "faces", sum(stats.values()), stats)
    return run
