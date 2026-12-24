"""Pyros (FIGHTR3) clean low-poly parts, measured on the MECHLAB turntable (anim 18) like blueprints.

Edit by hand. Units = MECHLAB px, hull frame (x front, y = HAR's left = image right in the front view, z up).
Front view f00 at frame (81, 6), side view f05 at frame (143, 5) (side row s = front row s - 1), turntable axis
column 155.31 (pyros_hull.npz).
Pyros: hooded head with two ear points and cream V brows, wide shoulder yoke, torso tapering to a narrow waist,
ONE flared robe/jet column instead of legs (blue, red flames licking up from the hem), cream upper-arm rods
ending in big red flame hands, and a lower pair of cream rods with red end caps (bones x_pyros_lowerarm/hand).
The leg bones carry no geometry (the robe is rigid on the pelvis).
Right-side parts are authored (y < 0, image left in the front view) and mirrored to the left.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sculpt_clean import P, S, T, adder, apply_tune, box, group_of, joint, load_tune, loft, prism, rect  # noqa: E402,F401

AX = 155.31
COS = math.cos(math.radians(15))


def YL(c):
    return c + 81 - AX


def YR(c):
    return c + 82 - AX


def FT(r):
    return (60 - (6 + r)) / COS


def FB(r):
    return FT(r + 1)


def FR(r):
    return FT(r + 0.5)


def XF(c):
    return AX - (143 + c)


def XB(c):
    return AX - (143 + c + 1)


Z_TOP = FT(0)
Z_CHIN = FR(10.0)
Z_NECK = FR(12.0)
Z_SHO = FR(19.0)
Z_WAIST = FR(38.0)
Z_HIPJ = FR(46.0)
Z_LOW = FR(37.0)        # lower rods
Y_SHO = 22.0
Y_ELB = 34.0
Y_WRI = 46.0
Y_HAND = 74.0
X_ARM = 3.5             # upper rods sit forward of the body axis (side view)
X_LOW = 1.0

BONES = {
    "pelvis": ((0, 0, FR(50.0)), (0, 0, Z_HIPJ)),
    "spine": ((0, 0, Z_HIPJ), (0, 0, Z_WAIST)),
    "chest": ((0, 0, Z_WAIST), (0, 0, Z_NECK)),
    "neck": ((0, 0, Z_NECK), (0, 0, Z_CHIN)),
    "head": ((0, 0, Z_CHIN), (0, 0, Z_TOP)),
}
for _s, _g in (("r", -1), ("l", 1)):
    BONES.update({
        f"shoulder_{_s}": ((X_ARM, _g * 8.0, Z_SHO + 1.0), (X_ARM, _g * Y_SHO, Z_SHO)),
        f"upperarm_{_s}": ((X_ARM, _g * Y_SHO, Z_SHO), (X_ARM, _g * Y_ELB, Z_SHO)),
        f"forearm_{_s}": ((X_ARM, _g * Y_ELB, Z_SHO), (X_ARM, _g * Y_WRI, Z_SHO)),
        f"hand_{_s}": ((X_ARM, _g * Y_WRI, Z_SHO), (X_ARM, _g * Y_HAND, Z_SHO)),
        f"x_pyros_lowerarm_{_s}": ((X_LOW, _g * 9.0, Z_LOW), (X_LOW, _g * 32.0, Z_LOW)),
        f"x_pyros_lowerhand_{_s}": ((X_LOW, _g * 32.0, Z_LOW), (X_LOW, _g * 38.0, Z_LOW)),
        f"thigh_{_s}": ((0, _g * 4.0, Z_HIPJ), (0, _g * 4.0, FR(63.0))),
        f"shin_{_s}": ((0, _g * 4.0, FR(63.0)), (0, _g * 4.0, FR(79.0))),
        f"foot_{_s}": ((0, _g * 4.0, FR(79.0)), (4.0, _g * 4.0, FB(83.0))),
    })

PARTS = []
add = adder(PARTS)

# ---------------------------------------------------------------- head: hood, front rows 0-11 cols 65-82 (ears at
# row 0 cols 67-68 / 81-82), side rows 0-10 cols 5-16
add("head", "head", loft("z", [
    (FB(11.5), rect(XF(7), XB(15), YL(68), YR(79), 1.5)),
    (FT(8), rect(XF(6), XB(16), YL(67), YR(81), 2.0)),
    (FT(3), rect(XF(5), XB(17), YL(65), YR(82), 2.0)),
    (FT(1.5), rect(XF(6), XB(14), YL(66), YR(81), 1.5)),
], T))
add("ear", "head", prism("x", XF(9), XB(12), [(YL(66), FT(1.6)), (YR(71), FT(1.6)), (YL(67) + 0.3, FT(0))], T),
    both=True)
add("brow", "head", prism("x", XF(6) - 0.6, XF(6) + 0.5, [(YL(68), FT(6)), (YL(70), FT(6)), (YR(72), FT(7.5)),
                                                           (YR(72), FB(8)), (YL(70), FB(7))], S), both=True)

# ---------------------------------------------------------------- yoke + torso (T, red flames P on the front)
add("chest", "chest", loft("z", [
    (FB(38), rect(XF(2), XB(17), YL(66), YR(82), 2.0)),
    (FT(33), rect(XF(2), XB(17), YL(64), YR(84), 2.0)),
    (FT(28), rect(XF(2), XB(18), YL(61), YR(87), 2.0)),
    (FT(23), rect(XF(2), XB(19), YL(57), YR(88), 2.0)),
    (FB(17), rect(XF(3), XB(19), YL(53), YR(94), 2.0)),
    (FT(13), rect(XF(4), XB(18), YL(52), YR(96), 2.0)),
    (FT(12), rect(XF(6), XB(15), YL(62), YR(85), 1.5)),
], T))
# red chest bulge on the front (side rows 28-50 reach col 1): rows 25-38 cols 62-84
add("chest_p", "chest", loft("z", [
    (FB(38.5), rect(XF(1), XF(4), YL(67), YR(81), 1.0)),
    (FT(29), rect(XF(1), XF(4), YL(63), YR(84), 1.2)),
    (FT(25), rect(XF(2), XF(4), YL(61), YR(85), 1.0)),
], P))
# waist (P with T plates) rows 39-46 cols 65-84
add("waist", "spine", loft("z", [
    (FB(46), rect(XF(2), XB(17), YL(65), YR(84), 1.5)),
    (FT(39), rect(XF(1.5), XB(17), YL(66), YR(83), 1.5)),
], P))

# ---------------------------------------------------------------- robe / jet column on the pelvis
# front: row 47 cols 67-82, row 50 65-83, row 57 63-85, row 64 64-84, row 70 62-86, row 74 60-89, row 78 58-91,
# row 80 62-86, row 83 cols 70-79; side (front row = side row - 1): rows 52-61 cols 4-18, rows 69-79 cols 0-23
_robe = [(47, 67, 82, 5, 17), (50, 65, 83, 5, 18), (57, 63, 85, 4, 18), (64, 64, 84, 4, 18), (70, 62, 86, 3, 19),
         (74, 60, 89, 2, 20), (78, 58, 91, 0, 22)]
add("robe", "pelvis", loft("z", [(FB(83), rect(XF(6), XB(15), YL(70), YR(79), 2.0)),
                                  (FB(80.5), rect(XF(1), XB(21), YL(61), YR(87), 3.0))] +
                        [(FT(r), rect(XF(sf), XB(sb), YL(c0), YR(c1), 2.0)) for r, c0, c1, sf, sb in reversed(_robe)],
                        T))
# owner close-up: the lower robe is red flames: a red shell from the rounded bottom up to row 66, blue drips hanging
# down into it (rows 66-76) and red tongues licking up into the blue (to rows 55-60), all round the robe
add("hem", "pelvis", loft("z", [
    (FB(83.2), rect(XF(5.6), XB(15.6), YL(69.6), YR(79.4), 2.0)),
    (FB(80.5), rect(XF(0.6), XB(21.4), YL(60.6), YR(87.4), 3.0)),
    (FT(78), rect(XF(-0.4), XB(22.4), YL(57.6), YR(91.4), 2.0)),
    (FT(74), rect(XF(1.6), XB(20.4), YL(59.6), YR(89.4), 2.0)),
    (FT(69), rect(XF(3.0), XB(19.0), YL(62.6), YR(85.4), 2.0)),
], P))
_X0, _X1 = XF(1) + 0.4, XB(21) - 0.4   # through-depth slices: proud of the front and the back surface
for _c, _rb in ((64, 71), (67, 75), (70, 72), (73, 76), (76, 70), (79, 74), (82, 72)):  # blue drips down
    add(f"drip{_c}", "pelvis", prism("x", _X1, _X0, [(YL(_c) - 0.5, FT(68)), (YR(_c + 1) + 0.5, FT(68)), (YL(_c) + 1.0, FB(_rb + 1))], T))
for _c, _rt in ((62, 58), (65, 61), (69, 59), (72, 62), (75, 57), (78, 60), (81, 58), (85, 59)):  # red tongues up
    add(f"flame{_c}", "pelvis", prism("x", _X1, _X0, [(YL(_c) - 0.3, FB(70)), (YR(_c + 1) + 0.3, FB(70)), (YL(_c) + 1.0, FT(_rt))], P))
for _x, _rt in ((4.0, 58), (0.0, 60), (-4.0, 57), (-8.0, 61)):  # tongues on the sides (through-width slices)
    add(f"flame_s{int(_x)}", "pelvis", prism("y", YL(62) - 0.4, YR(86) + 0.4,
                                             [(FB(67), _x - 1.2), (FB(67), _x + 1.2), (FT(_rt), _x)], P))

# owner close-up (back): the back view (f10, frame x=82 y=5: front row = back row - 1, mirrored about AX) shows a red
# band across the lower back of the yoke (rows 31-37), red streaks running down the yoke (rows 24-33) and red
# streaks + red edges down the blue robe (rows 49-77). Thin back-only slabs, 0.5 proud of the local back surface.
def _by(c0, c1):  # back-view cols -> model y (mirrored)
    return -(83 + c1 - AX), -(82 + c0 - AX)


def _sb(r):  # back surface side col by front row (chest table, then robe table)
    tab = [(12, 15), (13, 18), (23, 19), (28, 18), (33, 17), (46, 17)] + [(r_, sb_) for r_, _a, _b, _f, sb_ in _robe]
    for (ra, sa), (rb_, sb2) in zip(tab, tab[1:]):
        if ra <= r <= rb_:
            return sa + (sb2 - sa) * (r - ra) / max(rb_ - ra, 1)
    return tab[-1][1]


for _k, (_c0, _c1, _r0, _r1) in enumerate((
        (61, 86, 31, 37),                                                   # yoke band
        (59, 62, 24, 31), (64, 66, 26, 33), (72, 72, 27, 33), (75, 75, 27, 33), (83, 86, 24, 33),  # yoke streaks
        (67, 68, 52, 58), (72, 74, 61, 74), (76, 76, 62, 70), (79, 80, 70, 74), (82, 84, 49, 55),  # robe streaks
        (82, 84, 64, 74), (69, 69, 61, 66), (63, 64, 60, 74), (85, 86, 64, 74))):            # robe edges
    _ra, _rb2 = _r0 - 1, _r1 - 1
    _s0, _s1 = _sb(_ra), _sb(_rb2)
    _y0, _y1 = _by(_c0, _c1)
    add(f"back_p{_k}", "chest" if _r1 < 39 else "pelvis", loft("z", [
        (FB(_rb2), rect(XB(_s1 - 2.0), XB(_s1 + 0.5), _y0, _y1, 0.2)),
        (FT(_ra), rect(XB(_s0 - 2.0), XB(_s0 + 0.5), _y0, _y1, 0.2)),
    ], P))

# ---------------------------------------------------------------- arms (right authored, mirrored)
# upper rods S rows 16-22 cols 29-52 (forward of the body: side rows 22-27 cols 5-10)
add("upper_rod", "upperarm", loft("y", [
    (YR(52), rect(FB(21), FT(17), X_ARM - 2.5, X_ARM + 2.5, 0.8)),
    (-Y_ELB, rect(FB(21), FT(17), X_ARM - 2.3, X_ARM + 2.3, 0.8)),
], S), both=True)
add("fore_rod", "forearm", loft("y", [
    (-Y_ELB, rect(FB(20.8), FT(17.2), X_ARM - 2.2, X_ARM + 2.2, 0.8)),
    (YL(28), rect(FB(20.5), FT(17.5), X_ARM - 2.0, X_ARM + 2.0, 0.7)),
], S), both=True)
# flame hand P rows 14-24 cols 0-28: widest at the tips (rows 14-24), narrow at the wrist (rows 16-22)
# owner close-up: the flame hand is a bundle of parallel red streamers (rows 14-24) of different lengths with
# ragged tips (cols 0-4), spread a little in depth, not one smooth spindle
add("flame_core", "hand", loft("y", [
    (YL(29), rect(FB(21.5), FT(16.5), X_ARM - 2.5, X_ARM + 2.5, 0.8)),
    (YL(24), rect(FB(22.5), FT(15.5), X_ARM - 3.0, X_ARM + 3.0, 1.0)),
    (YL(10), rect(FB(22), FT(16), X_ARM - 2.5, X_ARM + 2.5, 1.0)),
], P), both=True)
for _k, (_r, _dx, _tip) in enumerate(((14.5, 0.0, 2), (16.0, 2.0, 0), (17.5, -2.0, 1), (19.0, 0.5, 0), (20.5, 2.2, 3),
                                      (22.0, -1.8, 1), (23.5, 0.0, 4))):
    _z = FR(_r)
    add(f"streamer{_k}", "hand", loft("y", [
        (YL(26), rect(_z - 0.8, _z + 0.8, X_ARM + _dx * 0.5 - 1.0, X_ARM + _dx * 0.5 + 1.0, 0.3)),
        (YL(10), rect(_z - 0.9, _z + 0.9, X_ARM + _dx - 1.1, X_ARM + _dx + 1.1, 0.3)),
        (YL(_tip), rect(_z - 0.3, _z + 0.3, X_ARM + _dx - 0.3, X_ARM + _dx + 0.3, 0.1)),
    ], P), both=True)
# lower rods S rows 35-38 cols 42-65, red end caps P rows 33-40 cols 37-41
add("lower_rod", "x_pyros_lowerarm", loft("y", [
    (YR(65), rect(FB(38), FT(35), X_LOW - 1.8, X_LOW + 1.8, 0.6)),
    (YL(42), rect(FB(38), FT(35), X_LOW - 1.6, X_LOW + 1.6, 0.6)),
], S), both=True)
add("lower_cap", "x_pyros_lowerhand", loft("y", [
    (YR(41), rect(FB(39.5), FT(33.5), X_LOW - 3.0, X_LOW + 3.0, 1.2)),
    (YL(37), rect(FB(39), FT(34), X_LOW - 2.5, X_LOW + 2.5, 1.0)),
], P), both=True)

# ---------------------------------------------------------------- blueprint fit (per part group, parts_fit.py)
CARRIER = {'ear': 'head', 'brow': 'head', 'hem': 'robe', 'drip64': 'robe', 'drip67': 'robe', 'drip70': 'robe', 'drip73': 'robe', 'drip76': 'robe', 'drip79': 'robe', 'drip82': 'robe', 'flame62': 'robe', 'flame65': 'robe', 'flame69': 'robe', 'flame72': 'robe', 'flame75': 'robe', 'flame78': 'robe', 'flame81': 'robe', 'flame85': 'robe', 'flame_s4': 'robe', 'flame_s0': 'robe', 'flame_s-4': 'robe', 'flame_s-8': 'robe'}
CARRIER.update({n: ("chest" if b == "chest" else "robe") for n, b, _p in PARTS if n.startswith("back_p")})
PARTS = apply_tune(PARTS, load_tune("pyros"), CARRIER)
