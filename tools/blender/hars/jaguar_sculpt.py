# Jaguar sculpt overrides, exec'd into build_har.py globals (see the hook at the end of build_har.py).
# The MECHLAB.BK turntable shows the original 1994 Jaguar as a faceted low-poly model: flat-shaded
# chamfered boxes, an inverted-trapezoid cat head, a wide inverted-trapezoid chest with twin back fins,
# primary-coloured joints. These overrides swap the generic rounded lofts for that hard-surface look;
# bones, components, sockets and the paint mask stay exactly as the generic builder makes them.
SEGS = 8          # chamfered-box cross-sections (octagons), not tubes
SUB = 0           # straight facets between authored sections
SHARP_DEG = 28    # every fold of the armour shades crisp, like the original flat-shaded renders


YAW = 0.0  # per-part "yaw" can still turn a box toward the camera; default axis-aligned (w = side, d = front)
_YAW = [YAW]
_LAT = [None]  # lateral axis of the current loft (u x n2); None = world Y


def ring(center, n2, w, d, ch):
    """Chamfered box turned by _YAW toward the camera.

    `w` is the screen width measured on the 3/4-view fight sprite, `d` the true lateral width measured
    on the MECHLAB turntable front view; the forward extent is solved so the projected width stays `w`."""
    y = _LAT[0] if _LAT[0] is not None else Vector((0, 1, 0))
    th = math.radians(_YAW[0])
    cs, sn = math.cos(th), math.sin(th)
    hl = min(d / 2, (w / 2) * 0.8 / max(sn, 1e-3))
    hf = max((w / 2 - hl * sn) / max(cs, 1e-3), 0.15 * hl, PX * 0.3)
    fwd, lat = n2 * cs - y * sn, n2 * sn + y * cs
    c = max(0.08, min(0.95, ch * 1.6)) * min(hf, hl)
    pts2 = [(hf, -hl + c), (hf, hl - c), (hf - c, hl), (-hf + c, hl),
            (-hf, hl - c), (-hf, -hl + c), (-hf + c, -hl), (hf - c, -hl)]
    return [center + fwd * a + lat * b for a, b in pts2]


def build_loft(bm, part):
    # 3D axis: joints may differ in depth (arms foreshortened toward/away from the camera in the 3/4 fight
    # sprites keep their 2D projection but get the true MECHLAB length).
    (ax, az), (dx, dz), (nx, nz), ln = hm.section_frame(SPEC, part)
    a3 = Vector(SPEC["J"][part["a"]])
    b3 = Vector(SPEC["J"][part.get("b", part["a"])])
    dy_off = part.get("dy", 0.0)
    ax3 = b3 - a3
    ln3 = ax3.length if ax3.length > 1e-6 else ln
    u = ax3.normalized() if ax3.length > 1e-6 else Vector((dx, 0, dz))
    n2 = Vector((nx, 0, nz))
    n2 = (n2 - u * n2.dot(u)).normalized()
    lat = u.cross(n2)
    _LAT[0] = lat if lat.dot(Vector((0, 1, 0))) >= 0 else -lat
    ch = part.get("chamfer", 0.35)
    _YAW[0] = part.get("yaw", YAW)
    rings = []
    for t, w, d, o, oy in smooth_sections(part["sections"]):
        p = a3 + u * (t * ln3) + n2 * o + Vector((0, dy_off + oy, 0))
        c = p * PX
        rings.append([bm.verts.new(p) for p in ring(c, n2, w * PX, d * PX, ch)])
    faces = []
    for r0, r1 in zip(rings, rings[1:]):
        for i in range(SEGS):
            faces.append(bm.faces.new((r0[i], r0[(i + 1) % SEGS], r1[(i + 1) % SEGS], r1[i])))
    faces.append(bm.faces.new(tuple(reversed(rings[0]))))  # flat caps: crisp plate ends
    faces.append(bm.faces.new(tuple(rings[-1])))
    return faces


def build_round(bm, part):
    c3 = SPEC["J"][part["a"]]
    ox, oz = part.get("off", [0, 0])
    c = Vector(((c3[0] + ox) * PX, (c3[1] + part.get("dy", 0.0)) * PX, (c3[2] + oz) * PX))
    r = part["r"] * PX
    mat = Matrix.Translation(c) @ Matrix.Rotation(math.pi / 2, 4, "X")
    if part["shape"] == "ball":
        ret = bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=6, radius=r, matrix=Matrix.Translation(c))
    else:  # octagonal hinge drum
        ret = bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=r, radius2=r,
                                    depth=part.get("d", 8) * PX, matrix=mat)
    vs = set(ret["verts"])
    return [f for f in bm.faces if all(v in vs for v in f.verts)]


# Shoulder fins are true 3D blades (generic lofts are planar in X/Z): MECHLAB front view shows them rising
# up and out from the shoulder tops at ~35 deg, the side view puts them slightly behind the chest.
from sculpt_kit import Kit  # noqa: E402

_K = Kit(HAR)
SKIP = {"fin", "fin2"}


def sculpt_component(bm, comp, add):
    if comp != "torso":
        return
    for a, b in (("fin_a", "fin_b"), ("fin2_a", "fin2_b")):
        add(_K.loft(bm, _K.j(a), _K.j(b), [(0, 3.2, 1.6, 0, 0, 1.2), (0.7, 2.2, 1.2, 0, 0, 1.2), (1, 0, 0)],
                    segs=4, phase=0.0), "x_jaguar_fin", "T")
