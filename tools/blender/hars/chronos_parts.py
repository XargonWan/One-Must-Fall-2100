"""Chronos (FIGHTR9) clean low-poly parts, measured on the MECHLAB turntable (anim 24) like blueprints.

Edit by hand. Units = MECHLAB px, hull frame (x front, y = HAR's left = image right in the front view, z up).
Front view f00 at frame (96, 6), side view f05 at frame (149, 6) (same rows), turntable axis column 155.24
(chronos_hull.npz).
Chronos is a slim, boxy robot: flat-topped head block with cream eyes, a long straight segmented arm bar (blue
segments with red joint bands), an inverted-trapezoid torso with a cream chest triangle, a red belt, straight
legs with red knee and ankle bands, flat feet. Very thin in depth (side view 13 px).
Right-side parts are authored (y < 0, image left in the front view) and mirrored to the left.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sculpt_clean import P, S, T, adder, apply_tune, box, group_of, joint, load_tune, loft, prism, rect  # noqa: E402,F401

AX = 155.24
COS = math.cos(math.radians(15))


def YL(c):
    return c + 96 - AX


def YR(c):
    return c + 97 - AX


def FT(r):
    return (60 - (6 + r)) / COS


def FB(r):
    return FT(r + 1)


def FR(r):
    return FT(r + 0.5)


def XF(c):
    return AX - (149 + c)


def XB(c):
    return AX - (149 + c + 1)


Z_TOP = FT(0)
Z_CHIN = FR(9.0)
Z_NECK = FR(11.0)
Z_SHO = FR(16.0)
Z_WAIST = FR(40.0)
Z_HIPJ = FR(50.0)
Z_KNEE = FR(60.0)
Z_ANKLE = FR(75.5)
Z_SOLE = FB(80)
Y_SHO = 15.0
Y_ELB = 35.5
Y_WRI = 56.0
Y_HAND = 59.0
Y_LEG = 4.5

BONES = {
    "pelvis": ((0, 0, FR(53.0)), (0, 0, Z_HIPJ)),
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

# ---------------------------------------------------------------- head: rows 0-10, flat top (rows 1-3 cols 51-66),
# narrowing to the chin (rows 8-9 cols 54-63); cream eyes rows 4-6 cols 54-56 / 61-63; side cols 2-11
add("head", "head", loft("z", [
    (FB(10), rect(XF(4), XB(10), YL(53), YR(64), 1.0)),
    (FT(7), rect(XF(3), XB(11), YL(53), YR(64), 1.2)),
    (FT(4), rect(XF(2), XB(11), YL(52), YR(65), 1.2)),
    (FT(1), rect(XF(2), XB(11), YL(51), YR(66), 1.2)),
    (FT(0), rect(XF(3), XB(9), YL(55), YR(61), 0.8)),
], T))
add("eye", "head", prism("x", XF(2) - 0.6, XF(2) + 0.5, [(YL(54), FT(4)), (YR(56), FT(4)), (YR(56), FB(5)),
                                                         (YL(55), FB(6))], S), both=True)

# ---------------------------------------------------------------- torso: rows 11-31 (row 11 cols 50-68, rows 13-19
# cols 43-75, row 22 cols 45-72, row 26 cols 48-70, row 31 cols 52-66); cream chest triangle rows 18-31
# owner close-up: the torso is an open FRAME, not a solid block: a shoulder bar (rows 12-19 cols 43-75), two
# struts running from the bar's outer ends (row 20 cols 44-51) down-in to the abdomen (row 31 cols 52-57), and a
# faceted grey crystal (S) hanging inside as an inverted pyramid (row 19 cols 52-64 -> point at row 31 col 59),
# with see-through gaps between crystal and struts (visible from the front AND the back)
add("bar", "chest", loft("z", [
    (FB(18.5), rect(XF(2), XB(11), YL(43), YR(75), 1.5)),
    (FT(14), rect(XF(2), XB(11), YL(43), YR(75), 1.5)),
    (FT(12.5), rect(XF(2.5), XB(10.5), YL(49), YR(69), 1.2)),
    (FT(11), rect(XF(3), XB(10), YL(50), YR(68), 1.0)),
], T))
add("strut", "chest", loft("z", [
    (FB(32), rect(XF(3), XB(10), YL(53), YR(57), 0.8)),
    (FT(18), rect(XF(2.5), XB(10.5), YL(45), YR(49), 0.8)),
], T), both=True)
_xc = (XF(2) + XB(11)) / 2
add("crystal", "chest", loft("z", [
    (FB(31), [(_xc + 0.4, 0.0), (_xc, 0.4), (_xc - 0.4, 0.0), (_xc, -0.4)]),
    (FT(24), [(_xc + 3.0, 0.0), (_xc, YR(63)), (_xc - 3.0, 0.0), (_xc, YL(55))]),
    (FT(19.5), [(_xc + 3.5, 0.0), (_xc, YR(65)), (_xc - 3.5, 0.0), (_xc, YL(52))]),
    (FT(18.5), [(_xc + 2.0, 0.0), (_xc, YR(63)), (_xc - 2.0, 0.0), (_xc, YL(54))]),
], S))
# abdomen rows 32-40 cols 48-70, belt P rows 41-45, pelvis rows 46-50 cols 50-68; side cols 1-11
add("abdomen", "spine", loft("z", [
    (FB(40), rect(XF(1), XB(10), YL(49), YR(69), 1.0)),
    (FT(32), rect(XF(0.5), XB(10.5), YL(48), YR(70), 1.0)),
], T))
add("belt", "spine", box((XF(1) + 0.3, YL(49), FB(45)), (XB(11) - 0.3, YR(68), FT(41)), P, chamfer=0.8))
add("pelvis", "pelvis", box((XF(2), YL(50), FB(50.5)), (XB(10), YR(68), FT(46)), T, chamfer=0.8))

# ---------------------------------------------------------------- legs (right authored, mirrored)
# thigh rows 51-57 cols 51-58 (gap col 59), knee band P rows 58-62, shin rows 63-74 cols 52-58, ankle P rows 75-76,
# foot rows 76-80 cols 50-60; side legs cols 2-10, feet cols 1-11
add("thigh", "thigh", box((XF(2), YL(51), FB(57.5)), (XB(10), YR(58) - 0.3, FT(51)), T, chamfer=0.8), both=True)
add("knee", "shin", box((XF(2) + 0.3, YL(51) - 0.3, FB(62)), (XB(11) - 0.3, YR(59) - 0.3, FT(58)), P, chamfer=0.8),
    both=True)
add("shin", "shin", loft("z", [(FB(75), rect(XF(4), XB(9), YL(53), YR(58) - 0.3, 0.8)),
                               (FT(63), rect(XF(3), XB(10), YL(52), YR(58) - 0.3, 0.8))], T), both=True)
add("ankle", "foot", box((XF(3), YL(53), FB(76)), (XB(10), YR(58) - 0.3, FT(75)), P, chamfer=0.5), both=True)
add("foot", "foot", loft("z", [(Z_SOLE, rect(XF(1), XB(11), YL(53), YR(59) - 0.4, 1.0)),
                               (FT(77), rect(XF(1), XB(11), YL(50), YR(59) - 0.4, 1.0)),
                               (FT(76), rect(XF(2), XB(10), YL(51), YR(59) - 0.4, 1.0))], T), both=True)

# ---------------------------------------------------------------- arms: one straight bar rows 13-19 out to col 0,
# red joint bands at cols 43-48 (shoulder), 22-27 (elbow), 0-5 (hand); side ~x 3..-5
_az0, _az1 = FB(19), FT(13)
add("upperarm", "upperarm", loft("y", [(YR(43), rect(_az0, _az1, XB(10), XF(2), 0.8)),
                                       (YL(27), rect(_az0, _az1, XB(10), XF(2), 0.8))], T), both=True)
add("sho_band", "upperarm", loft("y", [(YR(48), rect(_az0 - 0.3, _az1 + 0.3, XB(10) - 0.3, XF(2) + 0.3, 0.8)),
                                       (YL(43), rect(_az0 - 0.3, _az1 + 0.3, XB(10) - 0.3, XF(2) + 0.3, 0.8))], P),
    both=True)
add("elbow", "forearm", loft("y", [(YR(27), rect(_az0 - 0.3, _az1 + 0.3, XB(10) - 0.3, XF(2) + 0.3, 0.8)),
                                   (YL(22), rect(_az0 - 0.3, _az1 + 0.3, XB(10) - 0.3, XF(2) + 0.3, 0.8))], P),
    both=True)
add("forearm", "forearm", loft("y", [(YL(22), rect(_az0, _az1, XB(10), XF(2), 0.8)),
                                     (YL(6), rect(_az0, _az1, XB(10), XF(2), 0.8))], T), both=True)
add("hand", "hand", loft("y", [(YL(6), rect(_az0 - 0.3, _az1 + 0.3, XB(10) - 0.3, XF(2) + 0.3, 0.8)),
                               (YL(0), rect(_az0 + 0.5, _az1 - 0.5, XB(9), XF(3), 0.8))], P), both=True)

# ---------------------------------------------------------------- blueprint fit (per part group, parts_fit.py)
CARRIER = {"eye": "head", "belt": "abdomen", "knee": "shin", "ankle": "shin",
           "sho_band": "upperarm", "elbow": "forearm", "hand": "forearm"}
PARTS = apply_tune(PARTS, load_tune("chronos"), CARRIER)
