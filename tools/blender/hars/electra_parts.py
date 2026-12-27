"""Electra (FIGHTR4) clean low-poly parts, measured on the MECHLAB turntable (anim 19) like blueprints.

Edit by hand. Units = MECHLAB px, hull frame (x front, y = HAR's left = image right in the front view, z up).
Front view f00 at frame (85, 8), side view f05 at frame (145, 6) (side row s = front row s - 2), turntable axis
column 155.61 (electra_hull.npz).
Electra is sharp and flat-faceted: a cream V crown with a red nose wedge, a blue inverted-triangle chest with
up-swept shoulder fins over a larger cream inverted triangle (flanks + pelvis V), cream tapering arm rods ending
in red lightning-bolt forearms, and red spike legs with outer fins and splayed pointed feet.
Right-side parts are authored (y < 0, image left in the front view) and mirrored to the left.
"""
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sculpt_clean import F, P, S, T, adder, apply_tune, box, group_of, joint, load_tune, loft, prism, rect  # noqa: E402,F401

AX = 155.61
COS = math.cos(math.radians(15))


def YL(c):
    return c + 85 - AX


def YR(c):
    return c + 86 - AX


def FT(r):
    return (60 - (8 + r)) / COS


def FB(r):
    return FT(r + 1)


def FR(r):
    return FT(r + 0.5)


def XF(c):
    return AX - (145 + c)


def XB(c):
    return AX - (145 + c + 1)


Z_TOP = FT(0)
Z_CHIN = FR(13.0)
Z_NECK = FR(15.0)
Z_SHO = FR(20.5)
Z_WAIST = FR(40.0)
Z_HIPJ = FR(52.0)
Z_LHIP = FR(47.5)  # leg hip joint inside the V (sprite leg starts at row ~47); pelvis/spine pivot stays at Z_HIPJ
Z_KNEE = FR(62.5)
Z_ANKLE = FR(74.5)
Z_SOLE = FB(79)
X_ARM = 2.5
Y_SHO = 20.0  # outside the shield edge (|y| ~15.5), at the fin tip (sprite shoulder blob cols 40-49)
Y_ELB = 32.0
Y_WRI = 42.0
Y_HAND = 70.0
Y_LEG = 5.5

BONES = {
    "pelvis": ((0, 0, FR(56.0)), (0, 0, Z_HIPJ)),
    "spine": ((0, 0, Z_HIPJ), (0, 0, Z_WAIST)),
    "chest": ((0, 0, Z_WAIST), (0, 0, Z_NECK)),
    "neck": ((0, 0, Z_NECK), (0, 0, Z_CHIN)),
    "head": ((0, 0, Z_CHIN), (0, 0, Z_TOP)),
}
for _s, _g in (("r", -1), ("l", 1)):
    BONES.update({
        f"shoulder_{_s}": ((X_ARM, _g * 6.0, Z_SHO + 1.0), (X_ARM, _g * Y_SHO, Z_SHO)),
        f"upperarm_{_s}": ((X_ARM, _g * Y_SHO, Z_SHO), (X_ARM, _g * Y_ELB, Z_SHO)),
        f"forearm_{_s}": ((X_ARM, _g * Y_ELB, Z_SHO), (X_ARM, _g * Y_WRI, Z_SHO)),
        f"hand_{_s}": ((X_ARM, _g * Y_WRI, Z_SHO), (X_ARM, _g * Y_HAND, Z_SHO)),
        f"thigh_{_s}": ((0, _g * Y_LEG, Z_LHIP), (0, _g * Y_LEG, Z_KNEE)),
        f"shin_{_s}": ((0, _g * Y_LEG, Z_KNEE), (0, _g * Y_LEG, Z_ANKLE)),
        f"foot_{_s}": ((0, _g * Y_LEG, Z_ANKLE), (4.0, _g * Y_LEG, Z_SOLE + 1.0)),
    })

PARTS = []
add = adder(PARTS)

# ---------------------------------------------------------------- head: cream V crown (rows 0-13, horns at cols
# 58-59 / 82-83 row 0), red nose wedge (rows 9-14, apex col 70-71 row 9, base cols 65-77 row 13) jutting forward
# (side rows 9-12 reach col 5)
def _ell(cx, cy, hx, hy, n=12):
    """Smooth elliptic ring (x, y) for a z-loft; cx/cy are column boundaries in the side/front frame."""
    return [(XF(cx) + hx * math.cos(2 * math.pi * k / n), YL(cy) + hy * math.sin(2 * math.pi * k / n))
            for k in range(n)]


# rounded tapered horns (measured at 8x on views 0/3/5/10): tips at cols 58-59 / 82-83 on row 0, 1 px deep, widening
# to ~8 cols x 5 px deep at row 8 where they merge into the head block; each horn leans in towards the centre
_horn = [(0, 59.0, 1.0, 12.5, 0.5), (2, 60.4, 2.0, 12.0, 1.0), (4, 62.5, 3.2, 11.8, 1.5), (6, 64.7, 4.2, 11.8, 2.0),
         (8, 66.8, 5.0, 11.5, 2.5)]
add("crown", "head", loft("z", [(FT(r), _ell(cx, cy, hx, hy)) for r, cy, hy, cx, hx in _horn], S), both=True)
# cream head block rows 8-14 (cols 61-80 at the top, 63-78 at the chin), horns and wedge sit on it
add("skull", "head", loft("z", [
    (FB(14), rect(XF(8.5), XB(13), YL(63.5), YR(78.5), 1.2)),
    (FT(11), rect(XF(8.5), XB(13), YL(62), YR(79.5), 1.2)),
    (FT(8), rect(XF(9), XB(13), YL(61), YR(80), 1.5)),
], S))
# red wedge: apex row 9 (col 70-71), base row 13 cols 65-77, jutting forward to side col 5
add("face", "head", loft("x", [
    (XB(12) + 0.5, [(0.4, FT(8.5)), (YL(64), FB(13.5)), (YR(77), FB(13.5))]),
    (XF(9), [(0.4, FT(9)), (YL(65), FB(13)), (YR(76), FB(13))]),
    (XF(5), [(0.4, FT(11)), (YL(68), FB(13)), (YR(73), FB(13))]),
], P))
# back view shows the same red patch as a diamond (rows 9-16: widths 2, 14 at row 14, 5 at row 16) on the nape
add("nape", "head", loft("z", [
    (FB(16), rect(XB(13) - 0.5, XB(13) + 1.5, YL(68.5), YR(72.5), 0.3)),
    (FT(14), rect(XB(13) - 0.5, XB(13) + 1.5, YL(63), YR(77), 0.8)),
    (FT(12), rect(XB(13) - 0.5, XB(13) + 1.5, YL(65.5), YR(75.5), 0.8)),
    (FT(9), rect(XB(13) - 0.5, XB(13) + 1.5, YL(69), YR(72), 0.3)),
], P))

# ---------------------------------------------------------------- body + shield: smooth shells (no bevel facets)
# Sprite (MECHLAB c00/c05, blue mask): ONE blue triangle, rows 14-45, 32 cols wide at rows 17-23 (cols 55-86), apex
# row 45; in side view it is a thin plate (cols 7-13 = 6-7 px deep at rows 17-23, 2-4 px below, back face flush
# at col 13). Cream: larger inverted triangle behind it (flanks 3 px each side), body depth cols 3-13 (~9-10 px).
# Rounded superellipse rings (16 verts) instead of chamfered rects: smooth shading, no seams, no second slab.
def _rr(xf, xb, y0, y1, n=2.6, N=16):
    cx, cy, hx, hy = (xf + xb) / 2, (y0 + y1) / 2, abs(xf - xb) / 2, abs(y1 - y0) / 2
    out = []
    for k in range(N):
        t = 2 * math.pi * k / N
        c, sn = math.cos(t), math.sin(t)
        out.append((cx + hx * math.copysign(abs(c) ** (2 / n), c), cy + hy * math.copysign(abs(sn) ** (2 / n), sn)))
    return out


# shield rows -> (left col, right col edge of the blue mask), front surface x (side-view slope), back face x
_SH = [(14, 64, 78, 3.0, -3.0), (17, 55, 87, 3.6, -3.4), (23, 55, 87, 2.8, -3.4), (30, 59, 83, 1.0, -3.4),
       (35, 62, 80, 0.2, -3.0), (40, 67, 76, -0.6, -2.6), (45, 70.2, 71.8, -1.4, -2.0)]


def _sh_front(r):
    return float(np.interp(r, [q[0] for q in _SH], [q[3] for q in _SH]))


add("chest_t", "chest", loft("z", [(FB(r) if r == 45 else FT(r), _rr(xf, xb, YL(c0), YR(c1))) for r, c0, c1, xf, xb in _SH], T))
# cream flanks: the sprite shows cream only OUTSIDE the blue outline (3 px bands rows 24-45) but ~10 px deep in side
# view (cols 3-13), so the body is two smooth flank shells beside the shield (inner edge tucked 1 px under it)
# instead of a full slab (which hid the blue plate from the back and buried it in the side view)
_FL = [(23, 52.0, 56.2), (30, 55.0, 59.4), (35, 57.0, 62.4), (40, 59.5, 67.3), (45.5, 61.0, 70.6)]
add("body", "chest", loft("z", [(FB(r) if r == 45.5 else FT(r), _rr(XF(3.5), XB(13), YL(c0), YL(c1))) for r, c0, c1 in _FL], S),
    both=True)
# lower V (S): rows 46-61, two halves with the 1-col slit (col 72) down the middle, in front of the thighs
add("pelvis_v", "pelvis", loft("z", [
    (FB(61), _rr(XF(5), XB(9), -0.9, -0.3)),
    (FT(52), _rr(XF(2.5), XB(10), YL(65), -0.3)),
    (FT(45.5), _rr(XF(2), XB(10), YL(61), -0.3)),
], S), both=True)
# applique: the sprite's single dark dot on the shield (row 19.5, col 71) as a thin plate 0.4 px above the surface
_xs = _sh_front(19.5)
_dot = [(0.4 + 0.9 * math.cos(2 * math.pi * k / 12), FR(19.5) + 0.9 * math.sin(2 * math.pi * k / 12)) for k in range(12)]
add("shield_dot", "chest", loft("x", [(_xs - 0.5, _dot), (_xs + 0.4, _dot)], F))
# shoulder fins T: rows 11-16 from the shoulder (cols 55-58) up-out to the tip at col 49 row 11
add("fin", "chest", prism("x", XB(12), XF(8), [(YL(49), FT(11)), (YR(50), FT(11)), (YR(58), FT(16)), (YR(58), FB(18)),
                                               (YL(54), FB(17))], T), both=True)

# ---------------------------------------------------------------- arms (right authored, mirrored)
# cream rod S rows 17-24 at the shoulder (col 54) tapering to rows 20-22 at col 28
def ZA(t):
    """z range of an arm part t rows thick, centred on the arm axis (row 21)."""
    return FT(21) - t / 2 / COS, FT(21) + t / 2 / COS


# Shoulder joint now OUTSIDE the shield (edge |y| ~15.5, fin tip 20.6): cap rows 17-25 from inside the shield (y -13)
# to y -24 (sprite: 8-row shoulder blob at cols 40-49), cream arms ~20% thinner than before (8 -> 6.4 rows upper,
# 5 -> 4 elbow/forearm), elbow block and wrist collar overlap both neighbours by >= 1.5 px.
add("shoulder_cap", "shoulder", loft("y", [
    (-13.0, rect(*ZA(7.2), X_ARM - 3.2, X_ARM + 3.2, 0.8)),
    (-Y_SHO - 3.5, rect(*ZA(6.8), X_ARM - 2.8, X_ARM + 2.8, 0.8)),
], S), both=True)
add("arm_rod", "upperarm", loft("y", [
    (-Y_SHO - 2.0, rect(*ZA(6.4), X_ARM - 2.4, X_ARM + 2.4, 0.7)),
    (-Y_ELB - 0.3, rect(*ZA(4.2), X_ARM - 1.8, X_ARM + 1.8, 0.6)),
], S), both=True)
add("elbow", "forearm", loft("y", [
    (-Y_ELB + 1.5, rect(*ZA(4.8), X_ARM - 2.1, X_ARM + 2.1, 0.6)),
    (-Y_ELB - 3.0, rect(*ZA(4.8), X_ARM - 2.1, X_ARM + 2.1, 0.6)),
], S), both=True)
add("fore_rod", "forearm", loft("y", [
    (-Y_ELB - 1.3, rect(*ZA(4.0), X_ARM - 1.7, X_ARM + 1.7, 0.5)),
    (-Y_WRI - 0.5, rect(*ZA(3.2), X_ARM - 1.4, X_ARM + 1.4, 0.4)),
], S), both=True)
# wrist collar (hand bone): a red band slightly wider than the forearm, overlaps forearm rod and bolt by 2 px
add("wrist", "hand", loft("y", [
    (-Y_WRI + 1.5, rect(*ZA(4.4), X_ARM - 1.9, X_ARM + 1.9, 0.5)),
    (-Y_WRI - 4.0, rect(*ZA(4.4), X_ARM - 1.9, X_ARM + 1.9, 0.5)),
], P), both=True)
# red lightning bolt P rows 18-24 cols 0-28: lobes at cols 19-24 (rows 18-24) and 6-12 (rows 20-23), point col 0
add("bolt", "hand", loft("y", [
    (-Y_WRI - 2.0, rect(FB(22), FT(20.5), X_ARM - 1.2, X_ARM + 1.2, 0.3)),
    (YL(22), rect(FB(24), FT(18), X_ARM - 2.5, X_ARM + 2.5, 0.6)),
    (YL(15), rect(FB(22), FT(20.5), X_ARM - 1.4, X_ARM + 1.4, 0.4)),
    (YL(9), rect(FB(23), FT(20), X_ARM - 2.0, X_ARM + 2.0, 0.5)),
    (YL(0), rect(FB(22) - 0.6, FT(21) + 0.6, X_ARM - 0.3, X_ARM + 0.3, 0.1)),
], P), both=True)

# ---------------------------------------------------------------- legs: red spikes (P) with an outer fin
# right leg: row 52 cols 60-70, row 62 cols 62-70, row 66 cols 64-70, rows 70-74 cols 66-70 (gap col 71);
# side cols 4-14 (x 6.6..-3.4); outer fin rows 46-56 cols 59-63
# owner rebuild: the red legs are the outer bands beside the cream V (row 46 cols 59-63 widening to row 61
# cols 62-70), then separate legs (1-col gap) narrowing to cols 66-70 at row 74; side cols 4-13
add("thigh", "thigh", loft("z", [
    (FB(65), rect(XF(4.5), XB(12.5), YL(61), -0.6, 1.0)),  # thigh tail runs on into the knee block
    (FT(58), rect(XF(4.5), XB(12.5), YL(60.5), -0.6, 1.0)),
    (FT(52), rect(XF(4.5), XB(12), YL(60), -0.6, 1.0)),
    (FT(46), rect(XF(5), XB(11), YL(59), YL(65), 1.0)),
], P), both=True)
# sprite legs (docs/comparison/ELECTRA_DETAILS.md): hip row 47.5, knee 62.5 (9 cols per leg), ankle 74.5 (5 cols),
# side cols 4-13. Knee block overlaps the thigh tail and the shin head by >= 1.5 px.
add("knee", "shin", loft("z", [
    (FB(66), rect(XF(4.5), XB(12.5), YL(61.5), -0.6, 1.0)),
    (FT(62), rect(XF(4), XB(13), YL(61), -0.6, 1.0)),
    (FT(60), rect(XF(4.5), XB(12.5), YL(61.5), -0.6, 1.0)),
], P), both=True)
add("shin", "shin", loft("z", [
    (FB(75), rect(XF(5.5), XB(11.5), YL(65.6), -0.6, 0.8)),
    (FT(68), rect(XF(5), XB(12), YL(64), -0.6, 0.9)),
    (FT(61), rect(XF(4.5), XB(12.5), YL(61.5), -0.6, 1.0)),  # shin head runs up inside the knee block
], P), both=True)
_yc = -Y_LEG
# splayed foot points (side view rows 74-80: one to the front to x 8.6, one back to x -6.4; front view: one
# straight down at col 66), thin spikes from the ankle
for _k, (tx, ty) in enumerate(((8.6, _yc + 1.0), (-6.4, _yc + 1.0), (1.2, _yc - 0.5))):
    add(f"toe{_k}", "foot", loft("z", [
        (FT(74.5), rect(-0.5, 2.8, _yc - 0.8, _yc + 2.2)),
        (FT(76.5), rect(0.4 + 0.5 * tx - 0.9, 0.4 + 0.5 * tx + 0.9, 0.5 * (ty + _yc + 0.7) - 0.8,
                        0.5 * (ty + _yc + 0.7) + 0.8)),
        (FB(79.5), rect(tx - 0.25, tx + 0.25, ty - 0.25, ty + 0.25)),
    ], P), both=True)

# ---------------------------------------------------------------- blueprint fit (per part group, parts_fit.py)
CARRIER = {}
# no silhouette tune: the measured numbers rule (the old electra_tune.json moved/scaled whole parts off the sprite)
