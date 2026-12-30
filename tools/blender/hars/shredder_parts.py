"""Shredder (FIGHTR6) clean low-poly parts, rebuilt from the MECHLAB turntable (anim 21) like blueprints.

Edit by hand. Units = MECHLAB px, hull frame (x front, y = HAR's left = image right in the front view, z up).
Front view f00 at frame (94, 2), side view f05 at frame (148, 2) (same rows), turntable axis column 155.85.
Channels (default scheme): T = blue armour, P = gold (chest/abdomen triangles, neck, hip bar, eye patches, arm
rods, leg cores, shoulder caps), S = red (crest fins, claw hands, clawed feet, hip stars).

Shredder from the sprite (checklist in docs/comparison/SHREDDER_DETAILS.md):
- head: a wide round dome (ellipsoid, front cols 51-71 rows 3-13, side cols 3-15), red mohawk crest (front spike,
  swept-back top fin, lower back lobe), round gold eye patches on the lower outer face, short gold neck drum;
- chest: blue block with ONE big gold inverted triangle in front (rows 15-33) and one behind, a small gold
  triangle on each flank, gold shoulder caps with blue cones pointing up-out;
- abdomen: tapering blue block with a gold inverted triangle front and back, a red 4-point star on each hip side;
- arms: round blue tubes with a gold rod along them and gold elbow collars, red three-prong claw hands;
- legs: skeletal: four thin blue rods round a tapering gold core (thigh, gold knee, shin), red clawed feet.
No tune file: every number is measured, nothing is group-fitted. Right-side parts are authored (y < 0) and
mirrored.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sculpt_clean import P, S, T, _orient, adder, box, joint, loft, mirror, prism  # noqa: E402,F401
from sculpt_clean import rect as _rect  # noqa: E402


def rect(a0, a1, b0, b1, ch_a=0.0, ch_b=None):  # order-free: XF (front) may come before XB (back)
    return _rect(min(a0, a1), max(a0, a1), min(b0, b1), max(b0, b1), ch_a, ch_b)

AX = 155.85
COS = math.cos(math.radians(15))


def YL(c):  # front view: left edge of column c -> y
    return c + 94 - AX


def YR(c):
    return c + 95 - AX


def YC(c):
    return c + 94.5 - AX


def FT(r):  # row top edge -> z
    return (58 - r) / COS


def FB(r):
    return FT(r + 1)


def FR(r):
    return FT(r + 0.5)


def XF(c):  # side view: front edge of column c -> x
    return AX - (148 + c)


def XB(c):
    return AX - (149 + c)


def XC(c):
    return AX - (148.5 + c)


def ell(ca, cb, ra, rb, n=12, rot=0.5):
    return [(ca + ra * math.cos(2 * math.pi * (k + rot) / n), cb + rb * math.sin(2 * math.pi * (k + rot) / n))
            for k in range(n)]


def ellipsoid(c, r, ch=T, n=12, m=8, squash_bottom=1.0):
    """Low-poly ellipsoid (loft of m+1 elliptic rings along z)."""
    secs = []
    for k in range(m + 1):
        th = math.pi * (0.06 + 0.88 * k / m)
        rz = r[2] * (squash_bottom if math.cos(th) < 0 else 1.0)
        z = c[2] - rz * math.cos(th)
        s = math.sin(th)
        secs.append((z, ell(c[0], c[1], r[0] * s, r[1] * s, n)))
    secs.sort(key=lambda t: t[0])
    return loft("z", secs, ch)


def tube(p0, p1, r0, r1, ch=T, n=8):
    """Straight frustum/cone between two points (any direction); r1 ~ 0 gives a cone."""
    import numpy as np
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


def wedge_z(z_top, z_bot, x_face, depth, hw_top, y_c=0.0, ch=P, tip=0.4):
    """Inverted-triangle plate on a face normal to x (depth > 0: proud toward +x, < 0 toward -x)."""
    x0, x1 = sorted((x_face, x_face + depth))
    poly = [(y_c - hw_top, z_top), (y_c + hw_top, z_top), (y_c + tip, z_bot), (y_c - tip, z_bot)]
    return prism("x", x0, x1, poly, ch)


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

# ---------------------------------------------------------------- head: round dome
# front rows 3-13, widest row 9 (cols 51-70, hw ~10), side cols 3-15 (x 4.35..-7.65)
HX, HY, HZ = XC(9.0), 0.0, FR(8.3)
add("head", "head", ellipsoid((HX, HY, HZ), (6.3, 10.1, 5.7), T, n=14, m=8))
# eye patches P: front rows 8-12, cols 54-56 (right) / 65-68: round gold lenses on the lower outer face
add("eye", "head", ellipsoid((HX + 4.6, YC(55.6), FR(9.6) + 1.2), (1.3, 1.9, 2.3), P, n=8, m=4), both=True)  # +1.2: front
# features at x ~ +4.5 are drawn ~1 row lower by the 15 deg camera tilt
# crest S: one thin central blade, three pieces in the side view (front spike rows 0-7 cols 3-8, swept-back top
# fin rows 3-6 to col 20, lower back lobe rows 9-17 cols 14-18); front/back views: 2-4 px stripe on the centre
_cy = (YL(60) - 0.2, YR(61) + 0.2)
for _n, _poly in (("crest", ((FB(7.5), XF(3) + 0.3), (FT(2), XF(4)), (FT(0), XF(7)), (FB(1), XB(8.5)),
                             (FB(5), XB(9)), (FB(7.5), XB(6)))),
                  ("crest_fin", ((FT(4), XB(9)), (FT(3), XB(13)), (FT(4), XB(20.3)), (FB(5), XB(19)),
                                 (FB(6.5), XB(13)), (FB(7), XB(9)))),
                  ("crest_lobe", ((FT(8), XB(12)), (FT(9), XB(16.5)), (FB(11.5), XB(18.5)), (FB(13.2), XB(17.5)),
                                  (FB(12.2), XB(15)), (FB(10.5), XB(12))))):
    add(_n, "head", prism("y", _cy[0], _cy[1], [(z, x) for z, x in _poly], S))
add("crest_base", "head", prism("y", YL(59) - 0.2, YR(62) + 0.2, [(FT(2.5), XF(4.5)), (FT(2.5), XB(9.5)), (FB(7.5), XB(9.5)),
                                                                  (FB(7.5), XF(3.6))], S))
add("neck", "neck", loft("z", [(FB(15.5), ell(XC(8.5), 0.0, 3.6, 3.4, 8)), (FT(12.5), ell(XC(8.5), 0.0, 3.3, 3.1, 8))],
                         P))

# ---------------------------------------------------------------- chest = red V-neck SHIRT under an open blue JACKET
# Owner reading of the sprites (docs/comparison/SHREDDER_DETAILS.md "Chest structure"): the red (channel P) is a shirt
# shell that wraps chest, back and the shoulder tops with a V opening in front (and a V at the back); the blue (T) is an
# open jacket: two front lapels and two back panels framing the V, plus side plates, standing JK px proud of the red.
# front rows 15-33 cols 47-75 (narrower 49-73 at rows 27-31), side cols 1-15 (x 6.35..-7.65)
CX0, CX1 = XF(1.6), XB(14.6)   # jacket outer faces (front / back)
JK = 1.9                       # jacket lapel thickness = how far the blue stands proud of the red floor
SH = 0.8                       # shirt side faces are this far inside the jacket side plates
# closed solid core under both (nothing hollow); reaches into the abdomen for the spine joint overlap
add("chest_core", "chest", loft("z", [
    (FT(36.2), rect(XF(3.4) - 1.0, XB(13.2) + 1.0, YL(51.0), YR(71.0), 3.0)),
    (FT(30), rect(CX0 - JK - 1.6, CX1 + JK + 1.6, YL(51.5), YR(70.5), 3.5)),
    (FT(25), rect(CX0 - JK - 1.6, CX1 + JK + 1.6, YL(49.5), YR(72.5), 3.5)),
    (FT(19), rect(CX0 - JK - 1.6, CX1 + JK + 1.6, YL(47.0), YR(75.0), 3.5)),
    (FT(18.4), rect(CX0 - JK - 1.8, CX1 + JK + 1.8, YL(47.5), YR(74.5), 3.0)),
], P))
# red shirt shell: smooth loft over chest, back and shoulder tops (wide top ring = red band across the shoulder line,
# front/back faces JK behind the jacket faces = the recessed V floor, front and back)
add("shirt", "chest", loft("z", [
    (FT(36.0), rect(XF(3.0) - 1.0, XB(13.4) + 1.0, YL(50.0), YR(72.0), 3.0)),
    (FT(30), rect(CX0 - 0.6 - JK, CX1 + 0.4 + JK, YL(50.5) + SH, YR(71.5) - SH, 3.5)),
    (FT(25), rect(CX0 - JK, CX1 + JK, YL(48) + SH, YR(74) - SH, 3.8)),
    (FT(19), rect(CX0 - JK, CX1 + JK, YL(47.3), YR(74.7), 3.8)),
    (FT(18.2), rect(CX0 - JK - 0.2, CX1 + JK + 0.2, YL(45.5), YR(76.5), 3.0)),
    (FT(19.0), rect(XF(4.5), XB(10.0), YL(53), YR(69), 1.5)),
], P))
# blue jacket lapels (thin plates, outer face = jacket face, inner face buried 0.5 px in the shirt): inner edge follows
# the V (front cols 49 -> 58.4 from row 15.2 to 34.2), outer edge the chest side; front and back (view 10: same stripes)
# Inner edge = the sprite's V (half widths per apparent row, measured from f00: 12.5 at the shoulder top, 11.5 at row 19,
# 4.5 at row 31, 2.5 at row 34 and a rounded 2-row tail); outer edge = sprite blue outer edge (cols 46 -> 50.3).
# Apparent row p of a front-face feature = true row p - 1.6 (camera tilt at x ~ +6).
def _lz(p):
    return FT(p - 1.6)


_V = [(14.8, 11.2), (16.6, 11.2), (17.2, 12.1), (18.6, 11.85), (19.5, 11.4), (26.5, 7.6), (31.5, 4.5), (34.5, 2.5), (35.5, 1.7), (36.5, 0.9), (37.4, 0.15)]
_LO = [(46.7, 14.8), (46.5, 15.6), (46.0, 17.2), (45.6, 18.6), (45.3, 19.5), (50.0, 31.5), (53.4, 34.5), (56.8, 36.5), (60.6, 37.8)]  # outer (col, row)
FRONT_LAPEL_R, FRONT_LAPEL_L = (15.6, 15.6), (17.2, 19.6)  # far lapel (view 3) shows blue only from row ~20; 18.6 keeps the view-0 V (row 16 merges)


def _clip(chain, ptop):
    """Polyline (a, p) with p ascending, cut at p = ptop (linear interpolation)."""
    out = []
    for (a0, p0), (a1, p1) in zip(chain, chain[1:]):
        if p1 <= ptop:
            continue
        if p0 < ptop:
            a0, p0 = a0 + (a1 - a0) * (ptop - p0) / (p1 - p0), ptop
        if not out:
            out.append((a0, p0))
        out.append((a1, p1))
    return out


def _lapel(ptop, ptop_in=None):
    """Lapel outline (y, z): outer chain down, inner V chain back up; the outer chain is cut at apparent row ptop, the inner\n    one at ptop_in (default ptop), so a lower ptop_in gives a slanted top edge (thin diagonal stripe)."""
    o = _clip(_LO, ptop)
    i = _clip([(h, p) for p, h in _V], ptop if ptop_in is None else ptop_in)
    return [(YL(c), _lz(p)) for c, p in o] + [(-h - 0.25, _lz(p)) for h, p in reversed(i)]


# red tail of the V below the lapels (sprite rows 35-36, 3 -> 2 px wide), a thin plate on the abdomen's top front
add("v_tail", "chest", prism("x", CX0 - 3.0, CX0 - 0.35, [(-2.7, _lz(34.0)), (2.7, _lz(34.0)), (1.8, _lz(35.5)), (1.0, _lz(36.5)),
                                                          (0.25, _lz(37.4)), (-0.25, _lz(37.4)), (-1.0, _lz(36.5)),
                                                          (-1.8, _lz(35.5))], P))
add("jacket_f_r", "chest", prism("x", CX0 - JK - 0.5, CX0, _lapel(*FRONT_LAPEL_R), T))
add("jacket_f_l", "chest", mirror(prism("x", CX0 - JK - 0.5, CX0, _lapel(*FRONT_LAPEL_L), T)))
add("jacket_b", "chest", prism("x", CX1, CX1 + JK + 0.5, _lapel(17.2), T), both=True)
# jacket side plates (blue, over the chest sides): front and back part, the red flank triangle shows between them
for _n, _xa, _xb in (("jacket_sf", XF(2.4), XC(6.2)), ("jacket_sb", XC(9.8), XB(13.8))):
    add(_n, "chest", loft("z", [(FB(33.0), rect(_xa, _xb, YL(50.0) - 0.2, YL(50.0) + 1.6, 0.4)),
                                (FT(26), rect(_xa, _xb, YL(48.0) - 0.2, YL(48.0) + 1.6, 0.4)),
                                (FT(21.5), rect(_xa, _xb, YL(46.0) - 0.2, YL(46.0) + 1.6, 0.4))], T), both=True)
# small red flank triangle (side rows 22-30, cols 6-10 -> apex col 8) = the shirt showing through the jacket side
# opening; sits SH deeper than the jacket side plates
add("flank_tri", "chest", loft("z", [
    (FT(21.5), rect(XF(5.5), XB(10.5), YL(46.0) + 0.6, YL(46.0) + 1.9)),
    (FB(30.5), rect(XC(8.0) - 0.4, XC(8.0) + 0.4, YL(50.0) + 0.6, YL(50.0) + 1.9))], P), both=True)
# gold shoulder caps (front rows 14-17 cols 41-46, side rows 14-17 cols 4-14) and the blue cones rooted in them,
# pointing up-out (tip front col 37.5 row 9, base col 43.5 row 13)
add("sho_cap", "chest", box((XF(4.6), YL(42.6), FB(16.6)), (XB(12.4), YR(46.0), FT(13.8)), P, chamfer=1.2), both=True)
add("sho_spike", "chest", tube((XC(8.5), YC(44.6), FR(13.0)), (XC(8.5), YC(37.3), FR(8.2)), 2.3, 0.05, T, n=8),
    both=True)

# ---------------------------------------------------------------- abdomen (spine)
# gold lugs at the waist sides (front rows 35-38, cols 49-53 -> 51-52)
add("waist_lug", "spine", prism("x", XF(4.0), XB(12.0), [(YL(48.8), FT(34.8)), (YR(53.6), FT(34.8)), (YR(53.0), FB(36.5)),
                                                         (YR(52.4), FB(38.6)), (YL(50.6), FB(38.6))], T), both=True)
# front rows 34-46: cols 49-73 -> 54-69; side rows 34-46 cols 1-14 -> 4-12; gold triangle rows 36-46 (56-66 -> 61)
add("abdomen", "spine", loft("z", [
    (FB(46.3), rect(XF(4.3), XB(12.3), YL(54), YR(68.5), 2.8)),
    (FT(39), rect(XF(3.2), XB(13.2), YL(52), YR(70.5), 3.4)),
    (FT(33.6), rect(XF(2.2), XB(13.8), YL(49), YR(73), 3.8)),
], T))
add("abd_tri", "spine", wedge_z(FT(35.8), FB(46.0), XF(3.0) - 0.9, 1.3, 5.4, YC(61.0), P, tip=0.5))
add("abd_tri_b", "spine", wedge_z(FT(35.8), FB(45.5), XB(13.0) + 0.9, -1.3, 5.0, YC(61.0), P, tip=0.5))
# (the 'red star' at the hip in the side views is the near claw hand seen end-on, drawn ~15 rows lower by
# the camera's 15 deg tilt; the HD remaster paints it as a hip star: not a part)
# gold hip bar across the crotch top (front rows 45-48 cols 55-67, side cols 4-13)
add("hip_bar", "pelvis", box((XF(4.4), YL(55.5), FB(48.2)), (XB(12.6), YR(66.5), FT(46.4)), P, chamfer=0.6))

# ---------------------------------------------------------------- legs (right authored, mirrored)
# front: right leg cols 54-60 (centre ~57.4), side cols 4-13. The sprite draws each segment as a solid blue leg
# with a tapering gold V down the middle of EVERY face (front, back, both sides): blue chamfered loft + thin gold
# wedge plates (paint decals, 0.4 proud). The HD remaster's open rods are not in the original.
LY, LX = YC(57.4), XC(8.6)


def leg_seg(name, bone, z0, z1, hy0, hx0, hy1, hx1, vy, vx):
    """Blue segment z0 (top) -> z1 (bottom) with half widths (hy, hx) top/bottom, gold V plates of top half
    width vy (front/back faces) / vx (side faces) tapering to a point at z1."""
    add(name, bone, loft("z", [(z1, rect(LX - hx1, LX + hx1, LY - hy1, LY + hy1, 0.9)),
                               (z0, rect(LX - hx0, LX + hx0, LY - hy0, LY + hy0, 1.1))], T), both=True)
    zt, zb = z0 - 0.3, z1 + 0.6
    for g in (1, -1):  # front / back faces (proud along x)
        xf0, xf1 = LX + g * (hx0 - 0.25), LX + g * (hx1 - 0.25)
        V = [(xf0, LY - vy, zt), (xf0, LY + vy, zt), (xf1, LY + 0.35, zb), (xf1, LY - 0.35, zb)]
        add(f"{name}_v{'fb'[g < 0]}", bone, _plate(V, g * 0.65, 0), both=True)
        yf0, yf1 = LY + g * (hy0 - 0.25), LY + g * (hy1 - 0.25)
        V = [(LX - vx, yf0, zt), (LX + vx, yf0, zt), (LX + 0.35, yf1, zb), (LX - 0.35, yf1, zb)]
        add(f"{name}_v{'io'[g < 0]}", bone, _plate(V, g * 0.65, 1), both=True)


def _plate(quad, d, axis):
    """Thin plate: quad pushed outward by d along x (axis 0) or y (axis 1)."""
    V = [list(v) for v in quad] + [[v[0] + (d if axis == 0 else 0), v[1] + (d if axis == 1 else 0), v[2]] for v in quad]
    F = [[0, 1, 2, 3], [7, 6, 5, 4], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]]
    return _orient(V, F, [P] * 6)


# thigh rows 47-63 (front hw 3.5 -> 3.2, side hw 4.7 -> 4.2), gold V 4 px wide at the top
leg_seg("thigh", "thigh", FT(46.8), FB(63.3), 3.5, 4.7, 3.2, 4.2, 2.1, 2.6)
# gold knee (front rows 64-67 cols 56-60, side cols 6-11)
add("knee", "shin", box((XF(5.6), LY - 2.7, FB(67.4)), (XB(11.6), LY + 2.7, FT(63.6)), P, chamfer=0.8), both=True)
# shin rows 68-77: front cols 55-60, side cols 5-12; gold V 3 px
leg_seg("shin", "shin", FT(67.4), FB(77.4), 3.1, 3.9, 2.9, 3.6, 1.6, 1.7)
# red clawed feet: block rows 78-82 (front cols 53-61, side cols 5-15), claws front/outer/inner/back spur
_fy = LY - 0.4
add("foot", "foot", loft("z", [
    (Z_SOLE, rect(XF(5.2), XB(14.8), _fy - 4.4, _fy + 4.3, 1.2)),
    (FT(79), rect(XF(5.5), XB(14.5), _fy - 4.3, _fy + 4.2, 1.2)),
    (FT(77.8), rect(XF(6.8), XB(11.8), _fy - 2.8, _fy + 2.8, 0.8)),
], S), both=True)
for _k, (_dy, _x0, _x1) in enumerate(((0.0, XF(4.6), XF(7.5)), (-3.6, XF(5.4), XF(8.0)), (3.3, XF(5.4), XF(8.0)))):
    add(f"toe{_k}", "foot", prism("y", _fy + _dy - 0.8, _fy + _dy + 0.8,
                                  [(Z_SOLE + 0.4, _x0), (Z_SOLE + 0.4, _x1), (FB(83.0), _x0 - 0.6)], S), both=True)
add("spur", "foot", prism("y", _fy - 0.8, _fy + 0.8, [(Z_SOLE + 0.4, XB(12.5)), (Z_SOLE + 0.4, XB(15.2)),
                                                      (FB(82.8), XB(15.6))], S), both=True)

# ---------------------------------------------------------------- arms (right authored, mirrored)
# arm rows 17-24 (round tube r ~3.7) from the shoulder cap (col 46) to the wrist (col 9); gold rod along the
# middle (row 21 on front and back), gold top rod at row 18 (front), gold elbow collar cols 21-26
AZ, AXC = FR(20.6), XC(8.5)
# HD: each arm segment = two blue rods (top rows 17-19, bottom rows 22-24) with a flat gold bar between them
# (rows 19-22), gold brackets at the shoulder, elbow (cols 21-26) and wrist; round blue wrist cap
for _n, _b, _y0, _y1 in (("upper", "upperarm", YL(46.6), YC(23.5)), ("fore", "forearm", YC(25.5), YL(8.6))):
    for _k, (_zc, _r) in enumerate(((FR(18.2), 1.55), (FR(22.9), 1.65))):
        add(f"{_n}_rod{_k}", _b, loft("y", [(_y0, ell(_zc, AXC, _r, _r * 1.15, 8)), (_y1, ell(_zc, AXC, _r, _r * 1.15, 8))],
                                      T), both=True)
    add(f"{_n}_bar", _b, loft("y", [(_y0, rect(FB(22.0), FT(19.2), AXC - 1.2, AXC + 1.2, 0.3)),
                                    (_y1, rect(FB(22.0), FT(19.2), AXC - 1.2, AXC + 1.2, 0.3))], P), both=True)
for _n, _b, _c0, _c1 in (("elbow", "forearm", 21.0, 26.5), ("wrist_brk", "forearm", 9.0, 11.5)):
    add(_n, _b, box((AXC - 2.0, YL(_c0), FB(23.2)), (AXC + 2.0, YR(_c1), FT(17.8)), P if _n == "elbow" else T, chamfer=0.7), both=True)
# shoulder collar (upperarm bone, centred on the shoulder pivot y=17): overlaps the gold cap, the chest side and the
# arm rods, so the arm root never shows a gap
add("sho_collar", "upperarm", box((AXC - 2.8, YL(43.0), FB(21.8)), (AXC + 2.8, YR(50.0), FT(15.8)), P, chamfer=0.9), both=True)
# red claw hand: palm cols 5-8 rows 17-24 and FOUR prongs in a cross, curling out to col 0: up (to row 16) and
# down (to row 25) in the front view, forward and backward (side cols 1 / 14) in the end-on side view, where the
# near hand reads as a red 4-point star at rows 31-42
add("hand", "hand", box((AXC - 1.8, YL(4.6), FB(23.6)), (AXC + 1.8, YR(9.0), FT(17.4)), S, chamfer=0.7), both=True)
# ---- buried connectors (owner: no rods/pins poking out of balls and drums, round joints stay round; see har_clip_check.py)
def _conn(c, r, axis, hl, ch, sides=12, e=0.1):
    """Short plain cylinder (centre c, radius r, half-length hl along axis) on the HOST bone: from inside the host into the joint
    piece, radius <= half-width - 0.6, every vertex >= 0.6 px below the surface; the visible joint shapes are untouched."""
    i = "xyz".index(axis)
    a, b = c[(i + 1) % 3], c[(i + 2) % 3]
    return loft(axis, [(c[i] + t, [(a + rr * math.cos(2 * math.pi * (k + 0.5) / sides), b + rr * math.sin(2 * math.pi * (k + 0.5) / sides))
                                   for k in range(sides)]) for t, rr in ((-hl, r - e), (-hl + e, r), (hl - e, r), (hl, r - e))], ch)


# right side authored (y<0), mirrored by both=True; (host bone, axis, t0, t1, cross-section centre, radius, channel, both)
CONNECTORS = {
    'conn_knee_thigh': ('thigh', 'z', -8.807, -3.407, (-1.25, -3.95), 1.6, P, True),
    'conn_shin_foot': ('shin', 'z', -22.6, -17.0, (-1.6, -4.15), 1.5, T, True),
    'conn_spine_pelvis': ('spine', 'z', 9.9, 14.0, (-1.05, -0.2), 2.2, P, False),
    'conn_hand_wrist_brk': ('forearm', 'y', -54.87, -50.02, (38.305, -1.15), 1.1, S, True),
}
for _cn, (_bone, _ax, _t0, _t1, _ab, _r, _ch, _both) in CONNECTORS.items():
    _c = [0.0, 0.0, 0.0]
    _i = 'xyz'.index(_ax)
    _c[_i] = (_t0 + _t1) / 2
    _c[(_i + 1) % 3], _c[(_i + 2) % 3] = _ab
    add(_cn, _bone, _conn(tuple(_c), _r, _ax, abs(_t1 - _t0) / 2, _ch), both=_both)

# neck <-> chest (the shirt top ring sits lower since the back shoulder gap): buried pin on the chest bone, up into the neck
add("conn_neck_chest", "chest", _conn((XC(8.5), 0.0, (FT(21.0) + FT(14.0)) / 2), 2.2, "z", abs(FT(21.0) - FT(14.0)) / 2, P))

for _k, _poly in enumerate((((YL(4.8), FT(17.6)), (YL(4.8), FB(19.4)), (YL(2.0), FT(17.8)), (YL(0.0), FT(16.0))),
                            ((YL(4.8), FT(22.8)), (YL(4.8), FB(24.4)), (YL(1.0), FB(25.2)), (YL(2.4), FB(23.4))))):
    add(f"claw{_k}", "hand", prism("x", AXC - 0.8, AXC + 0.8, list(_poly), S), both=True)
for _k, _g in ((2, 1), (3, -1)):  # forward / backward prongs (prism along z, poly in (x, y))
    add(f"claw{_k}", "hand", prism("z", FB(21.9), FT(20.3), [(AXC + _g * 1.0, YL(4.8)), (AXC + _g * 2.6, YL(4.8)),
                                                           (AXC + _g * 7.2, YL(0.3)), (AXC + _g * 4.4, YL(1.6))], S),
        both=True)
