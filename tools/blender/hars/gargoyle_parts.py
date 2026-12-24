"""Gargoyle (FIGHTR8) clean low-poly parts, measured on the MECHLAB turntable (anim 23) like blueprints.

Edit by hand. Units = MECHLAB px, hull frame (x front, y = HAR's left = image right in the front view, z up).
Front view f00 at frame (95, 1), side view f05 at frame (138, 0) (front row = side row - 1), turntable axis
column 156.0 (gargoyle_hull.npz).
Gargoyle: small head with a forward beak, cream eyes and one horn; big membrane wings on the back, spread up-out
and swept far back (side view: the wings reach x -42 behind the body), each with a cream claw at the tip; thin
horizontal arms with two-prong cream claws; a ribbed tapering chest, thin long legs with cream knee bands and
big cream bird feet.
Right-side parts are authored (y < 0, image left in the front view) and mirrored to the left.
"""
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sculpt_clean import P, S, T, _orient, adder, apply_tune, box, group_of, joint, load_tune, loft, prism, rect  # noqa: E402,F401

AX = 156.0
COS = math.cos(math.radians(15))


def YL(c):
    return c + 95 - AX


def YR(c):
    return c + 96 - AX


def FT(r):
    return (60 - (1 + r)) / COS


def FB(r):
    return FT(r + 1)


def FR(r):
    return FT(r + 0.5)


def XF(c):
    return AX - (138 + c)


def XB(c):
    return AX - (138 + c + 1)


def slab(poly, th, ch):
    """Thin closed slab from a 3D polygon (corners in order), thickness th along its mean normal."""
    Q = np.asarray(poly, float)
    k = len(Q)
    c = Q.mean(0)
    n = sum(np.cross(Q[i] - c, Q[(i + 1) % k] - c) for i in range(k))
    n = n / np.linalg.norm(n) * th / 2
    V = [list(q - n) for q in Q] + [list(q + n) for q in Q]
    F = [list(range(k)), [k + i for i in range(k)][::-1]] + [[i, (i + 1) % k, k + (i + 1) % k, k + i] for i in range(k)]
    return _orient(V, F, [ch] * len(F))


Z_TOP = FT(14)
Z_CHIN = FR(24.0)
Z_NECK = FR(26.0)
Z_SHO = FR(34.0)
Z_WAIST = FR(42.0)
Z_HIPJ = FR(49.0)
Z_KNEE = FR(61.5)
Z_ANKLE = FR(76.5)
Z_SOLE = FB(84)
Y_SHO = 15.0
Y_ELB = 33.0
Y_WRI = 51.0
Y_HAND = 60.0

BONES = {
    "pelvis": ((0, 0, FR(52.0)), (0, 0, Z_HIPJ)),
    "spine": ((0, 0, Z_HIPJ), (0, 0, Z_WAIST)),
    "chest": ((0, 0, Z_WAIST), (0, 0, Z_NECK)),
    "neck": ((0, 0, Z_NECK), (0, 0, Z_CHIN)),
    "head": ((0, 0, Z_CHIN), (0, 0, Z_TOP)),
}
for _s, _g in (("r", -1), ("l", 1)):
    BONES.update({
        f"shoulder_{_s}": ((0, _g * 6.0, Z_SHO + 1.0), (0, _g * Y_SHO, Z_SHO)),
        f"upperarm_{_s}": ((0, _g * Y_SHO, Z_SHO), (0, _g * Y_ELB, Z_SHO)),
        f"forearm_{_s}": ((0, _g * Y_ELB, Z_SHO), (0, _g * Y_WRI, Z_SHO)),
        f"hand_{_s}": ((0, _g * Y_WRI, Z_SHO), (0, _g * Y_HAND, Z_SHO)),
        f"x_gargoyle_wing_{_s}": ((2.0, _g * 3.0, 31.0), (-43.0, _g * 57.0, 26.0)),
        f"thigh_{_s}": ((0, _g * 3.0, Z_HIPJ), (0, _g * 5.5, Z_KNEE)),
        f"shin_{_s}": ((0, _g * 5.5, Z_KNEE), (0, _g * 7.5, Z_ANKLE)),
        f"foot_{_s}": ((0, _g * 7.5, Z_ANKLE), (6.0, _g * 7.5, Z_SOLE + 1.0)),
    })

PARTS = []
add = adder(PARTS)

# ---------------------------------------------------------------- head: rows 14-24 (row 14 cols 59-62, row 18
# cols 55-66, row 24 cols 56-65); beak forward to side col 0-3; horn S cols 60-61 rows 10-13; cream eyes rows 17-20
add("head", "head", loft("z", [
    (FB(24.5), rect(XF(8), XB(18), YL(57), YR(64), 1.5)),
    (FT(18), rect(XF(6), XB(19), YL(55), YR(66), 2.0)),
    (FT(15), rect(XF(9), XB(17), YL(57), YR(64), 1.5)),
    (FT(14), rect(XF(11), XB(15), YL(59), YR(62), 1.0)),
], T))
add("beak", "head", loft("x", [
    (XF(8), [(-3.0, FB(23)), (3.0, FB(23)), (3.0, FT(19)), (-3.0, FT(19))]),
    (XF(1), [(-0.6, FB(22)), (0.6, FB(22)), (0.6, FT(21)), (-0.6, FT(21))]),
], T))
add("horn", "head", prism("y", -1.0, 1.0, [(FT(15), XF(10)), (FT(15), XB(14)), (FT(10), XB(13))], S))
add("eye", "head", prism("x", XF(6) - 0.6, XF(6) + 0.5, [(YL(56), FT(17)), (YR(59), FT(18)), (YR(59), FB(20)),
                                                         (YL(56), FB(19))], S), both=True)

# ---------------------------------------------------------------- chest: ribbed (S ribs on T) rows 25-48
# row 33 cols 46-76, row 40 cols 48-74, row 45 cols 53-70, row 48 cols 55-67; side cols 7-21
add("chest", "chest", loft("z", [
    (FB(42), rect(XF(8), XB(20), YL(49), YR(73), 2.0)),
    (FT(33), rect(XF(7), XB(21), YL(46), YR(76), 2.0)),
    (FT(27), rect(XF(8), XB(20), YL(50), YR(72), 2.0)),
    (FT(25), rect(XF(9), XB(18), YL(56), YR(66), 1.5)),
], T))
for _k, _r in enumerate((35, 38, 41)):  # cream rib bands on the front
    add(f"rib{_k}", "chest", prism("x", XF(8) - 0.5, XF(7) + 0.5, [(YL(48 + _k), FT(_r)), (YL(56), FT(_r + 1.5)),
                                                                   (YL(56), FB(_r + 2)), (YL(48 + _k), FB(_r + 0.5))],
                                   S), both=True)
add("abdomen", "spine", loft("z", [
    (FB(48.5), rect(XF(10), XB(18), YL(55), YR(67), 1.5)),
    (FT(42), rect(XF(8), XB(20), YL(49), YR(73), 2.0)),
], T))

# ---------------------------------------------------------------- wings (x_gargoyle_wing): big swept panels
# front: root at the shoulder (col ~46 row 30), inner edge up-out to the claw (cols 23-35 rows 0-8), outer edge
# col 11 rows 12-25, lower edge back to row 31; side: x -4..-42, the panel hangs behind the body to row 56
_A = (2.0, -3.0, 31.0)       # root on the back (wingfit.py: corners fitted on all 20 views)
_B = (-18.0, -27.0, 49.8)    # inner top (claw)
_C = (-29.0, -37.0, 44.7)    # outer top
_D = (-43.0, -57.0, 26.0)    # tip, swept back and drooping (front view high, back view low)
_E = (-22.0, -22.0, 22.1)    # inner bottom behind the body
_W = [_A, _B, _C, _D, _E]
_B = _B
add("wing", "x_gargoyle_wing", slab(_W, 1.4, T), both=True)
_m = [tuple(np.asarray(p) * 0.82 + np.mean(_W, 0) * 0.18) for p in _W]
add("membrane", "x_gargoyle_wing", slab(_m, 2.2, P), both=True)
# owner close-up: the back view shows 4 cream/T rib spars on the red membrane, bat-finger style, fanning from the
# top (claw corner B, outer corner C) down to the trailing edge E-D. Ribs lie in the wing plane, proud of the
# membrane on both faces (slab 3.0 > 2.2), tapering from 1.6 to 0.9 wide.
_n = np.cross(np.subtract(_W[1], _W[0]), np.subtract(_W[3], _W[0]))
_n = _n / np.linalg.norm(_n)
for _k, (_p0, _t) in enumerate(((_m[1], 0.2), (_m[1], 0.45), (_m[1], 0.7), (_m[2], 0.9))):
    _p0 = np.asarray(_p0, float)
    _p1 = np.asarray(_m[4], float) * (1 - _t) + np.asarray(_m[3], float) * _t
    _q = np.cross(_n, _p1 - _p0)
    _q = _q / np.linalg.norm(_q)
    add(f"wrib{_k}", "x_gargoyle_wing", slab([_p0 - _q * 0.8, _p1 - _q * 0.45, _p1 + _q * 0.45, _p0 + _q * 0.8],
                                             3.0, T), both=True)
add("wing_claw", "x_gargoyle_wing", loft("x", [
    (_B[0] + 1.5, [(_B[1] + 1.5, _B[2] - 1.0), (_B[1] + 3.5, _B[2] - 1.0), (_B[1] + 3.5, _B[2] + 1.0),
                   (_B[1] + 1.5, _B[2] + 1.0)]),
    (_B[0] - 1.5, [(YL(23), FT(0)), (YL(23) + 0.6, FT(0)), (YL(23) + 0.6, FT(0) + 0.6), (YL(23), FT(0) + 0.6)]),
], S), both=True)

# ---------------------------------------------------------------- arms (right authored, mirrored)
# thin T rods rows 33-35 cols 10-46; two-prong S claws cols 0-9 rows 30-38
add("upperarm", "upperarm", loft("y", [(YR(46), rect(FB(35.5), FT(32.5), -2.0, 2.0, 0.5)),
                                       (-Y_ELB, rect(FB(35), FT(33), -1.6, 1.6, 0.5))], T), both=True)
add("forearm", "forearm", loft("y", [(-Y_ELB, rect(FB(35), FT(33), -1.6, 1.6, 0.5)),
                                     (YL(10), rect(FB(35), FT(33), -1.4, 1.4, 0.4))], T), both=True)
add("claw", "hand", prism("x", -1.2, 1.2, [(YL(10), FT(33)), (YL(10), FB(35)), (YL(5), FB(35.5)), (YL(1), FB(38)),
                                           (YL(0), FB(37)), (YL(4), FR(34)), (YL(0), FT(31)), (YL(1), FT(30)),
                                           (YL(5), FT(32.5))], S), both=True)

# ---------------------------------------------------------------- legs (right authored, mirrored)
# thigh rows 49-60 cols 56-60 -> 54-57; knee band S rows 61-62 cols 51-57; shin rows 63-76 cols 53-56 -> 51-54;
# side cols 13-21 (x 5..-3)
add("thigh", "thigh", loft("z", [(FB(60), rect(XF(14), XB(19), YL(54), YR(57), 0.8)),
                                 (FT(49), rect(XF(13), XB(20), YL(56), YR(60), 0.8))], T), both=True)
add("knee", "shin", loft("z", [(FB(62.5), rect(XF(13), XB(20), YL(52), YR(58), 0.8)),
                               (FT(60.5), rect(XF(13), XB(20), YL(51), YR(57), 0.8))], S), both=True)
add("shin", "shin", loft("z", [(FB(76.5), rect(XF(15), XB(19), YL(51), YR(54), 0.6)),
                               (FT(63), rect(XF(14), XB(19), YL(53), YR(56), 0.6))], T), both=True)
_yc = -7.5
for _k, (dy, dx, zb) in enumerate(((-6.0, 6.0, FB(86)), (0.0, 13.0, FB(88)), (5.0, 6.0, FB(86)), (0.0, -6.0, FB(82)))):
    add(f"toe{_k}", "foot", loft("x" if dx > 0 else "x", [
        (0.0, [(_yc - 1.4, FB(78)), (_yc + 1.4, FB(78)), (_yc + 1.4, FT(76.5)), (_yc - 1.4, FT(76.5))]),
        (dx, [(_yc + dy - 0.4, zb), (_yc + dy + 0.4, zb), (_yc + dy + 0.4, zb + 0.8), (_yc + dy - 0.4, zb + 0.8)]),
    ], S), both=True)

# ---------------------------------------------------------------- blueprint fit (per part group, parts_fit.py)
CARRIER = {"beak": "head", "horn": "head", "eye": "head", "rib0": "chest", "rib1": "chest", "rib2": "chest",
           "membrane": "wing", "wing_claw": "wing", **{f"wrib{k}": "wing" for k in range(4)}, "knee": "shin", "claw": "forearm"}
PARTS = apply_tune(PARTS, load_tune("gargoyle"), CARRIER)
