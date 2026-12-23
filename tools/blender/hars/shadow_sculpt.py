# Shadow sculpt hook, exec'd into build_har.py globals (see the hook at the end of build_har.py).
# MECHLAB.BK turntable (anim 16): small ball head, a very wide flat shoulder yoke, long thin arms with a
# '<' pair of swept blades at each elbow and three-prong claws, a tapering studded torso and thin legs.
# The elbow blades are 3D (they sweep back toward the body), so they are built here with sculpt_kit.
from sculpt_kit import Kit, install_3d_lofts  # noqa: E402

install_3d_lofts(globals())

_K = Kit(HAR)


def sculpt_component(bm, comp, add):
    if comp not in ("arm_l", "arm_r"):
        return
    sd = comp[-1]
    el, wr = _K.j(f"elbow_{sd}"), _K.j(f"wrist_{sd}")
    u, n, w, ln = _K.frame(el, wr)
    base = el + u * 1.5
    for sg in (1, -1):  # front rows 9-25: blades from the elbow sweeping back toward the shoulder
        tip = el - u * 8.0 + n * (11.0 * sg)
        add(_K.loft(bm, base, tip, [(0, 5.0, 2.0, 0, 0, 1.2), (0.6, 3.4, 1.5, 0, 0, 1.2), (1, 0, 0)],
                    segs=4, phase=0.0), f"forearm_{sd}", "S")
