"""Gargoyle (FIGHTR8) clean low-poly parts, rebuilt from the MECHLAB turntable (anim 23) like blueprints.

Edit by hand. Units = MECHLAB px, hull frame (x front, y = HAR's left = image right in the front view, z up).
Turntable axis column 156.0 (gargoyle_hull.npz). Exact MECHLAB projection (ortho, camera 15 deg down):
    front f00: screen col = AX + y, screen row = 60 - z cos15 + x sin15   (frame x 95, y 1)
    side  f05: screen col = AX - x, screen row = 60 - z cos15 + y sin15   (frame x 138, y 0; sees the left side)
    back  f10: screen col = AX - y, screen row = 60 - z cos15 - x sin15   (frame x 94, y 10)
so the swept-back wings sit ~10 rows higher in the front view than in the back view; wing points are solved
from the front + back rows (x from the row difference, z from the mean).
Channels (default scheme): T = blue body/spars, P = gold wing membranes and head side panel, S = red (beak,
crest, wing claws, pincers, rib grilles, elbow/knee discs, talons).

Gargoyle from the sprite (checklist in docs/comparison/GARGOYLE_DETAILS.md):
- head: long blue hood pointing forward with a red beak/jaw under the front, a thin red crest blade along the
  top, a red rim round the back, gold side panel;
- torso: blue chest tapering to a narrow waist, a red ribbed grille plate hanging under each arm;
- wings: big bat wings rooted on the back, spread up-out and swept far back: gold membranes (two panels) on blue
  spars (leading spar with a joint at the top, finger ribs down to the trailing edge), a red curved claw on the
  top joint, a red claw at the outer tip, a red 'thumb' horn rising from the wing root;
- arms: thin straight blue rods with a red disc at the elbow and shoulder, red C-shaped pincers;
- legs: thin blue limbs in an A stance with red knee discs, feet = three red talons fanned forward + heel spur.
Right-side parts are authored (y < 0) and mirrored.
"""
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sculpt_clean import P, S, T, W, _orient, adder, box, joint, loft, prism  # noqa: E402,F401
from sculpt_clean import rect as _rect  # noqa: E402

AX = 156.0
C15, S15 = math.cos(math.radians(15)), math.sin(math.radians(15))


def rect(a0, a1, b0, b1, ch_a=0.0, ch_b=None):  # order-free
    return _rect(min(a0, a1), max(a0, a1), min(b0, b1), max(b0, b1), ch_a, ch_b)


def FY(c):  # front frame column (centre) -> y
    return c + 95.5 - AX


def FZ(r, x=0.0):  # front frame row (centre) -> z for a point at depth x
    return (60 - (r + 1.5) + x * S15) / C15


def SX(c):  # side frame column (centre) -> x
    return AX - (138.5 + c)


def SZ(r, y=0.0):  # side frame row (centre) -> z for a point at lateral y
    return (60 - (r + 0.5) + y * S15) / C15


def ell(ca, cb, ra, rb, n=8, rot=0.5):
    return [(ca + ra * math.cos(2 * math.pi * (k + rot) / n), cb + rb * math.sin(2 * math.pi * (k + rot) / n))
            for k in range(n)]


def tube(p0, p1, r0, r1, ch=T, n=6):
    """Straight frustum/cone between two points (any direction); r1 ~ 0 gives a cone."""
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


def slab(poly, th, ch):
    """Thin closed slab from a (near planar) 3D polygon, thickness th along its mean normal."""
    Q = np.asarray(poly, float)
    k = len(Q)
    c = Q.mean(0)
    n = sum(np.cross(Q[i] - c, Q[(i + 1) % k] - c) for i in range(k))
    n = n / np.linalg.norm(n) * th / 2
    V = [list(q - n) for q in Q] + [list(q + n) for q in Q]
    F = [list(range(k)), [k + i for i in range(k)][::-1]] + [[i, (i + 1) % k, k + (i + 1) % k, k + i] for i in range(k)]
    return _orient(V, F, [ch] * len(F))


def claw(pts, r0, ch=S, n=6):
    """Curved horn/claw: chain of frusta through pts, radius r0 tapering to a point."""
    out = []
    m = len(pts) - 1
    for k in range(m):
        out.append(tube(pts[k], pts[k + 1], r0 * (1 - k / m) + 0.05, r0 * (1 - (k + 1) / m), ch, n))
    return out


# ---------------------------------------------------------------- key heights (side rows: centre line, y = 0)
Z_TOP = SZ(10.5)
Z_CHIN = SZ(21.5)
Z_NECK = SZ(23.0)
Z_SHO = FZ(34.0, 0.5)   # arm rod: front rows 33-35
Z_WAIST = SZ(41.0)
Z_HIPJ = SZ(48.0)
Z_KNEE = FZ(61.5, 1.0)
Z_ANKLE = FZ(76.5, 1.5)
Z_SOLE = FZ(88.5, 6.0)
ARM_X = SX(17.0)        # end-on near pincer in the side view at col 17
Y_SHO, Y_ELB, Y_WRI, Y_HAND = 12.0, 35.5, 50.5, 58.0
HIP_Y, KNEE_Y, ANK_Y = 3.0, 6.0, 9.2
LEG_X = SX(16.5)

# wing points (right wing, y < 0), solved from the front/back views (see module doc)
R1 = (-4.0, -9.0, 35.5)    # root, top (behind the shoulder)
R2 = (-5.0, -8.0, 16.0)    # root, bottom
W1 = (-15.5, -27.0, 47.6)  # leading-spar joint (top claw)
W2 = (-34.0, -51.0, 38.0)  # outer tip, top
W3 = (-42.0, -48.0, 22.3)  # outer tip, bottom
W4 = (-22.0, -28.5, 23.8)  # trailing edge, middle

BONES = {
    "pelvis": ((LEG_X, 0, SZ(51.0)), (LEG_X, 0, Z_HIPJ)),
    "spine": ((LEG_X, 0, Z_HIPJ), (3.0, 0, Z_WAIST)),
    "chest": ((3.0, 0, Z_WAIST), (3.0, 0, Z_NECK)),
    "neck": ((3.0, 0, Z_NECK), (4.0, 0, Z_CHIN)),
    "head": ((4.0, 0, Z_CHIN), (4.0, 0, Z_TOP)),
}
for _s, _g in (("r", -1), ("l", 1)):
    BONES.update({
        f"shoulder_{_s}": ((ARM_X, _g * 5.0, Z_SHO + 1.0), (ARM_X, _g * Y_SHO, Z_SHO)),
        f"upperarm_{_s}": ((ARM_X, _g * Y_SHO, Z_SHO), (ARM_X, _g * Y_ELB, Z_SHO)),
        f"forearm_{_s}": ((ARM_X, _g * Y_ELB, Z_SHO), (ARM_X, _g * Y_WRI, Z_SHO)),
        f"hand_{_s}": ((ARM_X, _g * Y_WRI, Z_SHO), (ARM_X, _g * Y_HAND, Z_SHO)),
        # wing chain on the shoulder blade: wing_root (R1 -> W1 leading spar), wing_mid (W1 -> W2), wing_tip (W2 -> W3);
        # x_gargoyle_wing keeps its old name/extent and rides on wing_root (inner part of the old rigid wing)
        f"wing_root_{_s}": ((R1[0], _g * 4.0, 30.0), (W1[0], _g * -W1[1], W1[2])),
        f"wing_mid_{_s}": ((W1[0], _g * -W1[1], W1[2]), (W2[0], _g * -W2[1], W2[2])),
        f"wing_tip_{_s}": ((W2[0], _g * -W2[1], W2[2]), (W3[0], _g * -W3[1], W3[2])),
        f"x_gargoyle_wing_{_s}": ((R1[0], _g * 4.0, 30.0), (W2[0], _g * -W2[1], W2[2])),
        f"thigh_{_s}": ((LEG_X, _g * HIP_Y, Z_HIPJ), (LEG_X - 0.5, _g * KNEE_Y, Z_KNEE)),
        f"shin_{_s}": ((LEG_X - 0.5, _g * KNEE_Y, Z_KNEE), (LEG_X, _g * ANK_Y, Z_ANKLE)),
        f"foot_{_s}": ((LEG_X, _g * ANK_Y, Z_ANKLE), (LEG_X + 8.0, _g * ANK_Y, Z_SOLE + 2.0)),
    })

PARTS = []
_add = adder(PARTS)
# wing geometry is split over the independent wing bones (same shapes as before, so the rest pose is unchanged):
# parts not listed stay on x_gargoyle_wing (rides on wing_root, the inner wing)
_WING_BONE = {n: "wing_mid" for n in ("membrane_mid", "finger_b", "finger_c", "joint_w1", "top_claw0", "top_claw1",
                                      "top_claw2", "top_claw3", "rib3", "rib4")}
_WING_BONE.update({n: "wing_tip" for n in ("membrane_out", "spar1", "edge", "edge2", "finger_a")})


def add(name, bone, part, both=False):
    if bone == "x_gargoyle_wing":
        bone = _WING_BONE.get(name, bone)
    _add(name, bone, part, both)


# ---------------------------------------------------------------- head: long hood, side cols 0-20 rows 11-21,
# front cols 54-67 (hw 6.5); red beak/jaw side rows 15-20 cols 0-9; gold side panel side rows 12-18 cols 13-19
add("head", "head", loft("x", [   # elongated hood: tall at the back, sloping down to a narrow forward tip (sprite top edge slopes ~3 px)
    (SX(20.5), ell(0.0, 45.6, 5.2, 4.8, 10)),
    (SX(16.5), ell(0.0, 46.4, 5.8, 4.8, 10)),
    (SX(10.0), ell(0.0, 46.8, 3.8, 3.0, 10)),
    (SX(5.0), ell(0.0, 46.4, 2.5, 2.0, 10)),
    (SX(1.5), ell(0.0, 45.6, 1.4, 1.3, 10)),
], T))
# red beak/jaw: thin blade raised ~2 px, runs along the lower front of the hood
add("beak", "head", loft("x", [
    (SX(14.0), [(-5.0, SZ(18.6)), (5.0, SZ(18.6)), (4.6, SZ(17.4)), (-4.6, SZ(17.4))]),
    (SX(6.0), [(-3.2, SZ(18.2)), (3.2, SZ(18.2)), (2.6, SZ(17.0)), (-2.6, SZ(17.0))]),
    (SX(-0.3), [(-0.8, SZ(17.6)), (0.8, SZ(17.6)), (0.8, SZ(16.6)), (-0.8, SZ(16.6))]),
], S))
# gold side panel: rear wedge, high at the back, tapering forward-down
add("cheek", "head", prism("y", -5.7, -4.7, [(SZ(12.0), SX(11.5)), (SZ(12.0), SX(19.4)), (SZ(19.0), SX(19.4)),
                                             (SZ(17.0), SX(17.0))], P), both=True)
add("crest", "head", prism("y", -0.8, 0.8, [(SZ(14.0), SX(8.5)), (SZ(11.2), SX(10.0)), (SZ(10.8), SX(14.0)),
                                            (SZ(11.0), SX(19.8)), (SZ(13.0), SX(21.0)), (SZ(19.5), SX(21.2)), (SZ(19.5), SX(20.0)), (SZ(14.0), SX(19.6))], S))
# (no red rim: the back view shows a blue head; the side view red column at col 20 is the crest running down
# the back of the head)

# ---------------------------------------------------------------- torso: side cols 5-21, front chest cols 50-71
# (hw 10.5) rows 25-31 tapering to the waist (hw 4) rows 40-47
add("neck", "neck", loft("z", [(SZ(24.0), ell(3.5, 0.0, 4.0, 4.0, 8)), (SZ(20.5), ell(3.8, 0.0, 3.4, 3.4, 8))], T))
add("chest", "chest", loft("z", [   # barrel chest (sprite: ~24 px wide at the shoulders, leaning forward), see GARGOYLE_DETAILS.md
    (SZ(41.0), rect(SX(8.0), SX(20.5), -4.6, 4.6, 1.5)),
    (SZ(36.0), rect(SX(5.5), SX(21.0), -8.0, 8.0, 2.4)),
    (SZ(31.0), rect(SX(3.5), SX(21.5), -11.0, 11.0, 3.0)),
    (SZ(27.0), rect(SX(3.0), SX(21.5), -12.0, 12.0, 3.2)),
    (SZ(24.5), rect(SX(4.5), SX(20.5), -10.5, 10.5, 3.0)),
    (SZ(22.5), rect(SX(8.0), SX(18.5), -6.0, 6.0, 2.0)),
], T))
# white rib slats: thin plates across the chest front (sprite: pale horizontal slats on the barrel)
for _k, (_r, _hw) in enumerate(((25.5, 8.5), (28.0, 10.5), (30.5, 10.0), (33.0, 8.0))):
    _xf = SX(3.3 + 0.35 * (_r - 28.0) * 0.0)
    _xs = float(np.interp(_r, [22.5, 24.5, 27.0, 31.0, 36.0], [SX(8.0), SX(4.5), SX(3.0), SX(3.5), SX(5.5)]))  # chest front at this row
    add(f"rib{_k}", "chest", box((min(_xf, _xs) - 1.6, -_hw, SZ(_r) - 0.55), (_xf + 0.7, _hw, SZ(_r) + 0.55), W, 0.3))  # back face sunk into the chest (flat decal)
add("abdomen", "spine", loft("z", [
    (SZ(49.0), rect(SX(11.0), SX(20.0), -4.4, 4.4, 1.4)),
    (SZ(44.0), rect(SX(9.5), SX(20.5), -4.2, 4.2, 1.4)),
    (SZ(40.5), rect(SX(8.5), SX(20.5), -4.4, 4.4, 1.4)),
], T))
# red ribbed grille under each arm: plate in the y-z plane (side cols 15-19), front rows 33-48: from the chest
# side (y -13..-5 at row 33) down to the waist (y -7..-4 at row 47); blue backing with 4 red diagonal slats
_gx0, _gx1 = SX(19.0), SX(15.0)
add("grille", "chest", prism("x", _gx0, _gx1, [(-4.4, FZ(32.0)), (-13.0, FZ(32.5)), (-7.5, FZ(47.5)), (-4.2, FZ(47.5))], S),
    both=True)
for _k in range(6):  # gill ribs: flat painted-style slats flush on the grille (sprite: ~6 fine diagonal lines)
    _f0, _f1 = 0.1 + 0.145 * _k, 0.14 + 0.145 * _k
    _a0 = (-4.4 + (-13.0 + 4.4) * _f0, FZ(32.0 + 15.5 * (1 - _f0)) )
    add(f"slat{_k}", "chest", prism("x", _gx0 - 0.4, _gx1 + 0.4,
                                    [(-4.4, FZ(47.5 - 12.0 * _f0)), (-4.4 - 8.0 * (1 - _f0) * 0.9, FZ(32.5 + 2.0 * _f0)),
                                     (-4.4 - 8.0 * (1 - _f1) * 0.9, FZ(32.5 + 2.0 * _f1)), (-4.4, FZ(47.5 - 12.0 * _f1))], T),
        both=True)

# ---------------------------------------------------------------- arms: thin rods (front rows 33-35), red discs
# at the shoulder (cols 48-50) and elbow (cols 24-26, rows 31-38), C-shaped red pincers (cols 0-9, rows 30-38)
add("upperarm", "upperarm", loft("y", [(-9.5, ell(Z_SHO, ARM_X, 1.6, 1.6, 6)), (-Y_ELB, ell(Z_SHO, ARM_X, 1.5, 1.5, 6))], T),
    both=True)
add("forearm", "forearm", loft("y", [(-Y_ELB, ell(Z_SHO, ARM_X, 1.5, 1.5, 6)), (-Y_WRI - 0.5, ell(Z_SHO, ARM_X, 1.4, 1.4, 6))],
                               T), both=True)
add("elbow", "forearm", joint((ARM_X, FY(25.0), Z_SHO), 3.8, "y", S, sides=8, hl=1.3), both=True)
add("sho_disc", "upperarm", joint((ARM_X, FY(49.0), Z_SHO), 2.6, "y", S, sides=8, hl=1.0), both=True)
# small pincers (sprite R5: thin red C hooking outward-up, ~9 px long): small wrist block overlapping the forearm end
# + two slim tapered claw lobes, the upper one hooking up at the tip, the lower one curling up slightly
add("wrist", "hand", box((ARM_X - 1.5, -Y_WRI - 2.6, Z_SHO - 1.6), (ARM_X + 1.5, -Y_WRI + 1.8, Z_SHO + 1.6), S, 0.6),
    both=True)
for _j, _hp in enumerate((
        [(ARM_X, -Y_WRI - 1.0, Z_SHO + 0.8), (ARM_X, -Y_WRI - 4.0, Z_SHO + 1.8), (ARM_X, -Y_WRI - 7.0, Z_SHO + 3.2),
         (ARM_X, -Y_WRI - 8.6, Z_SHO + 6.0)],
        [(ARM_X, -Y_WRI - 1.0, Z_SHO - 0.8), (ARM_X, -Y_WRI - 4.0, Z_SHO - 2.0), (ARM_X, -Y_WRI - 7.0, Z_SHO - 2.4),
         (ARM_X, -Y_WRI - 9.0, Z_SHO - 0.6)])):
    for _k, _prt in enumerate(claw(_hp, 1.3, S, 8)):
        add(f"pincer{_j}_{_k}", "hand", _prt, both=True)

# ---------------------------------------------------------------- legs: thin, A stance (front: hip cols 56-60,
# knee cols 54-57, ankle cols 51-53; side: thigh cols 12-20 -> shin cols 14-19)
add("hip", "pelvis", joint((LEG_X, -HIP_Y, Z_HIPJ + 0.5), 2.6, "y", T, sides=8, hl=2.4), both=True)
add("thigh", "thigh", loft("z", [
    (Z_KNEE + 1.5, rect(LEG_X - 3.6, LEG_X + 3.0, -KNEE_Y - 2.3, -KNEE_Y + 2.3, 1.2)),
    (Z_HIPJ, rect(LEG_X - 4.6, LEG_X + 4.4, -HIP_Y - 2.7, -HIP_Y + 2.7, 1.4)),
], T), both=True)
# knee block: overlaps thigh end and shin start (>= 1.5 px both ways)
add("knee", "shin", joint((LEG_X - 0.5, -KNEE_Y, Z_KNEE), 3.0, "y", T, sides=8, hl=3.0), both=True)
for _n, _dy in (("knee_out", -3.8), ("knee_in", 3.4)):
    add(_n, "shin", joint((LEG_X - 0.5, -KNEE_Y + _dy, Z_KNEE + 0.3), 1.6, "y", S, sides=8, hl=0.7), both=True)
# digitigrade shin: knee -> hock (swept back, 1.8 px) -> ankle; thicker than before (+~25% volume)
_ZH = Z_KNEE + (Z_ANKLE - Z_KNEE) * 0.55   # hock height
_YH = KNEE_Y + 0.55 * (ANK_Y - KNEE_Y)
_HX = LEG_X - 2.2                           # hock bend: the heel sits behind the knee/ankle line
add("shin", "shin", loft("z", [
    (Z_ANKLE, rect(LEG_X - 3.0, LEG_X + 3.0, -ANK_Y - 1.9, -ANK_Y + 1.9, 1.0)),
    (_ZH, rect(_HX - 3.0, _HX + 2.8, -_YH - 2.1, -_YH + 2.1, 1.0)),
    (Z_KNEE - 1.5, rect(LEG_X - 3.6, LEG_X + 3.0, -KNEE_Y - 2.2, -KNEE_Y + 2.2, 1.0)),
], T), both=True)
# hock block: a bulge at the bend, overlaps shin above and below
add("hock", "shin", joint((_HX - 0.6, -_YH, _ZH), 2.8, "y", T, sides=8, hl=2.8), both=True)
# feet: three red talons fanned forward (front: crescent cols 43-57 rows 78-88; side: talons to col 5),
# heel spur behind
_ank = np.array([LEG_X + 0.5, -ANK_Y, Z_ANKLE - 1.5])
add("ankle", "foot", joint(tuple(_ank), 2.0, "y", T, sides=8, hl=2.2), both=True)
# crescent/fan foot (sprite R7): a small hub pad under the ankle + three slim tapered claws that fan out, sweep
# down and curl UP/forward at the tips (front view: red U with up-curled tips; side view: fan reaching forward)
_zp = Z_ANKLE - 1.2
_fx, _fy, _fz = LEG_X + 0.5, -ANK_Y, _zp - 2.0
_CL = (
    [(_fx + 1.0, _fy - 1.0, _fz), (_fx + 3.0, _fy - 4.2, _fz - 3.5), (_fx + 5.0, _fy - 7.0, _fz - 5.0),
     (_fx + 6.5, _fy - 7.8, _fz - 3.0)],
    [(_fx + 1.5, _fy, _fz - 3.0), (_fx + 6.0, _fy, _fz - 5.0), (_fx + 10.5, _fy, _fz - 6.0), (_fx + 13.0, _fy, _fz - 4.5)],
    [(_fx + 1.0, _fy + 1.0, _fz), (_fx + 3.0, _fy + 4.2, _fz - 3.5), (_fx + 5.0, _fy + 7.0, _fz - 5.0),
     (_fx + 6.5, _fy + 7.8, _fz - 3.0)])
for _k, _c in enumerate(_CL):
    for _j, _prt in enumerate(claw(_c, 0.9, S, 8)):
        add(f"talon{_k}_{_j}", "foot", _prt, both=True)
# web: thin crescent shell (smile-shaped in the front view, tips curled up) filling the fan between the claws
def _arc(hw, zc, th, rise):
    up = [(_fy + hw * u, zc + rise * u * u) for u in (-1.0, -0.5, 0.0, 0.5, 1.0)]
    return up + [(y, z - th) for y, z in reversed(up)]


add("foot_web", "foot", loft("x", [
    (_fx + 0.3, _arc(4.6, _fz - 2.0, 0.9, 3.0)),
    (_fx + 3.5, _arc(6.2, _fz - 4.0, 0.9, 4.6)),
    (_fx + 6.5, _arc(6.6, _fz - 4.4, 0.9, 5.0)),
], S), both=True)
# ankle spur / spine: long curved blue horn from the ankle sweeping back and down (sprite back view: blue spike
# 4-5 px below the foot pad), rooted inside the ankle disc
for _j, _prt in enumerate(claw([tuple(_ank), tuple(_ank + [-3.0, 0, -1.0]), tuple(_ank + [-6.0, 0, -3.5]),
                                tuple(_ank + [-8.0, 0, -8.0])], 1.7, T, 8)):
    add(f"spur_{_j}", "foot", _prt, both=True)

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
    'conn_neck_head': ('head', 'z', 37.402, 45.152, (4.0, -0.5), 1.6, T, False),
    'conn_abdomen_chest': ('chest', 'z', 16.65, 22.05, (3.0, 0.0), 1.6, T, False),
    'conn_hip_thigh': ('thigh', 'z', 7.462, 12.862, (1.0, -3.5), 1.3, T, True),
    'conn_ankle_shin': ('shin', 'z', -19.785, -16.605, (2.5, -7.05), 1.6, T, True),
    'conn_wrist_forearm': ('forearm', 'y', -51.72, -46.32, (25.498, 0.5), 0.6, S, True),
}
for _cn, (_bone, _ax, _t0, _t1, _ab, _r, _ch, _both) in CONNECTORS.items():
    _c = [0.0, 0.0, 0.0]
    _i = 'xyz'.index(_ax)
    _c[_i] = (_t0 + _t1) / 2
    _c[(_i + 1) % 3], _c[(_i + 2) % 3] = _ab
    add(_cn, _bone, _conn(tuple(_c), _r, _ax, abs(_t1 - _t0) / 2, _ch), both=_both)

# ---------------------------------------------------------------- wings (x_gargoyle_wing): gold membranes on blue
# spars; leading spar R1 -> W1 -> W2, finger ribs from W1 to the trailing edge
# Membrane outline (back view f10 rows 9-43): the outer panel reaches the frame edge (back col 120 -> y ~ -55
# averaged with the front view, the turntable has some perspective), and the trailing edge is SCALLOPED: finger
# tips at back cols ~110/90/75 (rows 39/36/38) with notches between them (cols ~96/83, rows 29/33).
W5 = (-40.0, -53.0, 30.0)    # outer edge, middle (front view wants ~-49, back ~-58: compromise)
TA = (-42.0, -49.5, 21.0)    # finger tip, outer (= trailing corner)
N1 = (-27.0, -34.5, 28.5)    # notch
TB = (-22.0, -28.0, 20.4)    # finger tip, middle
N2 = (-16.0, -21.5, 21.8)    # notch
TC = (-10.0, -14.0, 14.6)    # finger tip, inner
_W = {k: np.array(v) for k, v in dict(R1=R1, R2=R2, W1=W1, W2=(-34.0, -51.5, 38.0), W5=W5, TA=TA, N1=N1, TB=TB,
                                      N2=N2, TC=TC).items()}
# 8 rib tips along the trailing edge (7 strips), notches pulled 8% toward W1 -> scalloped edge; strips are thin
# gold shells between thick blue ribs (sprite: ~7 ribs, deep chevron scallops, wide blue spars)
_tips = [_W["W2"], _W["W5"], _W["TA"], (_W["TA"] + _W["TB"]) / 2, _W["TB"], (_W["TB"] + _W["TC"]) / 2, _W["TC"], _W["R2"]]
_GF = 0.12   # gold starts this fraction of the way from the W1 hub to the trailing edge (blue panel near the root)
_RIBW = 0.84  # lateral shrink of the gold panels toward their centre line (thicker blue ribs between them)
for _k in range(7):
    _nt = (_tips[_k] + _tips[_k + 1]) / 2
    _nt = _nt + (_W["W1"] - _nt) * 0.05
    _bn = "wing_tip" if _k < 3 else ("wing_mid" if _k < 5 else "x_gargoyle_wing")
    _c0 = (_tips[_k] + _nt + _tips[_k + 1]) / 3
    _g = lambda q: _c0 + (q - _c0) * _RIBW
    _in = lambda q: _W["W1"] + (q - _W["W1"]) * _GF
    _ta, _tn, _tb = _g(_tips[_k]), _g(_nt), _g(_tips[_k + 1])
    for _h, (_p, _q) in enumerate(((_ta, _tn), (_tn, _tb))):
        _add(f"strip{_k}{'ab'[_h]}", _bn, slab([_in(_p), _p, _q], 1.0, P), both=True)
        _add(f"strip{_k}{'ab'[_h]}x", _bn, slab([_in(_p), _q, _in(_q)], 1.0, P), both=True)
    _add(f"panel{_k}a", _bn, slab([_W["W1"], _in(_tips[_k]), _nt], 1.0, T), both=True)
    _add(f"panel{_k}b", _bn, slab([_W["W1"], _nt, _in(_tips[_k + 1])], 1.0, T), both=True)
_add("strip_root", "wing_root", slab([_W["R1"], _W["W1"], _W["R2"]], 1.0, T), both=True)
for _k, _q in enumerate(_tips):
    _add(f"rib{_k}", "wing_tip" if _k < 3 else ("wing_mid" if _k < 6 else "x_gargoyle_wing"), tube(_W["W1"], _q, 1.3, 0.7, T), both=True)
for _n, (_a, _b, _r) in dict(spar0=("R1", "W1", 2.0), spar1=("W1", "W2", 1.5), edge=("W2", "W5", 1.0),
                             edge2=("W5", "TA", 0.9)).items():
    _add(_n, "wing_root" if _n == "spar0" else "wing_tip", tube(_W[_a], _W[_b], _r, _r * 0.7, T, n=8), both=True)
# leading-edge spikes (sprite: red hooks along the top spar)
for _k, _t in enumerate((0.35, 0.7)):
    _c = _W["R1"] + (_W["W1"] - _W["R1"]) * _t
    for _j, _prt in enumerate(claw([tuple(_c), tuple(_c + [-1.0, -1.0, 3.0]), tuple(_c + [-2.0, -2.5, 5.5])], 1.0)):
        _add(f"spike{_k}_{_j}", "x_gargoyle_wing", _prt, both=True)
_c = _W["W2"]
for _j, _prt in enumerate(claw([tuple(_c), tuple(_c + [-2.0, -2.0, 2.5]), tuple(_c + [-5.0, -3.0, 4.0])], 1.2)):
    _add(f"spike_tip_{_j}", "wing_tip", _prt, both=True)
add("joint_w1", "x_gargoyle_wing", joint(tuple(_W["W1"]), 2.0, "x", T, sides=8, hl=1.6), both=True)
# red claws: top joint (front rows 0-8 cols 34 -> 23: curls up and out), outer tip, thumb horn at the root
_c = _W["W1"]
for _j, _prt in enumerate(claw([tuple(_c), tuple(_c + [-1.0, -3.0, 4.5]), tuple(_c + [-2.0, -7.5, 8.0]),
                                tuple(_c + [-2.5, -11.0, 9.0])], 1.8)):
    add(f"top_claw{_j}", "x_gargoyle_wing", _prt, both=True)
# (the red bits beside the wing tips in the back view are the hands, not wing claws)
_c = np.array([-2.0, -13.0, 27.5])
for _j, _prt in enumerate(claw([tuple(_c), tuple(_c + [-1.5, -8.0, 4.5]), tuple(_c + [-3.0, -16.0, 7.5]),
                                tuple(_c + [-4.0, -23.0, 7.0])], 1.6)):
    add(f"thumb{_j}", "x_gargoyle_wing", _prt, both=True)
# wing root pin (chest bone): the first spar and the root plate only touch the chest back (thin plate + tube, gap 0.17), no pin fits with margin 0.6;
# a 1 px pin runs from deep inside the chest into the spar cap, visible as a 1 px stub at the root edge
add("conn_wingroot_chest", "chest", tube(np.array([-1.0, -9.0, 35.4]), np.array([-5.4, -9.0, 35.4]), 1.0, 1.0, T, n=8), both=True)
add("conn_thumb_upperarm", "upperarm", tube(np.array([-1.0, -13.0, 25.3]), np.array([-1.2, -13.0, 27.6]), 0.45, 0.45, T, n=8), both=True)  # thumb horn root <-> upper arm
