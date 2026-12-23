# Nova sculpt hook, exec'd into build_har.py globals (see the hook at the end of build_har.py).
# MECHLAB.BK turntable (anim 25): antenna head, two long blade fins rising up and out of the shoulders
# (front rows 3-13: from +-20 to +-45 px), a massive arm bar, small chest over a wide flared hip guard
# and close-set legs. The fight sprite (3/4 view) draws the far fin as a long backward sweep, so the 3D
# fins keep part of that sweep and add the lateral span.
from sculpt_kit import Kit  # noqa: E402

_K = Kit(HAR)
SKIP = {"fin_l", "fin_r"}


def sculpt_component(bm, comp, add):
    if comp != "torso":
        return
    ch = _K.j("chest")
    for sd, sg in (("l", 1), ("r", -1)):
        root = Vector((ch.x, 12.0 * sg, ch.z + 9.0))
        tip = Vector((ch.x - 18.0, 45.0 * sg, ch.z + 21.0))
        add(_K.loft(bm, root, tip, [(0, 6.0, 2.4, 0, 0, 1.3), (0.6, 4.5, 1.8, 0, 0, 1.3), (1, 0.6, 0.6)],
                    segs=4, phase=0.0), f"x_nova_fin_{sd}", "P")
