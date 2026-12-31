"""Pyros (FIGHTR3) clean low-poly parts, rebuilt on the MECHLAB turntable (anim 18) like blueprints.

Owner rules: rounded parts are rounded (superellipse lofts, cylinders), painted markings (the gold flames on the
yoke, waist and robe, the red eyes) are colour regions painted from the sprites (sculpt_paint), not geometry;
the flame hands are shaped (gold claw bundles). Units = MECHLAB px, hull frame (x front, y = HAR's left = image
right in the front view, z up). Front view f00 frame (81, 6), side f05 frame (143, 5) (front row = side row - 1),
turntable axis column 155.31 (pyros_hull.npz). The camera looks down 15 deg, so silhouette rows are read at x=0
(the robe hem is a flat ellipse at row 79; rows 80-83 are only its near rim seen from above).
Skeleton (BONES) unchanged from the previous model, so the traced pose library stays valid.
Right-side parts are authored (y < 0, image left in the front view) and mirrored to the left.
Checklist: docs/comparison/PYROS_DETAILS.md.
"""
import math
import sys

import numpy as np
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sculpt_clean import P, S, T, G, _orient, adder  # noqa: E402
from sculpt_paint import _coords  # noqa: E402,F401
from sculpt_paint import ering, paint, ploft  # noqa: E402

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pyros_flames  # noqa: E402

AX = 155.31
COS = math.cos(math.radians(15))


def YL(c):  # left edge of front col c
    return c + 81 - AX


def YR(c):  # right edge of front col c
    return c + 82 - AX


def FT(r):  # top of front row r (at x = 0)
    return (60 - (6 + r)) / COS


def FB(r):
    return FT(r + 1)


def FR(r):
    return FT(r + 0.5)


Z_TOP = FT(0)
Z_CHIN = FR(10.0)
Z_NECK = FR(12.0)
Z_SHO = FR(19.0)
Z_WAIST = FR(38.0)
Z_HIPJ = FR(46.0)
Z_LOW = FR(37.0)
Y_SHO = 22.0
Y_ELB = 46.0   # the arm bends where the red rod bundle meets the gold gauntlet (sprite punches/thrusts)
Y_WRI = 74.0   # gauntlet root..tip; the hand bone is only the (empty) tip stub
Y_HAND = 80.0
X_ARM = 3.5
X_LOW = 1.0

BONES = {
    "pelvis": ((0, 0, FR(50.0)), (0, 0, Z_HIPJ)),
    "spine": ((0, 0, Z_HIPJ), (0, 0, Z_WAIST)),
    "chest": ((0, 0, Z_WAIST), (0, 0, Z_NECK)),
    "neck": ((0, 0, Z_NECK), (0, 0, Z_CHIN)),
    "head": ((0, 0, Z_CHIN), (0, 0, Z_TOP)),
}
for _s, _g in (("r", -1), ("l", 1)):
    BONES.update({
        f"shoulder_{_s}": ((X_ARM, _g * 8.0, Z_SHO + 1.0), (X_ARM, _g * Y_SHO, Z_SHO)),
        f"upperarm_{_s}": ((X_ARM, _g * Y_SHO, Z_SHO), (X_ARM, _g * Y_ELB, Z_SHO)),
        f"forearm_{_s}": ((X_ARM, _g * Y_ELB, Z_SHO), (X_ARM, _g * Y_WRI, Z_SHO)),
        f"hand_{_s}": ((X_ARM, _g * Y_WRI, Z_SHO), (X_ARM, _g * Y_HAND, Z_SHO)),
        f"x_pyros_lowerarm_{_s}": ((X_LOW, _g * 2.0, Z_LOW), (X_LOW, _g * 32.0, Z_LOW)),
        f"x_pyros_lowerhand_{_s}": ((X_LOW, _g * 32.0, Z_LOW), (X_LOW, _g * 38.0, Z_LOW)),
        f"thigh_{_s}": ((0, _g * 4.0, Z_HIPJ), (0, _g * 4.0, FR(63.0))),
        f"shin_{_s}": ((0, _g * 4.0, FR(63.0)), (0, _g * 4.0, FR(79.0))),
        f"foot_{_s}": ((0, _g * 4.0, FR(79.0)), (4.0, _g * 4.0, FB(83.0))),
    })

PARTS = []
add = adder(PARTS)
CY = -0.3  # body centre line (front cols 65-82 / 52-96 are symmetric about y -0.3)


def body(sections, ch=T, n=16, p=2.6, flute=0.0):
    """z loft of (z, x_front, x_back, half_width[, p[, flute]]) rows, superellipse sections (flute = pleats)."""
    return ploft("z", [(sec[0], ering((sec[1] + sec[2]) / 2, CY, (sec[1] - sec[2]) / 2, sec[3], n,
                                      sec[4] if len(sec) > 4 else p, 0.0,
                                      sec[5] if len(sec) > 5 else flute)) for sec in sections], ch)


# ---------------------------------------------------------------- head: rounded hood, front rows 2-11 (hw 9 at
# rows 2-5 narrowing to 6 at the chin), side cols 5-16 (x 7.3..-4.7); red slit eyes painted (S rows 5-8)
add("head", "head", body([
    (FB(11.6), 5.6, -3.4, 5.6),
    (FB(8.0), 6.3, -3.9, 6.1),
    (FB(6.0), 6.8, -4.4, 8.0),
    (FB(4.0), 7.0, -4.7, 9.0),
    (FT(2.4), 6.6, -3.4, 8.8),
    (FT(1.3), 5.4, -1.2, 7.6),
], T, n=16, p=2.4))
# cat-ear points: row 1 two lobes cols 66-72 / 75-81, tips row 0 cols 67-68 / 80-81 (outer corners)
add("ear", "head", ploft("z", [
    (FT(3.0), ering(1.6, YL(69.0), 3.6, 3.4, 8, 2.2)),
    (FT(1.0), ering(1.6, YL(68.3), 2.4, 2.0, 8, 2.2)),
    (FT(-0.2), ering(1.6, YL(67.8), 0.4, 0.4, 8, 2.0)),
], T), both=True)

# ---------------------------------------------------------------- torso: collar row 12 (hw 12), flat yoke rows
# 13-16 (hw 22.5), shoulder rows 17-20 (hw 20), tapering to hw 8.5 at row 38; side front x 10.3, back -8.7 at
# the yoke. Gold flame tongues rising on the chest = paint.
add("chest", "chest", body([
    (FB(38.4), 6.0, -5.2, 8.6, 3.2, 0.06),
    (FB(34.0), 6.8, -5.4, 10.6, 3.2, 0.06),
    (FB(29.0), 7.4, -5.8, 13.2, 3.2, 0.06),
    (FB(24.0), 8.0, -6.4, 16.4, 3.6, 0.05),
    (FB(20.6), 8.6, -7.0, 19.6, 5.0, 0.03),
    (FB(15.8), 8.4, -7.0, 22.4, 6.0),
    (FT(13.5), 6.0, -5.0, 22.6, 6.0),
    (FT(13.0), 5.2, -4.4, 20.5, 5.0),
    (FT(12.4), 5.0, -4.2, 12.0),
    (FT(11.8), 4.6, -3.8, 7.0),
], T, n=20, p=3.2))
# ---------------------------------------------------------------- waist: gold belt with blue drips (paint),
# rows 39-46, hw 8.5-9.7, side x 6.3..-5.7
add("waist", "spine", body([
    (FB(46.6), 6.2, -5.6, 9.4),
    (FT(41.0), 6.4, -5.8, 9.8),
    (FT(38.2), 6.0, -5.4, 8.8),
], P, n=16, p=2.3))
# ---------------------------------------------------------------- robe / jet column: narrow under the belt
# (hw 7.5 row 47), bulge hw 11.5 rows 53-58, waist hw 10.5 rows 59-66, flaring to hw 17 at the flat hem row 79
# (side x 12.3..-11.7). Blue with gold flames licking up from the hem = paint.
add("robe", "pelvis", body([
    (FB(79.2), 12.0, -11.4, 17.0),
    (FB(77.0), 11.6, -11.0, 16.6),
    (FB(74.0), 10.6, -10.0, 15.2),
    (FB(70.0), 9.0, -8.4, 12.6),
    (FB(66.0), 8.0, -7.2, 11.0),
    (FB(61.0), 7.4, -6.8, 10.6),
    (FB(56.5), 8.0, -6.8, 11.6),
    (FB(52.5), 7.8, -6.6, 11.2),
    (FB(49.5), 6.4, -5.6, 9.2),
    (FT(46.8), 5.4, -4.8, 7.6),
], T, n=24, p=2.3, flute=0.05))

# ---------------------------------------------------------------- arms (rebuilt from the sprites, 2 segments):
# UPPER ARM = bundle of three round red rods (front rows 16-22, cols 29-55, 26 px, ~7 px thick, as the fight
# sprites' thick S bar), ELBOW at the rod/gauntlet junction (every punch/thrust frame bends there);
# FOREARM+HAND = one rigid gold gauntlet (rows 14-24, cols 0-28, 29 px): flared round cuff + five flat pointed
# blades stacked vertically (HD front: layered blades, HD side: a vertical column of blades).
Z_ARM = FR(19.0)


def tube_y(y0, y1, z, x, r, ch, n=14):
    return ploft("y", [(y0, ering(z, x, r, r, n)), (y1, ering(z, x, r, r, n))], ch)


# v3 (owner + HD remaster read): the upper arm is ONE smooth red tube (tapering 3.7 -> 3.1), the forearm is a gold
# cylinder with a flared elbow collar that ends in a chunky FIST of four fat parallel gold bars stacked vertically
# (HD front: a solid block ~12 px tall, bars ~3 px thick, 18 px long, slightly fanned, rounded tips), pointing
# along the forearm (forward/down in the punches, never a thin comb).
add("rod", "upperarm", ploft("y", [
    (-Y_SHO + 3.0, ering(Z_ARM, X_ARM, 3.7, 3.7, 20)),
    (-Y_ELB + 6.0, ering(Z_ARM, X_ARM, 3.3, 3.3, 20)),
    (-Y_ELB - 2.0, ering(Z_ARM, X_ARM, 3.1, 3.1, 20)),
], S), both=True)
# (gauntlet hand: see GAUNTLET below, built with revolve() after its definition)

# ---------------------------------------------------------------- lower staff: red rod rows 35-38 cols 42-65
# through the waist, flared gold end caps rows 33-40 cols 37-41. The two flame tubes pivot at the belt centre
# (the sprites show them crossing there and swinging freely), so each rod starts at the middle (y -1) and its bone
# head sits at y +-2; the pose pass (fit_pyros_tubes.py) aims every tube at the flame jets of the original frames.
Z_ST = FR(36.5)
add("lower_rod", "x_pyros_lowerarm", tube_y(-1.0, YL(40.0), Z_ST, X_LOW, 1.9, S, 10), both=True)
def revolve(axis, centre, profile, n=20):
    """Closed solid of revolution about a line along `axis` through `centre` = (a, b): profile [(t, r, ch)]; ch of the
    segment from point i to i+1. First/last points should sit on the axis (r 0) so the solid is watertight."""
    ca, cb = centre
    V, F, C = [], [], []
    for t, r, _ch in profile:
        for k in range(n):
            ang = 2 * math.pi * k / n
            V.append(_coords_y(axis, t, ca + r * math.cos(ang), cb + r * math.sin(ang)))
    for i in range(len(profile) - 1):
        for k in range(n):
            k2 = (k + 1) % n
            F.append([i * n + k, i * n + k2, (i + 1) * n + k2, (i + 1) * n + k])
            C.append(profile[i][2])
    # drop faces collapsed on the axis rings (r == 0): keep them as triangles
    F2, C2 = [], []
    for f, c in zip(F, C):
        out = []
        for q in f:
            if not out or V[q] != V[out[-1]]:
                out.append(q)
        if len(out) > 1 and V[out[0]] == V[out[-1]]:
            out.pop()
        if len(out) >= 3:
            F2.append(out)
            C2.append(c)
    return _orient(V, F2, C2)


def _coords_y(axis, t, a, b):
    assert axis == "y"
    return [b, t, a]   # ploft convention for axis y: p[1] = t, p[2] = a (z), p[0] = b (x)


# HOLLOW flame nozzle (v4): thin tube wall flaring into a bell, rim lip, then a real bored opening 5.5 px deep with a
# dark interior (channel BORE) closed at the bottom. Authored right side, y negative = outwards.
BORE = 7
# v6 (sprite: red round cap 8 px tall x 5 long on the end of the cream rod, NOT a funnel): a rounded cup r 4.0, rod
# enters its back face (1.7 px), shallow dark bore in the front face.
NOZ = [
    (-32.0, 0.0, P),
    (-32.0, 2.6, P),
    (-33.2, 3.5, P),
    (-34.6, 3.95, P),
    (-36.0, 4.0, P),
    (-37.0, 3.5, P),
    (-37.4, 2.6, P),
    (-37.4, 1.6, BORE),
    (-36.4, 1.5, BORE),
    (-36.4, 0.0, BORE),
]
add("nozzle", "x_pyros_lowerhand", revolve("y", (Z_ST, X_LOW), NOZ, 24), both=True)

# v6 (owner 2026-12-31 "hands and arms are wrong"; MECHLAB turntable): the hand is a SHEAF of round red (P) fingers, 11 px
# tall x 29 long (cols 0-28 of the front view, ragged staggered ends; the fight sprites show strips fanning out), not
# a barrel with pins. A rounded wrist cuff (r 5.9) takes the cream (S) upper arm; out of its front face come NINE round
# tapered fingers (one centre + eight on a ring, r 1.4, 0.2 px gaps, slight splay), tips rounded, lengths staggered.
GAUNT = [
    (-45.2, 0.0, P),
    (-45.2, 3.2, P),
    (-46.0, 4.9, P),
    (-47.2, 5.7, P),
    (-48.4, 5.9, P),
    (-49.4, 5.7, P),
    (-50.0, 5.2, P),
    (-50.3, 4.4, P),
    (-50.3, 0.0, P),
]
add("cuff", "forearm", revolve("y", (Z_ARM, X_ARM), GAUNT, 24), both=True)
F_ROOT = -49.2


# v7 (owner: the original hand is ONE solid fluted block = a star cross-section extruded along the arm): nine rounded
# lobes with shallow V grooves between them around a full solid core, lobe tips ending at staggered lengths.
N_LOBE, H_R, H_GROOVE, H_CORE = 9, 5.3, 0.28, 3.9
_TIPS = [-72.6, -69.4, -71.6, -68.6, -72.9, -70.0, -71.8, -69.0, -71.0]


def _lobe_r(th):
    """Radius of the star profile: rounded lobes, rounded groove bottoms (groove depth H_GROOVE of the radius)."""
    c = 0.5 + 0.5 * math.cos(N_LOBE * th)
    return H_R * (1.0 - H_GROOVE * (1.0 - c ** 0.6))


def _tip_at(th):
    """Smoothly staggered lobe end (interpolates the per-lobe tips)."""
    u = (th % (2 * math.pi)) / (2 * math.pi) * N_LOBE
    i = int(u) % N_LOBE
    f = u - int(u)
    f = f * f * (3 - 2 * f)
    return _TIPS[i] * (1 - f) + _TIPS[(i + 1) % N_LOBE] * f


def fluted_hand(n=72):
    ys = [F_ROOT + 0.0, -52.0, -60.0, -66.0] + [-66.0 - 0.5 * i for i in range(1, 14)]
    rings = []
    for y in ys:
        ring = []
        for k in range(n):
            th = 2 * math.pi * k / n
            tip = _tip_at(th + math.pi / N_LOBE)
            d = y - tip                      # >0 behind the lobe end
            R = _lobe_r(th)
            s = 1.0 if d >= 2.0 else (math.sqrt(max(0.0, 1.0 - (1.0 - d / 2.0) ** 2)) if d > 0 else 0.0)
            rc = H_CORE * (1.0 if y > -66.0 else math.sqrt(max(0.0, 1.0 - ((-66.0 - y) / 4.0) ** 2)))
            r = max(R * s, rc) if y > -72.9 else 0.0
            ring.append(r)
        rings.append((y, ring))
    rings.append((-73.0, [0.0] * n))
    V, F, C = [], [], []
    for y, ring in rings:
        for k, r in enumerate(ring):
            th = 2 * math.pi * k / n
            V.append(_coords_y("y", y, Z_ARM + r * math.cos(th), X_ARM + r * math.sin(th)))
    V.append(_coords_y("y", F_ROOT, Z_ARM, X_ARM))
    ctr = len(V) - 1
    for i in range(len(rings) - 1):
        for k in range(n):
            k2 = (k + 1) % n
            F.append([i * n + k, i * n + k2, (i + 1) * n + k2, (i + 1) * n + k]); C.append(P)
    for k in range(n):
        F.append([ctr, (k + 1) % n, k]); C.append(P)
    F2, C2 = [], []
    for f, c in zip(F, C):
        out = []
        for q in f:
            if not out or V[q] != V[out[-1]]:
                out.append(q)
        if len(out) > 1 and V[out[0]] == V[out[-1]]:
            out.pop()
        if len(out) >= 3:
            F2.append(out); C2.append(c)
    return _orient(V, F2, C2)


add("blade0", "forearm", fluted_hand(), both=True)


# ---------------------------------------------------------------- eyes: real 3D slit eyes (glowing, G channel).
# Two slanted lens-shaped domes following the head surface, along the sprite's slit (inner low at the nose line,
# outer high at the temple; polyline measured on the painted S region of the old head). Authored right side.
EYE_LINE = [(6.9, -1.9, 49.3), (6.55, -3.8, 49.8), (5.95, -5.6, 50.5), (5.05, -7.1, 51.1), (3.95, -8.2, 51.6),
            (2.7, -8.8, 52.0)]
EYE_W = [0.25, 0.8, 1.05, 1.0, 0.75, 0.25]   # half-widths along the surface
EYE_H = [0.35, 0.85, 0.95, 0.95, 0.8, 0.35]  # dome heights (centre sunk 0.3 into the hood)


def eye_part(line, widths, heights, n=10, bury=0.3):
    pts = np.asarray(line, float)
    rings = []
    for i, p in enumerate(pts):
        t = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
        t /= np.linalg.norm(t)
        nr = np.array([(p[0] - 1.15) / 5.85 ** 2, (p[1] + 0.3) / 8.9 ** 2, 0.0])
        nr /= np.linalg.norm(nr)
        nr = nr - (nr @ t) * t
        nr /= np.linalg.norm(nr)
        b = np.cross(t, nr)
        c = p - bury * nr
        rings.append([c + widths[i] * math.cos(a) * b + heights[i] * math.sin(a) * nr
                      for a in (2 * math.pi * k / n for k in range(n))])
    V = [list(map(float, v)) for r in rings for v in r]
    F = []
    for i in range(len(rings) - 1):
        for k in range(n):
            k2 = (k + 1) % n
            F.append([i * n + k, i * n + k2, (i + 1) * n + k2, (i + 1) * n + k])
    for ring_i, rev in ((0, True), (len(rings) - 1, False)):  # triangle-fan end caps
        base = ring_i * n
        for k in range(1, n - 1):
            tri = [base, base + k, base + k + 1]
            F.append(tri[::-1] if rev else tri)
    V, F, C = _orient(V, F, [G] * len(F))
    return V, F, C


add("eye", "head", eye_part(EYE_LINE, EYE_W, EYE_H), both=True)

# ---------------------------------------------------------------- paint the markings from the sprites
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
    'conn_nozzle_lower_rod': ('x_pyros_lowerhand', 'y', -33.0, -27.9, (17.6, 1.0), 1.2, S, True),
    'conn_waist_lower_rod': ('x_pyros_lowerarm', 'z', 13.346, 18.746, (1.0, -5.468), 0.45, S, True),
    'conn_head_chest': ('chest', 'z', 40.475, 45.875, (1.15, -0.3), 1.6, T, False),
    'conn_robe_waist': ('spine', 'z', 4.436, 9.836, (0.3, -0.3), 1.6, P, False),
    'conn_waist_chest': ('chest', 'z', 13.346, 18.746, (0.3, -0.3), 1.6, T, False),
}
for _cn, (_bone, _ax, _t0, _t1, _ab, _r, _ch, _both) in CONNECTORS.items():
    _c = [0.0, 0.0, 0.0]
    _i = 'xyz'.index(_ax)
    _c[_i] = (_t0 + _t1) / 2
    _c[(_i + 1) % 3], _c[(_i + 2) % 3] = _ab
    add(_cn, _bone, _conn(tuple(_c), _r, _ax, abs(_t1 - _t0) / 2, _ch), both=_both)

PARTS = paint(PARTS, "pyros", AX, {"head"}, allowed={"head": "T"})
# chest, belt and robe: body colour (tertiary) everywhere, the gold flames/belt are a smooth texture mask
# (pyros_flames.py: UVs = loft grid, mask baked from the sprite votes, recoloured by the primary paint channel)
PARTS = [(n, b, (V, F, [T] * len(F))) if n in pyros_flames.NAMES else (n, b, (V, F, C)) for n, b, (V, F, C) in PARTS]
FLAME_LAYOUT = pyros_flames.layout(PARTS)


def bake_flames(out_png):
    """Needs the git-ignored turntable sprites: python tools/blender/hars/pyros_parts.py <out.png>."""
    return pyros_flames.bake(PARTS, out_png, AX)


if __name__ == "__main__":
    bake_flames(sys.argv[1])

