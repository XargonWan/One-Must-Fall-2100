"""Sculpt kit for HAR-specific passes (gargoyle/chronos/nova): runs inside build_har.py's optional hook.

All coordinates are idle-sprite pixels as in hars/<har>.json joints: x right, y down, d = depth
(+ away from the camera, i.e. behind the body for the far side). The rest pose IS the idle sprite,
so geometry traced on the idle frame lands on the right bone. Every element is weighted 1.0 to one
bone and painted with one channel ('P','S','T','#') so the runtime palette remap keeps working.
"""
from __future__ import annotations

import math

import bmesh
import bpy
from mathutils import Vector

PX = 0.05
CH_RGBA = {"P": (1, 0, 0, 1), "S": (0, 1, 0, 1), "T": (0, 0, 1, 1), "#": (0, 0, 0, 1)}


class Kit:
    def __init__(self, rig, info, spec):
        self.rig, self.info, self.spec = rig, info, spec
        self.cx, self.cy = spec["idle_map"]["x"], spec["idle_map"]["y"]
        self.geo = {}  # comp -> list of (verts[], faces[[i..]], bone, ch, sharp_deg)

    # ------------------------------------------------------------ coordinates
    def P(self, x, y, d=0.0) -> Vector:
        return Vector(((x + self.cx) * PX, d * PX, -(y + self.cy) * PX))

    def joint(self, name):
        """Joint in idle-sprite px (x, y, d), side depth applied like har_model.load."""
        x, d, z = self.spec["J"][name]
        return x - self.cx, -z - self.cy, d

    def _add(self, comp, bone, ch, verts, faces, sharp=40):
        self.geo.setdefault(comp, []).append((verts, faces, bone, ch, sharp))

    # ------------------------------------------------------------ primitives
    @staticmethod
    def _densify(pts, sub=3):
        if len(pts) < 2:
            return pts
        out = []
        n = len(pts)
        for k in range(n - 1):
            p0, p1, p2, p3 = pts[max(k - 1, 0)], pts[k], pts[k + 1], pts[min(k + 2, n - 1)]
            for j in range(sub):
                u = j / sub
                out.append(tuple(0.5 * (2 * b + (-a + c) * u + (2 * a - 5 * b + 4 * c - e) * u * u
                                        + (-a + 3 * b - 3 * c + e) * u ** 3) for a, b, c, e in zip(p0, p1, p2, p3)))
        out.append(pts[-1])
        return out

    def tube(self, comp, bone, ch, pts, segs=12, expo=2.0, sub=3, cap=True, sharp=50, twist=0.0):
        """Loft along a polyline. pts: (x, y, d, rw[, rd]) - rw radius in the screen plane, rd along depth.
        expo: superellipse exponent (2 = ellipse, 4+ = rounded box). r=0 at an end gives a point."""
        pts = [tuple(p) + ((p[3],) if len(p) == 4 else ()) for p in pts]
        pts = self._densify(pts, sub)
        verts, faces, rings = [], [], []
        for i, (x, y, d, rw, rd) in enumerate(pts):
            c = self.P(x, y, d)
            a = self.P(*pts[max(i - 1, 0)][:3])
            b = self.P(*pts[min(i + 1, len(pts) - 1)][:3])
            t = (b - a).normalized()
            depth = Vector((0, 1, 0))
            n = t.cross(depth)
            if n.length < 1e-4:
                n = Vector((1, 0, 0))
            n.normalize()
            m = n.cross(t).normalized()  # ~ depth axis, orthogonal to t
            if twist:
                ca, sa = math.cos(twist), math.sin(twist)
                n, m = n * ca + m * sa, m * ca - n * sa
            if max(rw, rd) < 1e-3:
                rings.append([len(verts)])
                verts.append(c)
                continue
            ring = []
            for s in range(segs):
                ang = 2 * math.pi * (s + 0.5) / segs
                ca, sa = math.cos(ang), math.sin(ang)
                u = math.copysign(abs(ca) ** (2 / expo), ca)
                v = math.copysign(abs(sa) ** (2 / expo), sa)
                ring.append(len(verts))
                verts.append(c + n * (rw * u * PX) + m * (rd * v * PX))
            rings.append(ring)
        for r0, r1 in zip(rings, rings[1:]):
            if len(r0) == 1 and len(r1) == 1:
                continue
            if len(r0) == 1:
                faces += [[r0[0], r1[(s + 1) % segs], r1[s]] for s in range(segs)]
            elif len(r1) == 1:
                faces += [[r0[s], r0[(s + 1) % segs], r1[0]] for s in range(segs)]
            else:
                faces += [[r0[s], r0[(s + 1) % segs], r1[(s + 1) % segs], r1[s]] for s in range(segs)]
        if cap:
            if len(rings[0]) > 1:
                faces.append(list(reversed(rings[0])))
            if len(rings[-1]) > 1:
                faces.append(list(rings[-1]))
        self._add(comp, bone, ch, verts, faces, sharp)

    def slab(self, comp, bone, ch, outline, thick=1.0, normal=(0, 1, 0), sharp=60):
        """Extruded polygon (membranes, fins, plates). outline: (x, y, d) points in order.
        Thickness (px) along `normal` (world axis; (0,1,0) = depth)."""
        nrm = Vector(normal).normalized()
        P = [self.P(*p) for p in outline]
        h = thick * PX / 2
        k = len(P)
        cen = sum(P, Vector()) / k
        verts = [p - nrm * h for p in P] + [p + nrm * h for p in P] + [cen - nrm * h, cen + nrm * h]
        faces = [[i, (i + 1) % k, k + (i + 1) % k, k + i] for i in range(k)]
        for i in range(k):  # fan caps: robust for non-planar outlines
            j = (i + 1) % k
            faces.append([j, i, 2 * k])
            faces.append([k + i, k + j, 2 * k + 1])
        self._add(comp, bone, ch, verts, faces, sharp)

    def ball(self, comp, bone, ch, x, y, d, rx, ry=None, rd=None, u=14, v=8):
        ry = rx if ry is None else ry
        rd = rx if rd is None else rd
        verts, faces = [], []
        c = self.P(x, y, d)
        verts.append(c + Vector((0, 0, ry * PX)))
        for i in range(1, v):
            th = math.pi * i / v
            for j in range(u):
                ph = 2 * math.pi * j / u
                verts.append(c + Vector((rx * math.sin(th) * math.cos(ph) * PX, rd * math.sin(th) * math.sin(ph) * PX,
                                         ry * math.cos(th) * PX)))
        verts.append(c - Vector((0, 0, ry * PX)))
        last = len(verts) - 1
        for j in range(u):
            faces.append([0, 1 + (j + 1) % u, 1 + j])
        for i in range(v - 2):
            for j in range(u):
                a, b = 1 + i * u + j, 1 + i * u + (j + 1) % u
                faces.append([a, b, b + u, a + u])
        base = 1 + (v - 2) * u
        for j in range(u):
            faces.append([base + j, base + (j + 1) % u, last])
        self._add(comp, bone, ch, verts, faces, 80)

    # ------------------------------------------------------------ commit
    def remove_parts(self, names):
        """Drop the generic lofted parts (by hars/<har>.json part name); geometry only, bones stay."""
        idx = {i for i, p in enumerate(self.spec["parts"]) if p["name"] in names}
        for comp, ci in self.info.items():
            obj = bpy.data.objects[ci["mesh"]]
            bm = bmesh.new()
            bm.from_mesh(obj.data)
            pl = bm.faces.layers.int.get("part")
            dead = [f for f in bm.faces if pl is not None and f[pl] in idx]
            if dead:
                bmesh.ops.delete(bm, geom=dead, context="FACES")
                loose = [v for v in bm.verts if not v.link_faces]
                bmesh.ops.delete(bm, geom=loose, context="VERTS")
                bm.to_mesh(obj.data)
            bm.free()

    def commit(self):
        for comp, items in self.geo.items():
            ci = self.info[comp]
            obj = bpy.data.objects[ci["mesh"]]
            bm = bmesh.new()
            bm.from_mesh(obj.data)
            col = bm.loops.layers.color.get("paint") or bm.loops.layers.float_color.get("paint")
            dl = bm.verts.layers.deform.verify()
            chl = bm.faces.layers.int.get("ch")
            for verts, faces, bone, ch, sharp in items:
                vg = obj.vertex_groups.get(bone) or obj.vertex_groups.new(name=bone)
                bv = [bm.verts.new(v) for v in verts]
                for v in bv:
                    v[dl][vg.index] = 1.0
                new = []
                for f in faces:
                    try:
                        nf = bm.faces.new([bv[i] for i in f])
                    except ValueError:
                        continue
                    new.append(nf)
                    for lp in nf.loops:
                        lp[col] = CH_RGBA[ch]
                    if chl is not None:
                        nf[chl] = "PST#".index(ch) + 1
                bmesh.ops.recalc_face_normals(bm, faces=new)
                es = {e for f in new for e in f.edges}
                for e in es:
                    e.smooth = not (len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(sharp))
                if bone not in ci["bones"]:
                    ci["bones"] = sorted(set(ci["bones"]) | {bone})
            for f in bm.faces:
                f.smooth = True
            bm.to_mesh(obj.data)
            bm.free()
        # refresh per-channel face counts
        for comp, ci in self.info.items():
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
