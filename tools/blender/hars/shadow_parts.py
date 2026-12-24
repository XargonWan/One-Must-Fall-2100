"""Shadow (FIGHTR1) clean low-poly parts, measured on the MECHLAB turntable (anim 16) like blueprints.

Edit by hand. Units = MECHLAB px, hull frame (x front, y = HAR's left = image right in the front view, z up).
Front view f00 at frame (89, 5), side view f05 at frame (143, 3), turntable axis column 155.91 (shadow_hull.npz).
Edges: YL(c)/YR(c) = left/right edge of front column c, FT(r)/FB(r) = top/bottom edge of front row r,
XF(c)/XB(c) = front/back edge of side column c (front = image left).
Paint follows the sprite: blue armour T, cream studs/spikes/elbow blades/foot claws S,
red upper-arm bands, chest 'smile', thigh/shin stripes P.
Right-side parts are authored (y < 0, image left in the front view) and mirrored to the left.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sculpt_clean import P, S, T, adder, apply_tune, box, group_of, joint, load_tune, loft, mirror, prism, rect  # noqa: E402,F401

AX = 155.91
COS = math.cos(math.radians(15))


def YL(c):
    return c + 89 - AX


def YR(c):
    return c + 90 - AX


def FT(r):  # top edge of front row r (frame y 5)
    return (60 - (5 + r)) / COS


def FB(r):
    return FT(r + 1)


def FR(r):  # row centre
    return FT(r + 0.5)


def XF(c):  # side view (frame x 143): front edge of column c; the 1-px cream studs stick out, so the
    return AX - (143 + c) - 0.6  # armour surface sits ~0.6 px inside the outline on both sides


def XB(c):
    return AX - (143 + c + 1) + 0.6


Z_TOP = FT(0)
Z_CHIN = FR(9.5)
Z_NECK = FR(12.5)
Z_SHO = FR(17.5)        # arm axis (arm rows 14-20)
Z_WAIST = FR(39.0)
Z_HIPJ = FR(51.0)
Z_KNEE = FR(63.5)
Z_ANKLE = FR(77.0)
Z_SOLE = FB(81)
Y_SHO = 18.0
Y_ELB = 41.0            # front col ~25
Y_WRI = 54.5            # col 12
Y_HAND = 60.0
Y_LEG = 3.8             # leg centres cols 62.5 / 71.5

BONES = {
    "pelvis": ((0, 0, FR(55.0)), (0, 0, Z_HIPJ)),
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
        f"foot_{_s}": ((0, _g * Y_LEG, Z_ANKLE), (6.0, _g * Y_LEG, Z_SOLE + 1.0)),
    })

PARTS = []
add = adder(PARTS)


# ---------------------------------------------------------------- head: egg, front rows 0-8 (cols 60-73),
# side rows 0-12 (cols 5-19, widest low: the head leans back over the neck)
add("head", "head", loft("z", [
    (FB(10), rect(XF(8), XB(16), -3.0, 3.0, 1.0)),
    (FB(8), rect(XF(5), XB(18), YL(62), YR(71), 1.8)),
    (FT(5), rect(XF(6), XB(18), YL(60), YR(73), 2.2)),
    (FT(2), rect(XF(7), XB(16), YL(61), YR(72), 2.0)),
    (FT(0.8), rect(XF(8.2), XB(14.8), YL(62), YR(71), 1.8)),  # HD: round dome, not a flat lid
    (Z_TOP, rect(XF(10), XB(13), YL(63.5), YR(69.5), 1.0)),
], T))
# neck rows 9-12 cols 65-70
add("neck", "neck", box((XF(9), YL(65), FB(13)), (XB(16), YR(70), FB(8)), T, chamfer=0.8))

# ---------------------------------------------------------------- torso: wide shoulder yoke tapering to the waist
# front: rows 12-20 cols 43-89 (yoke), row 22 cols 52-81, row 26 cols 52-81, row 38 cols 57-76
# side: rows 13-21 cols 4-20, row 26 cols 4-20, row 38 cols 6-17 (studs stick out 1 px)
add("chest", "chest", loft("z", [
    (FB(38.5), rect(XF(6.5), XB(17), YL(57), YR(76), 1.5)),
    (FT(26), rect(XF(5), XB(19), YL(52), YR(81), 2.0)),
    (FB(21), rect(XF(5), XB(19), YL(51), YR(82), 2.0)),
    (FB(20), rect(XF(5), XB(19), YL(44), YR(88), 2.0)),
    (FT(13.5), rect(XF(6), XB(18), YL(43), YR(89), 2.0)),
    (FT(12), rect(XF(8), XB(16), YL(45), YR(87), 1.5)),
], T))
# red 'smile' on the chest front (P): rows 29-38 cols 57-76, open at the top centre (cream studs rows 32-35)
_U = [(YL(59), FT(29)), (YL(61), FT(29)), (YL(63), FT(33)), (-1.0, FT(35.5)), (1.0, FT(35.5)), (YR(70), FT(33)),
      (YR(72), FT(29)), (YR(74), FT(29)), (YR(73), FT(36)), (YR(69), FB(38)), (YL(64), FB(38)), (YL(60), FT(36))]
add("smile", "chest", prism("x", XF(6.5) - 0.6, XF(5) + 0.4, _U, P))
# shoulder spikes S: rows 9-11 at cols 44-50 / 83-89, pointing up
add("sho_spike", "chest", prism("x", -1.5, 1.5, [(YL(44), FB(11.5)), (YR(50), FB(11.5)), (YL(47) + 0.5, FT(9))], S),
    both=True)
# owner close-up: bolts/rivets = small protruding cream crosses, positions read from the S clusters of the MECHLAB
# front (f00) and back (f10, frame (90, 4): y mirrored, front row = back row - 1) views
FRONT_STUDS = [(8.7, 63.0), (8.7, 70.0), (14.2, 48.2), (14.2, 84.8), (19.0, 52.5), (19.0, 80.5), (24.0, 57.5),
               (24.0, 75.5), (27.6, 53.5), (27.8, 79.3), (28.6, 62.0), (28.6, 71.0), (33.3, 55.7), (33.3, 77.3)]
BACK_STUDS = [(15.0, 47.5), (15.0, 83.5), (19.8, 51.8), (19.8, 79.2), (24.3, 56.4), (24.3, 74.6), (29.0, 61.5),
              (29.0, 69.5), (30.0, 53.5), (30.0, 78.2), (33.8, 55.0), (33.6, 65.7), (33.5, 76.5), (44.3, 54.7),
              (44.3, 77.3)]


def _xf(r):  # chest front surface (authored) at front row r
    return XF(5) if r <= 26 else XF(5) + (XF(6.5) - XF(5)) * min(1.0, (r - 26) / 12.5)


def _cross(y, z, h=1.7, w=0.6):
    return [(y - w, z + h), (y + w, z + h), (y + w, z + w), (y + h, z + w), (y + h, z - w), (y + w, z - w),
            (y + w, z - h), (y - w, z - h), (y - w, z - w), (y - h, z - w), (y - h, z + w), (y - w, z + w)]


for _k, (_r, _c) in enumerate(FRONT_STUDS):
    if _r < 10:  # neck bolts
        add(f"rivetf{_k}", "neck", prism("x", XF(9) - 0.5, XF(9) + 0.7, _cross(_c + 89.5 - AX, FR(_r), 1.0, 0.4), S))
        continue
    _x = _xf(_r)
    add(f"rivetf{_k}", "chest", prism("x", _x - 0.5, _x + 1.3, _cross(_c + 89.5 - AX, FR(_r)), S))
for _k, (_r, _c) in enumerate(BACK_STUDS):
    _rf = _r - 1
    _x = XB(18) if _rf <= 26 else XB(18) + (XB(17) - XB(18)) * min(1.0, (_rf - 26) / 12.5)
    _bone = "chest" if _rf < 39 else "spine"
    add(f"rivetb{_k}", _bone, prism("x", _x - 1.3, _x + 0.5, _cross(-(_c + 90.5 - AX), FR(_rf)), S))
# studs along the torso outline (front view cols 52-57 / 76-81, rows 21-44): small cream blocks on the flanks
for _k, _r in enumerate(range(21, 45, 3)):
    _yh = 14.5 if _r <= 26 else (14.5 - 4.5 * (_r - 26) / 12.5 if _r <= 38 else 11.5)
    add(f"edge{_k}", "chest" if _r < 39 else "spine", box((-1.0, -_yh - 0.9, FR(_r) - 0.7), (1.0, -_yh + 1.0, FR(_r) + 0.7), S),
        both=True)

# ---------------------------------------------------------------- belt (S) rows 39-44, pelvis (T) rows 45-52
add("belt", "spine", loft("z", [
    (FB(41), rect(XF(4), XB(20), YL(56), YR(77), 1.2)),
    (FT(39.5), rect(XF(5), XB(18), YL(57), YR(76), 1.2)),
], S))
add("hipband", "spine", loft("z", [  # rows 42-44 T with cream ends
    (FB(44.5), rect(XF(4.5), XB(19.5), YL(55), YR(78), 1.2)),
    (FB(41), rect(XF(4.5), XB(19.5), YL(56), YR(77), 1.2)),
], T))
add("pelvis", "pelvis", loft("z", [
    (FB(52.5), rect(XF(6), XB(16), YL(59), YR(75), 1.5)),
    (FB(49), rect(XF(4.5), XB(19), YL(57), YR(77), 1.5)),
    (FT(45), rect(XF(4.5), XB(19), YL(56), YR(77), 1.2)),
], T))

# ---------------------------------------------------------------- legs (right authored, mirrored)
# thigh rows 53-64 cols 59-66 (gap col 67), side cols 6-17; P stripe cols 62-64 rows 53-61
_y0, _y1 = YL(59) + 0.3, 0.35
add("thigh", "thigh", loft("z", [
    (FB(63.5), rect(XF(7), XB(16), _y0 + 0.3, _y1, 1.0)),
    (FT(53), rect(XF(6), XB(17), _y0, _y1, 1.0)),
], T), both=True)
add("thigh_stripe", "thigh", prism("x", XF(7) - 0.6, XF(6) + 0.4,
                                   [(YL(62), FT(53)), (YR(64), FT(53)), (YR(64), FB(61)), (YL(62), FB(61))], P),
    both=True)
# back of the thighs is red (P) in the 180-deg view: a P shell over the rear half
add("thigh_back", "thigh", loft("z", [
    (FB(63.0), rect(-0.5, XB(16) - 0.3, _y0 + 0.1, _y1, 0.8)),
    (FT(53.5), rect(-0.5, XB(17) - 0.3, _y0 - 0.2, _y1, 0.8)),
], P), both=True)
add("knee", "shin", joint((0.5, -Y_LEG, Z_KNEE), 2.6, "y", T, hl=3.0), both=True)
# shin rows 65-74 cols 60-65: P with a T front strip (cols 62-63); side cols 8-15 (P behind)
add("shin", "shin", loft("z", [
    (FB(76), rect(XF(8), XB(15), YL(60), YR(65), 1.0)),
    (FT(65), rect(XF(7), XB(16), YL(59.5), YR(65.5), 1.0)),
], P), both=True)
add("shin_strip", "shin", prism("x", XF(8) - 0.6, XF(7) + 0.4,
                                [(YL(62), FT(65)), (YR(63), FT(65)), (YR(63), FB(74)), (YL(62), FB(74))], T),
    both=True)
# HD detail: the greave is a stack of gold (P) ribs, 3 bands proud of the shin
for _k, _r in enumerate((67.0, 70.0, 73.0)):
    add(f"shin_rib{_k}", "shin", loft("z", [
        (FB(_r + 0.6), rect(XF(7.5) + 0.5, XB(15.5) - 0.5, YL(59.5) - 0.5, YR(65.5) + 0.5, 0.8)),
        (FT(_r - 0.6), rect(XF(7.5) + 0.5, XB(15.5) - 0.5, YL(59.5) - 0.5, YR(65.5) + 0.5, 0.8)),
    ], P), both=True)
# ankle block T rows 75-79, side cols 8-15
add("ankle", "foot", box((XF(8), YL(59), FB(79)), (XB(15), YR(66), FT(75)), T, chamfer=1.0), both=True)
# foot claws S: side rows 78-83 (= front rows 76-81: the side frame sits 2 rows higher) reach forward to col 0
# and back to col 18; the front view shows them lower (rows 80-85) through the downward perspective
_yc = -Y_LEG
for _k, (_dy, _zt, _zb) in enumerate(((-1.6, FT(76), FB(78)), (1.4, FT(77.5), FB(80.5)))):
    add(f"claw{_k}", "foot", prism("y", _yc + _dy - 0.8, _yc + _dy + 0.8,
                                    [(_zt, XB(9)), (_zb, XB(9)), (_zb - 0.8, XF(0))], S), both=True)
add("heel", "foot", prism("y", _yc - 0.8, _yc + 0.8, [(FT(77), XF(12)), (FB(79), XF(12)), (FB(81.5), XB(18))], S),
    both=True)

# ---------------------------------------------------------------- arms (right authored, mirrored)
# upper arm rows 14-20 cols 26-46: T top, red band rows 17-20 (cols 28-45)
_ad = 3.2  # arm depth half-width (not visible in front view; 54-deg view)
add("upperarm", "upperarm", box((-_ad, YL(26), FR(17.0)), (_ad, -16.0, FT(14.5)), T, chamfer=0.8), both=True)
add("arm_band", "upperarm", box((-_ad - 0.2, YL(28), FB(20.5)), (_ad + 0.2, -16.0, FR(17.0)), P, chamfer=0.8),
    both=True)
add("elbow", "forearm", joint((0, -Y_ELB, Z_SHO), 2.6, "y", T, hl=1.5), both=True)
# forearm rows 15-20 cols 12-25
add("forearm", "forearm", loft("y", [
    (YR(25), rect(FB(20), FT(15), -2.8, 2.8, 0.8)),
    (YL(12), rect(FB(19.5), FT(15.5), -2.4, 2.4, 0.8)),
], T), both=True)
# elbow blades S: '<' from col ~20 (row 15 / 21) to the tips at cols 30-31 (rows 10 / 25), ~3 px wide
add("blade_up", "forearm", prism("x", -0.8, 0.8, [(YL(20), FB(15)), (YR(23), FB(15)), (YR(31), FT(10)),
                                                  (YR(30), FT(10))], S), both=True)
add("blade_dn", "forearm", prism("x", -0.8, 0.8, [(YL(22), FT(21)), (YR(25), FT(21)), (YR(31), FB(25)),
                                                  (YR(30), FB(25))], S), both=True)
# hand block cols 7-12 rows 15-20 and three claw prongs (T): up-out rows 12-15, mid to col 4, down-out rows 21-24
add("hand", "hand", box((-2.6, YL(7), FB(19.5)), (2.6, YR(12), FT(15.5)), T, chamfer=0.7), both=True)
add("prong_up", "hand", prism("x", -0.8, 0.8, [(YL(6), FT(16)), (YR(8), FT(16)), (YL(0), FT(12)), (YL(0) - 0.3, FT(12.5))],
                              T), both=True)
add("prong_mid", "hand", prism("x", -0.8, 0.8, [(YL(7), FT(17)), (YL(7), FB(18)), (YL(3), FR(17.5))], T), both=True)
add("prong_dn", "hand", prism("x", -0.8, 0.8, [(YL(6), FB(19)), (YR(8), FB(19)), (YL(1), FB(24)), (YL(0.5), FB(23.5))],
                              T), both=True)

# ---------------------------------------------------------------- blueprint fit (per part group, parts_fit.py)
CARRIER = {'shin_rib0': 'shin', 'shin_rib1': 'shin', 'shin_rib2': 'shin', 'smile': 'chest', 'sho_spike': 'chest', 'thigh_stripe': 'thigh', 'thigh_back': 'thigh', 'shin_strip': 'shin', 'claw0': 'ankle', 'claw1': 'ankle', 'heel': 'ankle', 'elbow': 'forearm', 'knee': 'shin', 'rivetf0': 'neck', 'rivetf1': 'neck', 'rivetf2': 'chest', 'rivetf3': 'chest', 'rivetf4': 'chest', 'rivetf5': 'chest', 'rivetf6': 'chest', 'rivetf7': 'chest', 'rivetf8': 'chest', 'rivetf9': 'chest', 'rivetf10': 'chest', 'rivetf11': 'chest', 'rivetf12': 'chest', 'rivetf13': 'chest', 'rivetb0': 'chest', 'rivetb1': 'chest', 'rivetb2': 'chest', 'rivetb3': 'chest', 'rivetb4': 'chest', 'rivetb5': 'chest', 'rivetb6': 'chest', 'rivetb7': 'chest', 'rivetb8': 'chest', 'rivetb9': 'chest', 'rivetb10': 'chest', 'rivetb11': 'chest', 'rivetb12': 'chest', 'rivetb13': 'hipband', 'rivetb14': 'hipband', 'edge0': 'chest', 'edge1': 'chest', 'edge2': 'chest', 'edge3': 'chest', 'edge4': 'chest', 'edge5': 'chest', 'edge6': 'hipband', 'edge7': 'hipband'}
PARTS = apply_tune(PARTS, load_tune("shadow"), CARRIER)
