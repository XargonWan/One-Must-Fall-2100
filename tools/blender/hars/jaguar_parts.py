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
from sculpt_clean import STEEL, P, S, T, W, _orient, box, joint, loft, mirror, prism, rect  # noqa: E402


def drum(c, r, axis, hl, ch=P, sides=20, e=0.35):
    """HD-reference joint ring: a short cylinder (8 sides) with a small edge bevel, not a ball."""
    i = "xyz".index(axis)
    a, b = c[(i + 1) % 3], c[(i + 2) % 3]
    return loft(axis, [(c[i] + t, [(a + rr * math.cos(2 * math.pi * (k + 0.5) / sides),
                                    b + rr * math.sin(2 * math.pi * (k + 0.5) / sides)) for k in range(sides)])
                       for t, rr in ((-hl, r - e), (-hl + e, r), (hl - e, r), (hl, r - e))], ch)


def ball(c, r, axis="y", ch=P, sides=18, stacks=10):
    """True sphere (owner: the original joints are BALLS): lofted rings along `axis`, `sides` round, smooth shaded."""
    i = "xyz".index(axis)
    a, b = c[(i + 1) % 3], c[(i + 2) % 3]
    secs = []
    for k in range(stacks + 1):
        th = math.pi * (0.04 + 0.92 * k / stacks)
        rr = r * math.sin(th)
        secs.append((c[i] - r * math.cos(th), [(a + rr * math.cos(2 * math.pi * (m + 0.5) / sides),
                                                b + rr * math.sin(2 * math.pi * (m + 0.5) / sides)) for m in range(sides)]))
    return loft(axis, secs, ch)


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
    (_Z0, 5.0), (_Z1, 5.0),  # front = the two face plates (planar: depth only varies across y)
    (_Z1, -4.2), (FR(0.2), -5.2), (FR(1.0), -5.5), (FR(5.0), -5.5), (_Z0, -4.0)]


def _head_slice(y):
    """Slice at lateral offset y (sprite-centred): bottom edge from the front-view half-widths, front face a
    shallow prow (the side view sees the eye slits 2 px behind the front silhouette: x 4.7 at y 0, ~2.7 at
    |y| 4.3), back flat at x -5.3 (side cols 6-16)."""
    a = abs(y - HEAD_YC)
    # HD + owner: STRAIGHT sides (inverted pyramid) under a FLARED top rim. Front: the rim is rows -0.5..0.9 at
    # hw 10 (native row 0 is 20 px, rows 1-2 19 px), then the side steps in to hw 9.3 and runs straight down to the
    # chin (row 8.5, hw 4.5): native rows 3/5/7 hw 8/6.5/5.5 sit on that line within 0.4 px.
    # Owner: "the original face has only two plates": the native front view is a plain inverted trapezoid (row 0
    # hw 10 -> chin row 8.5 hw 4.5, no rim step) whose face is two flat slanted plates meeting in a vertical ridge
    # at the centre, eye slits on them. So zb is one straight edge and the prow depth xf is linear across the
    # whole width (each half of the face stays one plane); no flared rim, no V facets.
    zb = float(_interp(a, [0.0, 4.5, 10.0], [_Z0, _Z0, FR(-0.3)]))
    zt = _Z1
    xf = 4.9 - 0.3 * a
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


_HY = (0.0, 4.5, 10.0)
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
        xs = 4.9 - 0.3 * abs(y - HEAD_YC)
        return rect(z - 0.95, z + 0.95, xs - 0.8, xs + 0.35)  # HD: wide slits on the visor
    _a, _b = sorted([_o, _i])
    add(f"eye_{'l' if _g > 0 else 'r'}", "head", loft("y", [(_a[0], _ring(*_a)), (_b[0], _ring(*_b))], S))  # owner: logos+eyes take the secondary colour
# neck: red joint under the chin (front rows 9-10 cols 58-62; side rows 10-12 cols 10-14)
# HD reference: the neck is a wide metal ring (cylinder), not a block
add("neck_joint", "neck", drum((0.3, HEAD_YC, (Z_NECK - 1.5 + Z_CHIN) / 2), 3.8, "z", (Z_CHIN - Z_NECK + 1.5) / 2, ch=P))  # owner: neck = joint colour (P)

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
# Owner: no stepped flank plates (HD-only); the original chest flank is one plain slanted face.
# cat emblem (S), traced pixel-edge by pixel-edge from f00 rows 15-27 (col/row EDGES, mirrored about col
# edge 60): two ears rising from the outer corners (row 15 col 53, inner edge slanting to col 57 at row 18), a
# small forehead tip between them (row 18 cols 59-60), cheeks narrowing to the chin point (row 27 cols 59-60).
def _E(c, r):
    return (c + 95 - 155.21, FR(r - 0.5))


# Retraced (owner: "redo the logo more accurately") on the native f00 pixels, HD only for the edge shapes:
# outer ear edge vertical at col 53 rows 15-20.5, cheeks stepping in 1 col/row (r21-22 col 54, r23 55,
# r24-25 56, r26 58, r27 59) to the chin point at edge 60 row 28; ear tip 1 px wide (row 15), inner ear edge
# down to the notch at col 57.6 row 18.6, then up to the forehead point (row 18 cols 59-60, apex 60 / 17.6).
_emb_l = [(60, 27.6), (58.2, 26.6), (56, 24.6), (54.0, 22.6), (53, 21.2), (53, 14.8), (54.3, 14.8),
          (57.6, 18.6), (60, 17.6)]
_emb = [_E(c, r) for c, r in _emb_l[:-1]] + [_E(120 - c, r) for c, r in reversed(_emb_l[1:])]
# a thin decal on the chest plate (front face x 8.2 between rows 13 and 27): 0.1 proud, bound to the chest bone
add("emblem", "chest", prism("x", 7.9, 8.3, _emb, S))  # owner: logo = secondary colour
# emblem eyes (body-colour cutouts slanting down toward the centre): image-left eye = row 20 col 55,
# row 21 cols 56-57, row 22 cols 56-58; drawn as body-colour plates 0.1 proud of the emblem
# almond cutouts (HD shape on the native T pixels r20 col 55, r21 56-57, r22 56-58): pointed high outer end,
# pointed inner end low by the nose
_eye_l = [(54.9, 19.9), (57.2, 20.9), (59.4, 22.6), (59.0, 23.0), (56.6, 22.9), (55.4, 21.6)]
for _g in (-1, 1):
    _pts = [_E(c, r) for c, r in _eye_l] if _g < 0 else [_E(120 - c, r) for c, r in reversed(_eye_l)]
    add(f"emblem_eye_{'l' if _g > 0 else 'r'}", "chest", prism("x", 8.0, 8.4, _pts, T))
# HD reference: the chest back is a faceted V (triangle apex down) and the helmet back a faceted point
add("chest_back", "chest", wedge([(-7.75, -13.6, FR(13.6)), (-7.75, 13.6, FR(13.6)), (-7.2, 0.0, FR(26.6))],
                                 (-8.6, 0.0, FR(16.0))))
add("helmet_back", "head", wedge([(-5.1, HEAD_YC - 8.6, _Z1 - 0.9), (-5.1, HEAD_YC + 8.6, _Z1 - 0.9),
                                  (-3.7, HEAD_YC, _Z0 + 0.4)], (-5.9, HEAD_YC, FR(2.6))))
# shoulder spikes: 3-px blades rising up-out of the chest's upper outer corners (front rows 6-11, cols 38-46 /
# 73-81). Owner: they are part of the chest piece (HD + native turntable), not the arms: chest bone.
# Owner (menu close-up, circled): the blade must GROW OUT of the chest's top outer corner, not rise beside it near
# the shoulder ball. The blade's centre line passes through the top-ring corner (y -13, z Z_NECK+0.3 -> edge with
# the flank) and its base is buried 3 px inside the chest; the tip stays on the native line. The spike takes the
# chest's whole fit (FULL), so the root stays on the fitted corner; tip authored in pre-fit space.
_CZ = (FR(28.0) + Z_NECK + 0.3) / 2  # chest bbox centre z (fit pivot)


def _prefit(y, z):  # inverse of the chest fit (jaguar_tune.json "chest": shift 0,0,0.5 scale 0.92/0.88 in y/z)
    return (y / 0.92, (z - 0.5 - _CZ) / 0.88 + _CZ)


_tip = _prefit(-21.8, FR(5.5))
_cor = (-13.6, Z_NECK - 0.6)  # chest top outer corner (top ring hw 13 -> row 13 hw 15)
_d = (_tip[0] - _cor[0], _tip[1] - _cor[1])
_ln = math.hypot(*_d)
_d = (_d[0] / _ln, _d[1] / _ln)
_n = (_d[1], -_d[0])
_bw, _tw, _bur = 1.5, 0.45, 3.0
_root = (_cor[0] - _d[0] * _bur, _cor[1] - _d[1] * _bur)
add("spike", "chest", prism("x", 2.0, 5.6, [
    (_root[0] + _n[0] * _bw, _root[1] + _n[1] * _bw), (_tip[0] + _n[0] * _tw, _tip[1] + _n[1] * _tw),
    (_tip[0] - _n[0] * _tw, _tip[1] - _n[1] * _tw), (_root[0] - _n[0] * _bw, _root[1] - _n[1] * _bw)], T))
PARTS[-1] = ("spike_r", "chest", PARTS[-1][2])
PARTS.append(("spike_l", "chest", mirror(PARTS[-1][2])))

# ---------------------------------------------------------------- waist + abdomen + pelvis
for _g in (-1, 1):  # waist joints: HD shows vertical metal drums (front rows 28-31, cols 53-57 / 62-66)
    add(f"waist_ball_{'l' if _g > 0 else 'r'}", "spine", drum((0.8, _g * 4.6, Z_WAIST), 3.0, "z", 3.3))
# abdomen: front rows 30-40 cols 51-69 -> 53-67; side rows 34-41 cols 5-16
add("abdomen", "spine", loft("z", [
    (FR(40.8), rect(-4.6, 4.0, -7.0, 7.0, 1.0)),
    (FR(40.2), rect(-5.6, 5.0, -7.6, 7.6, 1.3)),
    (FR(31.0), rect(-5.8, 5.4, -9.3, 9.3, 1.3)),
    (FR(30.5), rect(-5.0, 4.4, -8.6, 8.6, 1.0)),
], T))
for _g in (-1, 1):  # hip joints: vertical drums (HD) (front rows 41-42, cols 54-57 / 63-65)
    add(f"hip_ball_{'l' if _g > 0 else 'r'}", "pelvis", drum((0.0, _g * 3.6, Z_HIPJ), 2.0, "z", 1.1))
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
_YI, _YO = -0.05, -6.9
add("thigh", "thigh", loft("z", [
    (FR(57.6), rect(-4.6, 3.6, -6.0, _YI, 0.8)),
    (FR(50.0), rect(-5.2, 4.3, -6.7, _YI, 0.9)),
    (Z_HIPJ - 0.5, rect(-5.2, 4.5, _YO, _YI, 0.9)),
], T), both=True)
# knee pad: a flat red block on the joint (front rows 58-59 over the whole leg width, side cols 10-12)
# HD reference: the knee is a metal cylinder across the leg in the thigh/shin gap, not a flat pad
# Owner: no knee rings/lip (HD-only): back to the original flat red knee pad in the thigh/shin gap
add("knee", "shin", ball((-0.5, -3.1, Z_KNEE), 2.5, "z"), both=True)
add("shin", "shin", loft("z", [
    (FR(74.0), rect(-3.9, 2.3, -5.45, -1.15, 0.7)),
    (FR(67.0), rect(-3.9, 3.1, -5.55, -0.85, 0.8)),
    (FR(60.0), rect(-3.9, 3.3, -5.65, -0.65, 0.8)),
], T), both=True)
# HD reference: the ankle is a flared metal ring round the leg
add("ankle", "foot", ball((-0.5, -3.1, (FR(76.6) + FR(73.8)) / 2), 2.45, "z"), both=True)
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
    (-17.4, rect(FR(19.9), FR(11.4), -5.9, 5.9, 1.5)),
    (-22.0, rect(FR(19.7), FR(11.8), -5.7, 5.7, 1.5)),
    (-32.9, rect(FR(18.4), FR(13.6), -3.9, 3.9, 1.1)),
], T), both=True)
add("shoulder_ball", "upperarm", drum((0, -Y_SHO - 0.6, Z_SHO), 2.4, "y", 1.7), both=True)
# owner ("abbassa leggermente"): the ring sat 0.55-0.9 px above the forearm axis / upper-arm end centre: lowered 0.9
ELB_DZ = 0.9
add("elbow", "forearm", drum((0, -Y_ELB, Z_SHO - ELB_DZ), 1.6, "y", 1.7), both=True)
# forearm: front rows 13-18 cols 8-24 (wider toward the elbow)
add("forearm", "forearm", loft("y", [
    (-35.4, rect(FR(18.5), FR(13.2), -3.2, 3.2, 1.6)),
    (-52.0, rect(FR(18.0), FR(13.6), -2.6, 2.6, 1.3)),
], T), both=True)
add("wrist", "hand", ball((0, -Y_WRI + 0.8, Z_SHO - 0.4), 1.4, "y"), both=True)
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
CARRIER = {"emblem": "chest", "emblem_eye": "chest", "eye": "helmet", "chest_back": "chest", "helmet_back": "helmet", "spike": "chest"}
FULL = {"emblem", "emblem_eye", "spike"}  # owner: the logo must stay inside the chest face: take its whole fit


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


# ---------------------------------------------------------------- connectivity (owner: every joint overlaps >= 1.5 px)
# Owner (regression of 3414382): stretching the visible joint pieces (`_ext`) deformed the round joints and let pins
# poke through the elbow ring / wrist ball. The visible joints keep their authored shapes; the overlap comes from
# separate BURIED connector cylinders (CONNECTORS), each on its HOST bone (the neighbour part it sits inside),
# running from inside the host through the gap into the joint piece. Every connector vertex must lie inside the
# host or the joint piece, >= 0.6 px below the surface (tools/comparison/har_clip_check.py --check, unit test).
# name: (joint part, host part, axis, start, end, radius); start/end = coordinate along `axis`, (a, b) = the two
# other coordinates of the line (centre of the joint piece). Solved by har_clip_check.py --solve.
CONNECTORS = {
    'conn_hip_ball_abdomen_r': ('hip_ball_r', 'abdomen', 'z', 11.5, 15.528, (0.0, -3.6), 1.2),
    'conn_hip_ball_thigh_r': ('hip_ball_r', 'thigh_r', 'z', 8.088, 11.28, (0.0, -3.6), 1.2),
    'conn_waist_ball_chest_r': ('waist_ball_r', 'chest', 'z', 21.211, 29.291, (0.3, -4.1), 1.2),
    'conn_shoulder_ball_chest_r': ('shoulder_ball_r', 'chest', 'y', -16.6, -10.84, (38.823, -0.5), 1.2),
    'conn_elbow_upperarm_r': ('elbow_r', 'upperarm_r', 'y', -35.7, -30.32, (37.923, -0.5), 0.55),
    'conn_wrist_forearm_r': ('wrist_r', 'forearm_r', 'y', -53.9, -49.8, (37.923, 0.0), 0.4),
    'conn_knee_thigh_r': ('knee_r', 'thigh_r', 'z', -7.992, -1.532, (-0.5, -3.1), 0.55),
    'conn_ankle_shin_r': ('ankle_r', 'shin_r', 'z', -25.221, -18.881, (-0.5, -3.1), 0.6),
    'conn_hip_ball_abdomen_l': ('hip_ball_l', 'abdomen', 'z', 11.5, 15.528, (0.0, 3.6), 1.2),
    'conn_hip_ball_thigh_l': ('hip_ball_l', 'thigh_l', 'z', 8.088, 11.28, (0.0, 3.6), 1.2),
    'conn_waist_ball_chest_l': ('waist_ball_l', 'chest', 'z', 21.211, 29.291, (0.3, 4.1), 1.2),
    'conn_shoulder_ball_chest_l': ('shoulder_ball_l', 'chest', 'y', 10.84, 16.58, (38.823, -0.5), 1.2),
    'conn_elbow_upperarm_l': ('elbow_l', 'upperarm_l', 'y', 30.3, 35.68, (37.923, -0.5), 0.55),
    'conn_wrist_forearm_l': ('wrist_l', 'forearm_l', 'y', 49.78, 53.9, (37.923, 0.0), 0.35),
    'conn_knee_thigh_l': ('knee_l', 'thigh_l', 'z', -7.992, -1.532, (-0.5, 3.1), 0.55),
    'conn_ankle_shin_l': ('ankle_l', 'shin_l', 'z', -25.221, -18.881, (-0.5, 3.1), 0.6),
}
CONNECTOR_MARGIN = 0.6


def _circ(a, b, r, n=16):
    return [(a + r * math.cos(2 * math.pi * k / n), b + r * math.sin(2 * math.pi * k / n)) for k in range(n)]


# name: (host part, axis, (a, b) centre in the two other coordinates (right side; for axis z b mirrors), sections
# [(t, radius)] from inside the host to the tip inside the joint piece (right side), direction sign of t on the right)
# t on the right side as written; for axis y the left side negates t.
REACH = {
    'reach_hip_abdomen': ('abdomen', 'z', (0.0, -3.6), [(14.03, 2.45), (12.49, 1.85), (11.35, 1.3)], 1),
    'reach_shoulder_chest': ('chest', 'y', (38.823, -0.5), [(-10.8, 2.3), (-13.9, 2.0), (-15.0, 1.4)], 1),
}
# neighbour ends moved toward the joint piece (flat extension of the limb's own end ring, same cross-section):
# part -> new end coordinate along y (right side, outward = negative). upperarm end -32.52 -> -34.0 (ring starts at
# -33.0: gap 0.5 closed + 1.0 overlap), forearm end -52.0 -> -53.52 (ball starts at -52.51: gap 0.5 + 1.0 overlap).
REACH_END = {'upperarm': -34.0, 'forearm': -53.52}
_MODE = _os.environ.get("JAG_MODE", "buried")  # dev only: old = before 3414382, ext = 3414382 (stretched joints)


def _ext(name, axis, end, d, thr=0.5):
    """Dev comparison only (JAG_MODE=ext): the stretch of 3414382."""
    i = "xyz".index(axis)
    for k, (n, b, (V, F, C)) in enumerate(PARTS):
        if n != name:
            continue
        e = -1 if (axis == "y" and n.endswith("_l")) else 1
        s = end * e
        ext = max(v[i] * s for v in V)
        V2 = [list(v) for v in V]
        for v in V2:
            if v[i] * s >= ext - thr:
                v[i] += d * s
        PARTS[k] = (n, b, (V2, F, C))


if _MODE == "ext":
    for _s in ("_r", "_l"):
        _ext("hip_ball" + _s, "z", +1, 2.4)
        _ext("hip_ball" + _s, "z", -1, 2.4)
        _ext("waist_ball" + _s, "z", +1, 2.0)
        _ext("shoulder_ball" + _s, "y", +1, 2.6)
        _ext("elbow" + _s, "y", +1, 2.6)
        _ext("elbow" + _s, "y", -1, 1.6)
        _ext("wrist" + _s, "y", +1, 3.0, 1.2)
        _ext("knee" + _s, "z", +1, 2.0)
        _ext("ankle" + _s, "z", +1, 2.6)
if _MODE != "old":
    _hostbone = {n: b for n, b, _g in PARTS}
    for _cn, (_jn, _hn, _ax, _t0, _t1, _ab, _r) in CONNECTORS.items():
        _c = [0.0, 0.0, 0.0]
        _i = "xyz".index(_ax)
        _c[_i] = (_t0 + _t1) / 2
        _c[(_i + 1) % 3], _c[(_i + 2) % 3] = _ab
        PARTS.append((_cn, _hostbone[_hn], drum(tuple(_c), _r, _ax, abs(_t1 - _t0) / 2, ch=P if _jn.split("_")[0] in ("elbow", "wrist", "shoulder") else T, sides=12, e=0.1)))
    # REACH collars (owner OK'd closing the 0.5-0.9 px rest gaps): a neighbour-coloured cone on the HOST bone starts
    # >= 0.6 px inside the neighbour, flares out of its face, meets the joint piece's face at (a little under) its
    # rim radius and ends 1.1 px inside the joint piece (tip >= 0.6 px below its surface). The joint pieces are not
    # touched; the cone fills the gap, so no connector pin is visible any more.
    for _k, (_n, _b, (_V, _F, _C)) in enumerate(PARTS):
        _bn = group_of(_n)
        if _bn in REACH_END and not _os.environ.get("JAG_NOREACH"):  # JAG_NOREACH=1: dev, the da14def state
            _sg = -1.0 if _n.endswith("_l") else 1.0
            _end = REACH_END[_bn] * _sg
            _ext = max(v[1] * -_sg for v in _V) * -_sg  # outermost y of the end ring
            PARTS[_k] = (_n, _b, ([[v[0], _end, v[2]] if abs(v[1] - _ext) < 0.05 else list(v) for v in _V], _F, _C))
    _hostbone = {n: b for n, b, _g in PARTS}
    for _rn, (_hn, _ax, _ab, _sec, _gs) in ([] if _os.environ.get("JAG_NOREACH") else REACH.items()):
        for _side in ("r", "l"):
            _i = "xyz".index(_ax)
            _sg = _gs * (-1 if (_ax == "y" and _side == "l") else 1)  # axis-direction of the right/left side
            _ctr = (_ab[0], _ab[1] * (1 if _side == "r" else -1)) if _ax == "z" else _ab
            _hn2 = _hn + "_" + _side if (_hn + "_" + _side) in _hostbone else _hn
            _secs = [(t * _sg, _circ(_ctr[0], _ctr[1], r)) for t, r in _sec]
            PARTS.append((f"{_rn}_{_side}", _hostbone[_hn2], loft(_ax, _secs, T)))
    # neck pin: a buried core from the chest top through the neck drum up into the helmet (neck>head 0.66 overlap,
    # 1.15 posed gap in the victory frames; chest>neck)
    PARTS.append(("neck_pin", "neck", drum((0.3, HEAD_YC, 44.0), 2.6, "z", 3.9, ch=P)))
