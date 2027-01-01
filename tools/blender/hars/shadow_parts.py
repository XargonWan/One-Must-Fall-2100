"""Shadow (FIGHTR1) clean low-poly parts, v2: ROUNDED rebuild after the owner's review (see SHADOW_DETAILS.md).

Edit by hand. Units = MECHLAB px, hull frame (x front, y = HAR's left = image right in the front view, z up).
Front view f00 at frame (89, 5), side view f05 at frame (143, 3) (side row = front row + 2), axis column 155.91.
Paint follows the MECHLAB sprite channels (HD colours in brackets): T body [bright blue], S studs, spikes, eyes,
belt, forearm fins, foot spikes, hand balls [red], P belly crescent, elbow cuffs, segmented thigh/shin plates
[gold], F recessed face [dark]. Hand spikes are T (blue), as on the sprite.
Shapes are rounded low-poly solids (superellipse lofts, cylinders, domes, cones), authored for the right side
(y < 0) and mirrored. No parts_fit tune: every number is authored here and judged by eye on the HD sheet.
Bones (pivots) are unchanged from v1.
"""
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sculpt_clean import F, P, S, STEEL, T, _orient, adder  # noqa: E402,F401

AX = 155.91
COS = math.cos(math.radians(15))


def FT(r):  # top edge of front row r (frame y 5)
    return (60 - (5 + r)) / COS


def FB(r):
    return FT(r + 1)


def FR(r):  # row centre
    return FT(r + 0.5)


def YC(c):  # front column centre -> y
    return c + 89.5 - AX


def XC(c):  # side column centre -> x (front = image left)
    return AX - (143 + c + 0.5)


Z_TOP = FT(0)
Z_CHIN = FR(9.5)
Z_NECK = FR(12.5)
Z_SHO = FR(17.5)
Z_WAIST = FR(39.0)
Z_HIPJ = FR(45.0)  # v5: the fight sprites swing the legs from just under the belt (gold thigh strips from row 43-46), not from the crotch
Z_KNEE = FR(63.5)
Z_ANKLE = FR(77.0)
Z_SOLE = FB(81)
Y_SHO, Y_ELB, Y_WRI, Y_HAND, Y_LEG = 18.0, 41.0, 54.5, 60.0, 4.1  # v4: legs 0.3 px wider apart (front diff)

BONES = {
    "pelvis": ((0, 0, FR(55.0)), (0, 0, Z_HIPJ)),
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
        f"foot_{_s}": ((0, _g * Y_LEG, Z_ANKLE), (6.0, _g * Y_LEG, Z_SOLE + 1.0)),
    })

PARTS = []
add = adder(PARTS)


# ---------------------------------------------------------------- rounded primitives
def solid(rings, ch=T, band_ch=None, cap_ch=None):
    """Closed solid from 3D rings (same vertex count), capped at both ends."""
    V, Fc, C = [], [], []
    n = len(rings[0])
    for r in rings:
        V.extend([[float(c) for c in p] for p in r])
    for k in range(len(rings) - 1):
        for j in range(n):
            j2 = (j + 1) % n
            Fc.append([k * n + j, k * n + j2, (k + 1) * n + j2, (k + 1) * n + j])
            C.append(band_ch[k] if band_ch else ch)
    Fc.append(list(range(n))[::-1])
    C.append(cap_ch or ch)
    m = len(rings) - 1
    Fc.append([m * n + j for j in range(n)])
    C.append(cap_ch or ch)
    return _orient(V, Fc, C)


def _basis(d):
    d = np.asarray(d, float)
    d = d / np.linalg.norm(d)
    a = np.array([0, 0, 1.0]) if abs(d[2]) < 0.9 else np.array([1.0, 0, 0])
    u = np.cross(d, a)
    u /= np.linalg.norm(u)
    return d, u, np.cross(d, u)


def tube(p0, p1, prof, n=10, ch=T, sq=(1.0, 1.0)):
    """Round solid along p0->p1; prof = [(t 0..1, r), ...]; sq scales the two cross axes."""
    p0, p1 = np.asarray(p0, float), np.asarray(p1, float)
    _d, u, v = _basis(p1 - p0)
    rings = []
    for t, r in prof:
        c = p0 + (p1 - p0) * t
        rings.append([c + r * (sq[0] * math.cos(2 * math.pi * j / n) * u + sq[1] * math.sin(2 * math.pi * j / n) * v)
                      for j in range(n)])
    return solid(rings, ch)


def cone(base, tip, r, n=10, ch=S, sink=0.6):
    """Smooth round cone (spike) from a base buried `sink` px in its carrier to a rounded tip."""
    base, tip = np.asarray(base, float), np.asarray(tip, float)
    d = (tip - base) / np.linalg.norm(tip - base)
    return tube(base - d * sink, tip, [(0, r), (0.12, r), (0.55, 0.52 * r), (0.9, 0.16 * r), (1.0, 0.04 * r)], n, ch)


def dome(c, nrm, r, ch=S, n=7, h=1.0):
    """Protruding round bolt head: a squashed half-sphere on the surface point c, normal nrm."""
    c, nrm = np.asarray(c, float), np.asarray(nrm, float) / np.linalg.norm(nrm)
    prof = [(0, r * 0.95), (0.35, r), (0.62, r * 0.86), (0.84, r * 0.55), (1.0, r * 0.12)]
    return tube(c - nrm * 0.5 * r * h, c + nrm * 0.95 * r * h, prof, n, ch)


def sel_ring(cx, cy, z, rf, rb, ry, n=16, e=2.6):
    """Superellipse ring at height z: front half radius rf, back half rb, half-width ry."""
    pts = []
    for j in range(n):
        a = 2 * math.pi * (j + 0.5) / n
        ca, sa = math.cos(a), math.sin(a)
        x = abs(ca) ** (2 / e) * math.copysign(1, ca)
        y = abs(sa) ** (2 / e) * math.copysign(1, sa)
        pts.append((cx + x * (rf if x > 0 else rb), cy + y * ry, z))
    return pts


def ribbed(cx, cy, z0, z1, rx, ry, nrib, depth=0.35, n=10):
    """Gold segmented plate stack: a cylinder whose radius dips between segments (z0 top > z1 bottom)."""
    rings = []
    f0 = 1 - depth / rx
    for k in range(nrib):
        a, b = z0 + (z1 - z0) * k / nrib, z0 + (z1 - z0) * (k + 1) / nrib
        for zz, f in ((a, f0), (a + (b - a) * 0.2, 1.0), (b - (b - a) * 0.2, 1.0)):
            rings.append(sel_ring(cx, cy, zz, rx * f, rx * f, ry * f, n, 2.0))
    rings.append(sel_ring(cx, cy, z1, rx * f0, rx * f0, ry * f0, n, 2.0))
    return solid(rings, P)


# Head: a single open cowl. In f13/f15 the rim runs diagonally from brow to nape.
# Loft down the outside, roll over the lip and return inside; neither cap spans the opening.
BORE = 7  # fixed dark interior, independent of the player's three paint colours


def hood_ring(front, back, width, brow, nape, tip=0.0):
    ring = []
    for i in range(32):
        angle = math.tau * i / 32
        t = (1 + math.cos(angle)) / 2
        # Keep the brow level over the mask; let the sweep steepen behind the temple.
        rise = max(0, nape - 4) * (0.75 - 0.60 * t) * math.sin(angle)**2
        # lower edge drops to a single pointed V at the front centre (linear flanks, not a U)
        point = tip * max(0.0, 1 - abs(math.remainder(angle, math.tau)) / 0.75)
        ring.append((back + (front - back) * t, width * math.sin(angle),
                     FT(nape + (brow - nape) * t - rise + point)))
    return ring


_HOOD = [  # front x, rear x, half-width, front row, rear row
    (0.4, -1.0, 0.7, 0.15, 0.15),
    (2.4, -3.0, 2.9, 0.55, 0.55),
    (4.4, -5.0, 4.8, 1.45, 1.6),
    (5.9, -6.3, 5.9, 2.9, 3.5, 1.2),
    (6.9, -7.3, 6.5, 4.8, 7.4, 2.6),
    (7.25, -7.4, 6.45, 5.55, 11.0, 3.8),
    (7.55, -7.1, 6.2, 5.95, 15.6, 3.8),
    (7.4, -6.8, 6.05, 6.1, 16.0, 3.0),
    (6.7, -6.0, 5.45, 5.9, 15.4, 2.0),
    (6.1, -6.3, 5.65, 5.0, 9.0, 1.0),
    (4.6, -4.9, 4.6, 2.9, 3.8),
    (1.0, -1.6, 1.4, 1.45, 1.45),
]
add("head", "head", solid([hood_ring(*row) for row in _HOOD],
                          band_ch=[T] * 8 + [BORE] * 3))
# The tapered mask sits behind the projecting lip, clear of the lenses suspended from the brim.
add("mask", "head", solid([sel_ring(0, 0, FT(row), front, back, width, 24, 2.4)
                           for row, front, back, width in [(3, 3, 3, 3), (6, 5.3, 4, 4.45),
                                                           (8.5, 5, 4, 4), (11.8, 2.7, 3, 2.85)]], BORE))
def almond(c, nrm, a, b, slant_deg, ch=S, n=16, depth=0.9, sink=0.8):
    """Flat almond (vesica) lens: pointed at both tips, outer tip slanted up; half-length a, half-height b."""
    c, nrm = np.asarray(c, float), np.asarray(nrm, float)
    nrm /= np.linalg.norm(nrm)
    u = np.cross([0, 0, 1.0], nrm)
    u /= np.linalg.norm(u)
    if u[1] > 0:
        u = -u  # u points to the outer (-y) side
    v = np.cross(u, nrm)  # outward u is -Y, so u × normal points up
    sl = math.radians(slant_deg)
    rings = []
    for t, k in [(0, 1.0), (0.4, 0.96), (0.75, 0.7), (1.0, 0.25)]:
        ctr = c - nrm * sink + nrm * (sink + depth) * t
        ring = []
        for j in range(n):
            q = math.tau * j / n
            x = a * k * math.cos(q)
            y = b * k * math.sin(q) * (1 - 0.6 * abs(math.cos(q)))
            xr = x * math.cos(sl) - y * math.sin(sl)
            yr = x * math.sin(sl) + y * math.cos(sl)
            point = ctr + xr * u + yr * v
            # Carry the upper arc into the underside of the cowl, leaving both tips on axis.
            point[2] += max(0.0, math.sin(q)) * (1.0 + 0.55 * math.cos(q)) * k
            ring.append(point)
        rings.append(ring)
    return solid(rings, ch)


add("eye", "head", almond((5.18, -3.25, FT(7.5)), (1, -1.22, -0.24), 2.25, 1.08, 12, ch=P, depth=1.08), both=True)
add("neck", "neck", tube((0, 0, FT(8)), (0, 0, FB(13)), [(0, 2.6), (1, 2.8)], 10, T))

# ---------------------------------------------------------------- torso: inverted triangle, rounded surface
# front: shoulder line rows 11-13 to col 43/89 (hw 23.5), flank 21 cols 50-83, 26 cols 52-81, 38 cols 57-76;
# side: rows 13-40 cols 6-18 (front 6.3, back -5.6), narrower at the waist.
_CH = [  # (front row, cx, rf, rb, hw)
    (11.5, 0.3, 3.0, 2.9, 17.0),  # v3: shoulder line top ~0.7 px lower (front/back diff showed a model-only band)
    (12.2, 0.3, 5.4, 5.2, 21.5),
    (13.4, 0.3, 6.4, 6.2, 23.6),
    (16.0, 0.3, 6.5, 6.2, 22.0),
    (21.0, 0.3, 6.5, 6.2, 15.6),
    (26.0, 0.3, 6.3, 6.1, 12.8),
    (32.0, 0.3, 6.0, 5.8, 10.4),
    (38.6, 0.3, 5.4, 5.2, 8.3),
    (39.6, 0.3, 5.0, 4.8, 8.0),
]
_E_CH = 2.8
add("chest", "chest", solid([sel_ring(cx, 0, FT(r), rf, rb, hw, 20, _E_CH) for r, cx, rf, rb, hw in _CH], T))


def chest_at(r):
    for (r0, *a), (r1, *b) in zip(_CH, _CH[1:]):
        if r0 <= r <= r1:
            t = (r - r0) / (r1 - r0)
            return [p + (q - p) * t for p, q in zip(a, b)]
    return list(_CH[-1][1:])


def chest_pt(r, y, back=False):
    """Surface point + normal of the chest superellipse at front row r, lateral y."""
    cx, rf, rb, hw = chest_at(r)
    rr = rb if back else rf
    u = min(abs(y) / hw, 0.97)
    xs = (1 - u ** _E_CH) ** (1 / _E_CH)
    x = cx + (-1 if back else 1) * rr * xs
    nx = (xs ** (_E_CH - 1)) / rr
    ny = (u ** (_E_CH - 1)) / hw * math.copysign(1, y)
    return (x, y, FR(r)), ((-1 if back else 1) * nx, ny, 0.0)


# red domed studs (S): front f00 and back f10 S clusters (back frame (90, 4): y mirrored, front row = back row - 1)
# v3: (27.8, 53.5) and (33.3, 55.7) were edge studs counted twice next to studs0-4 (the bead column on the flank)
FRONT_STUDS = [(14.5, 48.5), (19.0, 52.5), (24.0, 58.5), (28.6, 63.0)]
BACK_STUDS = [(15.0, 47.5), (19.8, 51.8), (24.3, 56.4), (29.0, 61.5), (30.0, 53.5), (33.8, 55.0)]
for _k, (_r, _c) in enumerate(FRONT_STUDS):
    _p, _n = chest_pt(_r, YC(_c))
    add(f"studf{_k}", "chest", dome(_p, _n, 1.6), both=True)
_p, _n = chest_pt(34.0, 0.0)
add("stud_belly", "chest", dome(_p, _n, 1.7))
for _k, (_r, _c) in enumerate(BACK_STUDS):
    _p, _n = chest_pt(_r - 1, -(_c + 90.5 - AX), back=True)
    add(f"studb{_k}", "chest", dome(_p, _n, 1.6), both=True)
_p, _n = chest_pt(32.8, 0.0, back=True)
add("stud_back", "chest", dome(_p, _n, 1.6))
# studs along the flanks (front view cols 52-57 / 76-81, rows 21-38: they ring the triangle's edge)
for _k, _r in enumerate((20.5, 25.5, 30.5, 35.5)):  # regular rows, two columns (front/back of the flank) as in the HD side view
    _cx, _rf, _rb, _hw = chest_at(_r)
    for _c, _dx in enumerate((-3.0, 3.0)):
        add(f"studs{_k}{_c}", "chest", dome((_cx + _dx, -_hw - 0.2, FR(_r)), (0.15, -1, 0), 1.45), both=True)
# shoulder spikes: short red cones on the top outer corners (rows 9-11 cols 44-50)
# v3: the sprite bolt is 5-6 px wide and 3 rows tall above the shoulder line (rows 9-11 cols 45-50): bigger dome
add("sho_stud", "chest", dome((0.3, YC(47.5) - 1.0, FT(12.1)), (0, -0.5, 1), 1.8), both=True)  # regular stud, not a disc
# gold crescent / V emblem low on the belly (rows 29-38 cols 59-75), horns up, red stud in the notch
_V = [(YC(60.0), 29.0), (YC(61.5), 29.0), (YC(63.0), 33.0), (YC(64.5), 35.3), (YC(68.5), 35.3), (YC(70.0), 33.0),
      (YC(71.5), 29.0), (YC(73.0), 29.0), (YC(74.2), 34.0), (YC(72.5), 38.2), (YC(60.5), 38.2), (YC(58.8), 34.0)]
# built as a ribbon of convex quads (outer edge, inner edge) so no concave n-gon caps
_OUT = [(57.6, 28.6), (58.2, 33.0), (60.0, 36.6), (63.0, 38.5), (66.5, 38.8), (70.0, 38.5), (73.0, 36.6), (74.8, 33.0),
        (75.4, 28.6)]
_IN = [(58.4, 28.6), (61.0, 32.0), (63.0, 34.0), (64.9, 35.0), (66.5, 34.6), (68.1, 35.0), (70.0, 34.0), (72.0, 32.0),
       (74.6, 28.6)]


def ribbon(outer, inner, lift=1.1, sinkd=0.9, ch=P):
    V, Fc = [], []
    for (co, ro), (ci, ri) in zip(outer, inner):
        for c, r in ((co, ro), (ci, ri)):
            (x, y, z), _n = chest_pt(r, YC(c))
            V += [[x + lift, y, z], [x - sinkd, y, z]]
    m = len(outer)
    for k in range(m - 1):
        a, b = 4 * k, 4 * (k + 1)  # a: outer-front, a+1 outer-back, a+2 inner-front, a+3 inner-back
        Fc += [[a, b, b + 2, a + 2], [a + 1, a + 3, b + 3, b + 1], [a, a + 1, b + 1, b], [a + 2, b + 2, b + 3, a + 3]]
    Fc += [[0, 2, 3, 1], [4 * (m - 1), 4 * (m - 1) + 1, 4 * (m - 1) + 3, 4 * (m - 1) + 2]]
    return _orient(V, Fc, [ch] * len(Fc))


# v6: the sprite smile is a filled red band rows 29-38; the lower edge rides 1.3 rows high so it clears the belt (row 39)
_UP = [(c, r - 1.3 * (r - 28.6) / 10.2) for c, r in _OUT]
_UI = [(c, r - 1.3 * (r - 28.6) / 10.2) for c, r in _IN]
# owner: the P parts are the RIBBED inner body showing under the blue armour (HD: gold, sprite: red), so the smile is four
# concentric ribs with grooves between them (blue chest shows in the grooves), not one decal
for _j, (_t0, _t1) in enumerate(((0.0, 0.23), (0.27, 0.49), (0.53, 0.75), (0.79, 1.0))):
    _lo = [(co + (ci - co) * _t0, ro + (ri - ro) * _t0) for (co, ro), (ci, ri) in zip(_UP, _UI)]
    _li = [(co + (ci - co) * _t1, ro + (ri - ro) * _t1) for (co, ro), (ci, ri) in zip(_UP, _UI)]
    add(f"crescent{_j}", "chest", ribbon(_lo, _li))


def chest_ang(r, deg, lift=0.0):
    """Chest surface point at front row r and angle deg around the superellipse (0 front, 90 = HAR's right side,
    180 back), lifted `lift` px along the radius."""
    cx, rf, rb, hw = chest_at(r)
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    x = abs(ca) ** (2 / _E_CH) * math.copysign(1, ca)
    y = abs(sa) ** (2 / _E_CH)
    rr = rf if x > 0 else rb
    k = 1 + lift / max(1.0, math.hypot(x * rr, y * hw))
    return (cx + x * rr * k, -y * hw * k, FR(r))


# segmented gold bands up the flanks (HD f03: from the crescent horn, along the side, up to the armpit; sprite f05
# side view P column at x ~0.4, front rows 22-28): short plates with gaps along a path on the chest surface
# v3: views 1-4 show the band IS the crescent's horn wrapping round the flank (U at 18 deg, one long diagonal at 54 deg,
# ~5 px wide, up to row 24): starts at the horn tip and climbs the approaching flank to ~73 deg (old path ran to the back)
_BAND = [(31.0, 16), (29.4, 25), (27.8, 34), (26.2, 42), (24.6, 50)]  # both flanks (view 18 mirrors view 2)
_BSIDE = 1
for _k, ((_r0, _a0), (_r1, _a1)) in enumerate(zip(_BAND, _BAND[1:])):
    _ra, _aa = _r0 + (_r1 - _r0) * 0.03, _a0 + (_a1 - _a0) * 0.03
    _rb2, _ab = _r0 + (_r1 - _r0) * 0.97, _a0 + (_a1 - _a0) * 0.97
    _ring = []
    for _rr, _aa2 in ((_ra, _aa), (_rb2, _ab)):
        for _dz, _lf in ((-2.4, -1.0), (2.4, -1.0), (2.4, 0.35), (-2.4, 0.35)):
            _x, _y, _z = chest_ang(_rr + _dz * COS, _aa2, _lf)
            _ring.append((_x, _y * _BSIDE, _z))
    if _BSIDE < 0:
        _ring = _ring[3::-1] + _ring[:3:-1]
    add(f"band{_k}", "chest", solid([_ring[:4], _ring[4:]], P), both=True)

# ---------------------------------------------------------------- belt (S, rows 39-41.5) and pelvis (T)
add("belt", "spine", solid([sel_ring(0.3, 0, FT(z), rf, rb, hw, 20, 2.6) for z, rf, rb, hw in
                            ((38.9, 5.1, 5.0, 8.6), (39.4, 5.6, 5.5, 9.2), (41.4, 5.6, 5.5, 9.2),
                             (41.9, 5.1, 5.0, 8.6))], S))
add("pelvis", "pelvis", solid([sel_ring(0.3, 0, FT(z), rf, rb, hw, 20, 2.6) for z, rf, rb, hw in
                               ((41.5, 7.6, 6.6, 9.6), (44.0, 8.4, 7.0, 10.8), (46.6, 7.6, 6.2, 9.8),
                                (47.6, 5.0, 4.2, 7.6))], T))  # R-table redo: sprite hip skirt hw 11-12 / depth 15-16 at rows 42-47
# front flap: pelvis plate dropping to a V crotch in front of the thighs (f00 rows 45-52 T; back is gold from 46)
_fl = [(-7.6, FT(45.6)), (7.6, FT(45.6)), (6.2, FT(47.4)), (2.0, FB(48.6)), (-2.0, FB(48.6)), (-6.2, FT(47.4))]  # v5: short, the thigh tops below it swing
add("flap", "pelvis", solid([[(1.0, y, z) for y, z in _fl], [(5.4, y, z) for y, z in _fl]], T))
for _k, _r in enumerate((43.2, 46.0)):  # hip studs (rows 43-44 cols 55/78, side view rows 44-49)
    add(f"studh{_k}", "pelvis", dome((0.3, -8.4 + 0.4 * _k, FR(_r)), (0, -1, 0), 1.4), both=True)

# ---------------------------------------------------------------- legs: slim rounded blue legs, gold segments
_ly, _tx = -Y_LEG - 0.7, 0.4
# thigh rows 52-63: gold segmented core (all gold from the back, f10 rows 47-59), blue front shell open on a
# front slot that widens to the knee (f00 rows 53-61 P cols 62-64)
add("thigh_core", "thigh", ribbed(_tx, _ly, FT(45.0), FB(63.0), 4.4, 3.5, 7), both=True)


def shell(cx, cy, z0, z1, rx, ry, slot0, slot1, back_deg=98, th=0.65, side=1, n=7):
    """Curved blue plate on one side of a leg: from the front slot angle to back_deg (degrees, side +-1)."""
    rings = []
    for z, sl in ((z0, slot0), (z1, slot1)):
        outer, inner = [], []
        for j in range(n):
            a = math.radians(sl + (back_deg - sl) * j / (n - 1)) * side
            outer.append((cx + (rx + th) * math.cos(a), cy + (ry + th) * math.sin(a), z))
            inner.append((cx + (rx - 0.3) * math.cos(a), cy + (ry - 0.3) * math.sin(a), z))
        rings.append(outer + inner[::-1])
    return solid(rings, T)


add("thigh_shell_o", "thigh", shell(_tx, _ly, FT(45.0), FB(61.5), 4.5, 3.6, 4, 30, back_deg=78, side=-1), both=True)
add("thigh_shell_i", "thigh", shell(_tx, _ly, FT(45.0), FB(61.5), 4.5, 3.6, 4, 30, back_deg=78, side=1), both=True)
add("knee", "shin", tube((_tx + 0.6, _ly, FT(61.3)), (_tx + 0.6, _ly, FB(65.2)),
                         [(0, 3.4), (0.25, 4.5), (0.7, 4.5), (1, 3.6)], 12, T), both=True)
# shin rows 65-75: gold segmented greave (gold sides/back), blue pointed front plate (f00 cols 62-63)
_sx = 0.9
add("shin_core", "shin", ribbed(_sx, _ly, FB(65.0), FB(75.0), 3.9, 3.2, 6), both=True)
_gp = [(-0.8, FB(64.5)), (0.8, FB(64.5)), (0.7, FB(70.5)), (1.1, FB(74.8)), (-1.1, FB(74.8)), (-0.7, FB(70.5))]  # v4: sprite front T strip 1-2 px, wider at the ankle
add("greave", "shin", solid([[(_sx + 3.6, _ly + y, z) for y, z in _gp], [(_sx + 4.4, _ly + y, z) for y, z in _gp]], T),
    both=True)
add("ankle", "foot", tube((_sx, _ly, FT(75.2)), (_sx, _ly, FB(80.0)),
                          [(0, 3.6), (0.2, 4.0), (0.8, 4.0), (1, 3.1)], 12, T), both=True)
# feet: a long red cone forward (side rows 78-83 reach col 0) and a heel cone behind (to col 18)
add("toe_spike", "foot", cone((_sx + 1.5, _ly, FR(79.0)), (XC(0), _ly, FR(81.7)), 1.9, 8, S, sink=2.0), both=True)
add("toe_spike2", "foot", cone((_sx + 1.0, _ly + 1.3, FR(80.2)), (XC(4.0), _ly + 1.6, FR(82.8)), 1.3, 8, S, sink=1.5),
    both=True)
add("heel_spike", "foot", cone((_sx - 1.5, _ly, FR(79.8)), (XC(18.5), _ly, FR(81.0)), 1.7, 8, S, sink=1.5),
    both=True)

# ---------------------------------------------------------------- arms: slim cylinders, gold elbow cuff
_AD = 0.0  # detail pass: the sprite's arms sit ~1.5 px higher than the model's (HANGAR_OVERLAY calibrated arms top +1.5)
_az = FR(17.2) + _AD
add("upperarm", "upperarm", tube((0, -15.0, _az), (0, -Y_ELB + 0.8, _az), [(0, 3.3), (1, 3.1)], 12, T), both=True)
# v3: the sprite's gold (P) on the upper arm is NOT a full ring: rows 17-20 under the arm near the elbow (cols 28-36),
# thinning to the bottom edge (row 20) up to the shoulder (col 45); top of the arm stays blue. Underside half-shell.
def arm_strip(y0, y1, z, r, a_half0, a_half1, n=9, th=0.45, a_mid=-90):
    rings = []
    for y, ah in ((y0, a_half0), (y1, a_half1)):
        outer, inner = [], []
        for j in range(n):
            a = math.radians(a_mid - ah + 2 * ah * j / (n - 1))  # a_mid -90 = under the arm, 0 = front
            outer.append(((r + th) * math.cos(a), y, z + (r + th) * math.sin(a)))
            inner.append((0.0 + (r - 0.6) * math.cos(a), y, z + (r - 0.6) * math.sin(a)))
        rings.append(outer + inner[::-1])
    return solid(rings, P)


# v4: the sprite patch is the FRONT-lower half of the arm at front cols 27-37 only (front view rows 17-20)
# ribbed: three bands with grooves (HD gold segmented cuff)
for _j, (_a, _b) in enumerate(((27.2, 30.0), (30.9, 33.6), (34.3, 37.0))):
    add(f"cuff{_j}", "upperarm", arm_strip(YC(_a), YC(_b), _az, 3.3, 62, 62, a_mid=-38), both=True)
add("elbow", "forearm", tube((0, -Y_ELB + 1.6, _az), (0, -Y_ELB - 1.6, _az),
                             [(0, 3.0), (0.3, 3.6), (0.7, 3.6), (1, 3.0)], 10, T), both=True)
add("forearm", "forearm", tube((0, -Y_ELB, _az), (0, -Y_WRI - 0.5, _az), [(0, 3.4), (1, 3.0)], 10, T), both=True)
# red fins on the forearm: smooth cones pointing back toward the shoulder, up and down (rows 10 / 25, col ~30)
add("fin_up", "forearm", cone((0, YC(21.5), FR(15.2) + _AD), (0, YC(30.5), FT(10.0) + _AD), 1.35, 8, S, sink=1.0), both=True)
add("fin_dn", "forearm", cone((0, YC(21.5), FR(19.8) + _AD), (0, YC(30.5), FB(25.0) + _AD), 1.35, 8, S, sink=1.0), both=True)
# hand: red ball (cols 8-11 rows 16-19) with a star of blue spikes (T, cols 0-12 rows 12-24)
_hc = (0, YC(9.5), FR(17.5) + _AD)
add("hand", "hand", tube((0, YC(12.5), _hc[2]), (0, YC(6.5), _hc[2]), [(0, 0.6), (0.15, 1.7), (0.35, 2.3), (0.65, 2.3), (0.85, 1.7), (1, 0.6)],
                         10, T), both=True)
for _k, _tip in enumerate(((0, YC(0.0), FT(12.0) + _AD), (0, YC(0.5), FB(24.0) + _AD), (0, YC(1.0), FR(17.5) + _AD),
                           (0, YC(11.5), FT(12.6) + _AD), (0, YC(11.5), FB(22.4) + _AD), (6.4, YC(8.0), FR(17.5) + _AD),
                           (-6.4, YC(8.0), FR(17.5) + _AD))):  # v5: depth spikes 4.6 -> 6.4, the 3/4 fight star rays are longer (MECHLAB side view f05)
    add(f"hspike{_k}", "hand", cone(_hc, _tip, 1.2 if _k < 3 else 0.95, 6, T, sink=0.0), both=True)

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
    'conn_pelvis_belt': ('spine', 'z', 10.961, 16.011, (0.35, 0.0), 1.6, P, False),
    'conn_belt_chest': ('spine', 'z', 14.212, 19.062, (0.35, 0.0), 1.6, P, False),
    'conn_cuff_forearm': ('forearm', 'y', -43.42, -36.4, (38.616, 0.0), 1.6, S, True),
    'conn_ankle_shin_core': ('shin', 'z', -23.917, -18.517, (0.9, -4.5), 1.6, S, True),
    'conn_hand_forearm': ('forearm', 'y', -56.93, -51.53, (38.305, 0.0), 1.1, S, True),
}
for _cn, (_bone, _ax, _t0, _t1, _ab, _r, _ch, _both) in CONNECTORS.items():
    _c = [0.0, 0.0, 0.0]
    _i = 'xyz'.index(_ax)
    _c[_i] = (_t0 + _t1) / 2
    _c[(_i + 1) % 3], _c[(_i + 2) % 3] = _ab
    add(_cn, _bone, _conn(tuple(_c), _r, _ax, abs(_t1 - _t0) / 2, _ch), both=_both)

CARRIER = {}
