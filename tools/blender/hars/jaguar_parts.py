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
from sculpt_clean import P, S, T, box, joint, loft, mirror, prism, rect  # noqa: E402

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
_PROF = [  # side profile (z, x) at y = 0, convex, front = +x
    (_Z0, 3.6), (FR(7.0), 5.0), (FR(4.0), 5.0), (FR(1.8), 4.7), (FR(0.6), 3.7), (_Z1 - 0.2, 2.0),
    (_Z1, -0.4), (_Z1 - 0.3, -2.8), (FR(0.4), -4.5), (FR(1.8), -5.4), (FR(5.0), -5.6), (_Z0, -3.6)]


def _head_slice(y):
    """Slice at lateral offset y (sprite-centred): bottom edge from the front-view half-widths, front face a
    shallow prow (the side view sees the eye slits 2 px behind the front silhouette: x 4.7 at y 0, ~2.7 at
    |y| 4.3), back flat at x -5.3 (side cols 6-16)."""
    a = abs(y - HEAD_YC)
    # front half-widths per row: r0 10, r2 9, r3 8, r4 7, r5 6.5, r6/7 5.5, r8 4.5
    zb = float(_interp(a, [0.0, 4.5, 5.5, 6.5, 7.0, 8.0, 9.0, 10.0],
                       [_Z0, FR(8.6), FR(7.5), FR(5.6), FR(4.6), FR(3.5), FR(2.5), FR(0.2)]))
    zt = float(_interp(a, [0.0, 8.0, 10.0], [_Z1, _Z1 - 0.1, _Z1 - 0.6]))
    xf = 4.9 - 0.47 * min(a, 6.0)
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


_HY = (0.0, 4.5, 5.5, 6.5, 7.0, 8.0, 9.0, 10.0)
add("helmet", "head", loft("y", [(HEAD_YC + s * a, _head_slice(HEAD_YC + s * a))
                                 for s, a in [(-1, v) for v in _HY[:0:-1]] + [(1, v) for v in _HY]], T))
# eyes: 1-px S slits on the prow's slanted cheek planes (front rows 3-6: image-left eye col 56 row 4 -> col 57
# row 6, right eye col 64 row 3 -> col 62 row 6: outer ends high); the side view sees them at x ~2.7
for _g in (-1, 1):
    _o, _i = (FC(55.6), FR(3.6)), (FC(57.6), FR(6.9))
    if _g > 0:
        _o, _i = (FC(64.6), FR(2.8)), (FC(62.4), FR(6.9))
    _w = 0.55 * _g
    _eye = [(_o[0] - _w, _o[1]), (_o[0] + _w, _o[1]), (_i[0] + _w, _i[1]), (_i[0] - _w, _i[1])]
    _ax = abs(0.5 * (_o[0] + _i[0]) - HEAD_YC)
    _xf = 4.9 - 0.47 * min(_ax, 6.0)
    add(f"eye_{'l' if _g > 0 else 'r'}", "head", prism("x", _xf - 1.2, _xf + 0.12, _eye, S))
# neck: red joint under the chin (front rows 9-10 cols 58-62; side rows 10-12 cols 10-14)
add("neck_joint", "neck", box((-3.0, -2.8, Z_NECK - 1.5), (3.6, 2.8, Z_CHIN), P, chamfer=0.8))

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
# cat emblem (S): shield with two ears, front rows 15-27 cols 53-66, a thin plate on the chest face
_emb = [(FC(53) + 0.5, FR(15)), (FC(56), FR(18)), (FC(63.5), FR(18)), (FC(66.5) - 0.5, FR(15)),
        (FC(66.5), FR(20)), (FC(64), FR(24)), (FC(60.0), FR(26.9)), (FC(56), FR(24)), (FC(53.5), FR(20))]
# a thin decal on the chest plate (front face x 8.2 between rows 13 and 27): 0.1 proud, bound to the chest bone
add("emblem", "chest", prism("x", 7.9, 8.3, [(a, b) for a, b in _emb], S))
# emblem eyes (body colour slits inside the cat face, front rows 20-22)
# cat-face cutouts traced from the f00 pixel rows: image-left eye = row 20 col 55, row 21 cols 56-57,
# row 22 cols 56-58 (slanting down toward the centre), mirrored about col 59.5
_eye_r = [(FC(54.5), FR(19.5)), (FC(55.6), FR(19.5)), (FC(58.6), FR(22.0)), (FC(58.6), FR(22.6)),
          (FC(55.5), FR(22.6)), (FC(54.6), FR(20.6))]
for _g in (-1, 1):
    _pts = _eye_r if _g < 0 else [(2 * FC(59.5) - a, b) for a, b in reversed(_eye_r)]
    add(f"emblem_eye_{'l' if _g > 0 else 'r'}", "chest", prism("x", 8.0, 8.4, _pts, T))
# the dark notch between the ears (rows 15-17 cols 57-62 are body colour) is the polygon dip above
# shoulder spikes: 3-px blades rising up-out of the shoulder tops (front rows 6-11, cols 38-46 / 73-81)
add("spike", "chest", prism("x", -1.0, 1.0, [(-13.8, FR(12.0)), (-17.5, FR(12.0)), (-22.0, FR(5.6)),
                                             (-20.6, FR(5.6))], T))
PARTS.append(("spike_l", "chest", mirror(PARTS[-1][2])))
PARTS[-2] = ("spike_r", "chest", PARTS[-2][2])

# ---------------------------------------------------------------- waist + abdomen + pelvis
for _g in (-1, 1):  # waist joint balls (front rows 28-31, cols 53-57 / 62-66)
    add(f"waist_ball_{'l' if _g > 0 else 'r'}", "spine", joint((0.8, _g * 4.6, Z_WAIST), 3.0, "y", P, hl=2.6))
# abdomen: front rows 30-40 cols 51-69 -> 53-67; side rows 34-41 cols 5-16
add("abdomen", "spine", loft("z", [
    (FR(40.8), rect(-4.6, 4.0, -7.0, 7.0, 1.0)),
    (FR(40.2), rect(-5.6, 5.0, -7.6, 7.6, 1.3)),
    (FR(31.0), rect(-5.8, 5.4, -9.3, 9.3, 1.3)),
    (FR(30.5), rect(-5.0, 4.4, -8.6, 8.6, 1.0)),
], T))
for _g in (-1, 1):  # hip joint balls (front rows 41-42, cols 54-57 / 63-65)
    add(f"hip_ball_{'l' if _g > 0 else 'r'}", "pelvis", joint((0.8, _g * 4.2, Z_HIPJ), 2.7, "y", P, hl=2.2))
# pelvis: one solid block rows 42-51 (hw 8.5 -> 6.5) down to where the thighs split at row 52; no separate
# crotch wedge (it read as extra pieces between the thigh tops). Side rows 42-53 cols 7-15.
add("pelvis", "pelvis", loft("z", [
    (FR(51.6), rect(-4.6, 4.2, -6.6, 6.6, 1.0)),
    (FR(46.5), rect(-5.2, 4.6, -7.6, 7.6, 1.0)),
    (FR(42.3), rect(-5.0, 4.4, -8.0, 8.0, 1.0)),
], T))

# ---------------------------------------------------------------- legs (right authored, mirrored)
_yc = -Y_LEG
# thigh: front rows 43-57 cols 54-59; side rows 43-56 cols 6-16 -> 7-15
add("thigh", "thigh", loft("z", [
    (FR(57.4), rect(-4.2, 3.6, _yc - 2.5, _yc + 2.4, 0.9)),
    (FR(50.0), rect(-4.8, 4.2, _yc - 3.0, _yc + 2.8, 1.0)),
    (Z_HIPJ - 0.5, rect(-5.0, 4.5, _yc - 3.1, _yc + 2.8, 1.0)),
], T), both=True)
add("knee", "shin", joint((0.0, _yc, Z_KNEE), 2.9, "y", P, hl=2.9), both=True)
# shin: front rows 60-73 cols 55-59; side rows 57-74 cols 8-14 -> 9-14
add("shin", "shin", loft("z", [
    (FR(73.6), rect(-3.6, 2.2, _yc - 2.2, _yc + 2.2, 0.8)),
    (FR(66.0), rect(-3.8, 3.0, _yc - 2.5, _yc + 2.5, 0.9)),
    (FR(59.8), rect(-3.8, 3.4, _yc - 2.5, _yc + 2.5, 0.9)),
], T), both=True)
add("ankle", "foot", joint((-0.6, _yc, Z_ANKLE), 2.7, "y", P, hl=2.8), both=True)
# foot: a flat wedge-less block like the side view: rows 75/76-80 (5-6 px tall over its whole length), heel
# col 14 (x -3.8) to toe col 0 (x 11.2), top sloping only from row 75 at the ankle to row 76 at the toe; the red
# ankle ball sits at the heel end. Front: rows 75-81, 5-6 px wide.
add("foot", "foot", loft("x", [
    (-3.8, rect(_yc - 2.7, _yc + 2.7, Z_SOLE, FR(75.6), 0.6)),
    (11.2, rect(_yc - 2.6, _yc + 2.6, Z_SOLE, FR(76.6), 0.6)),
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
CARRIER = {"emblem": "chest", "emblem_eye": "chest", "eye": "helmet"}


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
            if gk != group_of(n):  # decal: only the carrier's depth (x) fit, keep the measured y/z outline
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
