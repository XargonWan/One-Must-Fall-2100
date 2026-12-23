"""Small bmesh toolkit for per-HAR sculpt hooks (tools/blender/hars/<har>_sculpt.py).

All inputs are in origin-space sprite px like har_model spec["J"]: X right (HAR faces +X),
Y depth (negative = towards the camera, i.e. the HAR's right side), Z up. Output in metres.
"""
import math

import bmesh
from mathutils import Matrix, Vector

import har_model as hm

PX = hm.PX


class Kit:
    def __init__(self, har: str):
        self.spec = hm.load(har)

    def j(self, name: str) -> Vector:
        return Vector(self.spec["J"][name])

    def sp(self, x: float, y: float, d: float = 0.0) -> Vector:
        """Idle-sprite pixel (x right, y down) at depth d -> origin-space px."""
        ch = self.spec["idle_map"]
        return Vector((x + ch["x"], d, -(y + ch["y"])))

    def sampler(self, default: str = "S", r: int = 2):
        """Channel callable: majority of idle-sprite paint pixels around the face centre (X/Z projection,
        so the in-game side view shows the sprite's colours); fixed '#' pixels count low (effects)."""
        ch = self.spec["idle_map"]

        def f(face):
            c = face.calc_center_median() / PX
            px, py = int(math.floor(c.x - ch["x"])), int(math.floor(-c.z - ch["y"]))
            cnt = {}
            for yy in range(py - r, py + r + 1):
                for xx in range(px - r, px + r + 1):
                    if 0 <= yy < ch["h"] and 0 <= xx < ch["w"]:
                        k = ch["rows"][yy][xx]
                        if k != ".":
                            cnt[k] = cnt.get(k, 0) + (0.2 if k == "#" else 1)
            return max(cnt, key=cnt.get) if cnt else default
        return f

    @staticmethod
    def frame(a: Vector, b: Vector, up: Vector | None = None):
        """Unit axis u (a->b), screen-plane normal n, third axis w, length."""
        d = b - a
        ln = d.length
        u = d / ln if ln > 1e-6 else Vector((0, 0, 1))
        ref = up or Vector((0, 1, 0))
        if abs(u.dot(ref)) > 0.95:
            ref = Vector((1, 0, 0))
        n = ref.cross(u).normalized()
        w = u.cross(n).normalized()
        return u, n, w, ln

    def loft(self, bm, a, b, secs, segs: int = 8, phase: float = 0.5, up=None, cap: bool = True) -> list:
        """Loft along a->b. secs: (t, w, d[, on, ow, exp, twist_deg]); w along n, d along w-axis.

        exp 1 = diamond, 2 = ellipse, 4+ = rounded box. w=d=0 collapses to a tip vertex."""
        a, b = Vector(a), Vector(b)
        u, n, w, ln = self.frame(a, b, up)
        rings = []
        for s in secs:
            t, wd, dp = s[0], s[1], s[2]
            on = s[3] if len(s) > 3 else 0.0
            ow = s[4] if len(s) > 4 else 0.0
            ex = s[5] if len(s) > 5 else 2.0
            tw = math.radians(s[6]) if len(s) > 6 else 0.0
            c = a + u * (t * ln) + n * on + w * ow
            if wd <= 1e-4 and dp <= 1e-4:
                rings.append([bm.verts.new(c * PX)])
                continue
            r = []
            for i in range(segs):
                ang = 2 * math.pi * (i + phase) / segs + tw
                ca, sa = math.cos(ang), math.sin(ang)
                x = (wd / 2) * math.copysign(abs(ca) ** (2 / ex), ca)
                y = (dp / 2) * math.copysign(abs(sa) ** (2 / ex), sa)
                r.append(bm.verts.new((c + n * x + w * y) * PX))
            rings.append(r)
        faces = []
        for r0, r1 in zip(rings, rings[1:]):
            if len(r0) == 1 and len(r1) == 1:
                continue
            for i in range(segs):
                if len(r0) == 1:
                    faces.append(bm.faces.new((r0[0], r1[(i + 1) % segs], r1[i])))
                elif len(r1) == 1:
                    faces.append(bm.faces.new((r0[i], r0[(i + 1) % segs], r1[0])))
                else:
                    faces.append(bm.faces.new((r0[i], r0[(i + 1) % segs], r1[(i + 1) % segs], r1[i])))
        if cap:
            for r in (rings[0], rings[-1]):
                if len(r) > 2:
                    faces.append(bm.faces.new(r))
        return faces

    def spike(self, bm, base: Vector, tip: Vector, w: float, d: float, segs: int = 4, up=None) -> list:
        return self.loft(bm, base, tip, [(0, w, d, 0, 0, 1.0), (1, 0, 0)], segs=segs, phase=0.0, up=up)

    def plate(self, bm, pts2d, center: Vector, xaxis: Vector, yaxis: Vector, thick: float, bevel: float = 0.0) -> list:
        """Extruded flat polygon (pts2d in the x/y axes basis), thickness along x×y; optional chamfer."""
        xaxis, yaxis = Vector(xaxis).normalized(), Vector(yaxis).normalized()
        nrm = xaxis.cross(yaxis).normalized()
        front = [bm.verts.new((center + xaxis * px + yaxis * py - nrm * thick / 2) * PX) for px, py in pts2d]
        back = [bm.verts.new((center + xaxis * px + yaxis * py + nrm * thick / 2) * PX) for px, py in pts2d]
        faces = [bm.faces.new(front), bm.faces.new(list(reversed(back)))]
        k = len(pts2d)
        for i in range(k):
            faces.append(bm.faces.new((front[(i + 1) % k], front[i], back[i], back[(i + 1) % k])))
        if bevel > 0:
            edges = list({e for f in faces for e in f.edges})
            res = bmesh.ops.bevel(bm, geom=edges + list({v for f in faces for v in f.verts}), offset=bevel * PX,
                                  segments=1, affect="EDGES")
            faces = list({f for f in faces if f.is_valid} | set(res["faces"]))
        return faces

    def ball(self, bm, c: Vector, r: float, segs: int = 12) -> list:
        ret = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=max(6, segs * 2 // 3), radius=r * PX,
                                        matrix=Matrix.Translation(Vector(c) * PX))
        vs = set(ret["verts"])
        return [f for f in bm.faces if all(v in vs for v in f.verts)]

    def cyl(self, bm, a: Vector, b: Vector, r: float, segs: int = 12, r2: float | None = None) -> list:
        return self.loft(bm, a, b, [(0, 2 * r, 2 * r), (1, 2 * (r2 if r2 is not None else r), 2 * (r2 if r2 is not None else r))],
                         segs=segs)


    # ------------------------------------------------------------ stacked-ring bodies (refine pass)
    def stack(self, bm, rows, segs: int = 32, expo: float = 2.6, step: float = 1.0) -> list:
        """Closed body from horizontal rings, top -> bottom. rows: (sprite y, x centre, w = X width (fight idle),
        d = lateral width (MECHLAB front)); interpolated to ~`step` px rings; both ends fan-capped."""
        dense = []
        for (y0, *a), (y1, *b) in zip(rows, rows[1:]):
            n = max(1, int(math.ceil(abs(y1 - y0) / step)))
            dense += [(y0 + (y1 - y0) * k / n, *[p + (q - p) * k / n for p, q in zip(a, b)]) for k in range(n)]
        dense.append(tuple(rows[-1]))
        rings = []
        for y, cx, wd, dp in dense:
            r = []
            for i in range(segs):
                ang = 2 * math.pi * (i + 0.5) / segs
                ca, sa = math.cos(ang), math.sin(ang)
                u = math.copysign(abs(ca) ** (2 / expo), ca)
                v = math.copysign(abs(sa) ** (2 / expo), sa)
                r.append(bm.verts.new(self.sp(cx + u * wd / 2, y, v * dp / 2) * PX))
            rings.append(r)
        faces = []
        for r0, r1 in zip(rings, rings[1:]):
            faces += [bm.faces.new((r0[i], r1[i], r1[(i + 1) % segs], r0[(i + 1) % segs])) for i in range(segs)]
        for r, (y, cx, _, _) in ((rings[0], dense[0]), (rings[-1], dense[-1])):
            c = bm.verts.new(self.sp(cx, y) * PX)
            faces += [bm.faces.new((r[i], r[(i + 1) % segs], c)) for i in range(segs)]
        return faces

    def front_sampler(self, har: str, axis_x: float, fallback, frame: int = 0):
        """Channel callable from the MECHLAB turntable channel map (reference/local/turntable/<har>/fNN.json, local
        data read at build time like the idle sampler): face -> channel at (sprite y, lateral depth). Front/back
        and the far flank use it; the camera-side flank (-Y, what the game shows) uses `fallback` (fight sprite)."""
        import json
        path = hm.ROOT / f"reference/local/turntable/{har}/f{frame:02d}.json"
        if not path.exists():
            return fallback
        rows = json.loads(path.read_text())["rows"]
        top = next(i for i, r in enumerate(rows) if r.strip("."))
        bot = max(i for i, r in enumerate(rows) if r.strip("."))
        cols = sorted(x for r in rows[len(rows) // 2:] for x, c in enumerate(r) if c != ".")
        cx = cols[len(cols) // 2]
        ch = self.spec["idle_map"]
        scale = (bot - top) / float(ch["h"] - 1)

        def f(face):
            c = face.calc_center_median() / PX
            x, y, d = c.x - ch["x"], -c.z - ch["y"], c.y
            if d < 0 and -d > abs(x - axis_x) * 1.5:
                return fallback(face) if callable(fallback) else fallback
            ry = int(round(top + y * scale))
            for k in (1.0, 0.85, 0.7, 0.5):
                ix = int(round(cx + d * k))
                if 0 <= ry < len(rows) and 0 <= ix < len(rows[ry]) and rows[ry][ix] in "PST":
                    return rows[ry][ix]
            return fallback(face) if callable(fallback) else fallback
        return f


def by_height(z_split: list, chans: list):
    """Channel by face centre height (px, Z up): chans[i] for z below z_split[i] ... (top-to-bottom order)."""
    def f(face):
        z = face.calc_center_median().z / PX
        for zs, c in zip(z_split, chans):
            if z > zs:
                return c
        return chans[-1]
    return f


def install_3d_lofts(g: dict) -> None:
    """Make build_har's generic lofts follow the full 3D joint axis when a part's joints differ in depth.

    Call as `install_3d_lofts(globals())` from a <har>_sculpt.py hook. Parts whose two joints share a
    depth keep the generic planar loft; others get the same sections along a->b in 3D, so a joint can be
    pushed toward/away from the camera (true limb length) without changing the fight-sprite projection."""
    gen_loft, gen_ring = g["build_loft"], g["ring"]
    lat_now = [None]

    def ring(center, n2, w, d, ch):
        pts = gen_ring(center, n2, w, d, ch)
        if lat_now[0] is None:
            return pts
        y, lat = Vector((0, 1, 0)), lat_now[0]
        return [center + n2 * (p - center).dot(n2) + lat * (p - center).dot(y) for p in pts]

    def build_loft(bm, part):
        spec, PXg = g["SPEC"], g["PX"]
        a3 = Vector(spec["J"][part["a"]])
        b3 = Vector(spec["J"][part.get("b", part["a"])])
        if abs(a3.y - b3.y) < 1e-6 or (b3 - a3).length < 1e-6:
            return gen_loft(bm, part)
        (ax, az), (dx, dz), (nx, nz), ln = hm.section_frame(spec, part)
        u = (b3 - a3).normalized()
        ln3 = (b3 - a3).length
        n2 = Vector((nx, 0, nz))
        n2 = (n2 - u * n2.dot(u)).normalized()
        lat = u.cross(n2)
        lat_now[0] = lat if lat.y >= 0 else -lat
        ch = part.get("chamfer", 0.35)
        rings = []
        for t, w, d, o, oy in g["smooth_sections"](part["sections"]):
            c = (a3 + u * (t * ln3) + n2 * o + Vector((0, part.get("dy", 0.0) + oy, 0))) * PXg
            rings.append([bm.verts.new(p) for p in ring(c, n2, w * PXg, d * PXg, ch)])
        lat_now[0] = None
        segs = len(rings[0])
        faces = []
        for r0, r1 in zip(rings, rings[1:]):
            for i in range(segs):
                faces.append(bm.faces.new((r0[i], r0[(i + 1) % segs], r1[(i + 1) % segs], r1[i])))
        faces.append(bm.faces.new(tuple(reversed(rings[0]))))
        faces.append(bm.faces.new(tuple(rings[-1])))
        return faces

    g["ring"], g["build_loft"] = ring, build_loft
