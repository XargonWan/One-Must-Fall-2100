"""Jaguar (FIGHTR0) clean low-poly parts, measured on the MECHLAB turntable like blueprints.

Edit by hand. Units = MECHLAB px, hull frame (x front, y = HAR's left = image right in the front view, z up).
Measuring: print the channel rows of reference/local/turntable/jaguar/f00.json (front) and f05.json (side)
and read columns/rows; FC/FR/SC convert them (camera: 15 deg down, axis column 155.2, see sculpt_hull.project).
Paint follows the sprite: armour T (tertiary, blue), joints/belt P (primary, red), cat emblem/eyes S.
Right-side parts are authored (y < 0, image left in the front view) and mirrored to the left.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sculpt_clean import P, S, T, W, _orient, box, joint, loft, mirror, prism, rect  # noqa: E402


def drum(c, r, axis, hl, ch=P, sides=8, e=0.35):
    """HD-reference joint ring: a short cylinder (8 sides) with a small edge bevel, not a ball."""
    i = "xyz".index(axis)
    a, b = c[(i + 1) % 3], c[(i + 2) % 3]
    return loft(axis, [(c[i] + t, [(a + rr * math.cos(2 * math.pi * (k + 0.5) / sides),
                                    b + rr * math.sin(2 * math.pi * (k + 0.5) / sides)) for k in range(sides)])
                       for t, rr in ((-hl, r - e), (-hl + e, r), (hl - e, r), (hl, r - e))], ch)


def wedge(base, peak, ch=T):
    """Low pyramid: a triangle lying on a surface plus one raised peak (faceted V panels of the HD back plates)."""
    return _orient([list(v) for v in base] + [list(peak)], [[0, 2, 1], [0, 1, 3], [1, 2, 3], [2, 0, 3]], [ch] * 4)

COS, SIN = math.cos(math.radians(15)), math.sin(math.radians(15))


def FC(c):  # front view column -> y
    return c + 95 + 0.5 - 155.21


def FR(r, x=0.0):  # front view row -> z (row centre)
    return (60 - (7 + r + 0.5) + x * SIN) / COS


def SC(c):  # side view column -> x (front = image left)
    return 155.21 - (144 + c + 0.5)


# ---------------------------------------------------------------- key heights (front rows)
Z_HEAD_TOP = FR(-0.5)      # 55.0
Z_CHIN = FR(8.5)           # 45.5
Z_NECK = FR(11.0)          # 42.9
Z_SHO = FR(15.0)           # 38.8 shoulder / arm axis
Z_WAIST = FR(29.5)         # 23.8 waist joint balls
Z_HIPJ = FR(41.5)          # 11.4 hip joint balls
Z_KNEE = FR(58.5)          # -6.2
Z_ANKLE = FR(75.0)         # -23.3
Z_SOLE = (53.5 - 80.5) / COS  # -28.0 (side view bottom row)
Y_SHO = 15.5               # shoulder joint (front cols 43/76)
Y_ELB = 34.2               # elbow joint (cols 25/94)
Y_WRI = 54.7               # wrist joint (cols 5/114)
Y_HAND = 60.2              # claw cross tip
Y_LEG = 3.3                # leg centre (cols 56.5 / 63.5)

BONES = {  # (head, tail) hull frame; T-pose rest
    "pelvis": ((0, 0, 6.0), (0, 0, Z_HIPJ + 0.6)),
    "spine": ((0, 0, Z_HIPJ + 0.6), (0, 0, Z_WAIST)),
    "chest": ((0, 0, Z_WAIST), (0, 0, Z_NECK)),
    "neck": ((0, 0, Z_NECK), (0, 0, Z_CHIN)),
    "head": ((0, 0, Z_CHIN), (0, 0, Z_HEAD_TOP)),
}
for _s, _g in (("r", -1), ("l", 1)):
    BONES.update({
        f"shoulder_{_s}": ((0, _g * 5.0, Z_SHO + 1.0), (0, _g * Y_SHO, Z_SHO)),
        f"upperarm_{_s}": ((0, _g * Y_SHO, Z_SHO), (0, _g * Y_ELB, Z_SHO)),
        f"forearm_{_s}": ((0, _g * Y_ELB, Z_SHO), (0, _g * Y_WRI, Z_SHO)),
        f"hand_{_s}": ((0, _g * Y_WRI, Z_SHO), (0, _g * Y_HAND, Z_SHO)),
        f"thigh_{_s}": ((0, _g * Y_LEG, Z_HIPJ), (0, _g * Y_LEG, Z_KNEE)),
        f"shin_{_s}": ((0, _g * Y_LEG, Z_KNEE), (0, _g * Y_LEG, Z_ANKLE)),
        f"foot_{_s}": ((0, _g * Y_LEG, Z_ANKLE), (9.0, _g * Y_LEG, Z_SOLE + 1.0)),
    })

PARTS = []


def add(name, bone, part, both=False):
    """both=True: part authored on the right (y<0, bone *_r) and mirrored to *_l."""
    if both:
        PARTS.append((name + "_r", bone + "_r", part))
        PARTS.append((name + "_l", bone + "_l", mirror(part)))
    else:
        PARTS.append((name, bone, part))


# ---------------------------------------------------------------- head: inverted trapezoid helmet, arched crest
# front: row 0 cols 49-68 (hw 10), row 5 cols 53-66 (hw 7), row 8 cols 56-64 (hw 4.5); flat brow, rounded corners
# side: rows 2-8 cols 6-16 (x 4.7..-5.3), row 1 cols 8-16, row 0 cols 8-15: the top is a rounded crest
# front-to-back (arched profile), not a flat lid. Built as a loft across the width (y): every slice is the
# side profile below, squeezed between the trapezoid's lower edge zb(y) and the crest zt(y).
_Z0, _Z1 = Z_CHIN - 0.6, Z_HEAD_TOP - 0.6
_PROF = [  # side profile (z, x) at y = 0, front = +x. Native f05: rows 2-9 cols 6-16 straight (x 4.7..-5.3),
    # rows 0-1 cols 8-15 (top corners chamfered); HD f05: box-like, the front recedes a little toward the chin
    (_Z0, 3.9), (FR(4.0), 4.9), (FR(1.0), 5.0), (FR(0.2), 4.4), (_Z1, 2.6),
    (_Z1, -4.2), (FR(0.2), -5.2), (FR(1.0), -5.5), (FR(5.0), -5.5), (_Z0, -4.0)]


def _head_slice(y):
    """Slice at lateral offset y (sprite-centred): bottom edge from the front-view half-widths, front face a
    shallow prow (the side view sees the eye slits 2 px behind the front silhouette: x 4.7 at y 0, ~2.7 at
    |y| 4.3), back flat at x -5.3 (side cols 6-16)."""
    a = abs(y - HEAD_YC)
    # HD + owner: STRAIGHT sides (inverted pyramid) under a FLARED top rim. Front: the rim is rows -0.5..0.9 at
    # hw 10 (native row 0 is 20 px, rows 1-2 19 px), then the side steps in to hw 9.3 and runs straight down to the
    # chin (row 8.5, hw 4.5): native rows 3/5/7 hw 8/6.5/5.5 sit on that line within 0.4 px.
    zb = float(_interp(a, [0.0, 4.5, 9.3, 9.35, 10.0],
                       [_Z0, _Z0, FR(1.15), FR(0.95), FR(0.85)]))
    zt = float(_interp(a, [0.0, 9.0, 10.0], [_Z1, _Z1, _Z1 - 0.25]))
    xf = 4.9 - 0.3 * min(a, 6.0)
    out = []
    for z, x in _PROF:
        x = x * xf / 5.0 if x > 0 else x * 5.3 / 5.6
        out.append((zb + (z - _Z0) / (_Z1 - _Z0) * (zt - zb), x))
    return out


HEAD_YC = FC(59.0)  # the sprite head is centred on col 59 (y -0.7), not on the turntable axis


def _interp(v, xs, ys):
    for i in range(len(xs) - 1):
        if v <= xs[i + 1]:
            return ys[i] + (ys[i + 1] - ys[i]) * (v - xs[i]) / (xs[i + 1] - xs[i])
    return ys[-1]


_HY = (0.0, 4.5, 6.9, 9.3, 9.35, 10.0)
add("helmet", "head", loft("y", [(HEAD_YC + s * a, _head_slice(HEAD_YC + s * a))
                                 for s, a in [(-1, v) for v in _HY[:0:-1]] + [(1, v) for v in _HY]], T))
# eyes: 1-px S slits on the prow's slanted cheek planes (front rows 3-6: image-left eye col 56 row 4 -> col 57
# row 6, right eye col 64 row 3 -> col 62 row 6: outer ends high); the side view sees them at x ~2.7
for _g in (-1, 1):
    _o, _i = (FC(54.6), FR(3.0)), (FC(58.2), FR(6.6))  # HD: wide slanted diamonds (native: 1-px slits)
    if _g > 0:
        _o, _i = (FC(65.4), FR(3.0)), (FC(61.8), FR(6.6))
    # slab following the slanted prow: at each slit end the visor surface sits at x = 4.9 - 0.47*|y - HEAD_YC|
    # (the helmet slice front); the slit is 1.1 px tall, 0.15 proud of the surface and 1 px deep
    def _ring(y, z):
        xs = 4.9 - 0.3 * min(abs(y - HEAD_YC), 6.0)
        return rect(z - 0.95, z + 0.95, xs - 0.8, xs + 0.35)  # HD: wide slits on the visor
    _a, _b = sorted([_o, _i])
    add(f"eye_{'l' if _g > 0 else 'r'}", "head", loft("y", [(_a[0], _ring(*_a)), (_b[0], _ring(*_b))], W))  # owner: white eyes
# neck: red joint under the chin (front rows 9-10 cols 58-62; side rows 10-12 cols 10-14)
# HD reference: the neck is a wide metal ring (cylinder), not a block
add("neck_joint", "neck", drum((0.3, HEAD_YC, (Z_NECK - 1.5 + Z_CHIN) / 2), 3.8, "z", (Z_CHIN - Z_NECK + 1.5) / 2))

# ---------------------------------------------------------------- chest: V-shaped armour block
# front: row 13 cols 45-74 (hw 15), row 19 cols 48-72 (hw 12.5), row 27 cols 51-68 (hw 9)
# side: rows 11-26 cols 3-18 (x 8.2..-7.8, front face vertical), row 27 cols 5-16
add("chest", "chest", loft("z", [
    (FR(28.0), rect(-5.5, 5.5, -8.5, 8.5, 1.2)),
    (FR(27.0), rect(-7.3, 8.0, -9.5, 9.5, 1.5)),
    (FR(19.0), rect(-7.8, 8.2, -12.5, 12.5, 1.5)),
    (FR(13.0), rect(-7.8, 8.2, -15.0, 15.0, 1.5)),
    (Z_NECK + 0.3, rect(-6.0, 6.5, -13.0, 13.0, 1.5)),
], T))
# HD side view (f05/f15): the chest flank is stepped: an upper box (rows 12-20) and two horizontal bands
# (rows 20.5-23.5, 24-27) each set a little further in/back. Thin plates on the slanted flank (hw 15 at row 13,
# 12.5 at row 19, 9 at row 27), proud of it by 0.45 / 0.3 / 0.15.
def _hw(r):
    return _interp(r, [13.0, 19.0, 27.0], [15.0, 12.5, 9.0]) if r >= 13 else 15.0


for _r0, _r1, _pr, _x0, _x1 in ((12.4, 20.0, 0.6, -6.6, 7.0), (20.6, 23.4, 0.45, -6.2, 6.4),
                                (24.0, 26.8, 0.3, -5.8, 5.8)):
    # top/bottom edges bevelled so each band reads as its own plate (the bevel faces catch a different shade)
    add("chest_side", "chest", loft("z", [
        (FR(_r1), rect(_x0 + 0.3, _x1 - 0.3, -_hw(_r1) - 0.05, -_hw(_r1) + 0.6, 0.3)),
        (FR(_r1 - 0.45), rect(_x0, _x1, -_hw(_r1 - 0.45) - _pr, -_hw(_r1 - 0.45) + 0.6, 0.3)),
        (FR(_r0 + 0.45), rect(_x0, _x1, -_hw(_r0 + 0.45) - _pr, -_hw(_r0 + 0.45) + 0.6, 0.3)),
        (FR(_r0), rect(_x0 + 0.3, _x1 - 0.3, -_hw(_r0) - 0.05, -_hw(_r0) + 0.6, 0.3)),
    ], T), both=False)
    PARTS[-1] = (f"chest_side_{_r0:.0f}_r", "chest", PARTS[-1][2])
    PARTS.append((f"chest_side_{_r0:.0f}_l", "chest", mirror(PARTS[-1][2])))
# cat emblem (S), traced pixel-edge by pixel-edge from f00 rows 15-27 (col/row EDGES, mirrored about col
# edge 60): two ears rising from the outer corners (row 15 col 53, inner edge slanting to col 57 at row 18), a
# small forehead tip between them (row 18 cols 59-60), cheeks narrowing to the chin point (row 27 cols 59-60).
def _E(c, r):
    return (c + 95 - 155.21, FR(r - 0.5))


_emb_l = [(60, 27.6), (59.2, 27.2), (57, 26),  # HD: chin point, no stem
          (56, 24.5), (54.5, 23), (53, 20.5), (53, 15), (54, 15),
          (57, 18), (58, 19), (59, 18), (60, 18)]
_emb = [_E(c, r) for c, r in _emb_l[:-1]] + [_E(120 - c, r) for c, r in reversed(_emb_l[1:])]
# a thin decal on the chest plate (front face x 8.2 between rows 13 and 27): 0.1 proud, bound to the chest bone
add("emblem", "chest", prism("x", 7.9, 8.3, _emb, S))
# emblem eyes (body-colour cutouts slanting down toward the centre): image-left eye = row 20 col 55,
# row 21 cols 56-57, row 22 cols 56-58; drawn as body-colour plates 0.1 proud of the emblem
_eye_l = [(55, 20), (56, 20), (58, 21), (59, 22), (59, 23), (56, 23), (55, 21)]
for _g in (-1, 1):
    _pts = [_E(c, r) for c, r in _eye_l] if _g < 0 else [_E(120 - c, r) for c, r in reversed(_eye_l)]
    add(f"emblem_eye_{'l' if _g > 0 else 'r'}", "chest", prism("x", 8.0, 8.4, _pts, T))
# HD reference: the chest back is a faceted V (triangle apex down) and the helmet back a faceted point
add("chest_back", "chest", wedge([(-7.75, -13.6, FR(13.6)), (-7.75, 13.6, FR(13.6)), (-7.2, 0.0, FR(26.6))],
                                 (-8.6, 0.0, FR(16.0))))
add("helmet_back", "head", wedge([(-5.1, HEAD_YC - 8.6, _Z1 - 0.9), (-5.1, HEAD_YC + 8.6, _Z1 - 0.9),
                                  (-3.7, HEAD_YC, _Z0 + 0.4)], (-5.9, HEAD_YC, FR(2.6))))
# shoulder spikes: 3-px blades rising up-out of the shoulder tops (front rows 6-11, cols 38-46 / 73-81)
add("spike", "chest", prism("x", -1.0, 1.0, [(-13.8, FR(12.0)), (-17.5, FR(12.0)), (-22.0, FR(5.6)),
                                             (-20.6, FR(5.6))], T))
PARTS.append(("spike_l", "chest", mirror(PARTS[-1][2])))
PARTS[-2] = ("spike_r", "chest", PARTS[-2][2])

# ---------------------------------------------------------------- waist + abdomen + pelvis
for _g in (-1, 1):  # waist joints: HD shows vertical metal drums (front rows 28-31, cols 53-57 / 62-66)
    add(f"waist_ball_{'l' if _g > 0 else 'r'}", "spine", drum((0.8, _g * 4.6, Z_WAIST), 2.7, "z", 2.1))
# abdomen: front rows 30-40 cols 51-69 -> 53-67; side rows 34-41 cols 5-16
add("abdomen", "spine", loft("z", [
    (FR(40.8), rect(-4.6, 4.0, -7.0, 7.0, 1.0)),
    (FR(40.2), rect(-5.6, 5.0, -7.6, 7.6, 1.3)),
    (FR(31.0), rect(-5.8, 5.4, -9.3, 9.3, 1.3)),
    (FR(30.5), rect(-5.0, 4.4, -8.6, 8.6, 1.0)),
], T))
for _g in (-1, 1):  # hip joints: vertical drums (HD) (front rows 41-42, cols 54-57 / 63-65)
    add(f"hip_ball_{'l' if _g > 0 else 'r'}", "pelvis", drum((0.8, _g * 4.2, Z_HIPJ), 2.5, "z", 1.4))
# pelvis: one solid block rows 42-51 (hw 8.5 -> 6.5) down to where the thighs split at row 52; no separate
# crotch wedge (it read as extra pieces between the thigh tops). Side rows 42-53 cols 7-15.
# Owner: the old block down to row 51.6 overlapped the thigh tops by 10 rows and, once the thighs swung apart
# (walk, kicks, guard stance), showed as a useless plate hanging between the legs. The thighs already cover
# rows 42-52 in the turntable. Owner (2nd pass): even the trimmed plate (rows 42.3-45.6) still showed as a dark
# strip bridging the thigh tops between the hip drums, so there is no pelvis part at all now: the abdomen ends at
# row 40.8 on the hip drums, the thighs hang from the drums and the crotch gap stays empty like the sprite.

# ---------------------------------------------------------------- legs (right authored, mirrored)
# Owner: the sprite legs are SEPARATE (1-px gap at front col 60 from row 52 down), thighs 6 px, shins 5 px,
# red knee pads (front rows 58-59) and ankle bands (rows 74-76). Measured edges (y, symmetric about the gap):
# thigh cols 54-59 -> |y| 0.55..6.4; shin cols 55-59 (62-65 below row 67) -> |y| 0.7..5.5; foot cols 55-59.
# Side (f05, x = 10.71 - col): thigh rows 45-56 cols 7-15 -> x 4.2..-4.8; shin cols 8-14 -> 3.2..-3.8, rows
# 70-74 cols 9-14 -> 2.2..-3.8. Leg tune entries are identity: the authored numbers are the fit.
_yc = -Y_LEG
_YI, _YO = -0.55, -6.4
add("thigh", "thigh", loft("z", [
    (FR(57.6), rect(-4.3, 3.3, -5.6, _YI, 0.8)),
    (FR(50.0), rect(-4.8, 4.0, -6.2, _YI, 0.9)),
    (Z_HIPJ - 0.5, rect(-4.8, 4.2, _YO, _YI, 0.9)),
], T), both=True)
# knee pad: a flat red block on the joint (front rows 58-59 over the whole leg width, side cols 10-12)
# HD reference: the knee is a metal cylinder across the leg in the thigh/shin gap, not a flat pad
add("knee", "shin", drum((0.4, -3.05, FR(58.4)), 1.7, "y", 1.9), both=True)
# HD: the shin top ends in a small flared lip right under the knee drum
add("shin", "shin", loft("z", [
    (FR(74.0), rect(-3.8, 2.2, -5.3, -1.2, 0.7)),
    (FR(67.0), rect(-3.8, 3.0, -5.4, -0.9, 0.8)),
    (FR(61.2), rect(-3.8, 3.2, -5.5, -0.7, 0.8)),
    (FR(60.7), rect(-4.4, 3.9, -6.0, -0.3, 0.8)),
    (FR(59.7), rect(-4.4, 3.9, -6.0, -0.3, 0.8)),
], T), both=True)
# HD reference: the ankle is a flared metal ring round the leg
add("ankle", "foot", drum((-0.5, -3.1, (FR(76.6) + FR(73.8)) / 2), 3.1, "z", (FR(73.8) - FR(76.6)) / 2), both=True)
# HD back view: a small metal spur points down from the ankle ring behind the heel (kept behind the heel block,
# x < -3.8, so it is not buried in the foot)
add("heel_spur", "foot", loft("z", [
    (Z_SOLE + 1.0, rect(-4.9, -4.4, -3.4, -2.8)),
    (FR(76.2), rect(-4.6, -2.6, -4.2, -2.0)),
], P), both=True)
# foot: flat block like the side view: rows 75/76-80, heel x -3.8 to toe x 11.2; front cols 55-59
add("foot", "foot", loft("x", [
    (-3.8, rect(-5.5, -0.6, Z_SOLE, FR(75.6), 0.6)),
    (11.2, rect(-5.4, -0.7, Z_SOLE, FR(76.6), 0.6)),
], T), both=True)

# ---------------------------------------------------------------- arms (right authored, mirrored)
# shoulder pad + upper arm: front rows 12-19 cols 27-44 (row 12 starts at col 33: sloped top)
add("upperarm", "upperarm", loft("y", [
    (-17.4, rect(FR(19.5), FR(11.8), -5.4, 5.4, 1.5)),
    (-22.0, rect(FR(19.5), FR(12.0), -5.4, 5.4, 1.5)),
    (-32.9, rect(FR(19.0), FR(13.0), -4.4, 4.4, 1.3)),
], T), both=True)
add("shoulder_ball", "upperarm", joint((0, -Y_SHO - 0.6, Z_SHO), 2.6, "y", P, hl=1.8), both=True)
add("elbow", "forearm", joint((0, -Y_ELB, Z_SHO), 2.4, "y", P, hl=1.6), both=True)
# forearm: front rows 13-18 cols 8-24 (wider toward the elbow)
add("forearm", "forearm", loft("y", [
    (-35.4, rect(FR(18.5), FR(12.6), -3.8, 3.8, 1.2)),
    (-52.0, rect(FR(18.0), FR(13.5), -3.2, 3.2, 1.0)),
], T), both=True)
add("wrist", "hand", joint((0, -Y_WRI + 0.8, Z_SHO - 0.4), 2.3, "y", P, hl=1.4), both=True)
# hand: the "+" claw cross: vertical blade (cols 4-6 rows 12-20) and an outward prong (cols 0-3 rows 15-16)
add("claw_v", "hand", box((-1.3, -Y_WRI - 1.6, FR(20.5)), (1.3, -Y_WRI + 0.2, FR(11.8)), T, chamfer=0.5), both=True)
add("claw_h", "hand", box((-1.1, -Y_HAND, FR(16.6)), (1.1, -Y_WRI, FR(14.6)), T, chamfer=0.4), both=True)

# ---------------------------------------------------------------- blueprint fit (per part group)
# jaguar_tune.json: {group: [dx, dy, dz, sx, sy, sz]} measured against all 20 MECHLAB views by
# tools/comparison/parts_fit.py (translation in px, scale about the group centroid; mirrored for *_l parts).
# The hand-authored shapes stay as written; the fit only moves/scales whole parts onto the sprite outline.
import json as _json  # noqa: E402
import os as _os  # noqa: E402

import numpy as _np  # noqa: E402


def group_of(name):
    for suf in ("_l", "_r"):
        if name.endswith(suf):
            return name[:-2]
    return name


# decals ride on their carrier: they take the carrier's depth fit (x scale/shift about the carrier centroid), so
# the emblem stays flush on the chest plate and the eyes on the visor; their y/z outline stays as measured
CARRIER = {"emblem": "chest", "emblem_eye": "chest", "eye": "helmet", "chest_back": "chest", "helmet_back": "helmet",
           "chest_side_12": "chest", "chest_side_20": "chest", "chest_side_24": "chest"}
FULL = {"chest_side_12", "chest_side_20", "chest_side_24"}  # take the carrier's whole fit (they sit on its flanks)


def apply_tune(parts, tune):
    groups = {}
    for n, _b, (V, _F, _C) in parts:
        groups.setdefault(group_of(n), []).append((n, V))
    out = []
    for n, b, (V, F, C) in parts:
        gk = CARRIER.get(group_of(n), group_of(n))
        t = tune.get(gk)
        if t:
            g = -1.0 if n.endswith("_l") else 1.0  # authored on the right; *_l mirrored
            Va = _np.asarray(V, float)
            Vr = Va * [1, g, 1]  # in authored (right-side) frame
            allv = _np.concatenate([_np.asarray(v, float) * [1, -1.0 if m.endswith("_l") else 1.0, 1]
                                    for m, v in groups[gk]])
            c = (allv.min(0) + allv.max(0)) / 2
            if gk != group_of(n) and group_of(n) not in FULL:  # decal: only the carrier's depth (x) fit, keep the measured y/z outline
                Vr[:, 0] = (Vr[:, 0] - c[0]) * t[3] + c[0] + t[0]
            else:
                Vr = (Vr - c) * t[3:6] + c + t[0:3]
            V = (Vr * [1, g, 1]).tolist()
        out.append((n, b, (V, F, C)))
    return out


_TUNE = Path(__file__).with_name("jaguar_tune.json")
if _TUNE.exists() and not _os.environ.get("PARTS_NO_TUNE"):
    PARTS = apply_tune(PARTS, _json.loads(_TUNE.read_text()))
    # keep the bones on the fitted joint balls (legs spread by the knee/ankle fit)
    _t = _json.loads(_TUNE.read_text())
    _dy = (_t.get("knee", [0, 0])[1] + _t.get("ankle", [0, 0])[1]) / 2
    for _s, _g in (("r", -1), ("l", 1)):
        for _bn in ("thigh", "shin", "foot"):
            _h, _tl = BONES[f"{_bn}_{_s}"]
            BONES[f"{_bn}_{_s}"] = ((_h[0], _h[1] + _g * _dy, _h[2]), (_tl[0], _tl[1] + _g * _dy, _tl[2]))
