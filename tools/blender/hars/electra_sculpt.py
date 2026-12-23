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
    add(K.spike(bm, sp(29, 9, 4), sp(24.5, -1, 9), 6, 5), "head", "S")
    add(K.spike(bm, sp(37.5, 9, -4), sp(39.5, 1.5, -9), 5, 5), "head", "S")


def torso(bm, add):
    # inverted-triangle chest: sprite widths in X/Z, turntable front-view widths in Y (30 -> 18 px down to the hips)
    rows = [(40, 7, 34.5, 18), (36, 13, 34, 22), (31, 19, 33.5, 26), (26, 21, 33, 30),
            (21, 22, 33, 31), (17.5, 21, 33, 34), (14.5, 15, 34, 26)]
    base, top = sp(33.5, 40), sp(33.5, 14.5)
    secs = [((sp(0, y).z - base.z) / (top.z - base.z), w, d, cx - 33.5, 0, 1.5) for y, w, cx, d in rows]
    add(K.loft(bm, base, top, secs, segs=8, phase=0), "chest", SAMPLE)
    # blue shoulder spikes, rising and leaning out
    add(K.spike(bm, sp(42, 18, -15), sp(45, 11, -19), 5, 5), "chest", "T")
    add(K.spike(bm, sp(22, 18, 15), sp(17.5, 10.5, 19), 5, 5), "chest", "T")
    # shoulder caps (cream) where the cone arms join
    add(K.loft(bm, sp(41, 21, -17), sp(41, 17, -17), [(0, 8, 8, 0, 0, 1.4), (1, 6, 7, 0, 0, 1.4)], segs=8), "chest", "S")
    add(K.loft(bm, sp(24, 21, 17), sp(24, 17, 17), [(0, 8, 8, 0, 0, 1.4), (1, 6, 7, 0, 0, 1.4)], segs=8), "chest", "S")


def arm(bm, add, s):
    sh, el, wr, he = j(f"shoulder_{s}"), j(f"elbow_{s}"), j(f"wrist_{s}"), j(f"hand_end_{s}")
    # cream cone upper arm (thick at the shoulder, faceted)
    add(K.loft(bm, sh, el, [(-0.05, 9, 9, 0, 0, 1.5), (0.5, 7, 7, 0, 0, 1.5), (1.05, 3.5, 4, 0, 0, 1.5)],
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
    add(K.loft(bm, hp + Vector((0, 0, 2)), kn, [(0, 12, 10, 0, 0, 1.5), (0.5, 10, 8, 0, 0, 1.5), (1.05, 5, 6, 0, 0, 1.5)],
               segs=8, phase=0), f"thigh_{s}", "S")
    # red outer thigh fin (turntable: red flank blades along the hips)
    lat = -1 if near else 1
    add(K.loft(bm, hp + Vector((-1, lat * 5, -2)), kn + Vector((-2, lat * 5, 1)),
               [(0, 1.5, 2, 0, 0, 1), (0.5, 4, 2.5, 0, 0, 1), (1.1, 0, 0)], segs=4, phase=0), f"thigh_{s}", "P")
    # red shin flaring towards the ankle, calf blade behind
    add(K.loft(bm, kn, an, [(-0.05, 5, 6, 0, 0, 1.5), (0.45, 8, 7, 0, 0, 1.5), (0.85, 10, 8, 0, 0, 1.5), (1.05, 6, 6, 0, 0, 1.5)],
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


def sculpt_component(bm, comp, add):
    if comp == "head":
        head(bm, add)
    elif comp == "torso":
        torso(bm, add)
    elif comp in ("arm_r", "arm_l"):
        arm(bm, add, comp[-1])
    elif comp in ("leg_r", "leg_l"):
        leg(bm, add, comp[-1])
