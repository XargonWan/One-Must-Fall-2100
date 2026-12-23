# Shredder sculpt hook, exec'd into build_har.py globals (see the hook at the end of build_har.py).
# MECHLAB.BK turntable (anim 21): crested head, horn spikes rising out of the shoulder tops (front rows
# 9-14), long straight arms with claw hands, compact torso and narrow legs kept close together.
from sculpt_kit import Kit  # noqa: E402

_K = Kit(HAR)


def sculpt_component(bm, comp, add):
    if comp in ("arm_l", "arm_r"):
        sd = comp[-1]
        sg = 1 if sd == "l" else -1
        sh = _K.j(f"shoulder_{sd}")
        add(_K.loft(bm, sh + Vector((0, -10.0 * sg, 1.0)), sh + Vector((-1.0, 5.0 * sg, 11.0)),
                    [(0, 6.0, 3.0, 0, 0, 1.2), (0.6, 4.0, 2.0, 0, 0, 1.2), (1, 0, 0)], segs=4, phase=0.0), f"upperarm_{sd}", "T")
