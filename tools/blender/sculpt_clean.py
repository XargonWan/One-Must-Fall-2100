"""Clean hand-authored low-poly HAR parts (1994-style blueprint modelling), for sculpt_hull.hull_build_tpose.

The hull is used ONLY to place the T-pose skeleton scale/offset; no hull geometry is kept. Every part is an
explicit watertight polyhedron written in a per-HAR data file (tools/blender/hars/<har>_parts.py) in
MECHLAB blueprint coordinates measured directly on the turntable sprites:

    front view (MECHLAB frame 0):  column c, row r   -> y = FC(c), z = FR(r)
    side view  (MECHLAB frame 5):  column c          -> x = SC(c)    (front of the HAR = image left)

Hull frame = MECHLAB px, x front, y the HAR's left (= image right in the front view), z up.
Primitives (all closed, smooth shaded below SHARP_DEG, one paint channel per face):
    loft(axis, sections, ch, cap_ch)   sections = [(t, [(a, b), ...]), ...] same vertex count per ring,
                                       (a, b) are the two other coordinates (cyclic order: x->y->z->x)
    box(lo, hi, ch, chamfer)           chamfered box (octagonal loft along z)
    prism(axis, t0, t1, poly, ch)      flat polygon (blade, fin, claw, emblem) extruded along axis
Channels: P=1 primary, S=2 secondary, T=3 tertiary, F=4 fixed metal, W=5 fixed white (eyes/lenses).
"""
from __future__ import annotations

import json
import math
import runpy
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
P, S, T, F, W = 1, 2, 3, 4, 5  # W = fixed white (eyes)
STEEL = 8  # fixed light steel (joint balls): har_recolor.gdshader draws it light grey for every colour scheme
RED = 9  # fixed dark glossy red (har_recolor.gdshader), same for every colour scheme
NAVY = 10  # fixed dark navy (har_recolor.gdshader), same for every colour scheme
VIOLET = 11  # fixed steel-violet (har_recolor.gdshader), Nova dome and pod rings
SHARP_DEG = 40  # edges folding more than this stay crisp (box/chamfer edges); rounder parts shade smooth
G = 6  # glow: crystal/eye material (secondary hue, fresnel + inner glow in har_recolor.gdshader)
_AX = {"x": 0, "y": 1, "z": 2}


def _coords(axis, t, a, b):
    i = _AX[axis]
    p = [0.0, 0.0, 0.0]
    p[i], p[(i + 1) % 3], p[(i + 2) % 3] = t, a, b
    return p


def loft(axis, sections, ch=T, cap_ch=None, band_ch=None):
    """Closed loft; band_ch: optional per-band channel list (len(sections)-1)."""
    V, Fc, C = [], [], []
    n = len(sections[0][1])
    for t, ring in sections:
        assert len(ring) == n, "rings need the same vertex count"
        for a, b in ring:
            V.append(_coords(axis, t, a, b))
    for k in range(len(sections) - 1):
        c = band_ch[k] if band_ch else ch
        for j in range(n):
            j2 = (j + 1) % n
            Fc.append([k * n + j, k * n + j2, (k + 1) * n + j2, (k + 1) * n + j])
            C.append(c)
    cc = cap_ch or ch
    Fc.append(list(range(n))[::-1])
    C.append(cc)
    m = len(sections) - 1
    Fc.append([m * n + j for j in range(n)])
    C.append(cc)
    return _orient(V, Fc, C)


def rect(a0, a1, b0, b1, ch_a=0.0, ch_b=None):
    """Ring for loft: rectangle in (a, b) with optional corner chamfer (8 verts if chamfered, else 4)."""
    ch_b = ch_a if ch_b is None else ch_b
    if ch_a <= 0:
        return [(a0, b0), (a1, b0), (a1, b1), (a0, b1)]
    return [(a0 + ch_a, b0), (a1 - ch_a, b0), (a1, b0 + ch_b), (a1, b1 - ch_b),
            (a1 - ch_a, b1), (a0 + ch_a, b1), (a0, b1 - ch_b), (a0, b0 + ch_b)]


def box(lo, hi, ch=T, chamfer=0.0):
    (x0, y0, z0), (x1, y1, z1) = lo, hi
    if chamfer <= 0:
        return loft("z", [(z0, rect(x0, x1, y0, y1)), (z1, rect(x0, x1, y0, y1))], ch)
    c = chamfer
    r_in = rect(x0 + c, x1 - c, y0 + c, y1 - c, c)
    r_out = rect(x0, x1, y0, y1, c)
    return loft("z", [(z0, r_in), (z0 + c, r_out), (z1 - c, r_out), (z1, r_in)], ch)


def prism(axis, t0, t1, poly, ch=T, side_ch=None):
    return loft(axis, [(t0, poly), (t1, poly)], side_ch or ch, cap_ch=ch)


def joint(c, r, axis="y", ch=P, sides=16, hl=None):
    """Joint ball: round (16-sided, smooth shaded) prism of radius r and half-length hl (default r) along axis, bevelled ends."""
    i = _AX[axis]
    sides = max(sides, 16)  # round parts get enough segments to shade smooth
    hl = r if hl is None else hl
    ca, cb = c[(i + 1) % 3], c[(i + 2) % 3]

    def ring(rr):
        return [(ca + rr * math.cos(2 * math.pi * k / sides + math.pi / sides),
                 cb + rr * math.sin(2 * math.pi * k / sides + math.pi / sides)) for k in range(sides)]
    e = min(0.5 * r, 0.5 * hl)
    return loft(axis, [(c[i] - hl, ring(r * 0.6)), (c[i] - hl + e, ring(r)), (c[i] + hl - e, ring(r)),
                       (c[i] + hl, ring(r * 0.6))], ch)


def mirror(part):
    """Mirror a part across y=0 (HAR's left <-> right)."""
    V, Fc, C = part
    return _orient([[v[0], -v[1], v[2]] for v in V], [f[::-1] for f in Fc], C)


def _orient(V, Fc, C):
    """Make face winding outward (signed volume > 0)."""
    Va = np.asarray(V, float)
    vol = 0.0
    for f in Fc:
        for k in range(1, len(f) - 1):
            vol += np.dot(Va[f[0]], np.cross(Va[f[k]], Va[f[k + 1]]))
    if vol < 0:
        Fc = [f[::-1] for f in Fc]
    return [list(map(float, v)) for v in V], Fc, list(C)


def load_parts(har):
    return runpy.run_path(str(ROOT / f"tools/blender/hars/{har}_parts.py"))


# ---------------------------------------------------------------- shared part-builder helpers for <har>_parts.py
CENTRAL = {"head", "neck", "chest", "spine", "pelvis"}


def adder(parts):
    """add(name, bone, part, both=False): both=True authors the right side (y<0) and mirrors it to *_l
    (central bones keep their name)."""
    def add(name, bone, part, both=False):
        if both:
            parts.append((name + "_r", bone if bone in CENTRAL else bone + "_r", part))
            parts.append((name + "_l", bone if bone in CENTRAL else bone + "_l", mirror(part)))
        else:
            parts.append((name, bone, part))
    return add


def group_of(name):
    for suf in ("_l", "_r"):
        if name.endswith(suf):
            return name[:-2]
    return name


def apply_tune(parts, tune, carrier=None):
    """<har>_tune.json {group: [dx, dy, dz, sx, sy, sz]} from parts_fit.py (scale about the group centre,
    authored right-side frame, mirrored for *_l). carrier {decal_group: carrier_group}: decals (emblems, stripes)
    move/scale with their carrier, about the carrier's centre, so they stay on its surface."""
    carrier = carrier or {}
    groups = {}
    for n, _b, (V, _F, _C) in parts:
        groups.setdefault(group_of(n), []).append((n, V))
    out = []
    for n, b, (V, F, C) in parts:
        g0 = carrier.get(group_of(n), group_of(n))
        t = tune.get(g0)
        if t and g0 in groups:
            g = -1.0 if n.endswith("_l") else 1.0
            Vr = np.asarray(V, float) * [1, g, 1]
            allv = np.concatenate([np.asarray(v, float) * [1, -1.0 if m.endswith("_l") else 1.0, 1]
                                   for m, v in groups[g0]])
            c = (allv.min(0) + allv.max(0)) / 2
            Vr = (Vr - c) * t[3:6] + c + t[0:3]
            V = (Vr * [1, g, 1]).tolist()
        out.append((n, b, (V, F, C)))
    return out


def load_tune(har):
    import os
    p = ROOT / f"tools/blender/hars/{har}_tune.json"
    if p.exists() and not os.environ.get("PARTS_NO_TUNE"):
        return json.loads(p.read_text())
    return {}


# ---------------------------------------------------------------- Blender side
# part id (1-based, written to the vertex colour alpha as id/255) -> name/bone/component; build_har.py puts it in
# components.json ("parts"). <= 250 parts per HAR.
PART_TABLE = {}


def writer(har):
    """hull_build_tpose writer: re-place the skeleton on the authored joints, then build the authored parts."""
    def run(rig, info, ctx):
        import bpy
        from mathutils import Vector
        import sculpt_trace
        s, off = ctx["s"], ctx["off"]
        D = load_parts(har)
        rig["hull_s"] = float(s)  # mechlab_render.py: exact MECHLAB camera in model space
        rig["hull_off"] = [float(v) for v in off]
        for comp, ci in info.items():
            bpy.data.objects[ci["mesh"]].data.clear_geometry()
        for pb in rig.pose.bones:
            pb.rotation_quaternion = (1, 0, 0, 0)
            pb.location = (0, 0, 0)
        bones = D.get("BONES", {})
        if bones:
            bpy.context.view_layer.objects.active = rig
            bpy.ops.object.mode_set(mode="EDIT")
            for eb in rig.data.edit_bones:
                if eb.name in bones:
                    h, t = (np.asarray(p, float) * s + off for p in bones[eb.name])
                    eb.use_connect = False
                    eb.head, eb.tail, eb.roll = Vector(h), Vector(t), 0.0
            # x_ bones keep their offset to the parent head
            bpy.ops.object.mode_set(mode="OBJECT")
        bpy.context.view_layer.update()
        b2c = {b: comp for comp, ci in info.items() for b in ci["bones"]}
        total = 0
        PART_TABLE.clear()
        for pidx, (name, bone, (V, Fc, C)) in enumerate(D["PARTS"]):
            me = bpy.data.meshes.new(name)
            me.from_pydata([tuple(v) for v in V], [], [tuple(f) for f in Fc])
            me.update()
            ob = bpy.data.objects.new(name, me)
            bpy.context.scene.collection.objects.link(ob)
            comp = b2c.get(bone)
            if comp is None:
                comp = next((c for c, ci in info.items() if bone in ci["bones"] or c == bone), None)
            pb = rig.data.bones.get(bone)
            while comp is None and pb is not None and pb.parent is not None:  # HAR json without a component
                pb = pb.parent                                                # for this bone: use the parent's
                comp = b2c.get(pb.name)
            assert comp is not None, f"part {name}: bone {bone} has no component ({sorted(b2c)})"
            sculpt_trace.append_part(rig, info, comp, bone, ob, C, s, off, sharp_deg=(5 if name.split('_')[0] in D.get("FLAT_PARTS", ()) else SHARP_DEG), smooth=True, pid=pidx + 1)
            PART_TABLE[pidx + 1] = {"name": name, "bone": bone, "component": comp, "faces": len(Fc)}
            total += len(Fc)
        for comp, ci in info.items():
            ob = bpy.data.objects[ci["mesh"]]
            at = ob.data.attributes.get("ch")
            if at is not None:
                names = {1: "primary", 2: "secondary", 3: "tertiary", 4: "fixed", 5: "white", 6: "glow"}
                cnt = {}
                for d in at.data:
                    k = names.get(d.value, "fixed")
                    cnt[k] = cnt.get(k, 0) + 1
                ci["faces_per_channel"] = cnt
        print("CLEAN parts", len(D["PARTS"]), "faces", total, flush=True)
    return run
