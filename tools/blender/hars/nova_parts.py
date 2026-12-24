"""Nova (FIGHTR10) clean low-poly parts, measured on the MECHLAB turntable (anim 25) like blueprints.

Edit by hand. Units = MECHLAB px, hull frame (x front, y = HAR's left = image right in the front view, z up).
Front view f00 at frame (86, 1), side view f05 at frame (140, 0) (front row = side row - 1), turntable axis column
155.20 (nova_hull.npz).
Nova: horned head with cream eyes and a red face, long red blade fins from the shoulders up-out (bones
x_nova_fin), heavy arms (blue, cream shoulder pads, red shoulder bands and red fists), a wide shoulder block,
cream/red chest V, an abdomen widening to the hips with a cream V, cream thighs with red knee stripes, blue shins
and big cream-and-blue boots.
Right-side parts are authored (y < 0, image left in the front view) and mirrored to the left.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sculpt_clean import P, S, T, adder, apply_tune, box, group_of, joint, load_tune, loft, prism, rect  # noqa: E402,F401

AX = 155.20
COS = math.cos(math.radians(15))


def YL(c):
    return c + 86 - AX


def YR(c):
    return c + 87 - AX


def FT(r):
    return (60 - (1 + r)) / COS


def FB(r):
    return FT(r + 1)


def FR(r):
    return FT(r + 0.5)


def XF(c):
    return AX - (140 + c)


def XB(c):
    return AX - (140 + c + 1)


Z_TOP = FT(1)
Z_CHIN = FR(12.0)
Z_NECK = FR(13.0)
Z_SHO = FR(18.0)
Z_WAIST = FR(40.0)
Z_HIPJ = FR(51.0)
Z_KNEE = FR(61.0)
Z_ANKLE = FR(72.0)
Z_SOLE = FB(89)
Y_SHO = 24.0
Y_ELB = 46.0
Y_WRI = 61.0
Y_HAND = 69.0
Y_LEG = 6.5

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
        f"x_nova_fin_{_s}": ((1.0, _g * 14.0, FR(12.0)), (6.0, _g * 44.0, FR(4.0))),
        f"thigh_{_s}": ((0, _g * Y_LEG, Z_HIPJ), (0, _g * Y_LEG, Z_KNEE)),
        f"shin_{_s}": ((0, _g * Y_LEG, Z_KNEE), (0, _g * Y_LEG, Z_ANKLE)),
        f"foot_{_s}": ((0, _g * Y_LEG, Z_ANKLE), (5.0, _g * Y_LEG, Z_SOLE + 1.0)),
    })

PARTS = []
add = adder(PARTS)

# ---------------------------------------------------------------- head: rows 2-12 cols 59-79 (horns at rows 0-4
# cols 56-62 / 79-84), cream eyes rows 4-8, red face/jaw rows 6-11; side rows 4-22 -> front 3-21? head cols 5-21
add("head", "head", loft("z", [
    (FB(12), rect(XF(6), XB(19), YL(63), YR(76), 1.5)),
    (FT(7), rect(XF(5), XB(20), YL(60), YR(78), 2.0)),
    (FT(3), rect(XF(7), XB(18), YL(64), YR(75), 1.5)),
    (FT(2), rect(XF(9), XB(16), YL(66), YR(72), 1.0)),
], T))
add("horn", "head", prism("x", XF(10), XB(14), [(YL(56), FT(0)), (YR(57), FT(0)), (YR(62), FT(5)), (YR(62), FB(7)),
                                                (YL(60), FB(6))], T), both=True)
add("eye", "head", prism("x", XF(5) - 0.6, XF(5) + 0.5, [(YL(64), FT(4)), (YR(67), FT(5)), (YR(68), FB(8)),
                                                         (YL(66), FB(8))], S), both=True)
add("face", "head", prism("x", XF(5) - 0.6, XF(5) + 0.6, [(YL(65), FT(9)), (YR(73), FT(9)), (YR(71), FB(11)),
                                                          (YL(67), FB(11))], P))

# ---------------------------------------------------------------- fins (x_nova_fin): red blades rows 3-12 from the
# shoulder (cols 52-58 rows 11-12) up-out to the tip (cols 24-27 rows 3-6); tip leans forward (side cols 4-16)
add("fin", "x_nova_fin", loft("y", [
    (YR(58), rect(FB(12.5), FT(10.5), -0.8, 0.8, 0.3)),
    (YL(40), rect(FB(9.5), FT(7.5), 1.8, 3.2, 0.3)),
    (YL(24), rect(FB(5.5), FT(3.5), 5.8, 6.6, 0.2)),
    (YL(22), rect(FB(4.0), FT(3.5), 6.2, 6.4, 0.1)),
], P), both=True)

# ---------------------------------------------------------------- torso: shoulder block rows 13-23 cols 43-92,
# chest V rows 24-31 (cream sides, red centre), abdomen rows 31-50 widening to cols 49-90 at row 40, cream V
add("chest", "chest", loft("z", [
    (FB(31), rect(XF(5), XB(19), YL(56), YR(82), 2.0)),
    (FT(24), rect(XF(6), XB(19), YL(54), YR(85), 2.0)),
    (FB(23), rect(XF(5), XB(20), YL(51), YR(86), 2.0)),
    (FT(14), rect(XF(5), XB(20), YL(43), YR(92), 2.0)),
    (FT(12.5), rect(XF(7), XB(18), YL(56), YR(81), 1.5)),
], T))
add("chest_v", "chest", loft("z", [
    (FB(31), rect(XF(5) + 0.6, XF(5) - 1.5, YL(66), YR(72), 0.5)),
    (FT(24), rect(XF(6) + 0.6, XF(6) - 1.5, YL(58), YR(81), 0.5)),
], S))
add("chest_p", "chest", prism("x", XF(6) - 0.4, XF(5) + 1.2, [(YL(64), FT(24)), (YR(74), FT(24)), (YR(70), FB(30)),
                                                              (YL(68), FB(30))], P))
add("abdomen", "spine", loft("z", [
    (FB(50), rect(XF(5), XB(19), YL(56), YR(81), 2.0)),
    (FT(40), rect(XF(4), XB(20), YL(49), YR(90), 2.0)),
    (FT(32), rect(XF(4.5), XB(19), YL(55), YR(83), 2.0)),
], T))
add("abd_v", "spine", loft("z", [
    (FB(50), rect(XF(5) + 0.6, XF(5) - 1.5, YL(61), YR(78), 0.5)),
    (FT(43), rect(XF(4) + 0.6, XF(4) - 1.5, YL(61), YR(78), 0.5)),
    (FT(39), rect(XF(4) + 0.6, XF(4) - 1.5, YL(64), YR(75), 0.5)),
], S))
add("abd_p", "spine", prism("x", XF(4) - 0.2, XF(4) + 1.3, [(YL(65), FT(32)), (YR(74), FT(32)), (YR(72), FB(42)),
                                                            (YL(67), FB(42))], P))

# ---------------------------------------------------------------- legs (right authored, mirrored)
# thighs S rows 51-59 cols 59-66, red knee stripe cols 62-64 rows 58-63, shins T rows 60-71 cols 60-67,
# boots rows 72-89 cols 58-69 (S upper, T sole); side legs cols 9-16, boots cols 2-22
add("thigh", "thigh", loft("z", [(FB(59), rect(XF(9), XB(15), YL(60), YR(66), 1.0)),
                                 (FT(51), rect(XF(9), XB(16), YL(59), YR(66), 1.0))], S), both=True)
add("knee", "shin", prism("x", XF(10) - 0.5, XF(9) + 0.6, [(YL(62), FT(58)), (YR(64), FT(58)), (YR(64), FB(63)),
                                                           (YL(63), FB(63))], P), both=True)
add("shin", "shin", loft("z", [(FB(71), rect(XF(10), XB(17), YL(60), YR(67), 1.0)),
                               (FT(60), rect(XF(10), XB(16), YL(60), YR(66), 1.0))], T), both=True)
add("boot", "foot", loft("z", [
    (FB(80), rect(XF(3), XB(21), YL(58), YR(69), 1.5)),
    (FT(76), rect(XF(6), XB(20), YL(58), YR(68), 1.5)),
    (FT(72), rect(XF(9), XB(19), YL(60), YR(67), 1.0)),
], S), both=True)
add("sole", "foot", loft("z", [
    (Z_SOLE, rect(XF(1), XB(21), YL(59), YR(69), 1.5)),
    (FT(81), rect(XF(2), XB(22), YL(58), YR(69), 1.5)),
], T), both=True)

# ---------------------------------------------------------------- arms (right authored, mirrored)
# shoulder pad S cols 37-49 rows 15-20; red band cols 33-37; arm T rows 13-23 cols 8-33; red fist cols 0-8 rows 15-22
add("sho_pad", "upperarm", loft("y", [(YR(49), rect(FB(20.5), FT(14.5), -6.0, 6.0, 1.5)),
                                      (YL(37), rect(FB(21), FT(14.5), -6.5, 6.5, 1.5))], S), both=True)
add("sho_band", "upperarm", loft("y", [(YR(37), rect(FB(22), FT(14), -6.0, 6.0, 1.5)),
                                       (YL(33), rect(FB(22), FT(14), -6.0, 6.0, 1.5))], P), both=True)
add("upperarm", "upperarm", loft("y", [(YL(33), rect(FB(23), FT(13.5), -5.5, 5.5, 1.5)),
                                       (-Y_ELB, rect(FB(23), FT(14), -5.0, 5.0, 1.5))], T), both=True)
add("forearm", "forearm", loft("y", [(-Y_ELB, rect(FB(23), FT(14), -5.0, 5.0, 1.5)),
                                     (YL(9), rect(FB(22.5), FT(14), -4.5, 4.5, 1.5))], T), both=True)
add("fist", "hand", loft("y", [(YL(9), rect(FB(22), FT(15), -4.0, 4.0, 1.2)),
                               (YL(0), rect(FB(21), FT(16), -3.5, 3.5, 1.2))], P), both=True)

# ---------------------------------------------------------------- blueprint fit (per part group, parts_fit.py)
CARRIER = {"eye": "head", "face": "head", "horn": "head", "chest_v": "chest", "chest_p": "chest",
           "abd_v": "abdomen", "abd_p": "abdomen", "knee": "shin"}
PARTS = apply_tune(PARTS, load_tune("nova"), CARRIER)
