"""Flail sculpt hook (loaded by build_har.py when present).

Reference: FIGHTR7.AF idle + MECHLAB.BK turntable (anim 22). The front view shows TWO spiked wheels side by side
(blue drums ~19 px wide at +-19 px lateral, red spikes all round) on one axle under a spiked red neck block,
instead of the single drum of the generic build; the fight view sees one wheel face-on (spiky disc). The arms
are horizontal bars from the saucer rim to the hanging fist boxes, so the upper arms get rods here.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from mathutils import Vector  # noqa: E402

from sculpt_kit import Kit  # noqa: E402

K = Kit("flail")
SKIP = {"wheel"}
j = K.j


def wheels(bm, add):
    c = j("ankle_l")
    c = Vector((c.x, 0.0, c.z))
    for side in (-1, 1):
        a, b = c + Vector((0, side * 9.5, 0)), c + Vector((0, side * 28.5, 0))
        add(K.loft(bm, a, b, [(0, 15, 15), (0.12, 17, 17), (0.88, 17, 17), (1, 15, 15)], segs=16), "foot_l", "T")
        for ring, lat in enumerate((12.5, 19.0, 25.5)):
            for k in range(10):
                ang = 2 * math.pi * (k + 0.5 * (ring % 2)) / 10
                rad = Vector((math.cos(ang), 0, math.sin(ang)))
                base = c + Vector((0, side * lat, 0)) + rad * 7.5
                add(K.spike(bm, base, base + rad * 4.0, 3.0, 3.0), "foot_l", "P")


def upper_arm(bm, add, s):
    sh, el = j(f"shoulder_{s}"), j(f"elbow_{s}")
    add(K.loft(bm, sh, el, [(-0.1, 5, 5), (1.05, 5, 5)], segs=10), f"upperarm_{s}", "T")


def sculpt_component(bm, comp, add):
    if comp == "leg_l":
        wheels(bm, add)
    elif comp in ("arm_r", "arm_l"):
        upper_arm(bm, add, comp[-1])
