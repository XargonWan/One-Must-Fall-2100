"""Katana (FIGHTR5) clean low-poly parts, REBUILT on the original MECHLAB turntable sprites (anim 20).

Edit by hand. Units = MECHLAB px, hull frame (x front, y = HAR's left = image right in the front view, z up).
Front view f00 at frame (87, 0), side view f05 at frame (145, 0), turntable axis column 155.50 (katana_hull.npz).
FR(r, x) = z of an edge at depth x that the 15-deg MECHLAB camera draws at front row r (front faces use their own x).
Feature checklist and paint map: docs/comparison/KATANA_DETAILS.md. Paint (sprite channels, default scheme):
  T (tertiary)  helmet/face, chest armour, arm tubes, thighs, feet, centre lines
  P (primary)   cheek guard, chest chevron, pectoral V plates, abdomen, hips
  S (secondary) crescent horns, shoulder spikes, collar plates, chest fins, forearm cones, swords, shin greaves
Right-side parts are authored (y < 0, image left in the front view) and mirrored to the left.
The skeleton (BONES) is the one of the previous model, so the traced pose library stays valid.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sculpt_clean import P, S, T, adder, box, joint, loft, prism, rect  # noqa: E402,F401

BORE = 7  # dark mid-grey (har_recolor.gdshader), as in pyros_parts
COS, SIN = math.cos(math.radians(15)), math.sin(math.radians(15))


def FC(c):  # front view column edge -> y
    return c + 87 - 155.50


def FR(r, x=0.0):  # front view row edge -> z, for an edge at depth x
    return (60 - r + x * SIN) / COS


def _FRC(r):  # row CENTRE (the previous model's bone convention)
    return (60 - (r + 0.5)) / COS


Z_HEAD_TOP = _FRC(6.0)
Z_CHIN = _FRC(15.0)
Z_NECK = _FRC(16.5)
Z_SHO = _FRC(18.5)
Z_WAIST = _FRC(35.0)
Z_HIPJ = _FRC(45.0)
Z_KNEE = _FRC(66.5)
Z_ANKLE = _FRC(81.5)
Z_SOLE = (60 - 88.5) / COS
Y_SHO = 20.0
Y_ELB = 44.0
Y_WRI = 58.0
Y_HAND = 62.0
Y_LEG = 6.0

BONES = {
    "pelvis": ((0, 0, _FRC(52.0)), (0, 0, Z_HIPJ)),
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
        # previous model's leg fit (ankle 4.5 px toward the centre): kept so the traced poses stay valid
        f"shin_{_s}": ((0, _g * Y_LEG, Z_KNEE), (0, _g * (Y_LEG - 4.5), Z_ANKLE)),
        f"foot_{_s}": ((0, _g * (Y_LEG - 4.5), Z_ANKLE), (5.0, _g * (Y_LEG - 4.5), Z_SOLE + 1.0)),
    })

# arm blades: own bone per side (child of the forearm, see katana.json extra_bones), pivot at the HILT (col 7.5,
# row 19.5), axis straight up to the upper tip (row 0). set_repair_pose counter-rotates x_katana_blade_* so the
# blade stays near-vertical like the sprite's.
for _s, _g in (("r", -1), ("l", 1)):
    BONES[f"x_katana_blade_{_s}"] = ((0, _g * -FC(7.5), FR(19.5)), (0, _g * -FC(7.5), FR(0.0)))

# repair-bay-only bones (`_rp_` in the name: HarView3D.apply_repair_adjust collapses them outside the repair pose, so
# the turntable and fights are unchanged): crest wings + dark V on the head, horizontal spike pairs on the chest top
for _s, _g in (("r", -1), ("l", 1)):
    BONES[f"x_katana_rp_wing_{_s}"] = ((0, _g * -FC(62.0), _FRC(9.0)), (0, _g * -FC(54.0), _FRC(5.0)))
    BONES[f"x_katana_rp_cspike_{_s}"] = ((0, _g * -FC(55.0), _FRC(18.0)), (0, _g * -FC(40.0), _FRC(18.0)))
BONES["x_katana_rp_vee"] = ((0, 0, _FRC(9.0)), (0, 0, _FRC(6.0)))


def ering(a0, a1, b0, b1, n=14, p=2.4):
    """Rounded (super-ellipse) ring, n verts, same vertex count everywhere: pills, lobes, rounded plates."""
    ca, cb, ra, rb = (a0 + a1) / 2, (b0 + b1) / 2, abs(a1 - a0) / 2, abs(b1 - b0) / 2
    out = []
    for k in range(n):
        t = 2 * math.pi * k / n
        c, s_ = math.cos(t), math.sin(t)
        out.append((ca + ra * math.copysign(abs(c) ** (2 / p), c), cb + rb * math.copysign(abs(s_) ** (2 / p), s_)))
    return out


def pill(x0, x1, y0, y1, z0, z1, ch, n=10):
    """Capsule-like block: vertical (z) loft of elliptical rings with rounded ends."""
    zc, hz = (z0 + z1) / 2, abs(z1 - z0) / 2
    secs = []
    for u, sc in ((-1.0, 0.45), (-0.72, 0.85), (0.0, 1.0), (0.72, 0.85), (1.0, 0.45)):
        secs.append((zc + u * hz, ering(*_sc(x0, x1, sc), *_sc(y0, y1, sc), n=n, p=2.0)))
    return loft("z", secs, ch)


def _sc(a, b, k):
    c, h = (a + b) / 2, (b - a) / 2 * k
    return c - h, c + h


PARTS = []
add = adder(PARTS)

# ================================================================ HEAD
# helmet (T): narrow face cols 66-71 rows 7-15 (front), side rows 8-17 cols 8-16 behind the cheek guard
add("helmet", "head", loft("z", [
    (FR(16.5), rect(-4, 1.5, FC(64), FC(73.5), 1.0)),
    (FR(13.0), rect(-5.5, 2.5, FC(63), FC(74.5), 1.5)),
    (FR(9.0), rect(-5, 2.5, FC(65.5), FC(72), 1.2)),
    (FR(7.3), rect(-2.5, 1, FC(67), FC(70.5), 1.0)),
], T))
# cheek guard (P): rows 11-15 cols 62-66 beside the face, side cols 3-8 (projects forward of the face, x up to 7)
add("cheek", "head", loft("z", [
    (FR(15.0, 5), rect(-3.0, 5.0, FC(63.5), FC(67), 1.0)),
    (FR(12.5, 7), rect(-3.5, 7.0, FC(62), FC(67), 1.2)),
    (FR(11.0, 6), rect(-3.0, 6.0, FC(62.5), FC(66.5), 1.0)),
], P), both=True)
# visor (T: the sprite's face is the tertiary channel, dark mid-grey in the grey ramp): a flat shallow plate over the face, cols 65.5-71.5 rows 8.5-15
# (no nose ridge; it stays inside the helmet's front so the turntable silhouette is unchanged)
add("visor", "head", loft("z", [
    (FR(15.2, 3.2), rect(-3.4, 3.4, FC(66), FC(71), 0.9)),
    (FR(12.0, 3.4), rect(-3.8, 3.8, FC(65.5), FC(71.5), 1.0)),
    (FR(8.8, 3.0), rect(-3.2, 3.2, FC(66), FC(71), 0.9)),
], T))
# crescent horns (S): from the brow (row 11 col 62 / row 7 col 66) up and out to the tip row 4 col 54. The repair bay
# sprite has wider P wings with a dark V, but wedge wings cost 0.02-0.03 IoU on turntable views 0 and 10: the turntable
# silhouette wins (R4 stays open)
for _k, _poly in enumerate((
        [(FC(66.5), FR(7)), (FC(66.5), FR(9.5)), (FC(62.5), FR(11.5)), (FC(59), FR(10.5)), (FC(57), FR(7.5)),
         (FC(60), FR(6))],
        [(FC(60), FR(6)), (FC(57), FR(7.5)), (FC(55), FR(6.5)), (FC(54.3), FR(4.2)), (FC(55.8), FR(4.8))])):
    add(f"horn{_k}", "head", prism("x", -2.0, 1.6, _poly, S), both=True)

# repair-bay crest (R4): wide wings flaring up and out from the helmet top (P inner, S tips) with a dark V between them;
# repair-only (bone x_katana_rp_wing_*), invisible everywhere else
add("rp_wing", "x_katana_rp_wing", prism("x", -1.6, 1.6, [(FC(63), FR(12.5)), (FC(61.5), FR(9)), (FC(58), FR(6.5)),
                                                         (FC(53), FR(3.0)), (FC(54.5), FR(7.5)), (FC(57), FR(11.0)),
                                                         (FC(60), FR(14.0))], P), both=True)
add("rp_vee", "x_katana_rp_vee", prism("x", 3.0, 3.8, [(FC(62.5), FR(4.5)), (FC(65.5), FR(4.5)), (FC(68.5), FR(10.0)),
                                                      (FC(71.5), FR(4.5)), (FC(74.5), FR(4.5)), (FC(68.5), FR(13.5))], BORE))

# ================================================================ TORSO
# upper chest armour (T): rows 16-23 between the shoulders, side rows 15-23 cols 3-17
add("chest_up", "chest", loft("z", [
    (FR(24.0), rect(-6.5, 6.5, FC(54.5), FC(83), 2.0)),
    (FR(19.0), rect(-7, 6, FC(51.5), FC(86), 2.0)),
    (FR(16.8, 3), rect(-3, 2.5, FC(58.5), FC(79), 1.5)),
], T))
# collar plates (S): rows 16-19 cols 52-63 / 74-84, sloping down to the shoulders
add("collar", "chest", loft("y", [
    (FC(64.2), ering(FR(16.3), FR(18.3), -4.2, 4.6, 12)),
    (FC(62.0), ering(FR(15.9), FR(20.4), -5.5, 6.0, 12)),
    (FC(57.0), ering(FR(16.6), FR(20.3), -5.5, 6.0, 12)),
    (FC(52.2), ering(FR(17.6), FR(19.2), -4.0, 4.6, 12)),
], S), both=True)
# chevron (P): two strokes cols 64-66 / 70-72 rows 18-20 joining into a block cols 64-71 rows 20-22
add("chevron", "chest", prism("x", 5.0, 7.2, [(FC(64), FR(18.2, 7)), (FC(66.5), FR(18.2, 7)), (FC(68.5), FR(20.2, 7)),
                                              (FC(68.5), FR(23, 7)), (FC(64.5), FR(23, 7)), (FC(63.5), FR(20.5, 7))],
                                     P), both=True)
# solid cores (T, closed lofts) behind and between the banded plates: no background shows through the torso/waist from
# any angle (the sprite torso is solid). torso_core rows 17.5-38 overlaps chest_up/bands/pec/fins and waist_core
# (rows 33.5-47.5, 4.5 px), waist_core overlaps the pelvis (rows 42-47.5) and hips; all stay inside the old silhouette
add("torso_core", "chest", loft("z", [
    (FR(33.0), rect(-4.2, 4.2, FC(60.6), FC(76.4), 1.2)),
    (FR(30.6), rect(-4.7, 5.5, FC(58.8), FC(78.2), 1.2)),
    (FR(29.4), rect(-4.7, 6.5, FC(57.5), FC(79.5), 2.0)),
    (FR(24.0), rect(-6.3, 6.3, FC(55), FC(81), 2.0)),
    (FR(17.5), rect(-6.0, 6.0, FC(54), FC(82), 1.5)),
], T))
add("waist_core", "spine", loft("z", [
    (FR(47.5), rect(-5.0, 3.8, FC(58.5), FC(78.5), 1.2)),
    (FR(43.8), rect(-4.7, 3.8, FC(58.5), FC(78.5), 1.2)),
    (FR(42.4), rect(-4.7, 4.2, FC(61.5), FC(75.5), 1.2)),
    (FR(41.0), rect(-4.7, 4.0, FC(62.2), FC(74.8), 1.2)),
    (FR(36.0), rect(-3.7, 3.4, FC(62.5), FC(74.5), 1.2)),
    (FR(30.4), rect(-4.7, 5.0, FC(61.0), FC(76.0), 1.2)),
    (FR(28.0), rect(-4.7, 5.0, FC(61.0), FC(76.0), 1.2)),
], T))
# core of the lower chest + abdomen (T, shows as the centre line between the P plates and as the back)
add("core", "spine", loft("z", [
    (FR(43.0), rect(-4, 3.5, FC(62.5), FC(75), 1.2)),
    (FR(34.0), rect(-4.2, 3.6, FC(62.5), FC(74.5), 1.2)),
    (FR(30.6), rect(-4.7, 5.0, FC(61), FC(76), 1.2)),
    (FR(29.4), rect(-5.0, 6.0, FC(57.5), FC(79.5), 2.0)),
    (FR(24.0), rect(-6.5, 6.3, FC(55), FC(82), 2.0)),
], T))
# shoulder yoke (S): flat horizontal shelf rows 16-21 across both shoulders, small V notch at the centre, no bulge
(lambda *a, **k: None)("yoke", "chest", prism("x", -5.0, 6.4, [(FC(51.5), FR(16.2, 6)), (FC(66.2), FR(16.2, 6)), (FC(68.0), FR(17.8, 6)),
                                          (FC(66.2), FR(18.4, 6)), (FC(66.2), FR(21.0, 6)), (FC(51.5), FR(21.0, 6))], S), both=True)
# chest plates (P): broad sloped mirrored plates, fat at the shoulder, curving to a V at the sternum (row 33.5); real ridges:
# top lip rows 22-24, groove row 25, groove row 30, lower lip rows 30.6-31.5
_CP = [(33.6, 5.6, 63.5), (32.6, 6.2, 61.5), (31.6, 6.4, 60.0), (30.6, 7.0, 59.4), (30.0, 7.3, 58.8), (29.4, 8.3, 58.0),
       (26.0, 9.3, 55.2), (25.2, 8.2, 54.6), (24.4, 9.8, 54.0), (22.4, 9.9, 52.8), (21.9, 7.5, 54.0)]
add("chest_plate", "chest", loft("z", [(FR(r, d), ering(0.0, d, FC(c), FC(67.3), 14, 3.0)) for r, d, c in _CP], P), both=True)
# sternum groove strip (T): 1.2 px centre strip from the yoke notch to row 41, sunk between the plates
add("sternum", "chest", loft("z", [(FR(41.0), rect(-4.0, 5.2, FC(67.4), FC(68.6), 0.3)), (FR(21.0), rect(-5.5, 6.6, FC(67.4), FC(68.6), 0.3))], T))
# abdomen drum segments (P halves, T gaps from the cores): 4-5 horizontal arched segments, 14 -> 11 px wide
for _i, (_r0, _r1, _hw) in enumerate([(33.2, 34.8, 7.2), (35.0, 36.4, 6.8), (36.8, 38.2, 6.1), (38.6, 40.0, 5.9), (40.1, 41.6, 6.0)]):
    _rm = (_r0 + _r1) / 2
    _df = 6.3 if _i == 4 else 5.3  # drum ~10 px deep, small bump (11) at the belt row 40
    add(f"abdomen_seg{_i}", "spine", loft("z", [
        (FR(_r1), ering(-3.7, _df - 0.5, FC(68.5 - _hw + 0.4), FC(67.5), 14, 3.0)),
        (FR(_rm), ering(-3.7, _df, FC(68.5 - _hw), FC(67.5), 14, 3.0)),
        (FR(_r0), ering(-3.7, _df - 0.5, FC(68.5 - _hw + 0.4), FC(67.5), 14, 3.0))], P), both=True)
# belt (T): one narrow straight band rows 41.4-43, no buckle
add("belt", "spine", loft("z", [(FR(43.0), ering(-4.7, 5.6, FC(62.2), FC(74.8), 16, 3.0)), (FR(41.4), ering(-4.7, 5.6, FC(62.2), FC(74.8), 16, 3.0))], T))
# side fins (S): rows 24-30.8 (the sprite's rib cage ends at row 30, abdomen below is 13-15 px), cols 51-56 at the top (also in the back view)
add("fin", "chest", prism("x", -4.5, 4.5, [(FC(51.5), FR(24)), (FC(56.0), FR(24.5)), (FC(58.0), FR(29.8)),
                                           (FC(55.8), FR(30.0))], S), both=True)
# ================================================================ HIPS
# pelvis core (T): rows 42-47, the centre is blue front AND back (crotch trapezoid cols 61-75 -> col 68)
add("pelvis", "pelvis", loft("z", [
    (FR(48.0, 5), rect(-4.5, 4.5, FC(67), FC(70.5), 1.0)),
    (FR(42.0, 5.5), rect(-4.7, 3.6, FC(62.0), FC(75.0), 1.5)),
], T))
# hip blocks (P): rows 42-47 cols 58-61 / 76-78, full depth (side rows 44-50 P cols 5-16)
add("hip", "pelvis", loft("z", [
    (FR(43.3), ering(-4.7, 4.2, FC(58.6), FC(61.2), 14)),
    (FR(43.5), ering(-5.7, 4.4, FC(58.0), FC(62.0), 14)),
    (FR(46.0), ering(-5.7, 4.4, FC(58.0), FC(63.2), 14)),
    (FR(47.8), ering(-4.7, 4.2, FC(58.6), FC(62.6), 14)),
], P), both=True)
# hip skirt plate (P): ONE wide convex plate cols 58-78 rows 43-52, groove near row 46, V lower edge ending in a tip at row 52
_HP = [(52.2, 0.8, 4.8), (51.0, 3.4, 5.2), (49.0, 6.0, 5.6), (47.0, 8.4, 5.3), (46.2, 8.0, 4.5), (45.4, 9.2, 4.6), (43.6, 10.0, 4.4), (42.8, 8.5, 4.2)]
add("hip_plate", "pelvis", loft("z", [(FR(r, 0), ering(-6.5 if r > 48 else -5.7, d, FC(68.5 - w), FC(68.5 + w), 16, 3.0)) for r, w, d in _HP], P))
# hip groove (T): the sprite's rows 45-46 are P at the sides (hip blocks) and T in the centre (the plate groove): a paint band
# 0.2 px proud of the plate, so the centre reads T while the hip blocks stay P (P count 21 + 21 -> ~23 vs sprite 24)
_HG = [(46.8, 7.7, 3.4), (45.8, 8.8, 4.6), (45.2, 9.4, 5.0)]
add("hip_groove", "pelvis", loft("z", [(FR(r, d), ering(-4.0, d, FC(68.5 - w), FC(68.5 + w), 16, 3.0)) for r, d, w in _HG], T))

# ================================================================ LEGS
# thighs (T): rows 48-66, cols 55-67 (1-col gap at 68), rounded; side cols 5-16
add("thigh", "thigh", loft("z", [
    (FR(67.0), rect(-4.5, 4.5, FC(58.5), FC(68), 2.0)),
    (FR(61.0), rect(-5.5, 5.5, FC(56), FC(68), 2.5)),
    (FR(55.0), rect(-5.5, 5.5, FC(56), FC(68), 2.5)),
    (FR(49.0), rect(-5, 5, FC(57.5), FC(66.5), 2.0)),
], T), both=True)
# shin greaves (S): rows 67-81, cols 59-67 narrowing to 62-67; side cols 7-14 (x 3.5..-3.5)
add("shin", "shin", loft("z", [
    (FR(82.0), rect(-3, 2.5, FC(62.5), FC(68), 1.0)),
    (FR(74.0), rect(-3.3, 3, FC(60.5), FC(68), 1.2)),
    (FR(67.0), rect(-3.5, 3.3, FC(59), FC(68), 1.2)),
], S), both=True)
# feet (T): rows 82-87, cols 60-68; side cols 5-17 (x 5.5..-6)
add("foot", "foot", loft("z", [
    (FR(88.0), rect(-5, 5.5, FC(61), FC(68.5), 1.0)),
    (FR(84.5), rect(-5.5, 5.5, FC(60.5), FC(68.5), 1.2)),
    (FR(82.0), rect(-3.5, 3.5, FC(61.5), FC(68), 1.0)),
], T), both=True)

# repair-bay chest spike pairs (R6): horizontal, wide, from the upper chest corners (repair-only)
add("rp_cspike", "x_katana_rp_cspike", prism("x", -1.6, 1.6, [(FC(56), FR(12.0)), (FC(36.5), FR(14.5)), (FC(56), FR(18.0))], S),
    both=True)

# ================================================================ ARMS (T-pose along -y)
# shoulder ball (S): rows 16-22 cols 44-49 (widened +2.5 px per side; round joint, NOT stretched: the chest link is a buried connector)
add("sho_ball", "upperarm", joint((0.0, FC(46.5), FR(19.5)), 3.8, "y", S, hl=3.2), both=True)
# shoulder spike (S): from the shoulder top (row 16.5 cols 44-49) up and out to the tip row 10 col 41. Rooted in the
# upper arm: the MECHLAB turntable (T-pose) shows it up-and-out, and the 65-deg repair pose swings it near-horizontal
# like the repair-bay sprite's spikes (a chest-rooted horizontal pair broke turntable view 0 by 0.03 IoU)
add("spike", "upperarm", prism("x", -1.5, 1.5, [(FC(44.5), FR(17)), (FC(49), FR(17)), (FC(42), FR(9.8)),
                                                (FC(41.2), FR(10.2))], S), both=True)
# upper arm (T): SMOOTH tube cols 25-44 (the sprite has no ribs): rows 15-22 (8 thick) with the sprite's slight
# bulge at col 32 (rows 14-22) and the 7-row taper at the elbow (col 26); 16-sided-ish chamfer = round section
add("upperarm", "upperarm", loft("y", [
    (FC(44.5), rect(FR(22.0), FR(16.5), -3.0, 3.0, 1.3)),
    (FC(38.0), rect(FR(22.5), FR(15.7), -3.4, 3.4, 1.5)),
    (FC(32.0), rect(FR(22.5), FR(15.3), -3.4, 3.4, 1.5)),
    (FC(26.0), rect(FR(22.5), FR(16.4), -3.0, 3.0, 1.3)),
    (FC(24.5), rect(FR(22.3), FR(16.6), -2.9, 2.9, 1.2)),
], T), both=True)
# forearm cone (S, cream): from the elbow (col 25, rows 16-22) to the hilt (col 9, rows 18-22, 5 thick)
add("forearm", "forearm", loft("y", [
    (FC(25.5), rect(FR(22.4), FR(16.6), -3.0, 3.0, 1.3)),
    (FC(17.0), rect(FR(22.2), FR(17.6), -2.6, 2.6, 1.0)),
    (FC(9.0), rect(FR(21.7), FR(18.2), -2.0, 2.0, 0.8)),
], S), both=True)
# thin pin joints (T), 4 px long, overlapping BOTH limb parts by 2.25 px: elbow (upper arm ends col 24.5, forearm
# starts col 25.5, pin cols 22.75-26.75) and wrist (forearm ends col 9, hand box cols 9-11, pin cols 8.2-12.2)
add("elbow_pin", "forearm", joint((0.0, FC(24.75), FR(19.5)), 4.0, "y", T, hl=2.0), both=True)
add("wrist_pin", "hand", joint((0.0, FC(10.2), FR(20.0)), 3.2, "y", T, hl=2.0), both=True)
# hand guard (T): cols 9-11 rows 17-22
add("hand", "hand", box((-2.0, FC(9.2), FR(21.6)), (2.0, FC(10.8), FR(18.0)), T, chamfer=0.6), both=True)
# hilt (S): cols 0-9 rows 18-21 through the blade
add("hilt", "x_katana_blade", loft("y", [
    (FC(9.0), rect(FR(21.5), FR(18.0), -1.8, 1.8, 0.5)),
    (FC(0.0), rect(FR(21.0), FR(18.5), -1.3, 1.3, 0.4)),
], S), both=True)
# sword blade (S): vertical lozenge, tip row 0 col 7, widest by the hilt (cols 3-10), leaning in to the lower
# tip row 42 col 14; side view 5-6 px deep (cols 7-12)
_BL = [(0.0, 7.5, 0.4, 0.4), (4.0, 7.3, 1.3, 1.6), (11.0, 6.8, 2.4, 2.3), (17.0, 6.5, 3.1, 2.7),
       (24.0, 7.5, 2.8, 2.7), (31.0, 10.0, 1.9, 2.1), (37.0, 12.0, 1.1, 1.4), (42.5, 14.2, 0.3, 0.4)]
add("blade", "x_katana_blade", loft("z", [
    (FR(r), [(hx, FC(c)), (0.0, FC(c) + hy), (-hx, FC(c)), (0.0, FC(c) - hy)]) for r, c, hy, hx in _BL], S),
    both=True)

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
    'conn_sho_ball_chest_up': ('chest', 'y', -21.82, -13.68, (40.865, 0.0), 1.6, S, True),
    'conn_shin_thigh': ('thigh', 'z', -10.256, -4.836, (-0.1, -5.0), 1.6, S, True),
    'conn_foot_shin': ('shin', 'z', -25.788, -20.368, (-0.1, -3.25), 1.6, T, True),
    'conn_hilt_wrist_pin': ('hand', 'y', -62.52, -57.12, (41.67, 0.0), 1.05, S, True),
}
for _cn, (_bone, _ax, _t0, _t1, _ab, _r, _ch, _both) in CONNECTORS.items():
    _c = [0.0, 0.0, 0.0]
    _i = 'xyz'.index(_ax)
    _c[_i] = (_t0 + _t1) / 2
    _c[(_i + 1) % 3], _c[(_i + 2) % 3] = _ab
    add(_cn, _bone, _conn(tuple(_c), _r, _ax, abs(_t1 - _t0) / 2, _ch), both=_both)

CARRIER = {}
