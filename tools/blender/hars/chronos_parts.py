"""Chronos (FIGHTR9) clean low-poly parts, rebuilt on the MECHLAB turntable (anim 24) like blueprints.

Chronos is a slim tube robot: a boxy inverted-trapezoid head with a small top cap and two round red eyes, one
straight horizontal arm bar of blue cylinders with gold rings (shoulder, elbow) and gold dome end caps, an
arched yoke bar on top of an OPEN V frame (two diagonal struts) holding a faceted red crystal, a bevelled
abdomen block, gold hip rings, round legs with gold knee and ankle rings, wedge feet. Very thin in depth.
Units = MECHLAB px, hull frame (x front, y = HAR's left = image right in the front view, z up). Front view f00
frame (96, 6), side f05 frame (149, 6) (same rows), turntable axis column 155.24 (chronos_hull.npz).
Rounded parts are cylinders/superellipse lofts; Chronos has no painted markings (eyes are red buttons). Right side authored (y < 0)
and mirrored. Checklist: docs/comparison/CHRONOS_DETAILS.md.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sculpt_clean import G, P, S, T, adder, rect  # noqa: E402
from sculpt_paint import ering, ploft  # noqa: E402

AX = 155.24
COS = math.cos(math.radians(15))


def YL(c):  # left edge of front col c
    return c + 96 - AX


def YR(c):
    return c + 97 - AX


def FT(r):  # top of front row r at x = 0
    return (60 - (6 + r)) / COS


def FB(r):
    return FT(r + 1)


def FR(r):
    return FT(r + 0.5)


def XF(c):  # front edge of side col c
    return AX - (149 + c)


def XB(c):
    return AX - (149 + c + 1)


Z_TOP = FT(0)
Z_CHIN = FR(9.0)
Z_NECK = FR(11.0)
Z_SHO = FR(16.0)
Z_WAIST = FR(40.0)
Z_HIPJ = FR(50.0)
Z_HIPL = FR(43.0)  # hip ball centre: leg bones start HERE (was row 50: thigh bone only 10 long, kicks fell 15 px short)
THIGH, SHIN = 18.0, 18.0  # sprite kick: thigh ~19-22, shin ~20-24; standing 18.5 / 16.5 (docs/comparison/CHRONOS_DETAILS.md)
Z_KNEE = Z_HIPL - THIGH
Z_ANKLE = Z_KNEE - SHIN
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
        f"thigh_{_s}": ((0, _g * Y_LEG, Z_HIPL), (0, _g * Y_LEG, Z_KNEE)),
        f"shin_{_s}": ((0, _g * Y_LEG, Z_KNEE), (0, _g * Y_LEG, Z_ANKLE)),
        f"foot_{_s}": ((0, _g * Y_LEG, Z_ANKLE), (4.0, _g * Y_LEG, Z_SOLE + 1.0)),
    })
# spinning crystal (owner): its own bone on the gem's vertical axis, turned at runtime by HarSpin (x_*_spin)
X_GEM = 0.4
BONES["x_chronos_spin"] = ((X_GEM, 0, FT(18.4)), (X_GEM, 0, FB(31.2)))

PARTS = []
add = adder(PARTS)
XC = -0.6  # body depth centre (side cols 2-11)


def zl(secs, ch=T, n=12, p=2.0, cy=0.0):
    """vertical loft of (z, x_front, x_back, half_width[, p]) sections."""
    return ploft("z", [(s[0], ering((s[1] + s[2]) / 2, cy, (s[1] - s[2]) / 2, s[3], n, s[4] if len(s) > 4 else p))
                       for s in secs], ch)


def yl(secs, ch=T, n=12, z=None, x=XC):
    """horizontal (y) loft of (y, radius) sections round (z, x)."""
    return ploft("y", [(y, ering(z, x, r, r, n)) for y, r in secs], ch)


# ---------------------------------------------------------------- head: boxy inverted trapezoid (rows 1-3 hw 8,
# rows 8-9 hw 5), side cols 2-11 (x 3.7..-5.3), chin recessed (rows 8-10 front col 4); small top cap row 0
# cols 57-60; red round eyes painted (S rows 4-6 cols 53-55 / 60-62)
# red round eye buttons (rows 4-6 cols 53-55 / 60-62), proud of the face
for _yc in (YL(54.5), YL(61.5)):
    add(f"eye{'r' if _yc < 0 else 'l'}", "head", ploft("x", [
        (2.4, ering(_yc, FR(4.8), 1.5, 1.5, 8)), (3.5, ering(_yc, FR(4.8), 1.4, 1.4, 8)),
        (3.9, ering(_yc, FR(4.8), 0.8, 0.8, 8))], G))
add("head", "head", zl([
    (FB(9.6), 1.6, -5.0, 4.8, 3.5),
    (FB(7.5), 3.0, -5.2, 5.6, 3.5),
    (FB(4.0), 3.3, -5.3, 7.0, 3.5),
    (FT(1.4), 3.3, -5.3, 8.0, 3.5),
    (FT(0.9), 2.6, -4.6, 7.2, 3.5),
], T, n=16))
add("head_cap", "head", zl([(FT(1.2), 1.0, -2.6, 2.0, 3.0), (FT(0.0), 0.6, -2.2, 1.7, 3.0)], T, n=8))
add("neck", "neck", zl([(FT(12.0), 1.0, -3.0, 3.6), (FT(9.5), 1.0, -3.0, 3.6)], T, n=10))

# ---------------------------------------------------------------- arched yoke bar between the shoulder rings
# (rows 11-19 cols 49-70: row 11 narrower = arched top), side cols 2-12
add("yoke", "chest", ploft("y", [
    (-10.6, ering(FR(15.6), XC, 4.2, 4.4, 12)),
    (-5.0, ering(FR(15.2), XC, 4.7, 4.6, 12)),
    (5.0, ering(FR(15.2), XC, 4.7, 4.6, 12)),
    (10.6, ering(FR(15.6), XC, 4.2, 4.4, 12)),
], T))
# open V frame: diagonal struts row 19 cols 44-51 -> row 25 cols 47-54 -> row 31 cols 52-57 (see-through gaps
# beside the crystal)
# round tubes like the yoke: shoulder ring (y -13, row 19) down to the abdomen (y -3.5, row 32)
_sa, _sb = (-0.8, -12.4, FR(18.6)), (-0.8, -3.6, FR(31.6))
add("strut", "chest", ploft("z", [
    (_sb[2] - 0.6, ering(_sb[0], _sb[1] + 0.25, 2.9, 3.0, 10)),
    (_sa[2], ering(_sa[0], _sa[1], 2.9, 3.4, 10)),
], T), both=True)
# faceted crystal (owner): a real gem hanging in the open frame, 8-sided crown + girdle + long pavilion point
# (row 18.4 table, girdle hw 6.3, point row 31), on its own spin bone; glow channel G (shared crystal/eye
# material: translucent-looking, fresnel rim, inner glow, hue from the secondary colour)
def _oct(r, z0=0.0):
    return ering(X_GEM, 0.0, r, r, 8, 2.0, math.pi / 8)


add("crystal", "x_chronos_spin", ploft("z", [
    (FB(31.2), _oct(0.15)),
    (FT(25.0), _oct(3.6)),
    (FT(20.0), _oct(6.2)),
    (FT(19.2), _oct(6.3)),
    (FT(18.4), _oct(4.4)),
], G, res=50.0))
# abdomen block rows 32-40: hw 11.5 at rows 32-35, 10.5 at rows 37-40; side cols 0-11 (bevelled front)
add("abdomen", "spine", zl([
    (FB(40.6), 4.2, -5.0, 10.4, 4.0),
    (FB(35.5), 5.0, -5.6, 11.2, 4.0),
    (FT(32.0), 4.6, -5.6, 11.6, 4.0),
], T, n=16))

# ---------------------------------------------------------------- arms: blue tubes rows 13-19 (r 3.4) with gold
# rings: shoulder cols 43-48 rows 12-20 (r 4.5), elbow cols 22-27, dome end cap cols 0-4
add("sho_ring", "shoulder", yl([(-10.2, 4.0), (-10.8, 4.6), (-15.6, 4.6), (-16.2, 4.0)], P, 12, Z_SHO), both=True)
add("upper_tube", "upperarm", yl([(-15.8, 3.4), (-31.5, 3.4)], T, 12, Z_SHO), both=True)
add("elb_ring", "upperarm", yl([(-31.0, 3.7), (-31.6, 4.1), (-36.6, 4.1), (-37.2, 3.7)], P, 12, Z_SHO), both=True)
add("fore_tube", "forearm", yl([(-36.8, 3.4), (-54.6, 3.3)], T, 12, Z_SHO), both=True)
add("end_cap", "hand", yl([(-54.2, 3.4), (-54.8, 4.4), (-57.0, 4.9), (-58.8, 4.0), (-59.8, 2.0)], P, 12, Z_SHO),
    both=True)

# ---------------------------------------------------------------- legs (centre y 4.5): gold hip ring rows 41-45
# (r 4.9), thigh rows 45-57 (r 4.2), knee ring rows 58-62 (r 4.6), shin rows 63-74 (r 3.5 -> 3.1),
# ankle ring rows 75-76, wedge foot rows 77-80 (side cols 1-11, toe forward)
def leg_z(secs, ch, n=12):
    return ploft("z", [(z, ering(XC + 0.2, -Y_LEG, r, r, n)) for z, r in secs], ch)


add("hip_ring", "thigh", leg_z([(FB(46.4), 3.4), (FB(45.4), 4.8), (FB(43.5), 5.4), (FT(42.0), 5.0), (FT(40.8), 3.6)], P),
    both=True)  # gold hip balls (round from the back)
add("thigh", "thigh", leg_z([(FB(58.5), 4.0), (FB(50.0), 4.2), (FT(45.5), 4.5)], T), both=True)
add("knee_ring", "shin", leg_z([(Z_KNEE - 2.6, 4.1), (Z_KNEE - 2.1, 4.6), (Z_KNEE + 2.0, 4.6), (Z_KNEE + 2.5, 4.2)], P),
    both=True)
add("shin", "shin", leg_z([(Z_ANKLE + 1.2, 3.1), (Z_KNEE - 6.0, 3.3), (Z_KNEE - 2.0, 3.6)], T), both=True)
add("ankle_ring", "foot", leg_z([(Z_ANKLE - 1.2, 3.5), (Z_ANKLE - 0.8, 3.9), (Z_ANKLE + 1.2, 3.9), (Z_ANKLE + 1.5, 3.5)], P),
    both=True)
_ft = [(-5.2, -3.6), (2.0, -4.0), (5.6, 0.0), (2.0, 4.0), (-5.2, 3.6)]
add("foot", "foot", ploft("z", [
    (FB(79.6), [(x, -Y_LEG + y) for x, y in _ft]),
    (FB(78.2), [(x * 0.98, -Y_LEG + y * 1.05) for x, y in _ft]),
    (FT(77.0), [(x * 0.7 - 0.6, -Y_LEG + y * 0.85) for x, y in _ft]),
], T), both=True)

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
    'conn_foot_shin': ('shin', 'z', -26.818, -21.418, (-0.4, -4.5), 1.6, S, True),
    'conn_end_cap_fore_tube': ('forearm', 'y', -57.22, -51.82, (38.823, -0.6), 1.6, S, True),
    'conn_elb_ring_fore_tube': ('forearm', 'y', -39.6, -34.2, (38.823, -0.6), 1.6, S, True),
    'conn_sho_ring_upper_tube': ('upperarm', 'y', -18.6, -13.2, (38.823, -0.6), 1.6, S, True),
    'conn_neck_yoke': ('neck', 'z', 41.091, 45.401, (-1.0, 0.0), 1.3, S, False),
    'conn_abdomen_strut': ('chest', 'z', 19.757, 25.157, (-0.8, -4.586), 1.5, S, True),
    'conn_knee_ring_thigh': ('thigh', 'z', -7.65, -2.25, (-0.4, -4.5), 1.6, S, True),
    'conn_head_neck': ('neck', 'z', 44.132, 47.942, (-1.0, 0.0), 1.3, S, False),
}
for _cn, (_bone, _ax, _t0, _t1, _ab, _r, _ch, _both) in CONNECTORS.items():
    _c = [0.0, 0.0, 0.0]
    _i = 'xyz'.index(_ax)
    _c[_i] = (_t0 + _t1) / 2
    _c[(_i + 1) % 3], _c[(_i + 2) % 3] = _ab
    add(_cn, _bone, _conn(tuple(_c), _r, _ax, abs(_t1 - _t0) / 2, _ch), both=_both)

# EOF_MARK
