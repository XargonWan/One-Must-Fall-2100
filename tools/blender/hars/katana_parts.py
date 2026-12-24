"""Katana (FIGHTR5) clean low-poly parts, measured on the MECHLAB turntable (anim 20) like blueprints.

Edit by hand. Units = MECHLAB px, hull frame (x front, y = HAR's left = image right in the front view, z up).
Front view f00 at frame (87, 0), side view f05 at frame (145, 0), turntable axis column 155.50 (katana_hull.npz).
Paint follows the sprite: chest/hips/collar P (primary), armour T (tertiary), crown, shoulder spikes,
forearms, shins and the two wrist swords S (secondary).
Right-side parts are authored (y < 0, image left in the front view) and mirrored to the left.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sculpt_clean import P, S, T, box, joint, loft, mirror, prism, rect  # noqa: E402

COS, SIN = math.cos(math.radians(15)), math.sin(math.radians(15))


def FC(c):  # front view column -> y
    return c + 87 + 0.5 - 155.50


def FR(r, x=0.0):  # front view row -> z (row centre)
    return (60 - (0 + r + 0.5) + x * SIN) / COS


def SC(c):  # side view column -> x (front = image left)
    return 155.50 - (145 + c + 0.5)


Z_HEAD_TOP = FR(6.0)
Z_CHIN = FR(15.0)
Z_NECK = FR(16.5)
Z_SHO = FR(18.5)        # arm axis (rows 15-22)
Z_WAIST = FR(35.0)
Z_HIPJ = FR(45.0)       # hip balls (rows 42-47, cols 58-61 / 75-78)
Z_KNEE = FR(66.5)
Z_ANKLE = FR(81.5)
Z_SOLE = (60 - 88.5) / COS  # side view bottom row
Y_SHO = 20.0
Y_ELB = 44.0            # col 24
Y_WRI = 58.0            # col 10
Y_HAND = 62.0
Y_LEG = 6.0

BONES = {
    "pelvis": ((0, 0, FR(52.0)), (0, 0, Z_HIPJ)),
    "spine": ((0, 0, Z_HIPJ), (0, 0, Z_WAIST)),
    "chest": ((0, 0, Z_WAIST), (0, 0, Z_NECK)),
    "neck": ((0, 0, Z_NECK), (0, 0, Z_CHIN)),
    "head": ((0, 0, Z_CHIN), (0, 0, Z_HEAD_TOP)),
}
for _s, _g in (("r", -1), ("l", 1)):
    BONES.update({
        f"shoulder_{_s}": ((0, _g * 6.0, Z_SHO + 1.0), (0, _g * Y_SHO, Z_SHO)),
        f"upperarm_{_s}": ((0, _g * Y_SHO, Z_SHO), (0, _g * Y_ELB, Z_SHO)),
        f"forearm_{_s}": ((0, _g * Y_ELB, Z_SHO), (0, _g * Y_WRI, Z_SHO)),
        f"hand_{_s}": ((0, _g * Y_WRI, Z_SHO), (0, _g * Y_HAND, Z_SHO)),
        f"thigh_{_s}": ((0, _g * Y_LEG, Z_HIPJ), (0, _g * Y_LEG, Z_KNEE)),
        f"shin_{_s}": ((0, _g * Y_LEG, Z_KNEE), (0, _g * Y_LEG, Z_ANKLE)),
        f"foot_{_s}": ((0, _g * Y_LEG, Z_ANKLE), (5.0, _g * Y_LEG, Z_SOLE + 1.0)),
    })

PARTS = []


def add(name, bone, part, both=False):
    if both:
        PARTS.append((name + "_r", bone + "_r", part))
        PARTS.append((name + "_l", bone + "_l", mirror(part)))
    else:
        PARTS.append((name, bone, part))


# ---------------------------------------------------------------- head: small inverted wedge + V crown
# front: row 7 cols 57-80 (with crown), row 12 cols 62-75, row 15 cols 64-72; face T cols 66-70
# side: rows 4-10 cols 6-15 (x 4..-5)
add("helmet", "head", loft("z", [
    (Z_CHIN - 0.5, rect(-3.0, 3.5, -3.5, 3.5, 0.8)),
    (FR(11.0), rect(-4.5, 4.0, -6.0, 6.0, 1.2)),
    (FR(7.5), rect(-4.5, 3.5, -5.5, 5.5, 1.2)),
    (Z_HEAD_TOP, rect(-3.5, 2.5, -3.5, 3.5, 1.0)),
], T))
# V crown (S): horns from the brow up and out to rows 4 cols 54/82
_crown = [(-14.0, FR(3.5)), (-12.0, FR(3.5)), (-5.0, FR(8.0)), (5.0, FR(8.0)), (12.0, FR(3.5)), (14.0, FR(3.5)),
          (8.0, FR(10.5)), (-8.0, FR(10.5))]
add("crown", "head", prism("x", 1.0, 4.0, _crown, S))
# collar (P): rows 11-16 cols 62-75
add("collar", "neck", box((-3.5, -6.0, Z_NECK - 1.0), (4.5, 6.5, FR(11.5)), P, chamfer=1.0))

# ---------------------------------------------------------------- chest: wide inverted trapezoid (P)
# front: row 16 hw 9, row 20 hw 21, row 23 hw 20, row 25 hw 17, row 30 hw 13.5, row 34 hw 10.5
# side: row 17 x 7..-7, row 24 x 10..-8, row 30 x 7..-4, row 34 x 5..-4
# HD detail pass: the sprite/HD chest is armour (T, blue) above row ~24 and the gold V plates (P) below, so the
# loft is split there (both halves fit as one "chest" group, see CARRY).
add("chest_lo", "chest", loft("z", [
    (FR(35.0), rect(-4.0, 5.0, -9.5, 9.5, 1.2)),
    (FR(30.0), rect(-5.0, 7.0, -13.5, 13.5, 1.5)),
    (FR(24.5), rect(-8.0, 10.0, -17.5, 17.5, 2.0)),
], P))
add("chest_up", "chest", loft("z", [
    (FR(24.5), rect(-8.0, 10.0, -17.5, 17.5, 2.0)),
    (FR(21.5), rect(-8.0, 9.5, -20.5, 20.5, 2.0)),
    (FR(16.5), rect(-7.0, 7.0, -12.0, 12.0, 1.5)),
], T))
# HD: secondary (S) flank fins down the chest sides, rows 25-34 (cols 51-58 / 78-84)
_fin = prism("x", -3.0, 6.0, [(-18.6, FR(24.8)), (-16.2, FR(24.8)), (-9.6, FR(34.5)), (-11.0, FR(34.5))], S)
PARTS.append(("chest_fin_r", "chest", _fin))
PARTS.append(("chest_fin_l", "chest", mirror(_fin)))
# HD: gold (P) cheek plates beside the blue face, rows 11-14 cols 62-65 / 71-74
_cheek = prism("x", 3.0, 4.9, [(-6.4, FR(11.0)), (-2.8, FR(11.0)), (-2.8, FR(14.8)), (-5.0, FR(14.8))], P)
PARTS.append(("cheek_r", "head", _cheek))
PARTS.append(("cheek_l", "head", mirror(_cheek)))
# centre stripe (T): cols 66-70 rows 17-42 on the chest/abdomen face
add("stripe", "chest", prism("x", 4.6, 6.2, [(-1.6, FR(35.0)), (1.6, FR(35.0)), (1.6, FR(19.0)), (-1.6, FR(19.0))], T))
# shoulder spikes (S): blades from the pad edge (rows 21, cols 45-49) up and out to row 10 col 42
add("spike", "chest", prism("x", -2.5, 2.5, [(-26.5, FR(9.5)), (-24.5, FR(9.5)), (-18.0, FR(21.5)),
                                             (-22.5, FR(22.0))], S))
PARTS.append(("spike_l", "chest", mirror(PARTS[-1][2])))
PARTS[-2] = ("spike_r", "chest", PARTS[-2][2])

# ---------------------------------------------------------------- waist, abdomen, pelvis skirt
# abdomen: rows 35-42 cols 62-75 (hw 6.5), side cols 4-14
add("abdomen", "spine", loft("z", [
    (FR(43.0), rect(-4.0, 5.0, -7.0, 7.0, 1.0)),
    (FR(35.5), rect(-4.0, 5.5, -7.0, 7.0, 1.0)),
], P))
# HD: the abdomen is a stack of gold ribs (3 bands proud of the core)
for _i, _r in enumerate((37.0, 39.5, 42.0)):
    add(f"abd_rib{_i}", "spine", loft("z", [(FR(_r + 0.7), rect(-4.4, 6.1, -7.5, 7.5, 1.0)),
                                            (FR(_r - 0.7), rect(-4.4, 6.1, -7.5, 7.5, 1.0))], P))
for _g in (-1, 1):  # hip balls (P), front cols 58-61 / 75-78 rows 42-47
    add(f"hip_ball_{'l' if _g > 0 else 'r'}", "pelvis", joint((0.5, _g * 9.0, Z_HIPJ), 2.8, "y", P, hl=1.6))
# pelvis + skirt (T): rows 43-47 hw 10, rows 48-53 hw 12; side x 5..-6.5
add("pelvis", "pelvis", loft("z", [
    (FR(53.8), rect(-6.5, 5.0, -12.5, 12.5, 1.2)),
    (FR(48.0), rect(-6.0, 5.0, -11.0, 11.0, 1.2)),
    (FR(42.5), rect(-5.0, 5.0, -8.0, 8.0, 1.0)),
], T))
# front P triangle on the skirt (rows 46-53)
add("skirt_p", "pelvis", prism("x", 4.6, 5.6, [(-8.0, FR(46.0)), (8.0, FR(46.0)), (0.0, FR(53.5))], P))

# ---------------------------------------------------------------- legs (right authored, mirrored)
# thigh T: rows 54-66 cols 56-67 (y -12..-1); side cols 5-16 (x 5..-6)
_yc = -Y_LEG
# owner: stance legs were off. Traced per leg on f00 (y = col - 68): thighs bulge to col 55 (y -13.5) at rows
# 56-61 and keep a 1-px gap at col 68 from row 54; cream greaves rows 67-81 with a 2-px gap (cols 68-69):
# row 69 cols 59-66, row 75 cols 60-67, row 81 cols 62-67. No tune for thigh/shin: traced.
add("thigh", "thigh", loft("z", [
    (FR(66.8), rect(-5.0, 4.0, -11.0, -0.7, 1.2)),
    (FR(60.0), rect(-6.0, 5.0, -13.6, -0.6, 1.2)),
    (FR(53.5), rect(-6.0, 5.0, -12.5, -0.6, 1.2)),
], T), both=True)
add("knee", "shin", joint((0.0, _yc, Z_KNEE), 2.4, "y", T, hl=3.5), both=True)
add("shin", "shin", loft("z", [
    (FR(81.8), rect(-4.5, 3.0, -7.0, -1.0, 0.8)),
    (FR(75.0), rect(-4.5, 3.0, -9.0, -1.0, 0.9)),
    (FR(67.0), rect(-4.5, 3.5, -10.0, -1.4, 0.9)),
], S), both=True)
# foot T: rows 82-88, front cols 60-68 (hw 4.5), side cols 5-16 (x 5..-6.5)
add("foot", "foot", loft("x", [
    (-6.5, [(_yc - 4.0, Z_SOLE), (_yc + 4.0, Z_SOLE), (_yc + 4.0, FR(81.5)), (_yc - 4.0, FR(81.5))]),
    (2.0, [(_yc - 4.5, Z_SOLE), (_yc + 4.5, Z_SOLE), (_yc + 4.2, FR(82.0)), (_yc - 4.2, FR(82.0))]),
    (5.5, [(_yc - 4.0, Z_SOLE), (_yc + 4.0, Z_SOLE), (_yc + 3.5, Z_SOLE + 3.0), (_yc - 3.5, Z_SOLE + 3.0)]),
], T), both=True)

# ---------------------------------------------------------------- arms (right authored, mirrored)
# upper arm T: rows 15-22 cols 24-50
add("upperarm", "upperarm", loft("y", [
    (-17.0, rect(FR(22.5), FR(15.0), -5.5, 5.5, 1.5)),
    (-43.5, rect(FR(22.5), FR(15.5), -4.5, 4.5, 1.2)),
], T), both=True)
# HD: the upper arm is ribbed (4 armour rings)
for _i, _y in enumerate((-22.0, -27.0, -32.0, -37.0)):
    _w = 6.1 - 0.9 * _i / 3
    add(f"arm_rib{_i}", "upperarm", loft("y", [(_y + 0.8, rect(FR(23.0), FR(14.6), -_w, _w, 1.5)),
                                               (_y - 0.8, rect(FR(23.0), FR(14.6), -_w, _w, 1.5))], T), both=True)
add("elbow", "forearm", joint((0, -Y_ELB, Z_SHO), 2.2, "y", T, hl=1.2), both=True)
# forearm S: rows 16-22 cols 9-24
add("forearm", "forearm", loft("y", [
    (-44.5, rect(FR(22.5), FR(16.0), -4.0, 4.0, 1.0)),
    (-57.5, rect(FR(21.5), FR(17.0), -3.5, 3.5, 1.0)),
], S), both=True)
# hand S: cols 0-9 rows 18-21 (fist round the sword grip)
add("hand", "hand", box((-2.8, -Y_HAND, FR(21.8)), (2.8, -Y_WRI + 0.5, FR(17.0)), S, chamfer=0.8), both=True)
# sword guard/pommel point S: outward horizontal prong at the fist, rows 17-22 to col 0 (y -68)
add("prong", "hand", prism("x", -1.5, 1.5, [(-61.0, FR(22.0)), (-61.0, FR(16.5)), (-68.0, FR(19.0))], S), both=True)
# sword blade S (owner: was too short/thin): a long kite traced row by row on f00 (front col -> y = col - 68)
# and f05 (side col -> x = 10 - col): tip row 0 cols 7-8, widest rows 11-21 (cols 3-9, 6 px), tapering to the
# point at row 42 col 14; the side view shows it 6 px deep at rows 4-7 and ~3 px lower down. No tune: traced.
_BL = [  # (front row, y0, y1, x0, x1)
    (-0.5, -61.5, -59.5, -2.0, 1.0),
    (6.0, -62.5, -59.5, -3.0, 3.5),
    (15.0, -64.5, -58.5, -2.5, 2.5),
    (21.0, -65.0, -59.0, -2.2, 2.2),
    (25.0, -63.5, -57.5, -2.0, 2.0),
    (31.0, -60.5, -55.5, -1.8, 1.8),
    (37.0, -57.5, -54.5, -1.4, 1.4),
    (42.5, -54.6, -53.6, -0.7, 0.7),
]
add("blade", "hand", loft("z", [(FR(r), rect(x0, x1, y0, y1)) for r, y0, y1, x0, x1 in _BL], S), both=True)
# ---------------------------------------------------------------- blueprint fit (per part group)
# katana_tune.json: {group: [dx, dy, dz, sx, sy, sz]} measured against all 20 MECHLAB views by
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


# HD-detail parts follow their carrier's fit; only the carriers define the group centroid
CARRY = {"chest_lo": "chest", "chest_up": "chest", "chest_fin": "chest", "cheek": "helmet",
         "abd_rib0": "abdomen", "abd_rib1": "abdomen", "abd_rib2": "abdomen",
         "arm_rib0": "upperarm", "arm_rib1": "upperarm", "arm_rib2": "upperarm", "arm_rib3": "upperarm"}
_CARRIER_PARTS = {"chest_lo", "chest_up"}


def apply_tune(parts, tune):
    groups = {}
    for n, _b, (V, _F, _C) in parts:
        g0 = group_of(n)
        if g0 in CARRY and g0 not in _CARRIER_PARTS:
            continue
        groups.setdefault(CARRY.get(g0, g0), []).append((n, V))
    out = []
    for n, b, (V, F, C) in parts:
        t = tune.get(CARRY.get(group_of(n), group_of(n)))
        if t:
            g = -1.0 if n.endswith("_l") else 1.0  # authored on the right; *_l mirrored
            Va = _np.asarray(V, float)
            Vr = Va * [1, g, 1]  # in authored (right-side) frame
            allv = _np.concatenate([_np.asarray(v, float) * [1, -1.0 if m.endswith("_l") else 1.0, 1]
                                    for m, v in groups[CARRY.get(group_of(n), group_of(n))]])
            c = (allv.min(0) + allv.max(0)) / 2
            Vr = (Vr - c) * t[3:6] + c + t[0:3]
            V = (Vr * [1, g, 1]).tolist()
        out.append((n, b, (V, F, C)))
    return out


_TUNE = Path(__file__).with_name("katana_tune.json")
if _TUNE.exists() and not _os.environ.get("PARTS_NO_TUNE"):
    PARTS = apply_tune(PARTS, _json.loads(_TUNE.read_text()))
    # keep the bones on the fitted joint balls (legs spread by the knee/ankle fit)
    _t = _json.loads(_TUNE.read_text())
    # the legs converge toward the feet: knee follows the shin fit, ankle/foot the foot fit
    _ds, _df = _t.get("shin", [0, 0])[1], _t.get("foot", [0, 0])[1]
    for _s, _g in (("r", -1), ("l", 1)):
        _sh = {"thigh": (0.0, -_g * _ds), "shin": (-_g * _ds, -_g * _df), "foot": (-_g * _df, -_g * _df)}
        for _bn, (_a, _b) in _sh.items():
            _h, _tl = BONES[f"{_bn}_{_s}"]
            BONES[f"{_bn}_{_s}"] = ((_h[0], _h[1] + _a, _h[2]), (_tl[0], _tl[1] + _b, _tl[2]))
