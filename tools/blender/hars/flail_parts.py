"""Flail (FIGHTR7) clean low-poly parts, rebuilt from the MECHLAB turntable (anim 22) like blueprints.

Edit by hand. Units = MECHLAB px, hull frame (x front, y = HAR's left = image right in the front view, z up).
Turntable axis column 153.64 (flail_hull.npz). Exact MECHLAB projection (ortho, camera 15 deg down):
    front f00: screen col = AX + y, screen row = 60 - z cos15 + x sin15   (frame x 96, y 10)
    side  f05: screen col = AX - x, screen row = 60 - z cos15 + y sin15   (frame x 131, y 4; sees the left side)
Channels (sprite c-map colours): T = blue armour, tyres, chains, pillar balls, stem ribs; P = RED in the c-map (stem body and
top collar, wheel spikes, clamp cones, pillar rods, arm rods, fangs, emblem); S = cream (visor slit, pillar collars,
arm ball joints, fist bands).

Flail from the sprite (checklist in docs/comparison/FLAIL_DETAILS.md):
- body: a wide flat blue slab ("saucer wings") out to the shoulders with a raised trapezoid head block in the
  middle (red visor slit, small gold emblem), two gold fangs under the front;
- two gold pillars rising from the slab with blue ball tops and red collars at the base;
- arms: gold rods out from the slab ends to a red ball joint, then a gold rod down to a blue fist box with red bands;
- a gold ribbed column down the middle to a blue axle; two blue drums with two rings of gold cone spikes each;
- blue chains hanging from under the slab to gold spiked clamps at the drums' outer ends.
Skeleton as the previous Flail build (legs = chain + wheel: thigh = chain, shin -> wheel hub, foot = wheel).
Right-side parts are authored (y < 0) and mirrored.
"""
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sculpt_clean import STEEL, P, S, T, _orient, adder, box, joint, loft, prism  # noqa: E402,F401
from sculpt_clean import rect as _rect  # noqa: E402

AX = 153.64
C15, S15 = math.cos(math.radians(15)), math.sin(math.radians(15))


def rect(a0, a1, b0, b1, ch_a=0.0, ch_b=None):  # order-free
    return _rect(min(a0, a1), max(a0, a1), min(b0, b1), max(b0, b1), ch_a, ch_b)


def FY(c):  # front frame column (centre) -> y
    return c + 96.5 - AX


def FZ(r, x=0.0):  # front frame row (centre) -> z at depth x
    return (60 - (r + 10.5) + x * S15) / C15


def SX(c):  # side frame column (centre) -> x
    return AX - (131.5 + c)


def SZ(r, y=0.0):  # side frame row (centre) -> z at lateral y
    return (60 - (r + 4.5) + y * S15) / C15


def ell(ca, cb, ra, rb, n=8, rot=0.5):
    return [(ca + ra * math.cos(2 * math.pi * (k + rot) / n), cb + rb * math.sin(2 * math.pi * (k + rot) / n))
            for k in range(n)]


def tube(p0, p1, r0, r1, ch=T, n=6):
    a, b = np.asarray(p0, float), np.asarray(p1, float)
    d = (b - a) / np.linalg.norm(b - a)
    u = np.cross(d, [0, 0, 1] if abs(d[2]) < 0.9 else [1, 0, 0])
    u /= np.linalg.norm(u)
    v = np.cross(d, u)
    V = []
    for c, r in ((a, r0), (b, max(r1, 0.05))):
        for k in range(n):
            t = 2 * math.pi * (k + 0.5) / n
            V.append((c + r * (math.cos(t) * u + math.sin(t) * v)).tolist())
    F = [[k, (k + 1) % n, n + (k + 1) % n, n + k] for k in range(n)]
    F += [list(range(n))[::-1], [n + k for k in range(n)]]
    return _orient(V, F, [ch] * len(F))


def ball(c, r, ch=T, n=8, m=5):
    secs = []
    for k in range(m + 1):
        th = math.pi * (0.08 + 0.84 * k / m)
        secs.append((c[2] - r * math.cos(th), ell(c[0], c[1], r * math.sin(th), r * math.sin(th), n)))
    return loft("z", secs, ch)


# ---------------------------------------------------------------- key positions
BODY_X = 1.0                      # slab/head centre depth (side cols 10-32)
Z_TOP = FZ(23.0, BODY_X)          # head block top
Z_CHIN = FZ(30.0, BODY_X)
Z_NECK = FZ(33.0, BODY_X)
Z_SHO = FZ(38.0, BODY_X)
Z_WAIST = FZ(42.0, BODY_X)
Z_HIPJ = FZ(46.0, BODY_X)
Y_SHO, Y_ELB = 38.0, FY(6.0)      # arm: slab end -> red ball (col 5) / fist (cols 1-12)
Z_ARM = FZ(40.0, BODY_X)          # gold arm rod rows 39-41
Z_WRI = FZ(48.0, BODY_X)
Z_HAND = FZ(56.0, BODY_X)
Y_CHAIN = FY(30.5)                # chains hang at cols 29-32
Y_WHEEL = FY(38.5)                # drum cols 29-48
Z_KNEE = FZ(51.0, BODY_X)         # chain bottom / clamp
Z_ANKLE = FZ(63.5, -2.0)          # drum centre
R_DRUM = 8.5
CLAMP_TOP = 49.0
Y_PIL = FY(27.5)                  # pillars cols 24-31
X_PIL = SX(23.0)

BONES = {
    "pelvis": ((BODY_X, 0, FZ(50.0, BODY_X)), (BODY_X, 0, Z_HIPJ)),
    "spine": ((BODY_X, 0, Z_HIPJ), (BODY_X, 0, Z_WAIST)),
    "chest": ((BODY_X, 0, Z_WAIST), (BODY_X, 0, Z_NECK)),
    "neck": ((BODY_X, 0, Z_NECK), (BODY_X, 0, Z_CHIN)),
    "head": ((BODY_X, 0, Z_CHIN), (BODY_X, 0, Z_TOP)),
}
for _s, _g in (("r", -1), ("l", 1)):
    BONES.update({
        f"shoulder_{_s}": ((BODY_X, _g * 20.0, Z_ARM + 1.0), (BODY_X, _g * Y_SHO, Z_ARM)),
        f"upperarm_{_s}": ((BODY_X, _g * Y_SHO, Z_ARM), (BODY_X, -_g * Y_ELB, Z_ARM)),
        f"forearm_{_s}": ((BODY_X, -_g * Y_ELB, Z_ARM), (BODY_X, -_g * Y_ELB, Z_WRI)),
        f"hand_{_s}": ((BODY_X, -_g * Y_ELB, Z_WRI), (BODY_X, -_g * Y_ELB, Z_HAND)),
        f"thigh_{_s}": ((BODY_X, -_g * Y_CHAIN, Z_HIPJ), (BODY_X, -_g * Y_CHAIN, Z_KNEE)),
        f"shin_{_s}": ((BODY_X, -_g * Y_CHAIN, Z_KNEE), (-2.0, -_g * Y_WHEEL, Z_ANKLE)),
        f"foot_{_s}": ((-2.0, -_g * Y_WHEEL, Z_ANKLE), (4.0, -_g * Y_WHEEL, Z_ANKLE)),
    })

# slab end tips: head = inner end (the repair pose scales the bone along y about its head)
# damper stem: own bone (pivot = axle centre, tail = slab underside) so the pose library can lean it
BONES["x_flail_stem"] = ((-1.5, 0, Z_ANKLE - 1.0 - 1.0 / C15), (BODY_X, 0, FZ(44.0, BODY_X)))
BONES["x_flail_tip_r"] = ((BODY_X, FY(17.5), Z_ARM), (BODY_X, FY(7.5), Z_ARM))
BONES["x_flail_tip_l"] = ((BODY_X, FY(97.5), Z_ARM), (BODY_X, FY(107.5), Z_ARM))
BORE = 7  # dark mid-grey (har_recolor.gdshader)
# repair-bay-only strut (`_rp_`: collapsed outside the repair pose): sprite shows a long slanted strut/chain from under
# the slab end down to below the drums, 4 points (y magnitude, z relative to the waist) read off VS.BK anim 5
STRUT = [(32.5, 4.8), (36.3, -9.7), (38.7, -18.5), (43.2, -32.3)]
for _s, _g in (("r", -1), ("l", 1)):
    BONES[f"x_flail_rp_strut_{_s}"] = ((BODY_X, _g * STRUT[0][0], Z_WAIST + STRUT[0][1]),
                                       (BODY_X, _g * STRUT[-1][0], Z_WAIST + STRUT[-1][1]))

PARTS = []
add = adder(PARTS)

# ---------------------------------------------------------------- body: flat slab + raised head block
# slab front rows 28-41: rows 28-30 cols 18-98, rows 35-41 to the shoulders (cols 8-108 incl. the arm roots);
# side: slab cols 10-32 (x 12..-10), thinner toward the shoulder ends
_xf, _xb = SX(10.0), SX(32.0)
XFF = SX(10.0)  # front face depth: visible front edges are drawn at FZ(row, XFF)
_SLAB = [  # authored as one piece along y (right end to left end); the thin end tips are their own bones so the
    # repair pose can fold them away (sprite slab stops ~10 px short per side there, R1)
    (FY(7.5), rect(FZ(35.5, BODY_X), FZ(41.5, BODY_X), _xf - 9.0, _xb + 8.0, 1.0)),   # thin tapered wing tips
    (FY(17.5), rect(FZ(29.0, BODY_X), FZ(41.0, BODY_X), _xf - 6.0, _xb + 5.0, 1.2)),
    (FY(30.0), rect(FZ(28.0, BODY_X), FZ(41.5, BODY_X), _xf - 2.0, _xb + 1.5, 2.0)),
    (FY(45.0), rect(FZ(27.5, BODY_X), FZ(42.0, BODY_X), _xf, _xb, 2.4)),
    (FY(70.0), rect(FZ(27.5, BODY_X), FZ(42.0, BODY_X), _xf, _xb, 2.4)),
    (FY(85.0), rect(FZ(28.0, BODY_X), FZ(41.5, BODY_X), _xf - 2.0, _xb + 1.5, 2.0)),
    (FY(97.5), rect(FZ(29.0, BODY_X), FZ(41.0, BODY_X), _xf - 6.0, _xb + 5.0, 1.2)),
    (FY(107.5), rect(FZ(35.5, BODY_X), FZ(41.5, BODY_X), _xf - 9.0, _xb + 8.0, 1.0)),
]
add("slab", "chest", loft("y", _SLAB[1:-1], T))
add("slab_tip_r", "x_flail_tip_r", loft("y", _SLAB[0:2], T))
add("slab_tip_l", "x_flail_tip_l", loft("y", _SLAB[-2:], T))
# repair-only strut (R2): tube segments with overlapping ball joints
for _k in range(len(STRUT) - 1):
    _a = np.array([BODY_X, -STRUT[_k][0], Z_WAIST + STRUT[_k][1]])
    _b = np.array([BODY_X, -STRUT[_k + 1][0], Z_WAIST + STRUT[_k + 1][1]])
    add(f"rp_strut{_k}", "x_flail_rp_strut", tube(_a, _b, (1.7, 1.4, 1.1)[_k], (1.4, 1.1, 0.9)[_k], T, 8), both=True)
    add(f"rp_strutj{_k}", "x_flail_rp_strut", ball((_b[0], _b[1], _b[2]), (1.9, 1.6, 1.3)[_k], T, 8, 4), both=True)
# (the dark ribbed "front band" read off VS.BK was the gantry bars crossing the sprite, not a part: removed, it showed
# as a grey striped slab over the face; see FLAIL_DETAILS.md 'Stray slab')
# head block: front row 23 cols 50-64, row 24 47-68, row 26 45-70, row 27 44-71; side cols 13-29
# Step B (owner: the upper shell is a bulged CAR HOOD): crown ~15 x 8 px, 5 rows above the slab edge (row 28), shifted
# rearward (cols 19-27), front ring raked 1:1 (~45 deg) down to the nose, rear edge ~0.55:1, sides roll down as smooth
# 24-segment superellipse rings (no chamfer facets), base 22 deep x 28 wide buried in the slab.
HOOD_YC = FY(57.5)
HOOD_E = 3.2
HOOD_N = 24
# v2 (owner: NOT a dome: a long, wide, solid BEAK / rhino snout / car hood thrusting FORWARD): one heavy shell that rises from
# the slab top mid-length (crown ~9 rows over the slab edge, rear), runs forward and down, juts ~9 px past the slab front
# (sprite view 5: col 10 -> col 1) and ends in a blunt rounded tip that merges with the muzzle. ~24-26 px wide, convex across.
BEAK_X0, BEAK_X1 = SX(32.0), SX(1.5)  # rear (buried in the slab) -> blunt tip


def _lerp(t, pts):
    for (t0, v0), (t1, v1) in zip(pts, pts[1:]):
        if t <= t1:
            u = (t - t0) / (t1 - t0)
            u = u * u * (3 - 2 * u)
            return v0 + (v1 - v0) * u
    return pts[-1][1]


# t = 0 rear .. 1 tip.  top row (front frame), bottom row, half width
_TOP = [(0.0, 25.5), (0.12, 23.6), (0.45, 24.2), (0.7, 27.0), (0.88, 31.5), (1.0, 37.0)]
_BOT = [(0.0, 36.0), (0.5, 38.0), (0.8, 39.0), (1.0, 40.0)]


def _hwf(t):  # race-car bonnet: full width to 60%, then a blunt wedge nose (rounded-but-crisp front)
    return 14.0 if t <= 0.6 else 8.5 + 5.5 * max(0.0, 1 - ((t - 0.6) / 0.4) ** 2) ** 0.5


def beak_par(x):  # -> (z top, z bottom, half width)
    t = min(1.0, max(0.0, (x - BEAK_X0) / (BEAK_X1 - BEAK_X0)))
    return FZ(_lerp(t, _TOP), BODY_X), FZ(_lerp(t, _BOT), BODY_X), _hwf(t)


def beak_ring(x, k=1.0):
    zt, zb, hw = beak_par(x)
    zc, hh = (zt + zb) / 2, (zt - zb) / 2 * k
    hw *= k
    pts = []
    for i in range(HOOD_N):
        t = 2 * math.pi * (i + 0.5) / HOOD_N
        c, s_ = math.cos(t), math.sin(t)
        pts.append((HOOD_YC + hw * math.copysign(abs(c) ** (2 / HOOD_E), c), zc + hh * math.copysign(abs(s_) ** (2 / HOOD_E), s_)))
    return pts


def hood_surface_z(x, y):  # z of the beak top at (x, y) or None outside the footprint
    if not BEAK_X0 < x < BEAK_X1:
        return None
    zt, zb, hw = beak_par(x)
    v = abs(y - HOOD_YC) / hw
    if v >= 1.0:
        return None
    return (zt + zb) / 2 + (zt - zb) / 2 * (1 - v ** HOOD_E) ** (1 / HOOD_E)


_BX = [BEAK_X0 + (BEAK_X1 - BEAK_X0) * t for t in (0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.88, 0.93, 0.97, 0.99)]
_BK = [1.0] * 11 + [0.9, 0.8]
_beak_secs = [(x, beak_ring(x, k)) for x, k in zip(_BX, _BK)] + [(BEAK_X1 + 0.3, beak_ring(BEAK_X1, 0.45))]
add("head", "head", loft("x", _beak_secs, T))
# race-car splitter lip under the nose (S, overlaps the beak tip and the muzzle)
_spx = SX(2.0)
add("splitter", "head", loft("z", [
    (FZ(41.2, _spx), rect(_spx - 1.0, SX(9.0), HOOD_YC - 11.0, HOOD_YC + 11.0, 0.8)),
    (FZ(38.6, _spx), rect(_spx - 1.0, SX(9.0), HOOD_YC - 11.0, HOOD_YC + 11.0, 0.8))], T))


def swell(name, bone, cx, ys, surf, both=False):
    """soft low rounded ridge along y at depth cx: elliptical rings 1.0 high / 0.9 wide, buried 0.7+ in the surface"""
    secs = []
    for y in ys:
        zs = surf(cx, y)
        if zs is None:
            continue
        secs.append((y, ell(zs - 0.2, cx, 1.15, 0.95, 8)))
    add(name, bone, loft("y", secs, T), both=both)


# soft swells arc ACROSS the beak top along its length (owner: light blue strokes on the shell)
for _i, _c in enumerate((SX(15.0), SX(17.5), SX(20.0), SX(22.5), SX(25.0), SX(27.5))):
    swell(f"hood_swell{_i}", "head", _c, [HOOD_YC + d for d in (-8, -6, -4, -2, 0, 2, 4, 6, 8)], hood_surface_z)


def _slab_top(x, y):  # slab top z at (x, y<0): rows 28 -> 27.5 between the pillar and the hood
    t = (abs(y) - 27.14) / (27.14 - 12.14) * -1.0
    t = min(1.0, max(0.0, 1.0 + t))
    return FZ(28.0 + (27.5 - 28.0) * t, BODY_X)


for _i, _c in enumerate((SX(13.5), SX(16.0), SX(18.5))):  # short soft group at the slab root next to the pillar
    swell(f"root_swell{_i}", "chest", _c, [-26.0, -24.5, -23.0, -21.5, -20.0, -18.5], _slab_top, both=True)
XFF = SX(10.0)
_xfr = SX(10.0)  # slab front face
# arced eye screen (S): 21 px wide, ~2 rows long, bows ~1 px, lying across the beak's sloped top (follows its surface)
_va, _vb = SX(10.5), SX(13.5)
_sc = []
for _d in (-10.5, -7.5, -4.5, -1.5, 1.5, 4.5, 7.5, 10.5):
    _arc = 1.0 * (1 - (_d / 10.5) ** 2)
    _y = HOOD_YC + _d
    _xa, _xb2 = _va + _arc * 0.8, _vb + _arc * 0.8
    _za, _zb = hood_surface_z(_xa, _y), hood_surface_z(_xb2, _y)
    if _za is None or _zb is None:
        continue
    _sc.append((_y, [(_za + 0.2, _xa), (_za - 1.6, _xa), (_zb - 1.6, _xb2), (_zb + 0.2, _xb2)]))
add("visor", "head", loft("y", _sc, T))
add("emblem", "head", prism("x", _xfr - 2.4, _xfr + 0.7, [(FY(55.6), FZ(32.6, _xfr)), (FY(59.4), FZ(32.6, _xfr)),
                                                       (FY(58.8), FZ(34.4, _xfr)), (FY(56.2), FZ(34.4, _xfr))], P))
# MUZZLE (owner: the sprite's snout protrudes): side view 5 shows a red wedge in front of the slab, front edge from col 10
# (row 33) down to col 1 (row 44), i.e. it juts ~9 px forward and ~11 rows down; front view: a 4 px wide red bar under
# the visor. S channel, back buried 2.8 px in the slab (head bone), tapering to a blunt tip.
_mx = SX(10.0)
add("muzzle", "head", loft("z", [
    (FZ(34.0, _mx), rect(_mx - 2.8, _mx + 0.8, FY(55.0), FY(60.0), 0.6)),
    (FZ(38.0, _mx), rect(_mx - 2.8, SX(6.0), FY(55.4), FY(59.6), 0.6)),
    (FZ(41.5, _mx), rect(_mx - 2.8, SX(2.8), FY(55.8), FY(59.2), 0.6)),
    (FZ(44.5, _mx), rect(SX(7.0), SX(1.0), FY(56.4), FY(58.6), 0.5)),
], S))
# gold fangs under the front: big tusks (front rows 41-47, cols 46-52 / 63-69) curving down; side: forward to col 1-3
for _n, _c, _t in (("fang", 49.0, 50.0), ("fang_l", 66.0, 65.0)):
    _p0 = np.array([SX(9.0), FY(_c), FZ(40.5, XFF)])
    _p1 = np.array([SX(5.0), FY((_c + _t) / 2), FZ(44.5, 6.0)])
    _p2 = np.array([SX(2.0), FY(_t), FZ(48.0, 8.0)])
    add(_n + "0", "chest", tube(_p0, _p1, 3.4, 2.0, P, 6))
    add(_n + "1", "chest", tube(_p1, _p2, 2.0, 0.05, P, 6))

# ---------------------------------------------------------------- pillars: blue ball (rows 0-5), gold rod
# (rows 6-27, cols 26-30), red collar (rows 27-34, cols 27-29); side col 23
# R4: the sprite pillar is a slimmer segmented rod with a small cap (turntable keeps the rod ~4 px wide): r 2.1 rod
# with a slim ring every ~5 rows (r 2.5), cap ball r 3.1
_PSEC = []
for _k in range(6):
    _row = 30.0 - 25.0 * _k / 5
    _PSEC += [(FZ(_row + 0.4, X_PIL), ell(X_PIL, Y_PIL, 2.05, 2.05, 8)), (FZ(_row - 0.2, X_PIL), ell(X_PIL, Y_PIL, 2.5, 2.5, 8)),
              (FZ(_row - 0.8, X_PIL), ell(X_PIL, Y_PIL, 2.05, 2.05, 8))]
add("pil_rod", "chest", loft("z", _PSEC, P), both=True)
# SPALLINA (owner: hooded shoulder plate): a curved cap around each pillar foot, crest ~4.5 rows over the slab edge, with two
# stepped plates sweeping outward toward the wing. T channel, buried 2 rows in the slab, pillar rod passes through the cap.
_sy = Y_PIL - 1.5
add("spallina", "chest", loft("z", [
    (FZ(30.0, X_PIL), ell(X_PIL, _sy, 6.6, 7.6, 16, 0.0)), (FZ(27.5, X_PIL), ell(X_PIL, _sy, 6.3, 7.3, 16, 0.0)),
    (FZ(25.5, X_PIL), ell(X_PIL, _sy, 5.2, 6.2, 16, 0.0)), (FZ(24.0, X_PIL), ell(X_PIL, _sy, 3.8, 4.6, 16, 0.0)),
    (FZ(23.3, X_PIL), ell(X_PIL, _sy, 2.6, 3.2, 16, 0.0))], T), both=True)
# WING PLATES (owner annotation, FLAIL_DETAILS.md): the slab edge flares into a thin curved fairing swept UP and BACK
# beside each pillar foot (view 0: cols 19-35, crest ~2.5 rows over the slab top at row 28; view 5: swept toward the rear
# edge; view 17: cream S rim along the outer edge). Stations run outward along y; each ring is a 2.2 px thick shell whose
# top rises and whose depth window slides rearward (smaller x); first station is buried >= 2 px in the slab.
_WP = [  # (sprite col, top row, front x col, rear x col)
    (36.0, 28.6, 12.0, 30.0), (31.0, 27.4, 13.5, 30.5), (26.0, 26.4, 15.5, 31.0), (22.0, 25.6, 18.0, 31.5), (19.0, 25.2, 20.5, 32.0)]
_WPL = []
for _c, _r, _f, _b in _WP:
    _WPL.append((FY(_c), rect(FZ(_r, X_PIL), FZ(_r + 2.4, X_PIL), SX(_f), SX(_b), 0.9)))
add("wing_plate", "chest", loft("y", _WPL, T), both=True)
# cream S tip: the outer rim of the plate (thin band, buried 1.6 px in the plate end, swept back with it)
add("wing_tip", "chest", loft("y", [(FY(21.0), rect(FZ(25.6, X_PIL), FZ(27.8, X_PIL), SX(19.5), SX(31.8), 0.7)),
                                      (FY(17.8), rect(FZ(25.4, X_PIL), FZ(27.4, X_PIL), SX(22.5), SX(32.0), 0.7))], S), both=True)
add("pil_ball", "chest", ball((X_PIL, Y_PIL, FZ(2.8, X_PIL)), 3.1, T, 10, 6), both=True)
add("pil_collar", "chest", loft("z", [(FZ(34.0, X_PIL), ell(X_PIL, Y_PIL, 2.4, 2.4, 8)),
                                              (FZ(26.5, X_PIL), ell(X_PIL, Y_PIL, 1.9, 1.9, 8))], S), both=True)

# chains along each pillar, just behind it, from the ball down into the slab (side view rows 5-40, back view)
for _k in range(9):
    _z0 = FZ(5.0 + 2.6 * _k, X_PIL)
    _w = (1.1, 0.45) if _k % 2 == 0 else (0.45, 1.1)
    add(f"pil_link{_k}", "chest", box((X_PIL - 3.2 - _w[0], Y_PIL - _w[1], _z0 - 2.8), (X_PIL - 3.2 + _w[0], Y_PIL + _w[1], _z0), T,
                                      0.25), both=True)

# ---------------------------------------------------------------- arms: gold rod rows 39-41 from the slab end
# (col 18) to the red ball (cols 2-8, rows 35-40); gold rod down (cols 6-8, rows 41-48); fist box rows 48-58
add("arm_rod", "upperarm", loft("y", [(FY(19.0), ell(Z_ARM, BODY_X, 1.6, 1.6, 6)), (FY(7.0), ell(Z_ARM, BODY_X, 1.6, 1.6, 6))],
                                P), both=True)
# buried connector (upperarm bone): the rod ends 0.3 px short of the round red ball (thin rod, tangent contact), so a 0.4 px pin
# runs from inside the rod up into the ball; the rod and the ball keep their shapes (clipping audit of e4d4a20, which had
# pushed the rod end to the ball centre and poked it out under the ball)
add("conn_arm_rod_ball", "upperarm", tube(np.array([BODY_X, -47.0, 9.9]), np.array([BODY_X, -51.5, 11.6]), 0.4, 0.4, P, 8), both=True)
add("arm_ball", "forearm", ball((BODY_X, FY(5.0), FZ(37.6, BODY_X)), 3.1, S, 8, 5), both=True)
add("fore_rod", "forearm", loft("z", [(FZ(53.0, BODY_X), ell(BODY_X, FY(6.8), 1.4, 1.4, 6)),
                                      (FZ(39.5, BODY_X), ell(BODY_X, FY(6.8), 1.4, 1.4, 6))], P), both=True)
_fy0, _fy1 = FY(0.6), FY(12.4)
add("fist", "hand", box((BODY_X - 4.6, _fy0, FZ(58.4, BODY_X)), (BODY_X + 4.6, _fy1, FZ(47.8, BODY_X)), T, chamfer=0.7),
    both=True)
for _k, (_r0, _r1) in enumerate(((50.0, 51.6), (54.0, 55.6))):  # red bands round the fist
    add(f"fist_band{_k}", "hand", box((BODY_X - 4.9, _fy0 - 0.3, FZ(_r1, BODY_X)), (BODY_X + 4.9, _fy1 + 0.3, FZ(_r0, BODY_X)),
                                      S), both=True)

# ---------------------------------------------------------------- central stem = shock-absorber damper (owner: the
# "shock-absorber rod" is the central stem): sprite view 0 x 53-62 (10 px wide), rows 43-63 (~20 long), side depth ~16
# (view 5 cols 13-29), 4 collars at 5 px pitch (rows 48, 53, 58, 62), red top collar over a gold body, plus the bright
# piston bar (4 x 6 px, view 5 cols 19-22 rows 53-58) as a steel rod with its own collar in front of the stem.
SX0 = 0.6                                              # stem centre depth (side cols 13-29)
_RX, _RY = 7.2, 4.4                                    # body half depth / half width (16 x 8.8)
_CX, _CY = 8.0, 5.0                                    # collar half depth / half width (16 x 10)
add("stem", "x_flail_stem", loft("z", [(FZ(44.0, BODY_X), ell(SX0, 0.0, _RX, _RY, 12, 0.0)),
                                 (FZ(54.0, BODY_X), ell(SX0, 0.0, _RX, _RY, 12, 0.0)),
                                 (FZ(63.2, BODY_X), ell(SX0, 0.0, _RX - 0.5, _RY - 0.4, 12, 0.0))], P))
# top collar (row 48, P) with a flange buried in the slab above it (slab underside row 42)
add("col_collar", "x_flail_stem", loft("z", [(FZ(48.9, BODY_X), ell(SX0, 0.0, _CX - 0.7, _CY - 0.5, 12, 0.0)),
                                       (FZ(48.3, BODY_X), ell(SX0, 0.0, _CX, _CY, 12, 0.0)),
                                       (FZ(45.8, BODY_X), ell(SX0, 0.0, _CX, _CY, 12, 0.0)),
                                       (FZ(38.0, BODY_X), ell(SX0, 0.0, _CX, _CY, 12, 0.0))], P))
for _k, _r in enumerate((53.0, 58.0, 62.0)):          # blue (T) rib collars, 5 px pitch (rows 53, 58, 62; the c-map has blue ribs at rows 48/53/58)
    _z = FZ(_r, BODY_X)
    add(f"col_ring{_k}", "x_flail_stem", loft("z", [(_z + 1.2, ell(SX0, 0.0, _CX - 0.7, _CY - 0.5, 12, 0.0)),
                                              (_z + 0.8, ell(SX0, 0.0, _CX, _CY, 12, 0.0)),
                                              (_z - 0.8, ell(SX0, 0.0, _CX, _CY, 12, 0.0)),
                                              (_z - 1.2, ell(SX0, 0.0, _CX - 0.7, _CY - 0.5, 12, 0.0))], P if _k < 2 else T))
# bright piston bar in front of the stem (4 px wide, rows 52-59, 2 px proud of the body) with its own steel collar
_PX = SX0 + _RX - 0.6
add("piston", "x_flail_stem", loft("z", [(FZ(51.4, BODY_X), ell(_PX, 0.0, 2.0, 2.0, 8)), (FZ(59.6, BODY_X), ell(_PX, 0.0, 2.0, 2.0, 8))], STEEL))
add("piston_collar", "x_flail_stem", loft("z", [(FZ(52.6, BODY_X), ell(_PX, 0.0, 2.7, 2.7, 8)), (FZ(51.6, BODY_X), ell(_PX, 0.0, 2.7, 2.7, 8))], STEEL))
# neck: gold stub from the last collar into the axle (axle top ~ Z_AXLE + 2.5)
Z_AXLE = Z_ANKLE - 1.0 - 1.0 / C15                    # axle centre: sprite rows 63-67 = 1 row below the old rows 62-66
add("col_neck", "x_flail_stem", loft("z", [(FZ(60.0, BODY_X), ell(-1.5, 0.0, 2.2, 2.2, 8)), (Z_AXLE + 2.8, ell(-1.5, 0.0, 2.2, 2.2, 8)),
                                      (Z_AXLE + 2.3, ell(-1.5, 0.0, 1.4, 1.4, 8)), (Z_AXLE, ell(-1.5, 0.0, 1.4, 1.4, 8))], P))  # tapers inside the axle: nothing pokes out
# hip beam (pelvis bone, buried inside the slab): the chains hang from the slab and the skeleton parents them to the
# pelvis, which only owned the column far below; the beam ties the two together without changing the silhouette
add("hip_beam", "pelvis", box((BODY_X - 3.0, Y_CHAIN - 0.7, 9.6), (BODY_X + 3.0, -Y_CHAIN + 0.7, 17.6), T, chamfer=0.3))
# hip reach (pelvis bone, buried inside the slab): a posed thigh can sit up to ~6 px from the hip beam because the fit
# places each bone independently; a ball at each hip pivot (slab mid-height) is the pelvis part every posed thigh start touches
HIP_R, HIP_Z = 6.6, 15.5
add("hip_reach", "pelvis", ball((BODY_X, Y_CHAIN, HIP_Z), HIP_R, T, 12, 6), both=True)
# axle: 5 px thick (R 2.5), rows 63-67, x 49-67 (19 long) between the wheels, ends buried 1.6 px in the barrels
_ya0, _ya1 = FY(46.0), FY(69.0)
add("axle", "pelvis", loft("y", [(_ya0, ell(Z_AXLE, -2.0, 2.5, 2.5, 8)), (_ya1, ell(Z_AXLE, -2.0, 2.5, 2.5, 8))], T))

# ---------------------------------------------------------------- chains (blue links) from under the slab to the
# red cone clamps (front view: chain cols 29-32 rows 43-50, clamp cone rows 49-57; ~16 px total, vertical)
CH_TOP, CH_BOT = 41.5, 50.0
for _k in range(4):  # alternating link orientation
    _z0 = FZ(CH_TOP + 2.2 * _k, BODY_X) + (4.5 if _k == 0 else 0.0)  # top link reaches 4.5 px up into the slab
    _w = (1.2, 0.5) if _k % 2 == 0 else (0.5, 1.2)
    add(f"link{_k}", "thigh", box((BODY_X - _w[0], Y_CHAIN - _w[1], _z0 - 2.6 - (4.5 if _k == 0 else 0.0)), (BODY_X + _w[0], Y_CHAIN + _w[1], _z0), T, 0.3),
        both=True)
# red cone clamp at the drum's outer top: a cone from the chain end down onto the wheel top
ZD = Z_ANKLE - 1.0                 # drum centre: sprite drums sit ~1 px lower (R7); bones stay at Z_ANKLE
R_DRUM = 8.5                       # rim radius (tyre), tip radius 12
_zc_top = FZ(CLAMP_TOP, 0.0)
add("clamp", "shin", loft("z", [(_zc_top, ell(BODY_X - 0.5, Y_CHAIN, 1.8, 1.8, 8)), (ZD + R_DRUM - 3.2, ell(BODY_X - 0.5, Y_CHAIN, 4.2, 4.2, 8))], P), both=True)

# ---------------------------------------------------------------- wheels: blue tyre barrel 19 px wide (cols 29-48), rim r 8.5,
# ~10 SHORT pyramids per revolution (one every 36 deg, 3.5 px) in two rings, dark dish hub inside a grey ring
_yd0, _yd1 = FY(28.6), FY(47.6)
add("drum", "foot", loft("y", [
    (_yd0, ell(ZD, -2.0, R_DRUM - 1.0, R_DRUM - 1.0, 20, 0.0)),
    (_yd0 + 1.0, ell(ZD, -2.0, R_DRUM, R_DRUM, 20, 0.0)),
    (_yd1 - 1.0, ell(ZD, -2.0, R_DRUM, R_DRUM, 20, 0.0)),
    (_yd1, ell(ZD, -2.0, R_DRUM - 1.0, R_DRUM - 1.0, 20, 0.0)),
], T), both=True)


def _annulus(y_in, y_out, r_in, r_out, ch, n=16):
    """Watertight ring (tube wall) round the wheel axis: from y_in (buried) to y_out (proud)."""
    V, F, C = [], [], []
    for yy in (y_in, y_out):
        for r in (r_in, r_out):
            for k in range(n):
                t = 2 * math.pi * k / n
                V.append((-2.0 + r * math.cos(t), yy, ZD + r * math.sin(t)))
    # blocks: 0 = (y_in, r_in), 1 = (y_in, r_out), 2 = (y_out, r_in), 3 = (y_out, r_out)
    def q(a, b, k):
        k2 = (k + 1) % n
        return [a * n + k, a * n + k2, b * n + k2, b * n + k]
    for k in range(n):
        F += [q(1, 3, k), q(3, 2, k), q(2, 0, k), q(0, 1, k)]
        C += [ch] * 4
    return _orient(V, F, C)


# hub: grey ring r 4.4-6.8 standing 0.9 proud of the tyre face, dark dish r 4.6 only 0.2 proud = recessed inside the ring
_sgn = -1.0  # right wheel: outward = -y (both=True mirrors)
add("hub_ring", "foot", _annulus(_yd0 - _sgn * 1.2, _yd0 + _sgn * 0.9, 4.4, 6.8, STEEL), both=True)
add("hub_dish", "foot", loft("y", [(_yd0 - _sgn * 1.2, ell(ZD, -2.0, 4.6, 4.6, 16, 0.0)), (_yd0 + _sgn * 0.2, ell(ZD, -2.0, 4.6, 4.6, 16, 0.0))],
                             BORE), both=True)
for _ring, _yc in enumerate((FY(33.0), FY(43.4))):
    for _k in range(10):  # one pyramid every 36 deg, 3.5 px above the rim, both rings aligned
        _a = 2 * math.pi * _k / 10
        _d = np.array([math.sin(_a), 0.0, math.cos(_a)])  # (x, -, z) direction round the drum axis
        _c = np.array([-2.0, _yc, ZD])
        add(f"spike{_ring}_{_k}", "foot", tube(_c + _d * (R_DRUM - 0.8), _c + _d * (R_DRUM + 3.5), 1.7, 0.05, P, 4), both=True)
