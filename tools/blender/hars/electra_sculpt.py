"""Electra sculpt hook (loaded by build_har.py when present).

Reference: FIGHTR4.AF idle + MECHLAB.BK turntable (anim 19). Electra is a flat, spiky, faceted robot:
V crown of two cream horns with a red forehead triangle and a blue jaw band; a big blue inverted
triangle chest framed by cream V borders with blue shoulder spikes; cream cone upper arms ending in red
diamond-section spear forearms; cream thighs with red outer fins; red flared shins with three-prong claw
feet. Screen-plane (X/Z) sizes come from the idle sprite (game camera is a side view of the rig), lateral
depth (Y) from the turntable front view. Paint: sprite channel at the X/Z projection unless forced.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from mathutils import Vector  # noqa: E402

from sculpt_kit import Kit  # noqa: E402

K = Kit("electra")
SKIP = {"helmet", "crown_l", "crown_r", "chest_plate", "waist", "upperarm_r", "forearm_r", "hand_r", "upperarm_l",
        "forearm_l", "hand_l", "thigh_r", "shin_r", "foot_r", "thigh_l", "shin_l", "foot_l", "elbow_r", "elbow_l",
        "hip_r", "hip_l", "knee_r", "knee_l"}
SAMPLE = K.sampler("S")
j, sp = K.j, K.sp

# MECHLAB front channel map (local reference data, read at build time like the idle sampler): front/back faces
# the chest takes the turntable's cream V borders around the blue triangle by lateral position (the flanks the
# game camera sees become the cream borders, as in the fight sprite).
import json  # noqa: E402

import har_model as hm  # noqa: E402

_F0 = hm.ROOT / "reference/local/turntable/electra/f00.json"
_FROWS = json.loads(_F0.read_text())["rows"] if _F0.exists() else None


def _front(y, lat):
    rows = _FROWS
    top = next(i for i, r in enumerate(rows) if r.strip("."))
    bot = max(i for i, r in enumerate(rows) if r.strip("."))
    cols = sorted(x for r in rows[len(rows) // 2:] for x, c in enumerate(r) if c != ".")
    cx = cols[len(cols) // 2]
    ry = int(round(top + y * (bot - top) / 82.0))
    for f in (1.0, 0.85, 0.7, 0.5):
        ix = int(round(cx + lat * f))
        if 0 <= ry < len(rows) and 0 <= ix < len(rows[ry]) and rows[ry][ix] in "PST":
            return rows[ry][ix]
    return None


def chest_paint(face):
    c = face.calc_center_median() / hm.PX
    im = K.spec["idle_map"]
    x, y, d = c.x - im["x"], -c.z - im["y"], c.y
    if _FROWS:
        ch = _front(y, d)
        if ch:
            return ch
    return SAMPLE(face)


def thigh_paint(s):
    hip = j(f"hip_{s}")

    def f(face):
        c = face.calc_center_median() / hm.PX
        dx, dd = c.x - hip.x, c.y - hip.y
        outer = dd * (1 if s == "l" else -1) > 1.5
        return "P" if outer and abs(dx) > abs(dd) * 0.5 else "S"
    return f


def head(bm, add):
    nk, top = j("head"), j("head_top")
    # faceted head wedge (cream), diamond section, narrower at the chin
    add(K.loft(bm, nk + Vector((0, 0, -1)), top, [(0, 9, 10, 0, 0, 1.4), (0.35, 14, 15, 0.5, 0, 1.4),
                                                    (0.75, 12, 13, 0, 0, 1.4), (1.0, 5, 6, -1, 0, 1.4)],
                segs=8, phase=0), "head", "S")
    # red forehead triangle (front, between the horns)
    add(K.loft(bm, sp(35, 14, 0), sp(34.5, 8, 0), [(0, 6, 7, 1.2, 0, 1.0), (1, 0.5, 0.5, 0.8)], segs=4, phase=0),
        "head", "P")
    # blue jaw / collar band
    add(K.loft(bm, sp(33, 17.5, 0), sp(33, 13.5, 0), [(0, 14, 17, 0, 0, 1.6), (1, 15, 16, 0, 0, 1.6)], segs=8),
        "head", "T")
    # V crown: two tall cream horns leaning out laterally
    add(K.spike(bm, sp(29, 9, 5), sp(24.5, -1, 12.5), 6, 8), "head", "S")
    add(K.spike(bm, sp(37.5, 9, -5), sp(39.5, -1, -12.5), 5, 8), "head", "S")


TORSO_W = 1.0  # MECHLAB side view: the chest is a thin wedge; fight idle (3/4 drawing) wants it wider


def torso(bm, add):
    # inverted-triangle chest: sprite widths in X/Z, turntable front-view widths in Y (30 -> 18 px down to the hips)
    rows = [(40, 7, 34.5, 25), (36, 13, 34, 29), (31, 19, 33.5, 34), (26, 21, 33, 36),
            (21, 22, 33, 34), (17.5, 21, 33, 40), (14.5, 15, 34, 30)]
    base, top = sp(33.5, 40), sp(33.5, 14.5)
    secs = [((sp(0, y).z - base.z) / (top.z - base.z), w * TORSO_W, d, cx - 33.5, 0, 1.5) for y, w, cx, d in rows]
    # ~1 px rings so the paint (cream V borders) has the resolution to survive the clean-up
    dense = []
    for a, b in zip(secs, secs[1:]):
        n = max(1, int(abs(b[0] - a[0]) * 26))
        dense += [tuple(p + (q - p) * k / n for p, q in zip(a, b)) for k in range(n)]
    secs = dense + [secs[-1]]
    add(K.loft(bm, base, top, secs, segs=16, phase=0), "chest", chest_paint)
    # blue shoulder spikes, rising and leaning out
    add(K.spike(bm, sp(42, 18, -15), sp(45, 9.5, -28), 7, 6), "chest", "T")
    add(K.spike(bm, sp(22, 18, 15), sp(17.5, 9.5, 28), 7, 6), "chest", "T")
    # shoulder caps (cream) where the cone arms join
    add(K.loft(bm, sp(41, 21, -17), sp(41, 17, -17), [(0, 8, 8, 0, 0, 1.4), (1, 6, 7, 0, 0, 1.4)], segs=8), "chest", "S")
    add(K.loft(bm, sp(24, 21, 17), sp(24, 17, 17), [(0, 8, 8, 0, 0, 1.4), (1, 6, 7, 0, 0, 1.4)], segs=8), "chest", "S")


def arm(bm, add, s):
    sh, el, wr, he = j(f"shoulder_{s}"), j(f"elbow_{s}"), j(f"wrist_{s}"), j(f"hand_end_{s}")
    # cream cone upper arm (thick at the shoulder, faceted)
    add(K.loft(bm, sh, el, [(-0.05, 9, 10, 0, 0, 1.5), (0.5, 7, 8, 0, 0, 1.5), (1.05, 3.5, 5, 0, 0, 1.5)],
               segs=8, phase=0), f"upperarm_{s}", "S")
    # red spear forearm: diamond cross-section, widest past the elbow, point beyond the hand
    fl = (wr - el).length
    big = 8 if s == "l" else 6.5
    add(K.loft(bm, el, wr, [(-0.15, 2.5, 2.5, 0, 0, 1), (0.45, big, 5, 0, 0, 1), (1.0, big * 0.8, 4.5, 0, 0, 1)],
               segs=4, phase=0), f"forearm_{s}", "P")
    add(K.loft(bm, wr, he, [(0, big * 0.8, 4.5, 0, 0, 1), (1.0, big * 0.35, 2.5, 0, 0, 1), (1.6 if fl > 9 else 1.4, 0, 0)],
               segs=4, phase=0), f"hand_{s}", "P")


def leg(bm, add, s):
    hp, kn, an, to = j(f"hip_{s}"), j(f"knee_{s}"), j(f"ankle_{s}"), j(f"toe_{s}")
    near = s == "r"
    # cream thigh, faceted taper
    add(K.loft(bm, hp + Vector((0, 0, 2)), kn, [(0, 12, 20, 0, 0, 1.5), (0.5, 10, 18, 0, 0, 1.5), (1.05, 5, 14, 0, 0, 1.5)],
               segs=12, phase=0), f"thigh_{s}", thigh_paint(s))
    # red outer thigh fin (turntable: red flank blades along the hips)
    lat = -1 if near else 1
    add(K.loft(bm, hp + Vector((-1, lat * 5, -2)), kn + Vector((-2, lat * 5, 1)),
               [(0, 1.5, 2, 0, 0, 1), (0.5, 4, 2.5, 0, 0, 1), (1.1, 0, 0)], segs=4, phase=0), f"thigh_{s}", "P")
    # red shin flaring towards the ankle, calf blade behind
    add(K.loft(bm, kn, an, [(-0.05, 5, 17, 0, 0, 1.5), (0.45, 8, 15, 0, 0, 1.5), (0.85, 10, 10, 0, 0, 1.5), (1.05, 6, 7, 0, 0, 1.5)],
               segs=8, phase=0), f"shin_{s}", "P")
    u = (an - kn).normalized()
    ln = (an - kn).length
    calf = Vector((-1, 0, 0))
    add(K.spike(bm, kn + u * ln * 0.55 + calf * 3.0, kn + u * ln * 0.15 + calf * 6.5, 3, 3), f"shin_{s}", "P")
    # claw foot: wedge + three prongs (front, middle down, back)
    add(K.loft(bm, an, to, [(-0.3, 7, 7, 0, 0, 1.5), (0.4, 6, 6, 0, 0, 1.5), (1.0, 2, 3, 0, 0, 1.5)], segs=8, phase=0),
        f"foot_{s}", "P")
    base = an + Vector((0, 0, -3))
    f = (to - an)
    fwd = Vector((f.x, 0, 0)).normalized()
    for tip, wd in ((to + fwd * 2 + Vector((0, 0, -3)), 3.0), (base + fwd * 1 + Vector((0, 0, -6)), 2.5),
                    (an - fwd * 7 + Vector((0, 0, -6)), 2.5)):
        add(K.spike(bm, base, tip, wd, 3), f"foot_{s}", "P")


_clean_paint_generic = clean_paint  # noqa: F821  (build_har global)


def clean_paint(bm, ch_l, part_l, iters: int = 1, min_island: int = 3) -> None:
    """Lighter clean-up than the generic pass: keeps the narrow cream V borders."""
    _clean_paint_generic(bm, ch_l, part_l, iters, min_island)


def sculpt_component(bm, comp, add):
    if comp == "head":
        head(bm, add)
    elif comp == "torso":
        torso(bm, add)
    elif comp in ("arm_r", "arm_l"):
        arm(bm, add, comp[-1])
    elif comp in ("leg_r", "leg_l"):
        leg(bm, add, comp[-1])
