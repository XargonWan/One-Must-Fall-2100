"""Pyros sculpt hook (loaded by build_har.py when present).

Reference: FIGHTR3.AF idle (m11 f0) + MECHLAB.BK turntable (anim 18). Pyros is a blue fire robot: small
head with two ear points and cream V brows, wide shoulder yoke, torso tapering to a narrow waist, ONE flared
robe/jet column instead of legs (blue with red flames licking up from the hem), thin cream upper-arm rods
ending in red flame "hands" (fans of streamers), and a lower pair of cream rods with red end caps.

Body = stacked rings: X width (w) from the fight idle (the game camera sees the rig's X/Z plane),
lateral width (d) from the MECHLAB front view. The jet column is one rigid shell bound to the pelvis, split
at the mid plane into the leg_r / leg_l components (swappable halves; the leg bones carry no geometry).
Paint: body faces sample the MECHLAB channel map of the view their surface faces (front/back/sides) when
reference/local/turntable/pyros is present, else a flame rule; limbs are painted by part.
"""
import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from mathutils import Vector  # noqa: E402

from sculpt_kit import Kit  # noqa: E402

K = Kit("pyros")
SKIP = {p["name"] for p in K.spec["parts"]}  # everything is rebuilt below
j, sp = K.j, K.sp
AX = 33.0  # body axis column in the idle sprite

# (sprite y, x centre, w = X width (fight idle), d = lateral width (MECHLAB front))
BODY = [
    (0.6, 33.5, 9, 10), (1.5, 33.5, 14, 17.5), (3.0, 33, 16, 19), (5.0, 33, 16, 18), (6.5, 33, 14.5, 15.5),
    (8.0, 33, 12.5, 13.5), (10.0, 33, 12, 12), (11.6, 33.2, 12, 13),
    (12.2, 32, 18, 22), (12.7, 32, 22, 31), (13.3, 32.5, 26, 39), (14.0, 32.7, 28.5, 44), (14.6, 33, 30, 46), (17.0, 33, 30, 46.5), (19.0, 33.5, 29, 44),
    (20.5, 34.5, 29, 37), (22.5, 34.5, 28, 34), (25.0, 33.5, 28, 29.5), (28.0, 33.5, 27, 27), (31.0, 33.5, 25, 24),
    (34.0, 33, 22, 21.5), (38.0, 33, 20.5, 20.5), (43.0, 33, 20, 20), (46.5, 33.5, 17, 18), (49.5, 33.5, 14.5, 15.5),
]
SKIRT = [
    (48.5, 33.5, 15, 16), (51.0, 33.5, 15.5, 16.5), (53.5, 33, 19, 20.5), (56.0, 33, 20.5, 22.5), (62.0, 32.8, 19.5, 22),
    (68.0, 32.8, 20, 22.5), (72.0, 33, 22.5, 24), (76.0, 33.5, 25.5, 26.5), (79.5, 33.5, 28.5, 30.5),
    (82.5, 33, 31.5, 34.5), (84.6, 32.8, 32, 35.5), (85.8, 32.5, 28, 26), (86.8, 33.5, 20, 17), (87.6, 35, 9, 8),
]
SEGS = 56

# ---------------------------------------------------------------- paint from the MECHLAB channel maps
import har_model as hm  # noqa: E402

_TT = hm.ROOT / "reference/local/turntable/pyros"
_VIEWS = {}
if (_TT / "f00.json").exists():
    for k in (0, 10):
        rows = json.loads((_TT / f"f{k:02d}.json").read_text())["rows"]
        H = len(rows)
        top = next(i for i, r in enumerate(rows) if r.strip("."))
        bot = max(i for i, r in enumerate(rows) if r.strip("."))
        cols = sorted(x for r in rows[H // 2:] for x, c in enumerate(r) if c != ".")
        _VIEWS[k] = (rows, top, bot, cols[len(cols) // 2])
SPRITE_TOP, SPRITE_BOT = 0.0, 87.0
# view frame -> (lateral axis sign convention): front sees +X face, columns run along d
_LAT = {0: ("d", -1), 10: ("d", 1)}
_IDLE = K.spec["idle_map"]


def _lookup(view, y, lat, r=1):
    rows, top, bot, cx = _VIEWS[view]
    ry = top + (y - SPRITE_TOP) * (bot - top) / (SPRITE_BOT - SPRITE_TOP)
    iy, ix = int(round(ry)), int(round(cx + lat))
    cnt = {}
    for yy in range(iy - r, iy + r + 1):
        for xx in range(ix - r, ix + r + 1):
            if 0 <= yy < len(rows) and 0 <= xx < len(rows[yy]):
                c = rows[yy][xx]
                if c != ".":
                    cnt[c] = cnt.get(c, 0) + (0.2 if c == "#" else 1)
    return max(cnt, key=cnt.get) if cnt else None


def body_paint(face):
    c = face.calc_center_median() / 0.05
    im = K.spec["idle_map"]
    y = -c.z - im["y"]
    x = c.x - im["x"]
    d = c.y
    if not _VIEWS:  # fallback: blue body, red hem flames
        return "P" if y > 74 or (y > 60 and math.sin(d * 0.9 + x) > 0.3) else "T"
    dx, dd = x - AX, d
    ang = math.degrees(math.atan2(dd, dx))  # 0 = front (+X), 90 = +d side
    k = min((0, 90, 180, -90), key=lambda a: abs((ang - a + 180) % 360 - 180))
    if k in (90, -90):  # flanks = what the game camera sees: the fight idle sprite at (x, y)
        ch = _idle_lookup(x, y)
    else:
        view = {0: 0, 180: 10}[k]
        axis, sgn = _LAT[view]
        ch = _lookup(view, y, sgn * dd)
        if ch is None:  # silhouette edge: search inwards
            for f in (0.85, 0.7, 0.5):
                ch = _lookup(view, y, sgn * dd * f)
                if ch:
                    break
    if ch == "S" and y > 12:  # cream below the head is arms crossing the body, not body paint
        ch = None
    return ch if ch in ("P", "S", "T") else "T"


def _idle_lookup(x, y, r=1):
    cnt = {}
    for yy in range(int(round(y)) - r, int(round(y)) + r + 1):
        for xx in range(int(round(x)) - r, int(round(x)) + r + 1):
            if 0 <= yy < _IDLE["h"] and 0 <= xx < _IDLE["w"]:
                c = _IDLE["rows"][yy][xx]
                if c in "PT" or (c == "S" and y <= 12):
                    cnt[c] = cnt.get(c, 0) + 1
    return max(cnt, key=cnt.get) if cnt else None


# ---------------------------------------------------------------- geometry helpers
def _ring_pts(y, cx, w, dd, a0=0.0, a1=2 * math.pi, n=SEGS, closed=True, expo=2.6):
    out = []
    flute = max(0.0, min(1.0, (y - 54) / 30)) * 0.07  # robe folds deepening towards the hem
    cnt = n if closed else n + 1
    for i in range(cnt):
        a = a0 + (a1 - a0) * i / n
        ca, sa = math.cos(a), math.sin(a)
        u = math.copysign(abs(ca) ** (2 / expo), ca)
        v = math.copysign(abs(sa) ** (2 / expo), sa)
        f = 1 + flute * math.cos(14 * a)
        out.append(sp(cx + u * w / 2 * f, y, v * dd / 2 * f))
    return out


def _densify(rows, step=1.0):
    out = []
    for (y0, *a), (y1, *b) in zip(rows, rows[1:]):
        n = max(1, int(math.ceil((y1 - y0) / step)))
        for i in range(n):
            t = i / n
            out.append((y0 + (y1 - y0) * t, *[p + (q - p) * t for p, q in zip(a, b)]))
    out.append(rows[-1])
    return out


def stack(bm, rows, a0=0.0, a1=2 * math.pi, closed=True, cap_top=True, cap_bot=True):
    """Loft horizontal rings top -> bottom; open shells (closed=False) get fan caps on the angular range."""
    rows = _densify(rows)
    rings = [[bm.verts.new(p * 0.05) for p in _ring_pts(y, cx, w, dd, a0, a1, closed=closed)] for y, cx, w, dd in rows]
    faces = []
    m = len(rings[0])
    span = m if closed else m - 1
    for r0, r1 in zip(rings, rings[1:]):
        for i in range(span):
            faces.append(bm.faces.new((r0[i], r1[i], r1[(i + 1) % m], r0[(i + 1) % m])))
    for r, y, cx, flip in ((rings[0], rows[0][0], rows[0][1], cap_top), (rings[-1], rows[-1][0], rows[-1][1], cap_bot)):
        if not flip:
            continue
        c = bm.verts.new(sp(cx, y, 0.0) * 0.05)
        for i in range(span):
            faces.append(bm.faces.new((r[i], r[(i + 1) % m], c)))
    return faces


def _sl(rows, y0, y1):
    """Rows clipped to [y0, y1] with interpolated end rings."""
    def at(y):
        for (ya, *a), (yb, *b) in zip(rows, rows[1:]):
            if ya <= y <= yb:
                t = (y - ya) / (yb - ya)
                return (y, *[p + (q - p) * t for p, q in zip(a, b)])
        return None
    out = [at(y0)] + [r for r in rows if y0 < r[0] < y1] + [at(y1)]
    return [r for r in out if r]


# ---------------------------------------------------------------- parts
def head(bm, add):
    add(stack(bm, _sl(BODY, 0.6, 12.2)), "head", body_paint)
    # two ear points on the crown, leaning out laterally
    for s in (-1, 1):
        add(K.spike(bm, sp(33.2, 2.6, 5.0 * s), sp(33.5, -1.2, 7.0 * s), 4.5, 4.5, segs=6), "head", "T")


def torso(bm, add):
    add(stack(bm, _sl(BODY, 11.8, 30.0)), "chest", body_paint)
    add(stack(bm, _sl(BODY, 29.5, 41.0)), "spine", body_paint)


def pelvis(bm, add):
    add(stack(bm, _sl(BODY, 40.5, 49.5)), "pelvis", body_paint)


def skirt(bm, add, s):
    # one closed jet column, split at the mid plane: leg_r takes the camera side (d < 0), leg_l the far side
    a0, a1 = (math.pi, 2 * math.pi) if s == "r" else (0.0, math.pi)
    add(stack(bm, SKIRT, a0, a1, closed=False), "pelvis", body_paint)


def arm(bm, add, s):
    sh, el, wr, he = j(f"shoulder_{s}"), j(f"elbow_{s}"), j(f"wrist_{s}"), j(f"hand_end_{s}")
    # blue shoulder cap (fills the fight sprite's 3/4 shoulder line)
    add(K.loft(bm, sh + Vector((0, 0, 4)), sh + Vector((0, 0, -5)), [(0, 6, 6), (0.45, 9, 8), (1.0, 6, 6)], segs=12),
        f"upperarm_{s}", "T")
    # cream upper-arm rod (starts inside the shoulder yoke)
    add(K.loft(bm, sh, el, [(-0.05, 6.5, 8), (0.9, 6.5, 8), (1.0, 5.5, 7)], segs=10), f"upperarm_{s}", "S")
    # red flame forearm: block widening from the elbow (w shows in the fight view, d in the MECHLAB T-pose)
    add(K.loft(bm, el, wr, [(-0.12, 6, 6, 0, 0, 2.5), (0.15, 9, 9, 0, 0, 2.5), (1.0, 9.5, 10.5, 0, 0, 2.5)], segs=10),
        f"forearm_{s}", "P")
    # flame bundle: streamers from the wrist flaring past the hand end in both cross axes
    u, n, w, ln = K.frame(wr, he)
    fan = [(0.0, 0.0, 4.0)] + [(math.cos(a), math.sin(a), 3.0 - 0.8 * abs(math.sin(a)))
                                for a in (math.radians(30 + 60 * i) for i in range(6))]
    for cn, cw, back in fan:
        base = wr - u * 1.5 + n * (2.2 * cn) + w * (2.8 * cw)
        tip = he + u * back + n * (4.6 * cn) + w * (6.2 * cw)
        add(K.loft(bm, base, tip, [(0, 3.6, 3.6), (0.55, 2.8, 2.8), (1.0, 0.5, 0.5)], segs=8), f"hand_{s}", "P")


def lower_arm(bm, add, s):
    a, b, c = j(f"la_sh_{s}"), j(f"la_el_{s}"), j(f"la_hd_{s}")
    add(K.loft(bm, a, b, [(-0.05, 4.5, 4.5), (1.0, 4.2, 4.2)], segs=10), f"x_pyros_lowerarm_{s}", "S")
    add(K.loft(bm, b, c, [(0, 4.2, 4.2), (0.25, 4.2, 4.2)], segs=10), f"x_pyros_lowerhand_{s}", "S")
    # red end cap (disc-like block)
    add(K.loft(bm, b + (c - b) * 0.15, c + (c - b).normalized() * 1.0, [(0, 6.5, 7, 0, 0, 3), (1, 6.5, 7, 0, 0, 3)],
               segs=12), f"x_pyros_lowerhand_{s}", "P")


_clean_paint_generic = clean_paint  # noqa: F821  (build_har global)


def clean_paint(bm, ch_l, part_l, iters: int = 1, min_island: int = 3) -> None:
    """Lighter clean-up than the generic pass: keeps the thin flame tongues of the paint scheme."""
    _clean_paint_generic(bm, ch_l, part_l, iters, min_island)


def sculpt_component(bm, comp, add):
    if comp == "head":
        head(bm, add)
    elif comp == "torso":
        torso(bm, add)
    elif comp == "pelvis":
        pelvis(bm, add)
    elif comp in ("leg_r", "leg_l"):
        skirt(bm, add, comp[-1])
    elif comp in ("arm_r", "arm_l"):
        arm(bm, add, comp[-1])
    elif comp.startswith("equipment_lowerarm_"):
        lower_arm(bm, add, comp[-1])
