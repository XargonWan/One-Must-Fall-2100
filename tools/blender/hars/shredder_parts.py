"""Shredder (FIGHTR6) clean low-poly parts, measured on the MECHLAB turntable (anim 21) like blueprints.

Edit by hand. Units = MECHLAB px, hull frame (x front, y = HAR's left = image right in the front view, z up).
Front view f00 at frame (94, 2), side view f05 at frame (148, 2) (same rows), turntable axis column 155.85
(shredder_hull.npz).
Shredder: round head with a cream crest spike and swept-back cream fins, red eye patches; a big red inverted
triangle chest with blue flanks and blue up-out shoulder spikes; long straight arms (blue with a red stripe)
ending in cream claw hands; tapering abdomen, thick legs (blue with red stripes) and cream clawed feet.
Right-side parts are authored (y < 0, image left in the front view) and mirrored to the left.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sculpt_clean import P, S, T, adder, apply_tune, box, group_of, joint, load_tune, loft, prism, rect  # noqa: E402,F401

AX = 155.85
COS = math.cos(math.radians(15))


def YL(c):
    return c + 94 - AX


def YR(c):
    return c + 95 - AX


def FT(r):
    return (60 - (2 + r)) / COS


def FB(r):
    return FT(r + 1)


def FR(r):
    return FT(r + 0.5)


def XF(c):
    return AX - (148 + c)


def XB(c):
    return AX - (148 + c + 1)


Z_TOP = FT(0)
Z_CHIN = FR(13.0)
Z_NECK = FR(14.0)
Z_SHO = FR(20.0)
Z_WAIST = FR(34.0)
Z_HIPJ = FR(47.0)
Z_KNEE = FR(63.5)
Z_ANKLE = FR(77.0)
Z_SOLE = FB(81)
Y_SHO = 17.0
Y_ELB = 35.0
Y_WRI = 53.0
Y_HAND = 61.0
Y_LEG = 4.0

BONES = {
    "pelvis": ((0, 0, FR(50.0)), (0, 0, Z_HIPJ)),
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
        f"thigh_{_s}": ((0, _g * Y_LEG, Z_HIPJ), (0, _g * Y_LEG, Z_KNEE)),
        f"shin_{_s}": ((0, _g * Y_LEG, Z_KNEE), (0, _g * Y_LEG, Z_ANKLE)),
        f"foot_{_s}": ((0, _g * Y_LEG, Z_ANKLE), (4.0, _g * Y_LEG, Z_SOLE + 1.0)),
    })

PARTS = []
add = adder(PARTS)

# ---------------------------------------------------------------- head: rounded, front rows 3-13 (cols 52-70),
# side rows 3-13 cols 3-15; crest S cols 60-61 rows 0-7 (side cols 4-8); fins S swept back (side cols 12-20)
# owner close-up: round dome head (front rows 3-13 cols 51-70, widest rows 5-10), not fitted (the group fit shrank it)
add("head", "head", loft("z", [
    (FB(13), rect(XF(5), XB(14), YL(55), YR(66), 2.0)),
    (FB(11), rect(XF(3), XB(15), YL(52), YR(69), 3.0)),
    (FT(6), rect(XF(3), XB(15), YL(51), YR(70), 3.5)),
    (FT(4), rect(XF(4), XB(14), YL(53), YR(68), 3.0)),
    (FT(3), rect(XF(6), XB(12), YL(56), YR(65), 2.0)),
], T))
# crest S: ONE thin central blade (cols 60-61) running over the dome like a mohawk: a forward spike at the top
# front (side rows 0-6 cols 4-8), down the face to row 7, over the top and a big swept-back fin behind the head
# (side rows 3-12 to col 20, lower lobe to row 17 col 17)
_CZ = 2.0  # the head group is fitted 2 px down (head tune dz -2); the crest rides on it as a decal
# side view: three separate cream pieces on the centre line (cols 60-61): a front spike (rows 0-3, cols 4-8),
# a swept-back fin (rows 3-8, back to col 20) and a lower lobe curling down-back (rows 9-16, cols 15-18);
# front/back views show them as one 2-px stripe down the middle of the head
_cy = (YL(60) - 0.3, YR(61) + 0.3)
for _n, _poly in (("crest", ((FB(8), XF(3) + 0.5), (FT(3), XF(3) + 0.5), (FT(0), XF(5.5)), (FT(3), XF(8.5)),
                             (FB(8), XF(5)))),
                  ("crest_fin", ((FT(4.5), XB(10)), (FT(3), XB(13)), (FT(3.5), XB(20)), (FB(4.5), XB(20.5)),
                                 (FB(8), XB(13.5)), (FB(8), XB(10)))),
                  ("crest_lobe", ((FT(9), XB(12)), (FT(9), XB(15.5)), (FB(13), XB(18.5)), (FB(16), XB(18)),
                                  (FB(14), XB(16)), (FB(11), XB(12))))):
    add(_n, "head", prism("y", _cy[0], _cy[1], [(z + _CZ, x) for z, x in _poly], S))
add("eye", "head", prism("x", XF(3) - 0.7, XF(3) + 0.4, [(YL(53), FT(8)), (YR(56), FT(9)), (YR(56), FB(12)),
                                                         (YL(53), FB(11))], P), both=True)

# ---------------------------------------------------------------- chest: blue frame with the red triangle
# front rows 14-33: rows 17-24 cols 45-79, rows 25-33 cols 48-74; side cols 0-16
add("chest", "chest", loft("z", [
    (FB(33), rect(XF(2), XB(14), YL(49), YR(73), 1.5)),
    (FT(25), rect(XF(1), XB(15), YL(48), YR(75), 2.0)),
    (FB(23), rect(XF(0.5), XB(16), YL(45), YR(79), 2.0)),
    (FT(15), rect(XF(2), XB(15), YL(42), YR(82), 2.0)),
    (FT(13.5), rect(XF(5), XB(13), YL(52), YR(70), 1.5)),
], T))
add("chest_p", "chest", loft("z", [  # red triangle rows 15-31, cols 50-75 -> 58-66
    (FB(33.5), rect(XF(2) + 1.1, XF(2) - 1.5, YL(59.5), YR(63.5), 0.4)),  # HD: one big triangle to row 34
    (FT(25), rect(XF(1) + 1.1, XF(1) - 1.5, YL(53), YR(70), 0.5)),
    (FT(22), rect(XF(0.5) + 1.1, XF(0.5) - 1.5, YL(52), YR(71), 0.5)),
    (FT(15.5), rect(XF(1.5) + 1.1, XF(1.5) - 1.5, YL(49), YR(75), 0.5)),
], P))
# shoulder spikes T: rows 9-14 from the chest corner (cols 45-48, row 15) up-out to col 37-38 row 9
add("sho_spike", "chest", prism("x", -3.0, 3.0, [(YL(37), FT(9)), (YR(39), FT(9.5)), (YR(48), FB(15)), (YL(43), FB(15))],
                                T), both=True)

# ---------------------------------------------------------------- abdomen (spine) and pelvis
add("abdomen", "spine", loft("z", [
    (FB(46), rect(XF(4), XB(12), YL(54), YR(68), 1.5)),
    (FT(40), rect(XF(3), XB(13), YL(52), YR(70), 1.5)),
    (FT(34), rect(XF(2), XB(14), YL(49), YR(73), 1.5)),
], T))
add("abd_p", "spine", loft("z", [  # red V on the abdomen front rows 35-45
    (FB(45), rect(XF(4) + 0.5, XF(4) - 1.5, YL(60), YR(63), 0.4)),
    (FT(35), rect(XF(2) + 0.5, XF(2) - 1.5, YL(56), YR(67), 0.5)),
], P))
add("pelvis", "pelvis", box((XF(4), YL(54), FB(50)), (XB(13), YR(69), FT(46)), P, chamfer=1.2))

# ---------------------------------------------------------------- legs (right authored, mirrored): rows 47-76,
# thigh cols 54-61, shin cols 55-60; side cols 4-13; red stripe cols 57-59
add("thigh", "thigh", loft("z", [
    (FB(63), rect(XF(4.5), XB(12.5), YL(55), YR(61) - 0.4, 1.2)),
    (FT(47), rect(XF(4), XB(13), YL(54), YR(61) - 0.4, 1.2)),
], T), both=True)
add("thigh_p", "thigh", prism("x", XF(4.5) - 0.6, XF(4) + 0.5, [(YL(56), FT(47)), (YR(59), FT(47)), (YR(58), FB(62)),
                                                                (YL(57), FB(62))], P), both=True)
add("shin", "shin", loft("z", [
    (FB(76.5), rect(XF(5), XB(12), YL(55), YR(60), 1.0)),
    (FT(64), rect(XF(5), XB(12), YL(55), YR(61) - 0.4, 1.0)),
], T), both=True)
add("shin_p", "shin", prism("x", XF(5) - 0.6, XF(5) + 0.5, [(YL(56), FT(64)), (YR(59), FT(64)), (YR(58), FB(76)),
                                                            (YL(57), FB(76))], P), both=True)
add("knee", "shin", joint((0.0, -Y_LEG, Z_KNEE), 2.6, "y", P, hl=3.5), both=True)
_yc = -Y_LEG
add("foot", "foot", loft("z", [  # cream rows 77-81 cols 53-62, side cols 5-15
    (Z_SOLE, rect(XF(5), XB(15), _yc - 4.8, _yc + 4.0, 1.0)),
    (FT(77), rect(XF(6), XB(13), _yc - 3.5, _yc + 3.0, 1.0)),
], S), both=True)
for _k, _dy in enumerate((-3.0, 1.5)):  # toe claws rows 81-83
    add(f"toe{_k}", "foot", prism("y", _yc + _dy - 0.8, _yc + _dy + 0.8,
                                  [(Z_SOLE, XF(5)), (Z_SOLE, XF(8)), (FB(83), XF(6.5))], S), both=True)

# ---------------------------------------------------------------- arms (right authored, mirrored)
# arm rows 17-23 from the shoulder (col 45) to the wrist (col 9); red stripe rows 20-21; claws cols 0-8 rows 16-25
add("upperarm", "upperarm", loft("y", [
    (YR(45), rect(FB(23.5), FT(16.5), -3.5, 3.5, 0.8)),
    (-Y_ELB, rect(FB(23), FT(17), -3.2, 3.2, 0.8)),
], T), both=True)
add("forearm", "forearm", loft("y", [
    (-Y_ELB, rect(FB(23), FT(17), -3.2, 3.2, 0.8)),
    (YL(9), rect(FB(22.5), FT(17.5), -3.0, 3.0, 0.8)),
], T), both=True)
add("arm_stripe", "upperarm", box((-3.7, YL(25), FT(21)), (3.7, YR(45), FT(19.5)), P), both=True)
add("fore_stripe", "forearm", box((-3.4, YL(10), FT(21)), (3.4, YR(25), FT(19.5)), P), both=True)
add("hand", "hand", box((-2.8, YL(5), FB(23)), (2.8, YR(9), FT(17)), S, chamfer=0.7), both=True)
for _k, (r0, r1) in enumerate(((16, 17.5), (19.5, 21), (23.5, 25))):  # three claw prongs out to col 0
    add(f"claw{_k}", "hand", prism("x", -1.0, 1.0, [(YL(5), FT(r0) - 0.3), (YL(5), FB(r1) + 0.3), (YL(0), FR((r0 + r1) / 2))],
                                   S), both=True)

# ---------------------------------------------------------------- blueprint fit (per part group, parts_fit.py)
CARRIER = {'eye': 'head', 'crest': 'head', 'crest_fin': 'head', 'crest_lobe': 'head', 'chest_p': 'chest', 'abd_p': 'abdomen', 'thigh_p': 'thigh', 'shin_p': 'shin', 'arm_stripe': 'upperarm', 'fore_stripe': 'forearm', 'toe0': 'foot', 'toe1': 'foot', 'claw1': 'claw0'}
PARTS = apply_tune(PARTS, load_tune("shredder"), CARRIER)
