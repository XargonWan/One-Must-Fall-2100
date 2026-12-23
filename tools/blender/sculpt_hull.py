"""Visual-hull sculpting from the MECHLAB.BK turntable (20 views, 18 deg steps).

1) Carve (numpy; plain python with numpy or Blender's python), writes a committed, derived voxel file:
       uv run -q --no-project --with numpy python tools/blender/sculpt_hull.py carve <har> [axis_col] [elev_deg] [tol]
   -> tools/blender/hars/<har>_hull.npz (occupancy grid + paint channel per surface voxel, voted from the
   views where the voxel is frontmost). Needs reference/local/turntable/<har>/ (extract_turntable.py).
   Projection: ortho camera looking down `elev` deg, model spinning about Z (sign -1 = MECHLAB), image
   right = +Y (the HAR's left), frame 0 = facing +X. Same convention as turntable_render.py.
2) Build (inside a <har>_sculpt.py post_build hook): `hull_build(rig, info, spec, classify=None)` poses the rig
   in the turntable T-pose, fits the hull onto the posed skeleton, assigns every voxel to a bone (nearest
   bone segment, optional per-HAR `classify` override), moves it back into the rest (= idle sprite) pose and
   meshes each bone's voxels (points -> volume -> mesh), rigid-weighted, painted from the voted channels.
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
CH = {".": 0, "P": 1, "S": 2, "T": 3, "#": 4}
SIGN = -1.0


# ---------------------------------------------------------------- carving
def load_views(har):
    src = ROOT / f"reference/local/turntable/{har}"
    out = []
    for f in json.loads((src / "index.json").read_text())["frames"]:
        rows = json.loads((src / f"f{f['frame']:02d}.json").read_text())["rows"]
        out.append((f["frame"], f["x"], f["y"], np.array([[CH[c] for c in r] for r in rows], np.int8)))
    return out


def project(P, k, ax, phi, Y0=60.0):
    th = SIGN * math.radians(18 * k)
    c, s = math.cos(th), math.sin(th)
    qx = c * P[:, 0] - s * P[:, 1]
    qy = s * P[:, 0] + c * P[:, 1]
    vup = P[:, 2] * math.cos(phi) - qx * math.sin(phi)
    depth = qx * math.cos(phi) + P[:, 2] * math.sin(phi)  # toward the camera
    return qy + ax, Y0 - vup, depth


def carve(har, ax=None, elev=15.0, res=0.5, tol=1, L=75, Zlo=-40, H=130):
    views = load_views(har)
    phi = math.radians(elev)
    if ax is None:  # rotation axis column: mean bottom-rows centroid over the full turn
        cs = []
        for k, x0, y0, m in views:
            ys, xs = np.nonzero(m[-12:] > 0)
            cs.append(x0 + xs.mean())
        ax = float(np.mean(cs))
    g = np.arange(-L, L, res) + res / 2
    z = np.arange(Zlo, Zlo + H, res) + res / 2
    X, Y, Z = np.meshgrid(g, g, z, indexing="ij")
    P = np.stack([X.ravel(), Y.ravel(), Z.ravel()], 1).astype(np.float32)
    miss = np.zeros(len(P), np.int8)
    for k, x0, y0, m in views:
        u, v, _ = project(P, k, ax, phi)
        cu, cv = np.floor(u - x0).astype(int), np.floor(v - y0).astype(int)
        ok = (cu >= 0) & (cu < m.shape[1]) & (cv >= 0) & (cv < m.shape[0])
        inside = np.zeros(len(P), bool)
        inside[ok] = m[cv[ok], cu[ok]] > 0
        miss += ~inside
    occ = (miss <= tol).reshape(X.shape)
    # keep the largest connected blob only (drops floating specks from inconsistent thin features)
    occ = largest_component(occ)
    idx = np.argwhere(occ)
    Pk = np.stack([g[idx[:, 0]], g[idx[:, 1]], z[idx[:, 2]]], 1).astype(np.float32)
    # paint vote: each view votes the pixel channel for voxels within 1.5 px of its frontmost depth
    votes = np.zeros((len(Pk), 5), np.int32)
    for k, x0, y0, m in views:
        u, v, d = project(Pk, k, ax, phi)
        cu, cv = np.floor(u - x0).astype(int), np.floor(v - y0).astype(int)
        ok = (cu >= 0) & (cu < m.shape[1]) & (cv >= 0) & (cv < m.shape[0])
        key = np.where(ok, cv * 4096 + cu, -1)
        front = {}
        order = np.argsort(-d)
        for i in order[ok[order]]:
            front.setdefault(key[i], d[i])
        fd = np.array([front.get(kk, 1e9) for kk in key])
        vis = ok & (d >= fd - 1.5)
        ch = np.zeros(len(Pk), np.int64)
        ch[vis] = m[cv[vis], cu[vis]]
        votes[np.arange(len(Pk))[vis], ch[vis]] += 1
    votes[:, 0] = 0
    ch = np.where(votes.max(1) > 0, votes.argmax(1), 0).astype(np.uint8)
    return {"idx": idx.astype(np.int16), "ch": ch, "res": res, "L": L, "Zlo": Zlo, "ax": ax, "elev": elev}


def largest_component(occ):
    lab = np.zeros(occ.shape, np.int32)
    best, best_n, cur = 0, 0, 0
    for start in np.argwhere(occ):
        s = tuple(start)
        if lab[s]:
            continue
        cur += 1
        lab[s] = cur
        stack, n = [s], 0
        while stack:
            p = stack.pop()
            n += 1
            for ax_ in range(3):
                for dd in (-1, 1):
                    q = list(p)
                    q[ax_] += dd
                    q = tuple(q)
                    if 0 <= q[ax_] < occ.shape[ax_] and occ[q] and not lab[q]:
                        lab[q] = cur
                        stack.append(q)
        if n > best_n:
            best, best_n = cur, n
    return lab == best


def hull_points(har):
    d = np.load(ROOT / f"tools/blender/hars/{har}_hull.npz")
    res, L, Zlo = float(d["res"]), float(d["L"]), float(d["Zlo"])
    idx = d["idx"].astype(np.float32)
    P = np.stack([idx[:, 0] * res - L + res / 2, idx[:, 1] * res - L + res / 2, idx[:, 2] * res + Zlo + res / 2], 1)
    return P, d["ch"], res


# ---------------------------------------------------------------- Blender side
def tpose(rig, har, yaw=None):
    """Same aim table as turntable_render.py (+ the HAR's turntable_aim overrides)."""
    import bpy
    from mathutils import Matrix, Vector
    AIM = {"pelvis": (0, 0, 1), "spine": (0, 0, 1), "chest": (0, 0, 1), "neck": (0, 0, 1), "head": (0, 0, 1)}
    for s, dy in (("l", 1), ("r", -1)):
        for b in ("upperarm", "forearm", "hand"):
            AIM[f"{b}_{s}"] = (0, dy, 0)
        AIM[f"shoulder_{s}"] = (0, dy, -0.35)
        AIM[f"thigh_{s}"] = (0, 0.08 * dy, -1)
        AIM[f"shin_{s}"] = (0, 0, -1)
        AIM[f"foot_{s}"] = (1, 0, -0.25)
    for b in rig.pose.bones:
        if b.name.startswith("x_") and "blade" in b.name:
            AIM[b.name] = (0, 0, 1)
    spec = ROOT / f"tools/blender/hars/{har}.json"
    js = json.loads(spec.read_text())
    if yaw is None:
        yaw = js.get("torso_yaw", 0.0)
    for k, v in js.get("turntable_aim", {}).items():
        if v is None:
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
        if pb.name == "pelvis" and yaw:  # torso_yaw: the fight sprites see the body turned toward the camera
            m = Matrix.Translation(m.translation) @ Matrix.Rotation(-math.radians(yaw), 4, "Z") @ Matrix.Translation(-m.translation) @ m
        pb.matrix = m
        bpy.context.view_layer.update()
    return {pb.name: (pb.matrix.copy(), pb.head.copy(), pb.tail.copy()) for pb in rig.pose.bones}


def _seg_dist(P, a, b):
    ab = b - a
    t = np.clip(((P - a) @ ab) / max(ab @ ab, 1e-9), 0, 1)
    return np.linalg.norm(P - (a + t[:, None] * ab), axis=1)


def _mesh_points(name, pts, vox, mesh_vox=1.0, adapt=0.0):
    """points -> volume -> mesh via a geometry-nodes modifier; returns a new mesh object."""
    import bpy
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(pts))
    me.vertices.foreach_set("co", pts.astype(np.float32).ravel())
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ng = bpy.data.node_groups.get("hull_p2m")
    if ng is None:
        ng = bpy.data.node_groups.new("hull_p2m", "GeometryNodeTree")
        ng.interface.new_socket("Geometry", in_out="INPUT", socket_type="NodeSocketGeometry")
        ng.interface.new_socket("Geometry", in_out="OUTPUT", socket_type="NodeSocketGeometry")
        gi, go = ng.nodes.new("NodeGroupInput"), ng.nodes.new("NodeGroupOutput")
        mp = ng.nodes.new("GeometryNodeMeshToPoints")
        pv = ng.nodes.new("GeometryNodePointsToVolume")
        pv.name = "pv"
        vm = ng.nodes.new("GeometryNodeVolumeToMesh")
        vm.name = "vm"
        pv.inputs["Resolution Mode"].default_value = "Size"
        ng.links.new(gi.outputs[0], mp.inputs[0])
        ng.links.new(mp.outputs[0], pv.inputs[0])
        ng.links.new(pv.outputs[0], vm.inputs[0])
        ng.links.new(vm.outputs[0], go.inputs[0])
    pv = ng.nodes["pv"]
    pv.inputs["Radius"].default_value = vox * 0.85
    pv.inputs["Voxel Size"].default_value = vox * 0.5 * mesh_vox
    ng.nodes["vm"].inputs["Adaptivity"].default_value = adapt
    mod = ob.modifiers.new("p2m", "NODES")
    mod.node_group = ng
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier="p2m")
    return ob


def hull_build(rig, info, spec, classify=None, scale=None, arm_fit=1.0, fit_idle=(), sheet=(), sheet_px=1.0, idle_carve=None, idle_carve_skip=(), idle_carve_only=(), decimate=1.0, smooth=10, paint_iters=4, joint_balls=None, leg_fit=False, crotch_frac=None, min_faces=600, mesh_vox=1.0, adapt=0.0):
    """Replace every component's geometry by the bone-split, reposed visual hull.

    classify(Ph, J) -> array of bone names ('' = automatic) with Ph = hull points (hull px, T-pose frame)
    and J = posed joint positions in hull px. scale = fight px per hull px override;
    arm_fit = target arm reach as a multiple of the skeleton's (shoulder->hand_end) length, 0 = keep hull arms."""
    import bmesh
    import bpy
    from mathutils import Vector, kdtree
    har = spec["har"]
    PX = 0.05
    Ph, chv, res = hull_points(har)
    # bone -> component
    b2c = {}
    for comp, ci in info.items():
        for b in ci["bones"]:
            b2c[b] = comp
    posed = tpose(rig, har)
    rest = {b.name: b.matrix_local.copy() for b in rig.data.bones}
    # fit: torso (crotch -> shoulder line) sets the scale, feet bottom -> lowest posed foot point,
    # torso XY -> chest/spine XY; T-pose arms are then squashed laterally to the skeleton's arm length
    hd = {k: np.array(v[1]) for k, v in posed.items()}
    tl = {k: np.array(v[2]) for k, v in posed.items()}
    feet_z = min(min(hd[f"foot_{s}"][2], tl[f"foot_{s}"][2]) for s in "lr") - 1.0 * PX
    sh_z = np.mean([hd[f"upperarm_{s}"][2] for s in "lr"])
    pv_z = np.mean([hd[f"thigh_{s}"][2] for s in "lr"])
    zs = np.unique(Ph[:, 2])
    width = np.array([np.ptp(Ph[Ph[:, 2] == z, 1]) if (Ph[:, 2] == z).sum() > 3 else 0 for z in zs])
    arm_z = float(np.median(zs[width >= width.max() * 0.92]))  # T-pose arm line = widest rows
    foot_h = float(Ph[:, 2].min())
    # crotch: top of the highest gap on the centre line (|y| < 1) within the lower 60 % of the height
    cz = set(np.round(Ph[np.abs(Ph[:, 1]) < 1.0, 2] / res).astype(int))
    top = Ph[:, 2].max()
    gaps = [z for z in np.arange(foot_h, foot_h + 0.6 * (top - foot_h), res) if int(round(z / res)) not in cz]
    crotch = float(max(gaps) + res) if gaps else foot_h + 0.45 * (top - foot_h)
    if crotch_frac is not None:  # legs that touch in every view: crotch height as a fraction of the hull height
        crotch = foot_h + crotch_frac * (top - foot_h)
    im = spec["idle_map"]
    cx, cy, rows = im["x"], im["y"], im["rows"]
    sil = np.array([[c != "." for c in r] for r in rows])
    Hh, Ww = sil.shape

    sil_d = sil.copy()
    for _ in range(idle_carve or 0):
        n = sil_d.copy()
        n[1:] |= sil_d[:-1]; n[:-1] |= sil_d[1:]; n[:, 1:] |= sil_d[:, :-1]; n[:, :-1] |= sil_d[:, 1:]
        sil_d = n

    def raster(groups):
        img = np.zeros_like(sil)
        for Q in groups:
            u = np.floor(Q[:, 0] / PX - cx).astype(int)
            v = np.floor(-Q[:, 2] / PX - cy).astype(int)
            ok = (u >= 0) & (u < Ww) & (v >= 0) & (v < Hh)
            img[v[ok], u[ok]] = True
        return img

    def idle_iou(out):
        img = raster([q for q, _ in out.values()])
        return (img & sil).sum() / (img | sil).sum()

    def place(s, Ph=Ph, chv=chv, verbose=False):
        band = (Ph[:, 2] > crotch) & (Ph[:, 2] < arm_z) & (np.abs(Ph[:, 1]) < 10)
        cxy = Ph[band][:, :2].mean(0)
        torso_xy = (hd["chest"][:2] + hd["spine"][:2]) / 2
        off = np.array([torso_xy[0] - cxy[0] * s, torso_xy[1] - cxy[1] * s, feet_z - foot_h * s])
        Pm = Ph * s + off  # armature space (rig at identity), posed
        over = np.full(len(Ph), "", dtype=object)
        if classify is not None:
            Jh = {k: (v - off) / s for k, v in hd.items()}
            Jh.update({k + ".tail": (v - off) / s for k, v in tl.items()})
            Jh["_arm_z"], Jh["_crotch"], Jh["_foot"] = arm_z, crotch, foot_h  # hull-measured (hull px)
            over = classify(Ph, Jh)
        if arm_fit:
            for sd, sg in (("l", 1), ("r", -1)):
                shy = hd[f"upperarm_{sd}"][1]
                hz = arm_z * s + off[2]  # hull arm line in armature space
                arm = (Pm[:, 1] * sg > shy * sg) & (np.abs(Pm[:, 2] - hz) < 8 * PX) & (over == "")
                if not arm.any():
                    continue
                reach_h = (Pm[arm, 1] * sg).max() - shy * sg
                reach_s = sum(np.linalg.norm(tl[b] - hd[b]) for b in (f"upperarm_{sd}", f"forearm_{sd}", f"hand_{sd}"))
                reach_s *= arm_fit
                r = reach_s / reach_h
                Pm[arm, 1] = shy + (Pm[arm, 1] - shy) * r
                Pm[arm, 2] += sh_z - hz  # hull arm line onto the skeleton's shoulder height
                # centre the arm's lateral slices on the skeleton's T-pose arm line (x, z)
                line = [hd[f"upperarm_{sd}"], hd[f"forearm_{sd}"], hd[f"hand_{sd}"], tl[f"hand_{sd}"]]
                yk = np.floor(Pm[:, 1] / (res * s)).astype(np.int64)
                for k in np.unique(yk[arm]):
                    sl = arm & (yk == k)
                    y = (k + 0.5) * res * s
                    tgt = line[-1][[0, 2]]
                    for a, b in zip(line, line[1:]):
                        if (y - a[1]) * sg <= (b[1] - a[1]) * sg:
                            t = (y - a[1]) / (b[1] - a[1]) if abs(b[1] - a[1]) > 1e-6 else 0.0
                            tgt = a[[0, 2]] + (b[[0, 2]] - a[[0, 2]]) * min(max(t, 0), 1)
                            break
                    Pm[np.ix_(sl, [0, 2])] += tgt - Pm[np.ix_(sl, [0, 2])].mean(0)
                if verbose:
                    print("HULL arm", sd, "hull reach", round(reach_h / PX, 1), "skeleton",
                          round(reach_s / PX, 1), "px; arm line dz", round((sh_z - hz) / PX, 1))
        if leg_fit:  # hull legs (below the crotch) stretched/squashed onto the skeleton's hip height
            cz, fz = crotch * s + off[2], foot_h * s + off[2]
            leg = (Pm[:, 2] < cz) & (over == "")
            Pm[leg, 2] = feet_z + (Pm[leg, 2] - fz) * (pv_z - feet_z) / (cz - fz)
            # centre each leg's slices (ankle .. crotch) on the skeleton's T-pose leg line, so the rest-pose
            # rotation of thigh/shin does not turn a front/back offset into a vertical one
            for sd, sg in (("l", 1), ("r", -1)):
                az = hd[f"foot_{sd}"][2]
                line = [hd[f"thigh_{sd}"], hd[f"shin_{sd}"], hd[f"foot_{sd}"]]
                side = leg & (Pm[:, 1] * sg >= 0) & (Pm[:, 2] > az)
                zk = np.floor(Pm[:, 2] / (res * s)).astype(np.int64)
                for k in np.unique(zk[side]):
                    sl = side & (zk == k)
                    z = (k + 0.5) * res * s
                    a, b = (line[0], line[1]) if z >= line[1][2] else (line[1], line[2])
                    t = (z - a[2]) / (b[2] - a[2]) if abs(b[2] - a[2]) > 1e-6 else 0.0
                    tgt = a[:2] + (b[:2] - a[:2]) * min(max(t, 0), 1)
                    Pm[sl, :2] += tgt - Pm[sl, :2].mean(0)
        # bone assignment
        bones = [b for b in b2c if b in posed and b != "root"]
        D = np.stack([_seg_dist(Pm, hd[b], tl[b]) for b in bones], 1)
        asg = np.array(bones, dtype=object)[D.argmin(1)]
        if classify is not None:
            asg = np.where(over != "", over, asg)
        # thin membranes (wings): the hull of a curved sheet seen only from around Z is a fat wedge; keep, per
        # (y, z) column, the voxels within `sheet_px` of the column's median depth x
        keep = np.ones(len(Ph), bool)
        for b in sheet:
            sel = np.nonzero(asg == b)[0]
            if not len(sel):
                continue
            key = np.round(Ph[sel, 1] / res).astype(np.int64) * 100000 + np.round(Ph[sel, 2] / res).astype(np.int64)
            order = np.argsort(key, kind="stable")
            ks = key[order]
            bounds = np.flatnonzero(np.diff(ks)) + 1
            for grp in np.split(order, bounds):
                xs = Ph[sel[grp], 0]
                keep[sel[grp]] = np.abs(xs - np.median(xs)) <= sheet_px
        Pm, Ph, chv, asg = Pm[keep], Ph[keep], chv[keep], asg[keep]
        if verbose and __import__("os").environ.get("HULL_DUMP"):
            np.savez(__import__("os").environ["HULL_DUMP"], Pm=Pm / PX, asg=asg.astype(str))
        # back to rest
        out = {}
        for b in set(asg):
            sel = asg == b
            M = np.array(rest[b] @ posed[b][0].inverted())
            Q = Pm[sel] @ M[:3, :3].T + M[:3, 3]
            out[b] = (Q, chv[sel])
        if idle_carve is not None:  # rest pose == idle sprite: drop what falls outside its (dilated) silhouette
            for b, (Q, c) in list(out.items()):
                if b in idle_carve_skip or (idle_carve_only and b not in idle_carve_only):
                    continue
                u = np.floor(Q[:, 0] / PX - cx).astype(int)
                v = np.floor(-Q[:, 2] / PX - cy).astype(int)
                ok = (u >= 0) & (u < Ww) & (v >= 0) & (v < Hh)
                inside = np.zeros(len(Q), bool)
                inside[ok] = sil_d[v[ok], u[ok]]
                out[b] = (Q[inside], c[inside])
        return out

    s_torso = (sh_z - pv_z) / (arm_z - crotch)
    if scale == "fit":  # best idle-sprite silhouette over 0.6..1.2 x the torso estimate
        cands = [(idle_iou(place(s_torso * f)), f) for f in np.arange(0.6, 1.21, 0.05)]
        print("HULL scale search", [(round(float(f), 2), round(float(i), 3)) for i, f in cands])
        s = s_torso * max(cands)[1]
    else:
        s = s_torso if scale is None else scale * PX
    out = place(s, verbose=True)
    for b, (Q, _) in sorted(out.items()):
        if len(Q):
            u, v = Q[:, 0] / PX - cx, -Q[:, 2] / PX - cy
            print("HULL bone", b, len(Q), "x", round(float(u.min()), 1), round(float(u.max()), 1), "y",
                  round(float(v.min()), 1), round(float(v.max()), 1), "d", round(float(Q[:, 1].min() / PX), 1),
                  round(float(Q[:, 1].max() / PX), 1))
    joint_balls = {b: r * PX for b, r in (joint_balls or {}).items()}
    leg_s = np.mean([sum(np.linalg.norm(tl[b] - hd[b]) for b in (f"thigh_{x}", f"shin_{x}")) for x in "lr"])
    print("HULL leg: hull crotch->sole", round((crotch - foot_h) * s / PX, 1), "px; skeleton thigh+shin",
          round(leg_s / PX, 1), "px; hip z", round((pv_z - feet_z) / PX, 1))
    print("HULL fit scale", round(s / PX, 3), "fight px per hull px; idle IoU", round(float(idle_iou(out)), 3))
    # joint balls: fill knee/elbow/ankle/wrist gaps where the hull limb and the skeleton segment lengths differ
    for b, r in joint_balls.items():
        if b not in out:
            continue
        c = np.array(rig.data.bones[b].head_local)
        g = np.arange(-r, r + 1e-6, res * s)
        G = np.stack(np.meshgrid(g, g, g, indexing="ij"), -1).reshape(-1, 3)
        G = G[np.linalg.norm(G, axis=1) <= r * PX / PX] + c
        Q, cq = out[b]
        near = cq[np.argsort(np.linalg.norm(Q - c, axis=1))[:50]]
        fill = np.bincount(near, minlength=5)[1:].argmax() + 1 if len(near) else 3
        out[b] = (np.vstack([Q, G]), np.concatenate([cq, np.full(len(G), fill, cq.dtype)]))
    # optional: rotate listed bones' geometry about the depth axis (around the bone head) to best match the
    # idle sprite silhouette; the T-pose direction to put in the json's turntable_aim is printed.
    if fit_idle:
        def rot(Q, c, a):
            ca, sa = math.cos(a), math.sin(a)
            d = Q - c
            return np.stack([c[0] + ca * d[:, 0] + sa * d[:, 2], Q[:, 1], c[2] - sa * d[:, 0] + ca * d[:, 2]], 1)
        for b in fit_idle:
            if b not in out:
                continue
            others = [q for k, (q, _) in out.items() if k != b]
            base = raster(others)
            c = np.array(rig.data.bones[b].head_local)
            best = None
            for deg in range(-120, 121, 4):
                img = base | raster([rot(out[b][0], c, math.radians(deg))])
                iou = (img & sil).sum() / (img | sil).sum()
                if best is None or iou > best[0]:
                    best = (iou, deg)
            out[b] = (rot(out[b][0], c, math.radians(best[1])), out[b][1])
            bd = np.array(rig.data.bones[b].tail_local) - c
            # T-pose dir: undo the offset on the rest direction, then apply parent's T-pose rotation
            pm = posed[rig.data.bones[b].parent.name][0] @ rest[rig.data.bones[b].parent.name].inverted()
            a = -math.radians(best[1])
            rd = np.array([math.cos(a) * bd[0] + math.sin(a) * bd[2], bd[1], -math.sin(a) * bd[0] + math.cos(a) * bd[2]])
            td = np.array(pm.to_3x3()) @ rd
            td /= np.linalg.norm(td)
            print("HULL fit_idle", b, "deg", best[1], "iou", round(best[0], 3), "turntable_aim", [round(float(x), 3) for x in td])
    _write_meshes(rig, info, out, res * s, smooth, decimate, min_faces, mesh_vox, adapt, paint_iters)


def _loft_points(name, Q, head, tail, segs=24, step=0.07, expo=2.6, lo=4, hi=96):
    """Blueprint loft of one bone's hull points: slices along the bone axis, per slice the extents along the
    lateral and the front/back axis (4 radii, percentiles lo..hi so thin spikes do not bloat it), smoothed
    along the bone, lofted with superellipse rings (|x|^e + |y|^e = 1) and capped: a clean armour surface whose
    front and side outlines follow the carved MECHLAB contours."""
    import bpy
    head, tail = np.asarray(head, float), np.asarray(tail, float)
    u = tail - head
    if np.linalg.norm(u) < 1e-6 or len(Q) < 8:
        u = np.array([0, 0, 1.0])
    # principal axis of the points when the bone is short relative to the part (heads, hands, feet)
    c0 = Q.mean(0)
    w, V = np.linalg.eigh(np.cov((Q - c0).T))
    pa = V[:, -1]
    if np.linalg.norm(tail - head) < 0.6 * np.ptp((Q - c0) @ pa):
        u = pa if pa @ u >= 0 else -pa
    u = u / np.linalg.norm(u)
    ref = np.array([0, 1.0, 0]) if abs(u[1]) < 0.9 else np.array([1.0, 0, 0])
    a = ref - u * (ref @ u); a /= np.linalg.norm(a)
    b = np.cross(u, a)
    t = (Q - c0) @ u
    t0, t1 = np.percentile(t, 0.5), np.percentile(t, 99.5)
    n = max(3, int((t1 - t0) / step) + 1)
    edges = np.linspace(t0, t1, n + 1)
    prof = []
    for i in range(n):
        sel = (t >= edges[i]) & (t <= edges[i + 1])
        if sel.sum() < 4:
            prof.append(None)
            continue
        pa_, pb_ = (Q[sel] - c0) @ a, (Q[sel] - c0) @ b
        prof.append([(edges[i] + edges[i + 1]) / 2, np.percentile(pa_, lo), np.percentile(pa_, hi),
                     np.percentile(pb_, lo), np.percentile(pb_, hi)])
    prof = np.array([p for p in prof if p is not None])
    if len(prof) < 2:
        return None
    k = 3
    sm = prof.copy()
    for j in range(1, 5):  # median then mean smoothing along the bone (removes carving steps)
        med = np.array([np.median(prof[max(0, i - k):i + k + 1, j]) for i in range(len(prof))])
        sm[:, j] = np.convolve(np.pad(med, 2, mode="edge"), np.ones(5) / 5, mode="valid")
    verts, faces = [], []
    ang = np.linspace(0, 2 * np.pi, segs, endpoint=False)
    ca, sa = np.cos(ang), np.sin(ang)
    ex = 2.0 / expo
    for tt, a0, a1, b0, b1 in sm:
        cA, rA = (a0 + a1) / 2, max((a1 - a0) / 2, 0.01)
        cB, rB = (b0 + b1) / 2, max((b1 - b0) / 2, 0.01)
        for x, y in zip(ca, sa):
            px = np.sign(x) * abs(x) ** ex * rA + cA
            py = np.sign(y) * abs(y) ** ex * rB + cB
            verts.append(c0 + u * tt + a * px + b * py)
    m = len(sm)
    for i in range(m - 1):
        for j in range(segs):
            j2 = (j + 1) % segs
            faces.append((i * segs + j, i * segs + j2, (i + 1) * segs + j2, (i + 1) * segs + j))
    # domed caps
    for end, sgn in ((0, -1), (m - 1, 1)):
        tt, a0, a1, b0, b1 = sm[end]
        ctr = c0 + u * (tt + sgn * min(a1 - a0, b1 - b0) * 0.18) + a * (a0 + a1) / 2 + b * (b0 + b1) / 2
        ci = len(verts)
        verts.append(ctr)
        for j in range(segs):
            j2 = (j + 1) % segs
            ring = end * segs
            faces.append((ring + j2, ring + j, ci) if sgn < 0 else (ring + j, ring + j2, ci))
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.validate()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def _write_meshes(rig, info, out, vox, smooth=10, decimate=1.0, min_faces=600, mesh_vox=1.0, adapt=0.0, paint_iters=4,
                  loft=False):
    """Replace the components' geometry by one volume mesh per bone from out = {bone: (points m, channels)}."""
    import bmesh
    import bpy
    from mathutils import Vector, kdtree
    b2c = {b: comp for comp, ci in info.items() for b in ci["bones"]}
    # wipe generic geometry
    for comp, ci in info.items():
        obj = bpy.data.objects[ci["mesh"]]
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bm.clear()
        bm.to_mesh(obj.data)
        bm.free()
    for pb in rig.pose.bones:
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)
    bpy.context.view_layer.update()
    CH_RGBA = {1: (1, 0, 0, 1), 2: (0, 1, 0, 1), 3: (0, 0, 1, 1), 4: (0, 0, 0, 1), 0: (0, 0, 0, 1)}
    for b, (Q, cq) in sorted(out.items()):
        if len(Q) < 4:
            continue
        comp = b2c[b]
        if loft:
            bb = rig.data.bones[b]
            ob = _loft_points(f"hull_{b}", Q, bb.head_local, bb.tail_local)
            if ob is None:
                continue
        else:
            ob = _mesh_points(f"hull_{b}", Q, vox, mesh_vox, adapt)
        if smooth and not loft:
            m = ob.modifiers.new("sm", "SMOOTH")
            m.iterations, m.factor = smooth, 0.5
            bpy.ops.object.modifier_apply(modifier="sm")
        if decimate < 1 and not loft:
            m = ob.modifiers.new("dec", "DECIMATE")
            m.ratio = min(1.0, max(decimate, min_faces / max(len(ob.data.polygons), 1)))  # small bones keep shape
            bpy.ops.object.modifier_apply(modifier="dec")
        # colours: nearest painted voxel of this bone
        painted = np.nonzero(cq > 0)[0]
        kd = kdtree.KDTree(len(painted))
        for i, j in enumerate(painted):
            kd.insert(Vector(Q[j]), int(cq[j]))
        kd.balance()
        tgt = bpy.data.objects[info[comp]["mesh"]]
        bm = bmesh.new()
        bm.from_mesh(tgt.data)
        col = (bm.loops.layers.color.get("paint") or bm.loops.layers.float_color.get("paint")
               or bm.loops.layers.color.new("paint"))
        chl = bm.faces.layers.int.get("ch") or bm.faces.layers.int.new("ch")
        dl = bm.verts.layers.deform.verify()
        vg = tgt.vertex_groups.get(b) or tgt.vertex_groups.new(name=b)
        src = ob.data
        vmap = []
        vch = []
        for v in src.vertices:
            nv = bm.verts.new(v.co)
            nv[dl][vg.index] = 1.0
            vmap.append(nv)
            vch.append(kd.find(v.co)[1] if painted.size else 4)
        # paint clean-up: per-face majority channel, then neighbour-majority smoothing (kills speckles)
        fch = []
        for p in src.polygons:
            cs = [vch[i] for i in p.vertices]
            fch.append(max(set(cs), key=cs.count))
        e2f = {}
        for p in src.polygons:
            for ek in p.edge_keys:
                e2f.setdefault(ek, []).append(p.index)
        nb = [[] for _ in src.polygons]
        for fs in e2f.values():
            for a in fs:
                nb[a] += [x for x in fs if x != a]
        for _ in range(paint_iters):
            new = list(fch)
            for i, n in enumerate(nb):
                if len(n) >= 2:
                    cs = [fch[j] for j in n] + [fch[i]]
                    c = max(set(cs), key=cs.count)
                    if cs.count(c) * 2 > len(cs):
                        new[i] = c
            fch = new
        for p in src.polygons:
            try:
                f = bm.faces.new([vmap[i] for i in p.vertices])
            except ValueError:
                continue
            c = fch[p.index]
            f.smooth = True
            for lp in f.loops:
                lp[col] = CH_RGBA[c]
            if chl is not None:
                f[chl] = c if c in (1, 2, 3, 4) else 4
        bm.to_mesh(tgt.data)
        bm.free()
        tgt.data.color_attributes.active_color_name = "paint"
        tgt.data.color_attributes.render_color_index = tgt.data.color_attributes.find("paint")
        bpy.data.objects.remove(ob)
        if b not in info[comp]["bones"]:
            info[comp]["bones"] = sorted(set(info[comp]["bones"]) | {b})
    for comp, ci in info.items():
        me = bpy.data.objects[ci["mesh"]].data
        at = me.attributes.get("ch")
        if at is None:
            continue
        cnt = {}
        names = {1: "primary", 2: "secondary", 3: "tertiary", 4: "fixed"}
        for d in at.data:
            k = names.get(d.value, "fixed")
            cnt[k] = cnt.get(k, 0) + 1
        ci["faces_per_channel"] = cnt


def hull_build_tpose(rig, info, spec, classify=None, smooth=10, decimate=1.0, min_faces=600, mesh_vox=1.0, adapt=0.0,
                     paint_iters=4, height_px=None, loft=True, writer=None):
    """True-3D build for the three-quarter view: the hull keeps its MECHLAB proportions (no squashing onto the
    fight skeleton), the skeleton is re-placed inside the hull and the MECHLAB T-pose becomes the REST pose.
    Pose libraries must then be fitted in 3D (fit_pose_library_3d.py, format 2).
    height_px: standing height in fight px (default: the skeleton's torso sets the scale)."""
    import bpy
    from mathutils import Vector
    har = spec["har"]
    PX = 0.05
    Ph, chv, res = hull_points(har)
    posed = tpose(rig, har, yaw=0.0)
    hd = {k: np.array(v[1]) for k, v in posed.items()}
    tl = {k: np.array(v[2]) for k, v in posed.items()}
    zs = np.unique(Ph[:, 2])
    width = np.array([np.ptp(Ph[Ph[:, 2] == z, 1]) if (Ph[:, 2] == z).sum() > 3 else 0 for z in zs])
    arm_z = float(np.median(zs[width >= width.max() * 0.92]))
    foot_h, top = float(Ph[:, 2].min()), float(Ph[:, 2].max())
    cz = set(np.round(Ph[np.abs(Ph[:, 1]) < 1.0, 2] / res).astype(int))
    gaps = [z for z in np.arange(foot_h, foot_h + 0.6 * (top - foot_h), res) if int(round(z / res)) not in cz]
    crotch = float(max(gaps) + res) if gaps else foot_h + 0.45 * (top - foot_h)
    sh_z = np.mean([hd[f"upperarm_{x}"][2] for x in "lr"])
    pv_z = np.mean([hd[f"thigh_{x}"][2] for x in "lr"])
    s = (height_px * PX / (top - foot_h)) if height_px else (sh_z - pv_z) / (arm_z - crotch)
    band = (Ph[:, 2] > crotch) & (Ph[:, 2] < arm_z - 4) 
    cxy = Ph[band][:, :2].mean(0)
    off = np.array([(hd["chest"][0] + hd["spine"][0]) / 2 - cxy[0] * s, -cxy[1] * s, -foot_h * s])
    Pm = Ph * s + off
    # ---- re-place joints in the hull (T-pose): spine/neck/head scaled by torso, arms by hull reach, legs by crotch
    J = {}
    z0 = 0.0
    hip_z_new = crotch * s + off[2]
    torso_half = np.percentile(np.abs(Pm[band, 1]), 92)
    def slice_centre(mask_ax, val, sel, axes):
        near = sel & (np.abs(mask_ax - val) < 1.2 * res * s)
        return Pm[near][:, axes].mean(0) if near.sum() > 3 else None
    for b in hd:
        J[b] = [hd[b].copy(), tl[b].copy()]
    # legs: vertical rescale onto the hull crotch, then centre on hull slices
    kz = (hip_z_new - z0) / max(pv_z - z0, 1e-6)
    for x, sg in (("l", 1), ("r", -1)):
        legsel = (Pm[:, 2] < hip_z_new) & (Pm[:, 1] * sg >= 0)
        for b in (f"thigh_{x}", f"shin_{x}", f"foot_{x}"):
            for k in (0, 1):
                p = J[b][k]
                p[2] = z0 + (p[2] - z0) * kz
                c = slice_centre(Pm[:, 2], p[2], legsel, [0, 1])
                if c is not None and b != f"foot_{x}":
                    p[:2] = c
        J[f"shin_{x}"][0] = J[f"thigh_{x}"][1].copy()
        J[f"foot_{x}"][0] = J[f"shin_{x}"][1].copy()
    # arms: shoulder at the torso edge, hand_end at the hull arm tip, segment ratios kept
    for x, sg in (("l", 1), ("r", -1)):
        armsel = (Pm[:, 1] * sg > torso_half) & (np.abs(Pm[:, 2] - (arm_z * s + off[2])) < 10 * PX)
        if not armsel.any():
            continue
        tip = (Pm[armsel, 1] * sg).max() * sg
        chain = [f"upperarm_{x}", f"forearm_{x}", f"hand_{x}"]
        L = [np.linalg.norm(tl[b] - hd[b]) for b in chain]
        y0 = sg * torso_half
        ys = [y0]
        for l in L:
            ys.append(ys[-1] + sg * (abs(tip - y0)) * l / sum(L))
        pts = []
        for y in ys:
            c = slice_centre(Pm[:, 1], y, armsel | (np.abs(Pm[:, 1]) > torso_half), [0, 2])
            if c is None:
                c = np.array([J[chain[0]][0][0], arm_z * s + off[2]])
            pts.append(np.array([c[0], y, c[1]]))
        for i, b in enumerate(chain):
            J[b] = [pts[i], pts[i + 1]]
        J[f"shoulder_{x}"][1] = pts[0].copy()
    # x_ bones and anything else follow their parent's head displacement
    for pb in rig.pose.bones:
        n = pb.name
        if n.startswith("x_") and pb.parent is not None:
            pn = pb.parent.name
            d = J[pn][0] - hd[pn]
            J[n] = [hd[n] + d, tl[n] + d]
    # ---- bone assignment in the new skeleton
    bones = [b for b in J if b != "root" and any(b in ci["bones"] for ci in info.values())]
    D = np.stack([_seg_dist(Pm, J[b][0], J[b][1]) for b in bones], 1)
    asg = np.array(bones, dtype=object)[D.argmin(1)]
    if classify is not None:
        Jh = {k: (v[0] - off) / s for k, v in J.items()}
        Jh.update({k + ".tail": (v[1] - off) / s for k, v in J.items()})
        Jh["_arm_z"], Jh["_crotch"], Jh["_foot"] = arm_z, crotch, foot_h
        over = classify(Ph, Jh)
        asg = np.where(over != "", over, asg)
    out = {b: (Pm[asg == b], chv[asg == b]) for b in set(asg)}
    # ---- new rest pose = T-pose skeleton
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)
    bpy.context.view_layer.objects.active = rig
    rig.data.pose_position = "POSE"
    bpy.ops.object.mode_set(mode="EDIT")
    for eb in rig.data.edit_bones:
        if eb.name in J:
            eb.use_connect = False
            eb.head = Vector(J[eb.name][0])
            eb.tail = Vector(J[eb.name][1]) if np.linalg.norm(J[eb.name][1] - J[eb.name][0]) > 1e-4 else Vector(J[eb.name][0]) + Vector((0, 0, 0.05))
            eb.roll = 0.0
    bpy.ops.object.mode_set(mode="OBJECT")
    print("HULL3D scale", round(s / PX, 3), "fight px per hull px; height", round((top - foot_h) * s / PX, 1),
          "px; arm span", round((Pm[:, 1].max() - Pm[:, 1].min()) / PX, 1), "px")
    spec["_tpose_rest"] = True
    rig["tpose_rest"] = 1  # turntable_render.py: rest already is the MECHLAB T-pose, no re-aiming
    if writer is not None:  # e.g. sculpt_trace.trace_writer: blueprint-traced parts instead of voxel lofts
        writer(rig, info, {"Ph": Ph, "chv": chv, "asg": asg, "s": s, "off": off, "J": J, "res": res})
        return
    _write_meshes(rig, info, out, res * s, smooth, decimate, min_faces, mesh_vox, adapt, paint_iters, loft=loft)


if __name__ == "__main__" and len(sys.argv) > 2 and sys.argv[1] == "carve":
    har = sys.argv[2]
    ax = float(sys.argv[3]) if len(sys.argv) > 3 and sys.argv[3] not in ("", "auto") else None
    el = float(sys.argv[4]) if len(sys.argv) > 4 else 15.0
    tol = int(sys.argv[5]) if len(sys.argv) > 5 else 1  # views a voxel may fall outside of
    d = carve(har, ax, el, tol=tol)
    np.savez_compressed(ROOT / f"tools/blender/hars/{har}_hull.npz", **d)
    print("HULL", har, len(d["idx"]), "voxels; axis", d["ax"], "painted", int((d["ch"] > 0).sum()))
