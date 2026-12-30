"""Thorn (FIGHTR2) clean low-poly parts, measured on the MECHLAB turntable (anim 17) like blueprints.

Edit by hand. Units = MECHLAB px, hull frame (x front, y = HAR's left = image right in the front view, z up).
Front view f00 at frame (81, 8), side view f05 at frame (143, 8), turntable axis column 155.50 (thorn_hull.npz).
Edges: YL(c)/YR(c) = left/right edge of front column c, FT(r)/FB(r) = top/bottom edge of front row r (side rows
are the same rows: both frames start at y 8), XF(c)/XB(c) = front/back edge of side column c.
MECHLAB pose: upper arms horizontal, forearms hanging straight down, long horns from the elbows out to the sides.
Paint follows the sprite: blue head/yoke/struts/forearms/thin legs T, red chest V/upper arms/hands/knee blocks/
feet P, cream eyes/horns/rib spikes/claws S.
Right-side parts are authored (y < 0, image left in the front view) and mirrored to the left.
"""
import math
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sculpt_clean import P, S, T, _orient, adder, apply_tune, box, group_of, joint, load_tune, loft, prism, rect  # noqa: E402,F401

AX = 155.50
COS = math.cos(math.radians(15))


def YL(c):
    return c + 81 - AX


def YR(c):
    return c + 82 - AX


def FT(r):
    return (60 - (8 + r)) / COS


def FB(r):
    return FT(r + 1)


def FR(r):
    return FT(r + 0.5)


def FTX(r, x):
    """z of an edge at depth x that the 15-deg MECHLAB camera shows at front row r (front edges project
    x*tan15 rows lower than FT assumes, back edges higher)."""
    return FT(r) + x * math.tan(math.radians(15))


def XF(c):
    return AX - (143 + c)


def XB(c):
    return AX - (143 + c + 1)


Z_TOP = FT(0)
Z_CHIN = FR(10.0)
Z_NECK = FR(11.0)
Z_SHO = FR(18.0)
Z_WAIST = FR(30.0)
Z_HIPJ = FR(37.0)
Z_KNEE = FR(48.5)
Z_ANKLE = FR(71.5)
Z_SOLE = FB(75)
Y_SHO = 16.5  # owner: shoulder pivot under the yoke plate (was 22 = yoke edge: lowered arms hung off its corner)
Y_ELB = 40.0
Z_WRI = FR(37.0)
Z_HAND = FR(44.0)
Y_HIP = 2.0  # hip BALL now sits up in the V tip (row 27): thigh bone ~24 long (was 12; sprite kick thigh 25-26 px)
Z_HIPL = FR(27.0)
Y_KNEE = 11.5
Y_ANK = 11.0

BONES = {
    "pelvis": ((0, 0, FR(39.0)), (0, 0, Z_HIPJ)),
    "spine": ((0, 0, Z_HIPJ), (0, 0, Z_WAIST)),
    "chest": ((0, 0, Z_WAIST), (0, 0, Z_NECK)),
    "neck": ((0, 0, Z_NECK), (0, 0, Z_CHIN)),
    "head": ((0, 0, Z_CHIN), (0, 0, Z_TOP)),
}
for _s, _g in (("r", -1), ("l", 1)):
    BONES.update({
        f"shoulder_{_s}": ((0, _g * 8.0, Z_SHO + 1.0), (0, _g * Y_SHO, Z_SHO)),
        f"upperarm_{_s}": ((0, _g * Y_SHO, Z_SHO), (0, _g * Y_ELB, Z_SHO)),
        f"forearm_{_s}": ((0, _g * Y_ELB, Z_SHO), (0, _g * Y_ELB, Z_WRI)),
        f"hand_{_s}": ((0, _g * Y_ELB, Z_WRI), (0, _g * (Y_ELB - 1.0), Z_HAND)),
        f"thigh_{_s}": ((0, _g * Y_HIP, Z_HIPL), (0, _g * Y_KNEE, Z_KNEE)),
        f"shin_{_s}": ((0, _g * Y_KNEE, Z_KNEE), (0, _g * Y_ANK, Z_ANKLE)),
        f"foot_{_s}": ((0, _g * Y_ANK, Z_ANKLE), (7.0, _g * Y_ANK, Z_SOLE + 1.0)),
    })

PARTS = []
add = adder(PARTS)

# ---------------------------------------------------------------- head: dome, front rows 0-10 cols 64-83,
# side rows 0-7 cols 7-19; cream eyes rows 3-7, red nose/mouth between them
_HX, _HA, _HB = -0.5, 6.0, 9.0  # head centre x, half depth, half width (front cols 65-82, side cols 7-19)


def _ell(k, n=24, cx=_HX, a=_HA, b=_HB):
    """Elliptical ring of the z-lofts: points (x, y), a = half depth, b = half width, scaled by k."""
    return [(cx + a * k * math.cos(2 * math.pi * i / n), b * k * math.sin(2 * math.pi * i / n)) for i in range(n)]


# owner (v3): the head is a KNIGHT'S HELMET: a blue dome shell with a vertical keyhole slot at the front (rounded top,
# widening toward the chin); the RED part is the inner head seen through the slot, recessed behind the rim, and the
# cream eyes are attached to the red piece (proud of it, overlapping the blue rim). Boolean-free: the shell is a loft
# of C-shaped rings (outer arc + inner arc, open at the front, slot half-width sw(z) per ring).
_T_SHELL = 0.9  # shell wall thickness (px)
# EYE OPENINGS (owner: the helmet FOLLOWS THE CIRCUMFERENCE of the eyes): each lens is a dome of radius _ER; the shell
# opening around it is a circle of radius _RH = _ER + 1.2 px margin, concentric with the lens, authored as dense rings
# whose slot half-width traces the circle's outer arc (|y| = |ey| + sqrt(RH^2 - dz^2)); the red stem below stays a
# plain slot, the crown above is closed. No bezel: the opening is a plain hole in the wall.
_ER, _LD = 2.7, 0.45
_RH = float(os.environ.get("THORN_RH", "3.1"))  # opening radius: lens radius + a few tenths of a px (owner: hug the eyes)
_MARGIN = _RH - _ER  # lens depth = _LD * radius (flatter dome keeps clear of the sloping wall)
_ey, _ez = (YL(68.5) + YR(72)) / 2, (FT(3) + FB(7)) / 2 + 1.0  # lens centre (+1: the front face projects 1 row low)
_DOME_K = [(FB(10.5), 0.985), (FT(10), 0.99), (FT(8.5), 1.0), (FT(2.8), 1.0), (FT(2.0), 0.9), (FT(1.0), 0.7),
           (Z_TOP - 0.15, 0.34), (Z_TOP, 0.12)]


def _k_of(z):
    for (z0, k0), (z1, k1) in zip(_DOME_K, _DOME_K[1:]):
        if z0 <= z <= z1:
            return k0 + (k1 - k0) * (z - z0) / (z1 - z0)
    return _DOME_K[-1][1]


_CIRC = [(_ez + _RH * math.sin(math.radians(a)), abs(_ey) + _RH * math.cos(math.radians(a)))
         for a in range(-90, 91, 15)]  # (z, half-width) along the circle, bottom -> top
_SHELL = ([(FB(10.5), 0.985, 3.2), (FT(10), 0.99, 3.1), (FT(8.5), 1.0, 3.0)]
          + [(z, _k_of(z), w) for z, w in _CIRC]
          + [(_CIRC[-1][0] + 0.25, _k_of(_CIRC[-1][0] + 0.25), 0.0), (FT(1.0), 0.7, 0.0), (Z_TOP - 0.15, 0.34, 0.0),
             (Z_TOP, 0.12, 0.0)])


def _cring(k, sw, n=14):
    """C ring open at the front. The slot end faces are PARALLEL to the x axis (outer and inner arc end at the same
    |y| = sw), so the opening edge is the same circle on the outer and the inner surface (no slanted wall end).
    Only the two edge vertices follow the slot; the other n-2 sit on a FIXED angle grid (55..305 deg), so a quickly
    changing slot width (the eye circles) does not shear the quads between rings (no creases in the dome)."""
    ao, bo = _HA * k, _HB * k
    ai, bi = max(ao - _T_SHELL, 0.05), max(bo - _T_SHELL, 0.05)
    tho = math.asin(min(sw / bo, 1.0)) if sw > 0 else 0.0
    thi = math.asin(min(sw / bi, 1.0)) if sw > 0 else 0.0
    grid = [math.radians(55 + 250 * i / (n - 3)) for i in range(n - 2)]

    def arc(a, b, th):
        angs = [th] + grid + [2 * math.pi - th]
        return [(_HX + a * math.cos(t), b * math.sin(t)) for t in angs]
    return arc(ao, bo, tho) + arc(ai, bi, thi)[::-1]


add("head", "head", loft("z", [(z, _cring(k, sw)) for z, k, sw in _SHELL], T))
# red inner head: ellipsoid-ish capsule recessed in the slot (front ~0.6 px behind the rim), wider than the slot so
# its edges hide behind the shell, widest toward the chin like the sprite's tongue/teardrop
_RZ = [(FB(10.5), 0.95, 3.2), (FT(10), 1.0, 3.2), (FT(8.5), 1.0, 3.3), (FT(7), 1.0, 5.0), (FT(4), 1.0, 5.2),
       (FT(2.8), 0.95, 4.0), (FT(2.0), 0.8, 2.5), (FT(1.4), 0.5, 1.0)]
add("mouth", "head", loft("z", [(z, [(_HX - 0.3 + 4.9 * k * math.cos(2 * math.pi * i / 20), b * math.sin(2 * math.pi * i / 20))
                                      for i in range(20)]) for z, k, b in _RZ], P))
# HD detail: big ROUND eye lenses (domes r 2.7), centred on the S clusters cols 68-72 (_ey/_ez above), sitting INSIDE the
# shell opening, not touching the rim


def _sph(y0, z0, r, x0, n=16):
    secs = []
    for j in range(9):
        t = math.pi * (j / 8.0)
        rr = max(r * math.sin(t), 0.08)
        secs.append((x0 + r * _LD * math.cos(t),
                     [(y0 + rr * math.cos(2 * math.pi * i / n), z0 + rr * math.sin(2 * math.pi * i / n)) for i in range(n)]))
    return secs




def _shell_x(y, z):
    """Outer front surface x of the helmet shell at (y, z)."""
    k = _k_of(z)
    return _HX + _HA * k * math.sqrt(max(1.0 - (y / (_HB * k)) ** 2, 0.0))


_LENS_TIP = _shell_x(_ey, _ez) - 0.1
add("eye", "head", loft("x", _sph(_ey, _ez, _ER, _LENS_TIP - _LD * _ER), S), both=True)

# ---------------------------------------------------------------- shoulder yoke (T): rows 11-22 cols 52-95,
# side rows 8-17 cols 4-23 (deep plate)
add("yoke", "chest", loft("z", [
    # owner fix: the yoke's FRONT face ends at row 17.5 (sprite: red V corners show under it at rows 18-22), then
    # slopes back; its BACK keeps the full plate down to row 21 like the back view f10. The top edge is a THIN
    # ridge: the 15-deg MECHLAB camera shows no yoke top face above row 11 in front or back view.
    (FTX(21.5, -XB(21)), rect(XB(13), XB(21), YL(55), YR(92), 1.5)),  # back face: seen from behind
    (FTX(17.5, XF(4)), rect(XF(4), XB(22), YL(52), YR(96), 2.0)),
    (FB(13), rect(XF(5.5), XB(20), YL(52.5), YR(95.5), 1.5)),
    (FT(11), rect(XF(9), XB(15), YL(53), YR(95), 1.0)),
], T))
# blue V tip of the yoke on the front (rows 18-21: cols 60-86, 67-81, 70-78, 72-75)
add("yoke_tip", "chest", prism("x", XF(5.8) - 2.0, XF(3.2), [(y, z + XF(3.2) * math.tan(math.radians(15))) for y, z in [
    (YL(60), FT(17.5)), (YR(86), FT(17.5)), (YR(81), FB(19)), (YR(75), FB(21)), (YL(72), FB(21)), (YL(67), FB(19))]], T))
# chest V (P): inverted triangle rows 13-33 on the front (row 22 cols 61-86, row 28 cols 69-78, row 33 cols 73-75)
# Smooth chest shell (T, the armour) with the V as a thin plate (P) laid ON TOP like an applique: plate back face stays
# 0.3 px clear of the shell front, plate 0.6 thick, so there is no coplanar or intersecting geometry from any yaw.
_SH, _PT, _GAP, _IN = 0.9, 0.6, 0.3, 0.6  # +x is FRONT: plate front = shell front + GAP + PT
_VROWS = ((33.5, 7, -1.5, 1.5, 0.5), (28, 6, None, None, 1.0), (22, 4.5, None, None, 1.5), (18, 3.6, None, None, 1.5))
_VY = {28: (YL(69), YR(78)), 22: (YL(60), YR(88)), 18: (YL(53), YR(95))}




add("chest_shell", "chest", loft("z", [
    (FTX(33.5, XF(7) + _SH), rect(XF(7) + _SH, XB(12), -1.5, 1.5, 0.5)),
    (FTX(28, XF(6) + _SH), rect(XF(6) + _SH, XB(14), YL(69), YR(78), 1.0)),
    (FTX(22, XF(4.5) + _SH), rect(XF(4.5) + _SH, XB(17), YL(60), YR(88), 1.5)),
    (FTX(18, XF(3.6) + _SH), rect(XF(3.6) + _SH, XB(18), YL(53), YR(95), 1.5)),
    (FTX(17.5, XF(6.5)), rect(XF(6.5), XB(18), YL(54), YR(94), 1.5)),  # stays behind the yoke front above
    (FT(14), rect(XF(6.5), XB(18), YL(56), YR(92), 1.5)),
], T))
add("chest_v", "chest", loft("z", [
    (FTX(r, XF(c) + _SH + _GAP + _PT), rect(XF(c) + _SH + _GAP + _PT, XF(c) + _SH + _GAP,
                                             *((y0 + _IN, y1 - _IN) if y0 is not None else (_VY[r][0] + _IN, _VY[r][1] - _IN)), rd * 0.5))
    for r, c, y0, y1, rd in _VROWS
], P))
# SOLID CHEST CORE (T): the sprite torso is ONE block under the emblem. Its outer edge follows the struts' outer
# edge (so no diagonal slit between V plate/shell and struts), its front stays below the shell/V, its back is the
# shell's back; it overlaps the yoke (rows 16-21), the shell and the waist (rows 33-37) by >= 3 px, so nothing
# can be seen through or into the chest from any yaw (front, 3/4, side, back, below).
add("chest_core", "chest", loft("z", [
    (FTX(36.5, XF(8)), rect(XF(8), XB(14), -6.5, 6.5, 1.0)),
    (FTX(33, XF(7)), rect(XF(7), XB(14), -8.5, 8.5, 1.0)),
    (FTX(28, XF(6.5)), rect(XF(6.5), XB(14), -12.5, 12.5, 1.0)),
    (FTX(22, XF(6)), rect(XF(6), XB(15), -19.5, 19.5, 1.0)),
    (FTX(16, XF(6)), rect(XF(6), XB(17), -19.5, 19.5, 1.0)),
], T))
# side struts (T) of the V torso: row 23 cols 55-68 -> row 33 cols 66-72, joining at the waist (rows 34-36)
add("strut", "chest", loft("z", [  # back faces kept in front of the V's back (f10 shows red between them)
    (FB(36), rect(XF(10), XB(13), YL(68), -1.0, 0.6)),
    (FT(28), rect(XF(8), XB(13), YL(62), YL(70), 0.8)),
    (FB(22), rect(XF(6), XB(14), YL(55), YL(63), 1.0)),
], T), both=True)
# rib spikes (S): four per side, from the torso edge out-down (rows 22-37); one row only (a back row doubled them
# in every view through the 15-deg camera)
for _k, (c0, r0, c1, r1) in enumerate(((57, 23, 51, 25.5), (60, 26, 55, 29.5), (64, 30, 59, 33), (67, 34, 64, 37.5))):
    add(f"rib{_k}", "chest", prism("x", XF(9), XF(9) + 1.4, [(YL(c0), FT(r0)), (YL(c0), FB(r0 + 1.5)),
                                                             (YL(c1), FB(r1))], S), both=True)

# ---------------------------------------------------------------- waist + pelvis (T): rows 34-38 cols 68-79
add("waist", "spine", box((XF(10), YL(68.5), FB(37)), (XB(13), YR(78.5), FTX(33, XF(10))), T, chamfer=1.0))

# ---------------------------------------------------------------- legs: thin splayed struts, red knee blocks,
# thin shins, wide red feet with three cream claws
_hip, _kn = (0.0, -Y_HIP, FB(37.5)), (0.0, -Y_KNEE, FT(48))
add("thigh", "thigh", loft("z", [
    (FT(53), rect(XF(11), XB(14), YL(62), YR(65), 0.6)),  # thigh tail runs on into the knee block so the joint overlaps
    (FT(48), rect(XF(11), XB(14), YL(62), YR(65), 0.6)),
    (FT(37), rect(XF(11), XB(14), YL(67), YR(70), 0.6)),
    (FT(28), rect(XF(11), XB(14), YL(70.5), YR(73.5), 0.6)),  # upper thigh runs up inside the V tip to the hip ball
], T), both=True)
add("knee", "shin", loft("z", [  # rows 48-59 cols 58-67, side x 4.5..-6.5
    (FB(59.5), rect(XF(9), XB(17), YL(59), YR(67), 1.5)),
    (FT(50), rect(XF(7.5), XB(18), YL(58), YR(67), 1.5)),
    (FT(48), rect(XF(8), XB(17), YL(59), YR(66), 1.2)),
    (FT(45), rect(XF(8), XB(17), YL(59.5), YR(65.5), 1.2)),  # block wraps the pivot (row 48.5): overlaps the thigh end
], P), both=True)
add("knee_t", "shin", prism("x", XF(9) - 0.6, XF(7.5) + 0.5, [(YL(61), FT(53)), (YR(64), FT(53)), (YR(64), FB(59)),
                                                              (YL(61), FB(59))], T), both=True)
# knee spikes (S): the side view f05 shows cream points out of the knee block to the front (cols 4-5) and back
# (cols 20-22) at rows 52-54
_ky, _kz = (YL(59) + YR(66)) / 2, FR(53)
# the back spike base used to sit 0.7 px outside the knee block (floating island, audit): its hidden base now runs 2.5 px inside
for _nm, _x0, _x1 in (("kspike_f", XF(8), XF(3.5)), ("kspike_b", XB(16), XB(21.5))):
    add(_nm, "shin", loft("x", ([] if _nm == "kspike_f" else [(XB(13.5), [(_ky - 1.2, _kz - 1.2), (_ky + 1.2, _kz - 1.2), (_ky + 1.2, _kz + 1.2), (_ky - 1.2, _kz + 1.2)])]) + [
        (_x0, [(_ky - 1.2, _kz - 1.2), (_ky + 1.2, _kz - 1.2), (_ky + 1.2, _kz + 1.2), (_ky - 1.2, _kz + 1.2)]),
        (_x1, [(_ky - 0.25, _kz - 0.25), (_ky + 0.25, _kz - 0.25), (_ky + 0.25, _kz + 0.25), (_ky - 0.25, _kz + 0.25)]),
    ], S), both=True)
add("shin", "shin", loft("z", [  # rows 60-70 cols 61-64, side cols 8-15
    (FB(72.5), rect(XF(9), XB(14), YL(62), YR(64), 0.6)),  # shin tail runs into the foot wedge (ankle overlap)
    (FT(59), rect(XF(8.5), XB(15), YL(61), YR(64), 0.6)),
    (FT(50), rect(XF(8.5), XB(15), YL(61), YR(64), 0.6)),  # shin head runs up inside the knee block
], T), both=True)
_yc = -Y_ANK
# owner zoom: bird foot. Front: red wedge row 71 cols 59-66 widening to row 74 cols 53-73; side: cols 1-14
add("foot", "foot", loft("z", [
    (FB(75), rect(XF(3), XB(13), _yc - 9.5, _yc + 9.5, 1.5)),
    (FT(73), rect(XF(5), XB(13), _yc - 7.5, _yc + 7.5, 1.5)),
    (FT(71), rect(XF(8), XB(13), _yc - 3.5, _yc + 3.5, 1.0)),
], P), both=True)
# three cream claws per foot: outer (col 54 -> 52 row 79), centre (col 63 -> row 81), inner (col 72 -> 75 row 78),
# all reaching forward to side col 0-1 and down
for _k, (dy0, dy1, zb) in enumerate(((-8.0, -10.5, FB(78)), (0.0, 0.0, FB(79.5)), (8.0, 11.0, FB(77)))):
    add(f"claw{_k}", "foot", loft("x", [
        (XF(6), [(_yc + dy0 - 1.2, FB(75) + 0.3), (_yc + dy0 + 1.2, FB(75) + 0.3), (_yc + dy0 + 1.2, FB(74)),
                 (_yc + dy0 - 1.2, FB(74))]),
        (XF(1), [(_yc + dy1 - 0.3, zb), (_yc + dy1 + 0.3, zb), (_yc + dy1 + 0.3, zb + 0.6), (_yc + dy1 - 0.3, zb + 0.6)]),
    ], S), both=True)
add("spur", "foot", loft("x", [  # back claw (side rows 72-75 behind the heel)
    (XB(12), [(_yc - 1.0, FB(75)), (_yc + 1.0, FB(75)), (_yc + 1.0, FB(73.5)), (_yc - 1.0, FB(73.5))]),
    (XB(17), [(_yc - 0.3, FB(76.5)), (_yc + 0.3, FB(76.5)), (_yc + 0.3, FB(76)), (_yc - 0.3, FB(76))]),
], S), both=True)

# ---------------------------------------------------------------- arms (right authored, mirrored)
# upper arm P rows 14-22 cols 31-52, T band cols 38-44 rows 17-21
# shoulder ball (P) where the arm leaves the yoke; the upper arm starts inside the yoke at the pivot
add("sho_ball", "upperarm", joint((0.0, -21.5, Z_SHO), 4.0, "y", P, hl=2.5), both=True)
add("upperarm", "upperarm", loft("y", [
    (-Y_SHO, rect(FB(21.5), FT(15), -3.5, 3.5, 1.0)),
    (YR(52), rect(FB(22), FT(14.5), -4.0, 4.0, 1.0)),
    (YL(31), rect(FB(22.5), FT(15), -3.5, 3.5, 1.0)),
], P), both=True)
add("arm_band", "upperarm", loft("y", [
    (YR(44), rect(FB(21.3), FT(16.7), -4.3, 4.3, 0.8)),
    (YL(38), rect(FB(21.3), FT(16.7), -4.3, 4.3, 0.8)),
], T), both=True)
# forearm T rows 23-36 cols 31-37 (P stripe cols 33-35)
add("forearm", "forearm", loft("z", [
    (FB(39.5), rect(-2.0, 2.0, YL(32), YR(36), 0.6)),  # forearm tail runs into the hand box (wrist overlap)
    (FB(36.5), rect(-2.0, 2.0, YL(32), YR(36), 0.6)),
    (FT(22.5), rect(-2.5, 2.5, YL(31), YR(37), 0.8)),
    (FT(18.5), rect(-2.5, 2.5, YL(31), YR(37), 0.8)),  # forearm head runs up into the upper arm (elbow overlap)
], T), both=True)
add("fore_stripe", "forearm", prism("x", 1.8, 2.8, [(YL(33), FT(23)), (YR(34), FT(23)), (YR(34), FB(33)),
                                                    (YL(33), FB(33))], T), both=True)
# hand P rows 37-45 cols 32-39; claws S rows 39-45 cols 37-44 pointing in-down
add("hand", "hand", box((-3.0, YL(32), FB(42)), (3.0, YR(38), FT(37)), P, chamfer=0.8), both=True)
for _k, (r0, r1, c1) in enumerate(((39, 41, 44), (42, 45, 44))):
    add(f"finger{_k}", "hand", prism("x", -0.9 + _k * 1.2, 0.3 + _k * 1.2,
                                     [(YR(38), FT(r0)), (YR(38), FB(r0 + 1)), (YR(c1), FB(r1))], S), both=True)
add("thumb", "hand", prism("x", -0.9, 0.5, [(YL(33), FB(41)), (YR(35), FB(41)), (YL(34), FB(45.5))], P), both=True)
# elbow horn S: from the elbow (col 31, rows 16-22) out to the tip at col 0 row 22, curving down; the 54-deg view
# shows it swept back (far horn ends low behind the body), so the tip sits HORN_BACK px behind the elbow
HORN_BACK = 3.0
_HS = [(31, 16, 22), (23, 16, 21.5), (16, 17, 21), (8, 19, 21), (2, 20.5, 22)]  # (col, top row, bottom row)
add("horn", "upperarm", loft("y", [
    (YL(c) if c < 31 else YR(30), rect(FB(rb), FT(rt), -1.6 * (1 - k / 5) - 0.3 - HORN_BACK * (k / 4) ** 1.5,
                                       1.6 * (1 - k / 5) + 0.3 - HORN_BACK * (k / 4) ** 1.5))
    for k, (c, rt, rb) in enumerate(_HS)] + [(YL(0), rect(FB(22) + 0.4, FB(22) - 0.4, -HORN_BACK - 0.2, -HORN_BACK + 0.2))],
    S), both=True)

# ---------------------------------------------------------------- blueprint fit (per part group, parts_fit.py)
# ---- buried connectors (owner: no rods/pins poking out of balls and drums, round joints stay round; see har_clip_check.py)
from sculpt_clean import loft  # noqa: E402,F811


def _conn(c, r, axis, hl, ch, sides=12, e=0.1):
    """Short plain cylinder (centre c, radius r, half-length hl along axis) on the HOST bone: from inside the host into the joint
    piece, radius <= half-width - 0.6, every vertex >= 0.6 px below the surface; the visible joint shapes are untouched."""
    i = "xyz".index(axis)
    a, b = c[(i + 1) % 3], c[(i + 2) % 3]
    return loft(axis, [(c[i] + t, [(a + rr * math.cos(2 * math.pi * (k + 0.5) / sides), b + rr * math.sin(2 * math.pi * (k + 0.5) / sides))
                                   for k in range(sides)]) for t, rr in ((-hl, r - e), (-hl + e, r), (hl - e, r), (hl, r - e))], ch)


# right side authored (y<0), mirrored by both=True; (host bone, axis, t0, t1, cross-section centre, radius, channel, both)
CONNECTORS = {
    'conn_mouth_yoke': ('chest', 'z', 39.541, 44.941, (-0.8, 0.0), 1.6, T, False),
}
for _cn, (_bone, _ax, _t0, _t1, _ab, _r, _ch, _both) in CONNECTORS.items():
    _c = [0.0, 0.0, 0.0]
    _i = 'xyz'.index(_ax)
    _c[_i] = (_t0 + _t1) / 2
    _c[(_i + 1) % 3], _c[(_i + 2) % 3] = _ab
    add(_cn, _bone, _conn(tuple(_c), _r, _ax, abs(_t1 - _t0) / 2, _ch), both=_both)

CARRIER = {'sho_ball': 'upperarm', 'eye': 'head', 'mouth': 'head', 'rib0': 'strut', 'rib1': 'strut', 'rib2': 'strut', 'rib3': 'strut', 'ribb0': 'strut', 'ribb1': 'strut', 'ribb2': 'strut', 'ribb3': 'strut', 'knee_t': 'knee', 'fore_stripe': 'forearm', 'finger0': 'hand', 'finger1': 'hand', 'thumb': 'hand', 'claw0': 'foot', 'claw1': 'foot', 'claw2': 'foot', 'spur': 'foot'}
PARTS = apply_tune(PARTS, load_tune("thorn"), CARRIER)
