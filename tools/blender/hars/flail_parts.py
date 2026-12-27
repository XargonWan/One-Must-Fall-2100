"""Flail (FIGHTR7) clean low-poly parts, rebuilt from the MECHLAB turntable (anim 22) like blueprints.

Edit by hand. Units = MECHLAB px, hull frame (x front, y = HAR's left = image right in the front view, z up).
Turntable axis column 153.64 (flail_hull.npz). Exact MECHLAB projection (ortho, camera 15 deg down):
    front f00: screen col = AX + y, screen row = 60 - z cos15 + x sin15   (frame x 96, y 10)
    side  f05: screen col = AX - x, screen row = 60 - z cos15 + y sin15   (frame x 131, y 4; sees the left side)
Channels (default scheme): T = blue armour, drums, chains, pillar balls; P = gold (pillars, arm rods, spikes,
fangs, emblem, column, clamps); S = red (visor slit, pillar collars, arm ball joints, fist bands, column collar).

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
R_DRUM = 8.6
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
# R5: flat dish dome (top ~1.4 rows lower, wider flat top) with a thin ridge along it
add("head", "head", loft("z", [
    (FZ(29.0, BODY_X), rect(SX(11.5), SX(30.5), FY(43.5), FY(71.5), 2.5)),
    (FZ(26.4, BODY_X), rect(SX(12.5), SX(29.5), FY(44.5), FY(70.5), 2.5)),
    (FZ(24.8, BODY_X), rect(SX(14.0), SX(28.0), FY(46.0), FY(69.0), 2.0)),
    (FZ(23.9, BODY_X), rect(SX(15.5), SX(26.5), FY(49.0), FY(66.0), 1.5)),
], T))
add("head_ridge", "head", box((SX(24.4), FY(47.5), FZ(24.6, BODY_X) - 0.2), (SX(17.6), FY(67.5), FZ(24.6, BODY_X) + 1.4), T, chamfer=0.5))
XFF = SX(10.0)
_xfr = SX(10.0)  # slab front face
add("visor", "head", box((_xfr - 2.8, FY(47.5), FZ(31.6, _xfr)), (_xfr + 0.6, FY(67.5), FZ(29.6, _xfr)), S))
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
add("arm_rod", "upperarm", loft("y", [(FY(19.0), ell(Z_ARM, BODY_X, 1.6, 1.6, 6)), (FY(5.0), ell(Z_ARM, BODY_X, 1.6, 1.6, 6))],
                                P), both=True)
add("arm_ball", "forearm", ball((BODY_X, FY(5.0), FZ(37.6, BODY_X)), 3.1, S, 8, 5), both=True)
add("fore_rod", "forearm", loft("z", [(FZ(53.0, BODY_X), ell(BODY_X, FY(6.8), 1.4, 1.4, 6)),
                                      (FZ(39.5, BODY_X), ell(BODY_X, FY(6.8), 1.4, 1.4, 6))], P), both=True)
_fy0, _fy1 = FY(0.6), FY(12.4)
add("fist", "hand", box((BODY_X - 4.6, _fy0, FZ(58.4, BODY_X)), (BODY_X + 4.6, _fy1, FZ(47.8, BODY_X)), T, chamfer=0.7),
    both=True)
for _k, (_r0, _r1) in enumerate(((50.0, 51.6), (54.0, 55.6))):  # red bands round the fist
    add(f"fist_band{_k}", "hand", box((BODY_X - 4.9, _fy0 - 0.3, FZ(_r1, BODY_X)), (BODY_X + 4.9, _fy1 + 0.3, FZ(_r0, BODY_X)),
                                      S), both=True)

# ---------------------------------------------------------------- column (gold, ribbed) rows 42-62 cols 53-62,
# red collar on top; blue axle between the drums
for _k in range(4):  # R9: column ~3 rows shorter, thick collar
    _r0 = 45.4 + 4.0 * _k
    # connectivity: the top ring reaches 1.9 rows into the block above (blocks used to float 0.4 px apart)
    add(f"column{_k}", "pelvis", loft("z", [(FZ(_r0 + 3.6, BODY_X), ell(BODY_X - 1.0, 0.0, 4.4, 4.6, 8)),
                                             (FZ(_r0 + 0.6, BODY_X), ell(BODY_X - 1.0, 0.0, 4.8, 5.0, 8)),
                                             (FZ(_r0 - 1.9, BODY_X), ell(BODY_X - 1.0, 0.0, 4.0, 4.2, 8))], P))
add("col_collar", "pelvis", loft("z", [(FZ(45.6, BODY_X), ell(BODY_X - 1.0, 0.0, 5.8, 5.8, 8)),
                                       (FZ(41.2, BODY_X), ell(BODY_X - 1.0, 0.0, 5.8, 5.8, 8)),
                                       (FZ(38.0, BODY_X), ell(BODY_X - 1.0, 0.0, 5.8, 5.8, 8))], S))  # top buried in the slab
# neck: the last column block stopped 2 px above the axle (see-through slit): gold stub into both
_zc3 = FZ(45.4 + 12.0 + 3.6, BODY_X)
add("col_neck", "pelvis", loft("z", [(_zc3 + 1.8, ell(-1.5, 0.0, 2.2, 2.2, 8)),
                                     (Z_ANKLE - 0.5, ell(-1.5, 0.0, 2.2, 2.2, 8))], P))
# hip beam (pelvis bone, buried inside the slab): the chains hang from the slab and the skeleton parents them to the
# pelvis, which only owned the column far below; the beam ties the two together without changing the silhouette
add("hip_beam", "pelvis", box((BODY_X - 3.0, Y_CHAIN - 0.7, 9.6), (BODY_X + 3.0, -Y_CHAIN + 0.7, 14.6), T, chamfer=0.3))
add("axle", "pelvis", loft("y", [(FY(47.0), ell(Z_ANKLE - 1.0, -2.0, 2.6, 2.6, 8)), (FY(68.0), ell(Z_ANKLE - 1.0, -2.0, 2.6, 2.6, 8))], T))

# ---------------------------------------------------------------- chains (blue links) from under the slab to the
# gold clamps (front rows 42-50, cols 29-32)
for _k in range(4):  # alternating link orientation
    _z0 = FZ(41.5 + 2.2 * _k, BODY_X) + (4.5 if _k == 0 else 0.0)  # top link reaches 4.5 px up into the slab
    _w = (1.2, 0.5) if _k % 2 == 0 else (0.5, 1.2)
    add(f"link{_k}", "thigh", box((BODY_X - _w[0], Y_CHAIN - _w[1], _z0 - 2.6 - (4.5 if _k == 0 else 0.0)), (BODY_X + _w[0], Y_CHAIN + _w[1], _z0), T, 0.3),
        both=True)
# gold spiked clamp ("crown") on the drum's outer top (front rows 45-51, cols 26-34), three spikes up/out
add("clamp", "shin", box((-5.0, FY(26.2), FZ(51.5, 2.0)), (2.5, FY(34.4), FZ(47.0, 2.0)), P, chamfer=0.8), both=True)
for _k, _dy in enumerate((-3.2, 0.0, 3.2)):
    add(f"clamp_spike{_k}", "shin", tube((-1.2, FY(30.3) + _dy, FZ(47.4, 2.0)), (-0.5, FY(30.3) + _dy * 1.5, FZ(43.6, 2.0)),
                                         1.5, 0.05, P, 6), both=True)

ZD = Z_ANKLE - 1.0                 # drum centre: sprite drums sit ~1 px lower (R7); bones stay at Z_ANKLE

# ---------------------------------------------------------------- drums: blue 12-gon cylinders (cols 29-48,
# rows 55-72), two rings of 4 gold cone spikes (cols 31-35 / 41-46, out to rows 48 / 76)
_yd0, _yd1 = FY(28.6), FY(48.4)
add("drum", "foot", loft("y", [
    (_yd0, ell(ZD, -2.0, R_DRUM - 1.0, R_DRUM - 1.0, 12, 0.0)),
    (_yd0 + 1.0, ell(ZD, -2.0, R_DRUM, R_DRUM, 12, 0.0)),
    (_yd1 - 1.0, ell(ZD, -2.0, R_DRUM, R_DRUM, 12, 0.0)),
    (_yd1, ell(ZD, -2.0, R_DRUM - 1.0, R_DRUM - 1.0, 12, 0.0)),
], T), both=True)
# red hub boss on the drum's outer face (HD/3-4 view: red disc with a blue centre)
add("hub", "foot", loft("y", [(_yd0 - 1.2, ell(ZD, -2.0, 2.6, 2.6, 8)), (_yd0 - 0.6, ell(ZD, -2.0, 4.2, 4.2, 8)),
                              (_yd0 + 0.5, ell(ZD, -2.0, 4.4, 4.4, 8))], S), both=True)
for _ring, _yc in enumerate((FY(33.0), FY(43.5))):
    for _k in range(4):  # R7: sprite drums carry fewer spikes (was 8 per ring): 4 per ring, rings staggered 45 deg
        _a = 2 * math.pi * (_k + 0.5 * _ring) / 4
        _d = np.array([math.sin(_a), 0.0, math.cos(_a)])  # (x, -, z) direction round the drum axis
        _c = np.array([-2.0, _yc, ZD])
        _up = _ring == 0 and _k == 0  # the spike under the clamp reaches 2.4 px into it (feet used to float 0.74 px below)
        add(f"spike{_ring}_{_k}", "foot", tube(_c + _d * (R_DRUM - 0.5), _c + _d * (R_DRUM + (7.6 if _up else 5.2)), 2.0, 0.5 if _up else 0.05, P, 6),
            both=True)
