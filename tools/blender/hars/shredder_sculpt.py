# Shredder sculpt hook, exec'd into build_har.py globals (see the hook at the end of build_har.py).
# MECHLAB.BK turntable (anim 21): crested head, horn spikes rising out of the shoulder tops (front rows
# 9-14), long straight arms with claw hands, compact torso and narrow legs kept close together.
# Refine pass B: V chest rebuilt as rings painted from the MECHLAB front map, cream five-claw hands.
from sculpt_kit import Kit  # noqa: E402

_K = Kit(HAR)
SKIP = {"chest_plate", "waist", "shoulder_pad_r", "shoulder_pad_l", "hand_r", "hand_l", "elbow_r", "elbow_l",
        "forearm_r", "forearm_l", "upperarm_r", "upperarm_l"}

# Refine pass: V chest as stacked rings (sprite y, x centre, w = fight X width, d = MECHLAB front width);
# paint from the MECHLAB front map gives the red inverted triangle framed in blue.
CHEST = [(11.5, 31.5, 16, 22), (12.5, 31, 21, 32), (14.0, 31, 23, 40), (16.5, 31, 24, 42), (20.0, 31, 24, 41),
         (23.0, 31, 23, 36), (25.0, 31, 20, 30), (27.0, 30.5, 16.5, 26.5)]
WAIST = [(26.5, 30.5, 17, 27), (28.5, 30.5, 14, 24), (30.5, 30.5, 11.5, 22), (32.5, 31, 11, 23), (34.0, 31, 12, 24)]
_PAINT = _K.front_sampler(HAR, 31.0, _K.sampler("T"))


_ARM = _K.sampler("T")


def _arm_paint(face):
    """Blue rods with the sprite's red stripes; cream only belongs to the claws."""
    ch = _ARM(face)
    return "T" if ch == "S" else ch


def _arm(bm, add, sd):
    sh, el, wr = _K.j(f"shoulder_{sd}"), _K.j(f"elbow_{sd}"), _K.j(f"wrist_{sd}")
    add(_K.loft(bm, sh, el, [(-0.1, 9, 8, 0, 0, 3), (0.5, 8, 7, 0, 0, 3), (1.05, 7, 7, 0, 0, 3)], segs=12),
        f"upperarm_{sd}", _arm_paint)
    add(_K.loft(bm, el, wr, [(-0.08, 7, 7, 0, 0, 3), (0.5, 7, 6.5, 0, 0, 3), (1.0, 6, 6, 0, 0, 3)], segs=12),
        f"forearm_{sd}", _arm_paint)


def _claws(bm, add, sd):
    wr, he = _K.j(f"wrist_{sd}"), _K.j(f"hand_end_{sd}")
    u, n, w, ln = _K.frame(wr, he)
    add(_K.loft(bm, wr - u * 1.5, wr + u * 2.0, [(0, 5, 5), (1, 6, 6)], segs=8), f"hand_{sd}", "S")
    for on, ow in ((0, 0), (2.2, 3.5), (-2.2, -3.5), (2.2, -3.5), (-2.2, 3.5)):
        tip = he + u * 2.5 + n * (on * 1.8) + w * (ow * 1.6)
        add(_K.spike(bm, wr + u * 1.5 + n * on * 0.6 + w * ow * 0.5, tip, 2.4, 2.4), f"hand_{sd}", "S")


_clean_paint_generic = clean_paint  # noqa: F821  (build_har global)


def clean_paint(bm, ch_l, part_l, iters: int = 1, min_island: int = 3) -> None:
    """Lighter clean-up: keeps the red V plate edges and limb stripes."""
    _clean_paint_generic(bm, ch_l, part_l, iters, min_island)


def sculpt_component(bm, comp, add):
    if comp == "torso":
        add(_K.stack(bm, CHEST), "chest", _PAINT)
        add(_K.stack(bm, WAIST), "spine", _PAINT)
    if comp in ("arm_l", "arm_r"):
        _arm(bm, add, comp[-1])
        _claws(bm, add, comp[-1])
        sd = comp[-1]
        sg = 1 if sd == "l" else -1
        sh = _K.j(f"shoulder_{sd}")
        add(_K.loft(bm, sh + Vector((0, -10.0 * sg, 1.0)), sh + Vector((-1.0, 5.0 * sg, 11.0)),
                    [(0, 6.0, 3.0, 0, 0, 1.2), (0.6, 4.0, 2.0, 0, 0, 1.2), (1, 0, 0)], segs=4, phase=0.0), f"upperarm_{sd}", "T")
