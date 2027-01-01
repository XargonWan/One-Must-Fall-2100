"""Nova (FIGHTR10) clean low-poly parts, rebuilt on the MECHLAB turntable (anim 25) like blueprints.

Nova: round helmet with two V horns, red face with gold ear lenses (paint), two long round gold blade rods rising
up-out from behind the shoulders (bones x_nova_fin), a wide blue shoulder plate over red upper-arm tubes, gold
elbow rings, long bevelled blue forearm boxes and gold fists, a red chest with a gold centre plate and a gold
codpiece strip on a blue abdomen that widens to the hips (paint), blue hip skirts over red thighs, gold knee pads,
blue shins, red ankle cuffs and big blue boots with the toe forward.
Units = MECHLAB px, hull frame (x front, y = HAR's left = image right in the front view, z up). Front view f00
frame (86, 1), side f05 frame (140, 0) (front row = side row - 1), turntable axis column 155.20 (nova_hull.npz).
Rounded parts are cylinders/superellipse lofts; chest/abdomen/face colour regions are paint (sculpt_paint).
Right side authored (y < 0) and mirrored. Checklist: docs/comparison/NOVA_DETAILS.md.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sculpt_clean import NAVY, P, RED, S, STEEL, T, VIOLET, W, adder, rect  # noqa: E402
from sculpt_clean import loft as _loft  # noqa: E402
from sculpt_paint import ering, paint, ploft  # noqa: E402


AX = 155.20
COS = math.cos(math.radians(15))


def YL(c):  # left edge of front col c
    return c + 86 - AX


def YR(c):
    return c + 87 - AX


def FT(r):  # top of front row r at x = 0
    return (60 - (1 + r)) / COS


def FB(r):
    return FT(r + 1)


def FR(r):
    return FT(r + 0.5)


Z_TOP = FT(1)
Z_CHIN = FR(12.0)
Z_NECK = FR(13.0)
Z_SHO = FR(17.0)   # 1 row up vs 18 (mechlab sprite arms rows 14-22; 2.5 rows up made the silhouette worse)
Z_WAIST = FR(40.0)
Z_HIPJ = FR(51.0)
# Legs: MECHLAB frame hip row 45 -> sole row 91 (sprite) = 44 rows: thigh 18.5 + shin 16 + boot 9 px (calibrated; the sprite kick reaches ~55 in plane but MECHLAB 1:1 is the authority).
# The hip BALL sits up in the pelvis (skirt top, row 45) while pelvis/spine keep Z_HIPJ, so only leg bones change.
Z_HIPL = FR(45.0)
Z_KNEE = Z_HIPL - 18.5
Z_ANKLE = Z_KNEE - 16.0
Z_SOLE = Z_ANKLE - 9.0
Y_SHO = 21.0   # shoulder joint at the shoulder plate edge (red upper arm starts col 48)
Y_ELB = 34.0   # gold elbow ring cols 33-36
Y_WRI = 61.0   # gold fist cols 0-7
Y_HAND = 69.0
Y_LEG = 6.3
XL = 2.2       # leg depth centre (side cols 9-17; +0.8 lower-body shift below)

BONES = {
    "pelvis": ((0, 0, FR(54.0)), (0, 0, Z_HIPJ)),
    "spine": ((0, 0, Z_HIPJ), (0, 0, Z_WAIST)),
    "chest": ((0, 0, Z_WAIST), (0, 0, Z_NECK)),
    "neck": ((0, 0, Z_NECK), (0, 0, Z_CHIN)),
    "head": ((0, 0, Z_CHIN), (0, 0, Z_TOP)),
}
for _s, _g in (("r", -1), ("l", 1)):
    BONES.update({
        f"shoulder_{_s}": ((0, _g * 8.0, Z_SHO + 1.0), (0, _g * Y_SHO, Z_SHO)),
        f"upperarm_{_s}": ((0, _g * Y_SHO, Z_SHO), (0, _g * Y_ELB, Z_SHO)),
        f"forearm_{_s}": ((0, _g * Y_ELB, Z_SHO), (0, _g * Y_WRI, Z_SHO)),
        f"hand_{_s}": ((0, _g * Y_WRI, Z_SHO), (0, _g * Y_HAND, Z_SHO)),
        f"x_nova_fin_{_s}": ((0.0, _g * 13.0, FR(12.5)), (3.0, _g * 44.0, FR(3.5))),
        f"thigh_{_s}": ((XL, _g * Y_LEG, Z_HIPL), (XL, _g * Y_LEG, Z_KNEE)),
        f"shin_{_s}": ((XL, _g * Y_LEG, Z_KNEE), (XL, _g * Y_LEG, Z_ANKLE)),
        f"foot_{_s}": ((XL, _g * Y_LEG, Z_ANKLE), (6.0, _g * Y_LEG, Z_SOLE + 1.0)),
    })

BORE = 7  # fixed dark mid-grey (har_recolor.gdshader): pods and spikes stay dark navy-ish for every colour scheme
PARTS = []
add = adder(PARTS)


def zl(secs, ch=T, n=16, p=2.0, cy=0.0):
    """vertical loft of (z, x_front, x_back, half_width[, p]) sections centred on y = cy."""
    return ploft("z", [(s[0], ering((s[1] + s[2]) / 2, cy, (s[1] - s[2]) / 2, s[3], n, s[4] if len(s) > 4 else p))
                       for s in secs], ch)


def yl(secs, ch, z, x=0.5, n=12, p=2.0):
    """horizontal (y) loft of (y, rz, rx) sections round (z, x)."""
    return ploft("y", [(y, ering(z, x, rz, rx, n, p)) for y, rz, rx in secs], ch)


# ---------------------------------------------------------------- head: round helmet rows 2-12 (hw 7-8), crest on
# top (rows 2-3 cols 67-74), red face + gold ear lenses painted; V horns from the helmet sides up-out to the tips
# at row 0 cols 56 / 84
HEAD_UP = 5.8  # head step 6: dome, pods, fins and spikes sit this many sprite rows higher so the big head stands above the shoulder plate


def FTH(r):
    return FT(r - HEAD_UP)


def FRH(r):
    return FR(r - HEAD_UP)


_HEAD = [  # head step 6 (newsroom NovaHead render): WIDE shallow faceted dome (hw ~10.8 ~ pod length), crest bump on top
    (FTH(12.0), 4.6, -6.8, 8.4, 2.4),
    (FTH(10.0), 6.5, -9.0, 11.8, 2.4),
    (FTH(8.0), 7.0, -9.4, 12.1, 2.4),
    (FTH(6.0), 6.4, -8.6, 11.4, 2.2),
    (FTH(4.5), 5.6, -7.6, 9.2, 2.2),
    (FTH(3.5), 4.2, -6.2, 6.9, 2.2),
]
# head step A (owner: ONE smooth oval head, no dome/rim split): egg-shaped ellipsoid wider than tall, fixed steel-violet.
DR = 14.95          # half width (y)
DAX = 8.5          # half depth (x)
DCX = -1.2
DHZ = 4.8          # half height
DZC = FTH(7.6)


def _front_x(y, z):
    q = 1.0 - (y / DR) ** 2 - ((z - DZC) / DHZ) ** 2
    return DCX + DAX * math.sqrt(max(q, 0.0))


_NSIDE = 12
_CROWN = 0.85   # top cap at 0.85 of the dome height (flattened crown)
_RIDGE = 0.55   # central front-to-back ridge lift on the crown
_TIP = 0.82     # the two vertices beside the front vertex sit back: the forehead slopes to a central point


def _helmet():
    """faceted helmet shell: 12-sided lathe (flat facets), flattened crown with a central ridge, forehead point."""
    T_ = [-1.05, -0.75, -0.4, 0.0, 0.4, 0.7, _CROWN]
    V, F = [], []
    for t in T_:
        sc = max(math.sqrt(max(1 - min(t, 1.0) ** 2, 0.0)), 0.3)
        for j in range(_NSIDE):
            th = 2 * math.pi * j / _NSIDE
            fx = 1.0 if j == 0 else (_TIP if j in (1, _NSIDE - 1) else 1.0)
            x = DCX + DAX * sc * math.cos(th) * fx
            y = DR * sc * math.sin(th)
            z = DZC + DHZ * t
            if t == _CROWN and j in (0, _NSIDE // 2):
                z += _RIDGE
            V.append([x, y, z])
    n = _NSIDE
    for k in range(len(T_) - 1):
        for j in range(n):
            j2 = (j + 1) % n
            F.append([k * n + j, k * n + j2, (k + 1) * n + j2, (k + 1) * n + j])
    F.append(list(range(n))[::-1])
    top = (len(T_) - 1) * n
    for j in range(1, n // 2):           # y>0 half, fan from the front ridge vertex
        F.append([top, top + j, top + j + 1])
    for j in range(n // 2, n - 1):       # y<0 half
        F.append([top, top + j, top + j + 1])
    from sculpt_clean import _orient as _o
    return _o(V, F, [VIOLET] * len(F))


_HV, _HF, _HC = _helmet()

# ---- owner close-up: the OUTER helmet shell has a pentagonal WINDOW at the front (wide at the top, straight sides, tapering
# to a blunt chin point) edged by a thin lighter RIM; the dark INNER HEAD (head_inner) shows through it.
_WT = DZC + 0.45 * DHZ          # window top z
_WH = 0.6 * 1.9 * DHZ          # window height = 60% of the helmet height (photo proportions; spec 45% read as a flat mouth)
_WB = _WT - _WH                 # window bottom z
_WHW = 0.40 * DR             # half width 45% of the helmet half width (spec 55%: too wide vs the photo)
_WBF = 0.22
_WPOLY = [(-_WHW, _WT), (_WHW, _WT), (_WHW, _WT - 0.55 * _WH), (_WBF * _WHW, _WB), (-_WBF * _WHW, _WB), (-_WHW, _WT - 0.55 * _WH)]  # vertical upper 55%, bottom 22% of the top
_RIM = 0.8


def _planes(poly, d=0.0):
    """inside half-planes (a, b, c): a*y + b*z + c >= 0 for a CW/CCW polygon (auto-oriented), each edge shifted out by d."""
    area = sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1] for i in range(len(poly)))
    sg = 1.0 if area > 0 else -1.0
    out = []
    for i in range(len(poly)):
        (y0, z0), (y1, z1) = poly[i], poly[(i + 1) % len(poly)]
        dy, dz = y1 - y0, z1 - z0
        ln = math.hypot(dy, dz)
        a, b = -dz * sg / ln, dy * sg / ln
        out.append((a, b, -(a * y0 + b * z0) + d))
    return out


def _clip(poly, pl, keep_inside=True):
    """Sutherland-Hodgman against one half-plane on [(y, z, x)] points."""
    a, b, c = pl
    if not keep_inside:
        a, b, c = -a, -b, -c
    res = []
    n = len(poly)
    for i in range(n):
        p, q = poly[i], poly[(i + 1) % n]
        fp, fq = a * p[0] + b * p[1] + c, a * q[0] + b * q[1] + c
        if fp >= 0:
            res.append(p)
        if (fp >= 0) != (fq >= 0):
            t = fp / (fp - fq)
            res.append(tuple(p[k] + t * (q[k] - p[k]) for k in range(3)))
    return res


def _subtract(poly, planes):
    """(inside, [outside convex pieces]) of a convex poly against a convex region given by half-planes."""
    outside = []
    cur = poly
    for pl in planes:
        if len(cur) < 3:
            break
        o = _clip(cur, pl, False)
        if len(o) >= 3:
            outside.append(o)
        cur = _clip(cur, pl, True)
    return (cur if len(cur) >= 3 else None), outside


def _window_helmet():
    tris = []
    for f in _HF:
        for k in range(1, len(f) - 1):
            tris.append((f[0], f[k], f[k + 1]))
    pw, po = _planes(_WPOLY), _planes(_WPOLY, _RIM)
    keep, rim = [], []
    for tri in tris:
        P3 = [_HV[i] for i in tri]
        ux, uy, uz = [P3[1][k] - P3[0][k] for k in range(3)]
        vx, vy, vz = [P3[2][k] - P3[0][k] for k in range(3)]
        nx = uy * vz - uz * vy
        nref = (nx, uz * vx - ux * vz, ux * vy - uy * vx)
        nl = math.sqrt(nx * nx + nref[1] ** 2 + nref[2] ** 2)
        cx = sum(p[0] for p in P3) / 3
        if abs(nx) / max(nl, 1e-9) < 0.25 or cx < DCX + 1.5:
            keep.append((P3, nref))
            continue
        # plane x = x0 + ay*(y-y0) + az*(z-z0) from the triangle
        det = uy * vz - uz * vy
        # solve x as a function of (y, z): du = (uy, uz) -> ux, dv = (vy, vz) -> vx
        ay = (ux * vz - vx * uz) / det
        az = (uy * vx - vy * ux) / det

        def lift(y, z, P=P3, ay=ay, az=az):
            return (y, z, P[0][0] + ay * (y - P[0][1]) + az * (z - P[0][2]))
        poly = [(q[1], q[2], q[0]) for q in P3]
        _, outs = _subtract(poly, pw)
        for o in outs:
            inr, rest = _subtract(o, po)
            if inr:
                rim.append(([(lift(y, z)[2], y, z) for (y, z, _x) in inr], nref))
            for r in rest:
                keep.append(([(lift(y, z)[2], y, z) for (y, z, _x) in r], nref))
    return keep, rim


def _weld(polys, ch):
    idx, V, F = {}, [], []
    for pl, nr in polys:
        a_, b_, c_ = pl[0], pl[1], pl[2]
        cr = ((b_[1] - a_[1]) * (c_[2] - a_[2]) - (b_[2] - a_[2]) * (c_[1] - a_[1]),
              (b_[2] - a_[2]) * (c_[0] - a_[0]) - (b_[0] - a_[0]) * (c_[2] - a_[2]),
              (b_[0] - a_[0]) * (c_[1] - a_[1]) - (b_[1] - a_[1]) * (c_[0] - a_[0]))
        if sum(cr[k] * nr[k] for k in range(3)) < 0:
            pl = pl[::-1]
        ids = []
        for p in pl:
            k = tuple(round(c, 4) for c in p)
            if k not in idx:
                idx[k] = len(V)
                V.append(list(k))
            ids.append(idx[k])
        ids = [i for n, i in enumerate(ids) if i != ids[n - 1]]
        for k in range(1, len(ids) - 1):
            F.append([ids[0], ids[k], ids[k + 1]])
    return V, F, [ch] * len(F)


_KEEP, _RIMP = _window_helmet()
add("head", "head", _weld(_KEEP, VIOLET))
add("head_rim", "head", _weld(_RIMP, STEEL))


def _shell_x(y, z):
    """front surface x of the UNCUT helmet at (y, z) (x-ray against the shell triangles, nearest front hit)."""
    best = -99.0
    for f in _HF:
        for k in range(1, len(f) - 1):
            a, b, c = _HV[f[0]], _HV[f[k]], _HV[f[k + 1]]
            d = (b[1] - a[1]) * (c[2] - a[2]) - (b[2] - a[2]) * (c[1] - a[1])
            if abs(d) < 1e-9:
                continue
            u = ((y - a[1]) * (c[2] - a[2]) - (z - a[2]) * (c[1] - a[1])) / d
            v = ((b[1] - a[1]) * (z - a[2]) - (b[2] - a[2]) * (y - a[1])) / d
            if u >= -1e-6 and v >= -1e-6 and u + v <= 1 + 1e-6:
                best = max(best, a[0] + u * (b[0] - a[0]) + v * (c[0] - a[0]))
    return best


def _dome_h(x, y):
    """top surface height of the FACETED helmet at (x, y) (vertical ray against the shell triangles)."""
    best = None
    for f in _HF:
        for k in range(1, len(f) - 1):
            a, b, c = _HV[f[0]], _HV[f[k]], _HV[f[k + 1]]
            d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
            if abs(d) < 1e-9:
                continue
            l1 = ((b[1] - c[1]) * (x - c[0]) + (c[0] - b[0]) * (y - c[1])) / d
            l2 = ((c[1] - a[1]) * (x - c[0]) + (a[0] - c[0]) * (y - c[1])) / d
            l3 = 1 - l1 - l2
            if min(l1, l2, l3) >= -1e-9:
                z = l1 * a[2] + l2 * b[2] + l3 * c[2]
                best = z if best is None or z > best else best
    return best if best is not None else DZC


def _head_x(y, z):
    """front surface x of the head loft at height z (superellipse sections interpolated)."""
    zs = [s[0] for s in _HEAD]
    k = max(0, min(len(_HEAD) - 2, sum(1 for q in zs if q <= z) - 1))
    a, b = _HEAD[k], _HEAD[k + 1]
    u = max(0.0, min(1.0, (z - a[0]) / (b[0] - a[0])))
    xf, xb, hw = (a[i] + (b[i] - a[i]) * u for i in (1, 2, 3))
    cx, rx = (xf + xb) / 2, (xf - xb) / 2
    return cx + rx * max(0.0, 1.0 - (abs(y) / hw) ** 2.4) ** (1 / 2.4)


# horns: flat swept blades (sprite view 0: tip row 0 col 56/84, base on the helmet sides rows 6-9), rooted in the helmet
_hp = [(-13.4, FTH(0.8)), (-12.3, FTH(0.8)), (-6.0, FTH(8.0)), (-5.6, FTH(9.8)), (-10.4, FTH(9.8))]
# x thickness 3.0 -> 4.0 px (side view rows 0-6: sprite 27 horn px vs model 14)
# (horns removed in head step 6: the newsroom head has fins and spikes only)

# EYES: sprite view 0 shows two slanted RED (S) slits, outer top row 4 (cols 18-19 / 26-28) to inner bottom row 8-9
# (cols 20-22 / 25-26), a V converging down on the T nose ridge; no glow/colour difference in the sprite, so plain S.
# Built as a chain of small lenses sitting on the helmet surface (follow its curvature).
def _almond(side, cy, cz, ch):
    """one almond lens (spindle, flattened in depth) slanted down towards the nose, centred at (cy, cz) on the front."""
    import numpy as np
    ang = math.radians(32.0)
    a = np.array([0.0, math.cos(ang), -math.sin(ang)])
    xs = _head_x(cy, cz)
    O = np.array([xs - 0.5, cy, cz]) - a * 3.2
    u = np.array([1.0, 0.0, 0.0])
    v = np.cross(u, a)
    secs = [(0.0, 0.05), (1.2, 1.0), (3.2, 1.35), (5.2, 1.0), (6.4, 0.05)]
    V, F, C = ploft("y", [(t, ering(0.0, 0.0, r, r, 16, 2.2)) for t, r in secs], ch)
    out = [(O + x * 0.4 * u + t * a + z * v).tolist() for x, t, z in V]
    return out, F, C


# sunglass lenses (owner): two big dark rounded oval lenses side by side on the FRONT face, slightly wrap-around
def _lens(grow=1.0, back=0.0, ch=NAVY):
    cy, cz, hy, hz = -5.6, FTH(9.0), 3.9 * grow, 2.5 * grow
    xs = [(-0.8 - back, 1.0), (0.3 - back, 1.0), (0.9 - back, 0.9), (1.2 - back, 0.7)]
    out = []
    for dx, sc in xs:
        for j in range(16):
            th = 2 * math.pi * j / 16
            y = cy + hy * sc * math.cos(th)
            z = cz + hz * sc * math.sin(th)
            out.append((_front_x(y, z) + dx - 0.2, y, z))
    F = []
    for k in range(len(xs) - 1):
        for j in range(16):
            j2 = (j + 1) % 16
            F.append([k * 16 + j, k * 16 + j2, (k + 1) * 16 + j2, (k + 1) * 16 + j])
    F.append([15 - j for j in range(16)])
    F.append([(len(xs) - 1) * 16 + j for j in range(16)])
    from sculpt_clean import _orient as _o
    return _o(out, F, [ch] * len(F))


# (owner close-up: no eyes and no teeth; the window in the helmet shows the dark inner head)
# chin vent: painted detail (sprite rows 10-11 T slits), no geometry
add("neck", "neck", zl([(FT(14.5), 2.2, -2.6, 2.8), (FT(11.5), 2.2, -2.6, 2.8), (FT(4.4), 2.2, -2.6, 2.8)], NAVY, n=10))
# ---- head step 5 (wiki NovaHead top view only; the END1 ending crop is ANOTHER pilot/HAR and is not used): faceted dome,
# two LARGE curved petal fins over the dome (front-up to back), two big side pods (length ~ dome width, forward-down
# tilt ~15 deg) with a round lens end, two long thin dark spikes behind the pods.
_pz = FRH(8.0)


POD_YAW = 22.0  # pod axis: degrees off the front axis (towards outside)
POD_PITCH = 0.0
POD_C = (-1.0, -9.6, _pz)  # (x, y, z) pod centre (head pivot frame)


def _pod_xf(V, c=POD_C):
    """rotate a pod built along local -y (outward) so it points forward-out (yaw) and slightly down (pitch)."""
    import numpy as np
    ph, yw = math.radians(-POD_PITCH), math.radians(90.0 - POD_YAW)
    Rx = np.array([[1, 0, 0], [0, math.cos(ph), -math.sin(ph)], [0, math.sin(ph), math.cos(ph)]])
    Rz = np.array([[math.cos(yw), -math.sin(yw), 0], [math.sin(yw), math.cos(yw), 0], [0, 0, 1]])
    return (np.asarray(V, float) @ (Rz @ Rx).T + np.asarray(c)).tolist()


def _pod_part(secs, ch):
    V, F, C = ploft("y", [(t, ering(0.0, 0.0, rz, rx, 16, 2.2)) for t, rz, rx in secs], ch)
    return _pod_xf(V), F, C


# ANTENNA = one tapered piece per side (newsroom: fat dark cylinder with a round lens at the front end, the thin spike
# continues from its back end on the same axis). Centreline starts at the lens face, runs back (and outward), bending
# gently so the thin tip sweeps back/out. Radius: fat base for the first ~25 % of the length, then taper to the tip.
ANT_P0 = (5.2, -12.1)  # lens face centre (x, y), right side
ANT_TH0, ANT_TH1, ANT_T0 = 157.9, 222.0, 4.0  # heading deg (x=cos, y=sin) at the lens / at the tip, bend starts at t
ANT_L = 38.0


def _ant_part(secs, ch):
    import numpy as np
    V, F, C = ploft("y", [(t, ering(0.0, 0.0, r, r, 16, 2.2)) for t, r in secs], ch)
    V = np.asarray(V, float)
    out = []
    for x, t, z in V:
        c, pos = np.array(ANT_P0, float), 0.0
        h0 = math.radians(ANT_TH0)
        # integrate the centreline numerically to t (heading grows smoothly after ANT_T0)
        n = max(1, int(abs(t) / 0.25))
        dt = t / n
        for k in range(n):
            tm = (k + 0.5) * dt
            u = min(1.0, max(0.0, (tm - ANT_T0) / (ANT_L - ANT_T0)))
            th = h0 + math.radians(ANT_TH1 - ANT_TH0) * u * u * (3 - 2 * u)
            c = c + dt * np.array([math.cos(th), math.sin(th)])
        u = min(1.0, max(0.0, (t - ANT_T0) / (ANT_L - ANT_T0)))
        th = h0 + math.radians(ANT_TH1 - ANT_TH0) * u * u * (3 - 2 * u) if t > 0 else h0
        nx, ny = -math.sin(th), math.cos(th)
        out.append((c[0] + x * nx, c[1] + x * ny, _pz + z))
    return out, F, C


# ---- head step 10 (ending close-up): each antenna = a short wide OPEN TUBE (thick navy wall, recessed lighter lens disc) at
# the head side, axis forward-out, plus a LONG STRAIGHT CONE that starts at the tube's back rim and goes out/back/up.
def _ax_part(secs, ch, O, a):
    import numpy as np
    a = np.asarray(a, float)
    a /= np.linalg.norm(a)
    u = np.cross(a, [0.0, 0.0, 1.0])
    u /= np.linalg.norm(u)
    v = np.cross(u, a)
    V, F, C = ploft("y", [(t, ering(0.0, 0.0, r, r, 16, 2.2)) for t, r in secs], ch)
    out = [(np.asarray(O) + x * u + t * a + z * v).tolist() for x, t, z in V]
    return out, F, C


_TUBE_D = (0.45, -0.72, 0.42)  # forward-out and tilted up so the open end faces the camera
_TUBE_L, _TUBE_R = 10.0, 5.9  # prop round: diameter x1.3, length x1.25
_TUBE_WALL = 0.3 * _TUBE_R
_TUBE_IN = _TUBE_R - _TUBE_WALL
_TUBE_O = (-1.5, -12.0, _pz - 4.5)  # back end of the tube
add("antenna", "head", _ax_part([(0.0, _TUBE_R), (_TUBE_L, _TUBE_R), (_TUBE_L, _TUBE_IN), (_TUBE_L - 3.0, _TUBE_IN), (_TUBE_L - 3.0, 0.05)],
                                NAVY, _TUBE_O, _TUBE_D), both=True)
add("ant_lens", "head", _ax_part([(_TUBE_L - 3.4, _TUBE_IN), (_TUBE_L - 2.9, _TUBE_IN), (_TUBE_L - 2.9, 0.05)], VIOLET, _TUBE_O, _TUBE_D), both=True)
_CO = (_TUBE_O[0] + 0.5, _TUBE_O[1] - 1.5, _TUBE_O[2] + 0.05 * _TUBE_R)
def _blade(L=24.0, W=10.0, TH=1.2):
    """flat triangular side fin: broad root buried in the ear unit's back, sharp tip out/up/back (one side; mirrored)."""
    import numpy as np
    from sculpt_clean import _orient as _o
    d = np.array([-0.45, -0.80, 0.40])
    d /= np.linalg.norm(d)
    w = np.array([0.0, 0.0, 1.0]) - d * d[2]
    w /= np.linalg.norm(w)
    n = np.cross(d, w)
    O = np.array(_CO)
    r = O - d * 1.5
    V = []
    for sn in (-1, 1):
        for sw in (-1, 1):
            V.append((r + sw * 0.5 * W * w + sn * 0.5 * TH * n).tolist())
        V.append((O + d * L + sn * 0.05 * n).tolist())
    # 0,1,2 = -n side (root a, root b, tip); 3,4,5 = +n side
    F = [[0, 2, 1], [3, 4, 5], [0, 1, 4, 3], [1, 2, 5, 4], [2, 0, 3, 5]]
    return _o(V, F, [NAVY] * len(F))


add("ant_cone", "head", _blade(), both=True)
# glossy dark RED leaf fins (fixed RED channel), step A: two pointed leaf plates ON the dome in a V: bases at the back
# sides, tips converging at the front centre (gap 0.1 R), length 0.95 R, width 0.42 R, 0.8 thick, following the dome
# surface 0.4 above it (base end sunk 0.6 into the dome)
LENS_L, LENS_W, LENS_T = 16.0, 5.6, 2.2   # unscaled head units (x0.78 later): ~17 x 5.3 px, 1.7 px thick
LENS_RISE = 0.6       # outer end z above the inner tip
LENS_TIPZ = -2.8      # inner tip height relative to the window top (keeps the lens top under the helmet top)
LENS_GAP = 1.3        # half gap between the inner tips (x0.78 x2 = ~2 px)
LENS_HOVER = 1.6      # min clearance of the lens underside over the shell (x0.78 = ~1.7 px)
_DG = (0.92, 0.39)  # (x, z) of the diagonal "front-up" viewing / standoff direction


def _ray_hit(o, d):
    """nearest ray/shell-triangle hit distance (Moller-Trumbore) or None."""
    best = None
    for f in _HF:
        for k in range(1, len(f) - 1):
            a, b, c = _HV[f[0]], _HV[f[k]], _HV[f[k + 1]]
            e1 = [b[i] - a[i] for i in range(3)]
            e2 = [c[i] - a[i] for i in range(3)]
            pv = (d[1] * e2[2] - d[2] * e2[1], d[2] * e2[0] - d[0] * e2[2], d[0] * e2[1] - d[1] * e2[0])
            det = sum(e1[i] * pv[i] for i in range(3))
            if abs(det) < 1e-9:
                continue
            tv = [o[i] - a[i] for i in range(3)]
            u = sum(tv[i] * pv[i] for i in range(3)) / det
            if u < 0 or u > 1:
                continue
            qv = (tv[1] * e1[2] - tv[2] * e1[1], tv[2] * e1[0] - tv[0] * e1[2], tv[0] * e1[1] - tv[1] * e1[0])
            v = sum(d[i] * qv[i] for i in range(3)) / det
            if v < 0 or u + v > 1:
                continue
            t = sum(e2[i] * qv[i] for i in range(3)) / det
            if t > 0 and (best is None or t < best):
                best = t
    return best


def _surf(y, z):
    """shell point nearest (y, z) along the front-up diagonal."""
    t = None
    for dz in range(0, 40):
        o = (DCX + 30 * _DG[0], y, z - 0.5 * dz + 30 * _DG[1])
        t = _ray_hit(o, (-_DG[0], 0.0, -_DG[1]))
        if t is not None:
            break
    return (o[0] - t * _DG[0], y, o[2] - t * _DG[1])


def _fix_out(V, F, ref):
    """flip each face so its normal points away from ref(face centroid) (a point inside the solid near that face)."""
    out = []
    for f in F:
        P = [V[i] for i in f]
        cn = [sum(q[k] for q in P) / len(P) for k in range(3)]
        u = [P[1][k] - P[0][k] for k in range(3)]
        v = [P[2][k] - P[0][k] for k in range(3)]
        nr = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
        r = ref(cn)
        out.append(f if sum(nr[k] * (cn[k] - r[k]) for k in range(3)) >= 0 else f[::-1])
    return out


LENS_DATA = {}


def _lens():
    """RIGID SUNGLASS LENS (right side y<0): a straight, thick, convex almond slab (pointed at both ends, sharp perimeter, flat
    underside) held ABOVE the helmet on two navy bridge studs. Inner tip low near the centre (half gap LENS_GAP), outer end up
    and outward; the slab is a plane, NOT bent to the dome. Returns (lens, studs)."""
    from sculpt_clean import _orient as _o
    ai = _surf(-LENS_GAP, _WT + LENS_TIPZ)
    ao = list(_surf(-11.5, _WT + 8.0))
    ao[2] = ai[2] + LENS_RISE   # straight slab tilted up-outward (the dome falls away below it)
    ax_ = [ao[i] - ai[i] for i in range(3)]
    ln = math.sqrt(sum(c * c for c in ax_))
    ax_ = [c / ln for c in ax_]
    m = [_DG[0], 0.0, _DG[1]]
    dm = sum(m[i] * ax_[i] for i in range(3))
    m = [m[i] - dm * ax_[i] for i in range(3)]
    ml = math.sqrt(sum(c * c for c in m))
    m = [c / ml for c in m]
    w = [ax_[1] * m[2] - ax_[2] * m[1], ax_[2] * m[0] - ax_[0] * m[2], ax_[0] * m[1] - ax_[1] * m[0]]
    c0 = [ai[i] + ax_[i] * LENS_L / 2 for i in range(3)]
    NT = 10
    prof = []
    for i in range(NT + 1):
        t = i / NT
        prof.append((t, max(0.15, 0.5 * LENS_W * math.sin(math.pi * t) ** 0.75)))

    def pt(off, t, wu):
        return [c0[k] + ax_[k] * LENS_L * (t - 0.5) + w[k] * wu + m[k] * off for k in range(3)]
    clear = 99.0
    for t, wh in prof:
        for u in (-1, 0, 1):
            q = pt(0.0, t, wh * u)
            h = _ray_hit([q[k] + m[k] * 40 for k in range(3)], [-m[k] for k in range(3)])
            if h is not None:
                clear = min(clear, h - 40)
    off = LENS_HOVER - clear
    V, F = [], []
    rows = []
    for t, wh in prof:
        row = []
        for u in (-1, 0, 1):
            top = pt(off + (LENS_T if u == 0 else 0.3), t, wh * u)
            bot = pt(off, t, wh * u)
            row.append((len(V), len(V) + 1))
            V.append(top)
            V.append(bot)
        rows.append(row)
    for i in range(NT):
        for j in range(2):
            a0, a1 = rows[i][j], rows[i][j + 1]
            b0, b1 = rows[i + 1][j], rows[i + 1][j + 1]
            F.append([a0[0], a1[0], b1[0], b0[0]])
            F.append([a0[1], b0[1], b1[1], a1[1]])
    for i in range(NT):
        for j in (0, 2):
            F.append([rows[i][j][0], rows[i + 1][j][0], rows[i + 1][j][1], rows[i][j][1]])
    for i in (0, NT):
        F.append([rows[i][0][0], rows[i][0][1], rows[i][2][1], rows[i][2][0]])
    def _ref(c):
        t = sum((c[k] - c0[k]) * ax_[k] for k in range(3)) / LENS_L + 0.5
        return pt(off + 0.5 * LENS_T, min(max(t, 0.0), 1.0), 0.0)
    lens = (V, _fix_out(V, F, _ref), [RED] * len(F))
    SV, SF = [], []
    for t in (0.3, 0.7):
        q = pt(0.0, t, 0.0)
        h = _ray_hit([q[k] + m[k] * 40 for k in range(3)], [-m[k] for k in range(3)])
        dist = (h - 40) if h is not None else LENS_HOVER
        base = len(SV)
        for ex in (-0.9 - dist, off + 0.15):
            for r in range(6):
                an = 2 * math.pi * r / 6
                SV.append([q[k] + m[k] * ex + ax_[k] * 0.8 * math.cos(an) + w[k] * 0.8 * math.sin(an) for k in range(3)])
        for r in range(6):
            r2 = (r + 1) % 6
            SF.append([base + r, base + r2, base + 6 + r2, base + 6 + r])
        SF.append([base + 5 - r for r in range(6)])
        SF.append([base + 6 + r for r in range(6)])
    LENS_DATA.update(clear=clear, off=off, chord=ln, ai=ai, ao=ao)
    def _sref(c):
        q = min(((sum((c[k] - pt(0.0, t, 0.0)[k]) ** 2 for k in range(3)), t) for t in (0.3, 0.7)))[1]
        b0 = pt(0.0, q, 0.0)
        d = sum((c[k] - b0[k]) * m[k] for k in range(3))
        return [b0[k] + m[k] * d for k in range(3)]
    return lens, (SV, _fix_out(SV, SF, _sref), [NAVY] * len(SF))


_LENS, _STUD = _lens()
print("LENS", LENS_DATA)
add("petal", "head", _LENS, both=True)
add("petal_stud", "head", _STUD, both=True)
# INNER HEAD (owner): a complete dark navy faceted wedge INSIDE the helmet: front ridge (two angled faces) seen through the
# window recessed 1.2 px, own sides/back/top, chin projecting below the window rim.
_PK = 0.17
LIGHT_FACET = VIOLET   # lighter blue-steel class for the lit facet of the central ridge
LIGHT_J = 4             # quad index: 0 = y>0 face, 4 = y<0 face
_REC = 1.2


def _inner_head():
    from sculpt_clean import _orient as _o
    CH = []
    zs = [_WT + 0.8, _WT, _WT - 0.55 * _WH, _WB, _WB - 1.0, _WB - 2.3]
    V, F = [], []
    for i, z in enumerate(zs):
        zc = min(max(z, _WB), _WT)
        t = (zc - _WB) / _WH
        hw = (_WHW * _WBF + (_WHW - _WHW * _WBF) * min(1.0, t / 0.45)) if z <= _WT else _WHW
        if z < _WB:
            hw = _WHW * _WBF * (1.0 - 0.22 * (_WB - z))
        hw += 0.8 if z >= _WB else 0.0
        zq = min(z, _WT - 0.02)
        xr = _shell_x(0.0, max(zq, _WB)) - _REC
        if z < _WB:
            xr -= 0.55 * (_WB - z)
        xs = min(xr - _PK * hw, _shell_x(hw, max(zq, _WB)) - 1.0)
        for x, y in ((xr, 0.0), (xs, hw), (-3.2, hw), (-3.2, -hw), (xs, -hw)):
            V.append([x, y, z])
    n = 5
    for k in range(len(zs) - 1):
        for j in range(n):
            j2 = (j + 1) % n
            F.append([k * n + j, k * n + j2, (k + 1) * n + j2, (k + 1) * n + j])
            CH.append(LIGHT_FACET if j == LIGHT_J else NAVY)
    F.append(list(range(n))[::-1])
    F.append([(len(zs) - 1) * n + j for j in range(n)])
    CH += [NAVY, NAVY]
    return _o(V, F, CH)


add("head_inner", "head", _inner_head())

# ---------------------------------------------------------------- torso: wide shoulder plate (row 13-14 hw 28 over
# the upper arms, rows 15-20 hw 21, rows 21-23 hw 18 -> 15), chest rows 24-30 (hw 14), waist row 31 hw 13,
# abdomen widening to hw 20 at rows 37-42; side x 7..-6. Red chest, gold centre plate, gold codpiece = paint.
add("torso", "chest", zl([
    (FB(31.4), 6.8, -5.0, 12.8, 3.0),
    (FB(28.0), 6.6, -5.0, 12.0, 3.0),
    (FB(23.0), 6.8, -5.0, 11.0, 3.0),
    (FT(15.0), 7.6, -8.0, 12.0, 3.0),
    (FT(12.6), 4.6, -5.6, 9.0, 3.0),
], T, n=20))
# ANGULAR BOW-TIE shoulder plate (sprite + HD: two flat wing panels meeting at the centre, V-shaped lower edge with the lowest
# point in the middle, tips upswept; no smooth bowl). Loft along y, one flat quad ring (z, x) per station: a near-vertical panel
# (leaning back by _SK px of x per px of height), thickness _SX = 1.5 px in x, top edge dipped under the head, lower edge a V
# (centre lowest); faces between the stations are planar. Span as before (hw 28.6).
_SX, _SK, _XB = 1.5, 0.3, -2.2
_ST = [(28.6, FT(12.6), FB(14.0)), (24.0, FT(13.6), FB(16.4)), (14.0, FT(13.6), FB(19.5)), (0.0, FT(13.6), FB(21.4))]
_ST = sorted([(-y, t, b) for y, t, b in _ST[:-1]] + _ST)
_ST = sorted(_ST + [(y, t, b) for y, t, b in _ST if y < 0][::-1][:0])
_ST = sorted(set([(-y, t, b) for y, t, b in _ST] + _ST))
add("sho_plate", "chest", ploft("y", [
    (y, [(b, _XB + _SK * (t - b)), (t, _XB), (t, _XB + _SX), (b, _XB + _SK * (t - b) + _SX)]) for y, t, b in _ST], T, res=3.0))
add("abdomen", "spine", zl([
    (FB(39.0), 5.4, -5.6, 6.4, 3.0),
    (FB(38.0), 7.4, -6.8, 15.0, 3.0),
    (FB(34.5), 7.8, -7.2, 16.4, 3.0),
    (FT(31.0), 7.0, -7.4, 13.2, 3.0),
], T, n=20))
# hip skirts: angled blue side plates rows 36-50, outer edge col 49 (rows 37-43) -> col 56 (row 50), inner edge
# over the thigh (col 61), flaring out; side x 8.7..-3.3
add("skirt", "thigh", ploft("z", [
    (FB(50.4), rect(-0.8, 4.4, YL(58.0), YL(60.5), 0.8)),
    (FB(47.5), rect(-1.2, 5.0, YL(57.5), YL(61.0), 1.0)),
    (FB(44.5), rect(-1.6, 5.4, YL(53.5), YL(61.5), 1.4)),
    (FT(44.0), rect(-1.7, 5.6, YL(51.5), YL(61.8), 1.6)),
    (FT(42.5), rect(-1.7, 5.6, YL(49.6), YL(61.8), 1.6)),
    (FT(39.5), rect(-1.7, 5.4, YL(50.0), YL(62.0), 1.6)),
    (FT(36.2), rect(-1.2, 4.4, YL(51.5), YL(62.0), 0.8)),
], T), both=True)
# groin piece: rounded wedge between the legs under the abdomen (sprite front: the waist plate ends in a V at row ~44)
add("groin", "spine", zl([(FB(40.0), 3.0, -3.0, 1.6, 2.4), (FB(39.0), 5.0, -4.4, 4.4, 2.4), (FB(38.0), 6.2, -5.8, 6.6, 2.4),
                           (FT(38.5), 6.4, -6.0, 7.0, 2.4)], T, n=14))
# hip joint balls (sprite side views show a round ball at the hip): sphere on the thigh bone, centre = bone pivot
_HB = 4.3
add("hip_ball", "thigh", ploft("z", [(Z_HIPL + _HB * math.sin(math.radians(a)),
                                      ering(XL, -Y_LEG, _HB * math.cos(math.radians(a)), _HB * math.cos(math.radians(a)), 14, 2.0))
                                     for a in (-80, -55, -28, 0, 28, 55, 80)], T), both=True)

# rear spikes: two red cones on the back of the chest, pointing back-up (sprite side view)
def _ring(y, z, r, n=8):
    return [(y + r * math.cos(2 * math.pi * i / n), z + r * math.sin(2 * math.pi * i / n)) for i in range(n)]


add("spike", "chest", ploft("x", [(-4.5, _ring(-6.0, FR(26.0), 2.2)), (-5.9, _ring(-6.0, FR(25.2), 1.4)),
                                   (-7.0, _ring(-6.0, FR(24.4), 0.3))], S), both=True)

# ---------------------------------------------------------------- fins: wide flat swept blades (sprite view 0, rows
# 3-12, channel P): tip at the outer top (col 24-26, rows 3-6), lower edge slanting down-in to col 39 (row 12),
# upper edge sweeping to col 57 at the helmet side (row 12). Thin plate (x +-1.0, bevelled rim), mirrored.
# thickened to the sprite's fuller fan (R2: sprite 992 px vs model 683 in the bay head region, turntable fin P area
# 90 % view 0 / 48 % view 3): lower edge 0.3-0.6 px down, upper edge 0.3 px up at the inner end, plate 2.2 px thick in x
# redrawn (head step 3, sprite view 0 P mask cols 110-143 rows 4-14): a flat swept plate, blunt tip 4 rows high at col 110,
# straight inner-top edge down to the helmet side (col 143, row 12.6) and a lower edge that runs to the root at row 14.6;
# both long edges bow slightly outward (curved fin, wiki NovaHead), 9 samples each
def _bow(p0, p1, k, n=8):
    (y0, z0), (y1, z1) = p0, p1
    return [(y0 + (y1 - y0) * i / n, z0 + (z1 - z0) * i / n + k * math.sin(math.pi * i / n)) for i in range(n + 1)]


_fp = (_bow((YL(23.8), FT(4.0)), (YL(57.0), FT(12.6)), 0.7)
       + [(YL(57.0), FT(14.6))]
       + _bow((YL(41.0), FT(14.6)), (YL(23.8), FT(8.0)), -0.6)[:-1])
_fc = (sum(p[0] for p in _fp) / len(_fp), sum(p[1] for p in _fp) / len(_fp))


def _fs(k):
    return [(_fc[0] + (y - _fc[0]) * k, _fc[1] + (z - _fc[1]) * k) for y, z in _fp]


add("fin", "x_nova_fin", ploft("x", [(-1.6, _fs(0.8)), (-1.1, _fp), (1.1, _fp), (1.6, _fs(0.8))], P), both=True)


def _plate(x0, x1, x2, quad, k=0.9):
    """appliqué plate: quad [(y, z)] extruded from x0 (buried) to x1, rim section x2 shrunk by k about its centre."""
    cy = sum(q[0] for q in quad) / len(quad)
    cz = sum(q[1] for q in quad) / len(quad)
    return [(x0, quad), (x1, quad), (x2, [(cy + (y - cy) * k, cz + (z - cz) * k) for y, z in quad])]


# ---------------------------------------------------------------- appliqué plates on the smooth shells (audit #11):
# chest V plate (rows 24-28.5), codpiece strip (rows 32-42), helmet visor (rows 5-9.5)
add("chest_plate", "chest", ploft("x", _plate(6.9, 7.9, 8.4, [(-5.0, FT(24.0)), (5.0, FT(24.0)), (1.2, FB(28.5)),
                                                              (-1.2, FB(28.5))]), S))
add("codpiece", "spine", ploft("x", _plate(6.0, 10.6, 11.1, [(-4.2, FT(32.0)), (4.2, FT(32.0)), (4.2, FB(38.5)),
                                                           (-4.2, FB(38.5))]), P))


def comb(xb, xlo, xhi, y0, y1, pitch=1.2):
    """ring (x, y) of a ribbed strip: buried back edge xb, grooves at xlo, ribs to xhi, across y0..y1."""
    n = int(round((y1 - y0) / pitch))
    pts = [(xb, y0)]
    for i in range(n):
        ya = y0 + i * pitch
        pts += [(xlo, ya), (xhi, ya + 0.18), (xhi, ya + 0.72), (xlo, ya + 0.9)]
    pts += [(xlo, y1), (xb, y1)]
    return pts


# dark ribbed (grille) bands from the sprite repair/idle views: waist band either side of the gold codpiece (sprite rows
# 37-45 of the VS front = MECHLAB rows 33-40) and a band under each knee (VS rows 74-80), real geometry (ridges+grooves)
_wc = comb(5.0, 6.2, 7.4, -8.6, -4.8, 1.1)
add("waist_ribs", "spine", ploft("z", [(FB(39.6), _wc), (FT(33.2), _wc)], S), both=True)
# (shin ribs removed: plain shin in the sprite)
# back glyph as a thin gold plate on the red back (sprite back view: small plate, not a painted blob)
_bq = [(-4.0, FT(25.0)), (4.0, FT(25.0)), (2.4, FB(30.0)), (-2.4, FB(30.0))]
add("back_plate", "chest", ploft("x", [(-4.6, _bq), (-6.1, _bq), (-6.5, [(y * 0.85, z) for y, z in _bq])], S))
# ---------------------------------------------------------------- arms (Z_SHO): red upper arm cols 37-48 rows
# 15-20 (r 3), gold elbow ring cols 33-36 rows 14-22, blue forearm box cols 8-32 rows 13-23 (bevelled, wider at the
# far end), gold fist cols 0-7 rows 15-22
add("upper", "upperarm", yl([(-17.0, 2.9, 3.0), (-32.6, 2.9, 3.0)], S, Z_SHO), both=True)
add("elbow", "upperarm", yl([(-31.8, 3.6, 3.8), (-32.6, 4.3, 4.4), (-35.6, 4.3, 4.4), (-36.3, 3.8, 4.0)], S, Z_SHO),
    both=True)
FA_HZ, FA_HX = 4.6, 4.6


def fb(secs, ch, c=1.5):
    """bevelled box along y: secs [(y, scale_z, scale_x)], chamfered rect rings in (z, x)."""
    return ploft("y", [(y, rect(Z_SHO - FA_HZ * kz, Z_SHO + FA_HZ * kz, 0.5 - FA_HX * kx, 0.5 + FA_HX * kx, c))
                       for y, kz, kx in secs], ch)


# forearm = bevelled BOX (not a tube), shorter than the old tube, then a wider gold gauntlet band; dark rib grooves
add("forearm", "forearm", fb([(-36.2, 0.80, 0.80), (-37.4, 1.0, 1.0), (-57.0, 1.0, 1.0), (-57.6, 1.0, 1.0)], T),
    both=True)
add("wrist", "forearm", fb([(-56.6, 1.0, 1.0), (-57.2, 1.1, 1.1), (-58.4, 1.1, 1.1), (-59.0, 0.9, 0.9)], T),
    both=True)
# (gauntlet ribs removed: the sprite and HD references show a plain forearm)
# hand (sprite view 0: P block 8 px long x 8 tall, knuckle row stepped 2 px past the heel, thumb bump on top): round
# forms = palm/heel drum + a knuckle drum raised 1 px and reaching 2 px further + a thumb capsule on the underside front
_HZ = FR(17.5)
add("fist", "hand", yl([(-57.4, 3.0, 2.6), (-58.4, 3.5, 3.0), (-60.6, 3.6, 3.1), (-63.6, 3.4, 2.9), (-65.0, 2.6, 2.3)],
                       P, _HZ - 0.5, n=14, p=2.4), both=True)
add("fist_knuckle", "hand", yl([(-60.4, 2.2, 2.2), (-61.8, 2.8, 2.7), (-65.0, 2.9, 2.7), (-66.6, 2.2, 2.0)],
                               P, _HZ + 1.0, x=0.9, n=14, p=2.4), both=True)
add("thumb", "hand", yl([(-61.0, 1.0, 1.0), (-62.0, 1.4, 1.4), (-64.6, 1.4, 1.4), (-65.6, 0.9, 0.9)],
                        P, _HZ - 2.2, x=2.4, n=10, p=2.0), both=True)

# ---------------------------------------------------------------- legs (y -6.3, x 1.2): red thigh rows 43-57 (r 4),
# gold knee pad rows 58-63 (front), blue shin rows 60-71 (r 4), red ankle cuff rows 72-80 flaring, blue boot
# rows 81-88, toe forward (side cols 1-21)
def leg(secs, ch, n=12, p=2.0, dx=0.0):
    return ploft("z", [(z, ering(XL + dx, -Y_LEG, rx, ry, n, p)) for z, rx, ry in secs], ch)


add("thigh", "thigh", leg([(Z_KNEE - 1.5, 3.9, 3.8), (Z_KNEE + 9.0, 4.2, 3.8), (Z_HIPL + 2.5, 4.6, 4.2)], T), both=True)
# knee block: overlaps the thigh bottom and the shin top (rooted in both), gold pad proud at the front
add("knee", "shin", ploft("z", [(Z_KNEE - 0.5, rect(XL - 3.6, XL + 4.2, -Y_LEG - 3.6, -Y_LEG + 3.6, 1.0)),
                                (Z_KNEE + 6.0, rect(XL - 3.8, XL + 4.6, -Y_LEG - 4.0, -Y_LEG + 4.0, 1.2))], T),
    both=True)
# sprite (vs_front + turntable rows 58-63): the gold knee pad is a NARROW (3 px) strip at the front centre, not the full knee width
add("kneepad", "shin", ploft("z", [(Z_KNEE + 1.6, rect(XL + 3.0, XL + 5.6, -Y_LEG - 1.5, -Y_LEG + 1.5, 0.6)),
                                   (Z_KNEE + 6.4, rect(XL + 3.0, XL + 5.9, -Y_LEG - 1.5, -Y_LEG + 1.5, 0.6))], P), both=True)
add("shin", "shin", leg([(Z_ANKLE - 0.5, 3.8, 3.8), (Z_KNEE + 2.5, 4.2, 4.2)], T, p=2.4), both=True)
add("cuff", "foot", leg([(Z_ANKLE - 5.0, 5.4, 5.4), (Z_ANKLE - 1.5, 5.0, 5.0), (Z_ANKLE + 1.5, 4.0, 4.2)], S, n=14, p=3.2),
    both=True)
# ankle-cuff wings: thin red plates swept back on both sides of the cuff (HD wings are angular), rooted in the cuff;
# ring coords of a y loft are (z, x)
_wg = [(Z_ANKLE - 4.5, XL + 2.0), (Z_ANKLE - 3.2, XL - 3.8), (Z_ANKLE + 2.8, XL - 9.0), (Z_ANKLE + 2.8, XL + 3.0)]
for _nm, _y0, _y1 in (("wing_o", -Y_LEG - 4.0, -Y_LEG - 5.9), ("wing_i", -Y_LEG + 4.0, -Y_LEG + 5.9)):
    add(_nm, "foot", ploft("y", [(_y0, _wg), (_y1, _wg)], S), both=True)
def _wedge(h, m, t, w, tt):
    """plan ring of the wedge boot (x heel..tip, y): heel width w, pointed toe half-width tt (CCW in (x, y))."""
    return [(XL + h, -Y_LEG - w), (XL + m, -Y_LEG - w), (XL + t, -Y_LEG - tt), (XL + t, -Y_LEG + tt),
            (XL + m, -Y_LEG + w), (XL + h, -Y_LEG + w)]


# WEDGE boot (sprite + HD: pointed toe, low at the tip, heel block higher; sprite foot length 21-22 px): tapered prism whose toe
# end recedes with height, so the top slopes down to the tip and the plan narrows to a point
add("boot", "foot", ploft("z", [
    (Z_SOLE, _wedge(-7.6, 4.0, 12.8, 5.4, 1.2)),
    (Z_SOLE + 1.4, _wedge(-7.6, 3.4, 11.4, 5.4, 1.2)),
    (Z_SOLE + 3.4, _wedge(-7.4, 2.0, 7.6, 5.4, 2.0)),
    (Z_SOLE + 6.4, _wedge(-6.0, 1.5, 5.6, 5.3, 3.0)),
    (Z_ANKLE - 2.0, _wedge(-5.0, 1.0, 4.6, 5.0, 4.0)),
], T), both=True)

# ---- buried connectors (owner: no rods/pins poking out of balls and drums, round joints stay round; see har_clip_check.py)
def _conn(c, r, axis, hl, ch, sides=12, e=0.1):
    """Short plain cylinder (centre c, radius r, half-length hl along axis) on the HOST bone: from inside the host into the joint
    piece, radius <= half-width - 0.6, every vertex >= 0.6 px below the surface; the visible joint shapes are untouched."""
    i = "xyz".index(axis)
    a, b = c[(i + 1) % 3], c[(i + 2) % 3]
    return _loft(axis, [(c[i] + t, [(a + rr * math.cos(2 * math.pi * (k + 0.5) / sides), b + rr * math.sin(2 * math.pi * (k + 0.5) / sides))
                                   for k in range(sides)]) for t, rr in ((-hl, r - e), (-hl + e, r), (hl - e, r), (hl, r - e))], ch)


# right side authored (y<0), mirrored by both=True; (host bone, axis, t0, t1, cross-section centre, radius, channel, both)
CONNECTORS = {
    'conn_elbow_forearm': ('forearm', 'y', -40.0, -34.0, (Z_SHO, 0.5), 3.0, P, True),
}
for _cn, (_bone, _ax, _t0, _t1, _ab, _r, _ch, _both) in CONNECTORS.items():
    _c = [0.0, 0.0, 0.0]
    _i = 'xyz'.index(_ax)
    _c[_i] = (_t0 + _t1) / 2
    _c[(_i + 1) % 3], _c[(_i + 2) % 3] = _ab
    add(_cn, _bone, _conn(tuple(_c), _r, _ax, abs(_t1 - _t0) / 2, _ch), both=_both)

# arms swept back ARM_YAW deg (turntable joint fit over views 0/3/5/10, nova_arm_fit.py): the whole arm chain (upper arm, elbow,
# forearm, fist, connectors + the three arm bones) turns about the vertical axis through the shoulder joint; the shoulder ball and
# plate stay. data/hars/nova/poses.json is compensated (nova_arm_yaw_comp.py), so combat poses are unchanged.
ARM_YAW = -5.0
_ARM = ("upperarm", "forearm", "hand")


def _yaw_arm(p, sgn):
    a = math.radians(ARM_YAW) * sgn   # mirrored per side; ARM_YAW<0 sweeps both fists back (view-3 IoU .759 -> .781; +5 swept them forward: .732)
    c, s = math.cos(a), math.sin(a)
    y0 = sgn * Y_SHO
    dx, dy = p[0], p[1] - y0
    return (dx * c - dy * s, y0 + dx * s + dy * c, p[2])


def _arm_side(b):
    return -1 if b.endswith("_r") else 1


PARTS = [(n, b, ([list(_yaw_arm(v, _arm_side(b))) for v in V], F, C) if b.startswith(_ARM) else (V, F, C))
         for n, b, (V, F, C) in PARTS]
BONES = {b: (tuple(_yaw_arm(h, _arm_side(b)) for h in ht) if b.startswith(_ARM) else ht) for b, ht in BONES.items()}

# HEAD SCALE (owner: the head is too big): the whole head assembly (oval, lenses, teeth, chin, tubes, cones, petals) is scaled
# uniformly about the head base centre so the oval width is the sprite's ~23 px (was 29.6 after the +30% widening); the base
# stays on the neck (neck top raised so the neck overlaps the oval by >= 1.5 px)
HEAD_SCALE = 0.78
_HP = (-1.2, 0.0, 54.4)
PARTS = [(n, b, ([[_HP[0] + (v[0] - _HP[0]) * HEAD_SCALE, v[1] * HEAD_SCALE, _HP[2] + (v[2] - _HP[2]) * HEAD_SCALE] for v in V], F, C))
         if b == "head" else (n, b, (V, F, C)) for n, b, (V, F, C) in PARTS]

FLAT_PARTS = ("head", "head_rim", "head_inner", "petal", "petal_stud")  # flat-shaded facets (sculpt_clean writer: sharp_deg 5)

# side views f05/f15 agree: the upper body sits ~2.2 px forward of the turntable axis (legs ~0.8): shift it
X_UP = 2.2
_LOWER = ("thigh", "shin", "foot")
PARTS = [(n, b, ([[v[0] + (0.8 if b.startswith(_LOWER) else X_UP), v[1], v[2]] for v in V], F, C))
         for n, b, (V, F, C) in PARTS]
BONES = {b: tuple((h[0] + (0.8 if b.startswith(_LOWER) else X_UP), h[1], h[2]) for h in ht) for b, ht in BONES.items()}
_PAINTED = {"crest", "torso", "abdomen", "sho_plate", "skirt", "spike", "upper", "forearm",
            "thigh", "shin", "cuff", "boot", "chest_plate", "codpiece", "knee", "groin", "hip_ball"}
_PAINTED |= {n + s for n in list(_PAINTED) for s in ("_r", "_l")}
PARTS = paint(PARTS, "nova", AX, _PAINTED, allowed={**{n: "TSP" for n in _PAINTED},
                                                    **{n + s: "T" for n in ("head", "neck") for s in ("", "_r", "_l")},
                                                    **{n + s: "TS" for n in ("thigh", "torso", "abdomen") for s in ("", "_r", "_l")}})
