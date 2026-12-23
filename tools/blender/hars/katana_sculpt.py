# Katana sculpt hook, exec'd into build_har.py globals (see the hook at the end of build_har.py).
# MECHLAB.BK turntable (anim 20): samurai HAR with a V crescent crown, shoulder spikes rising out of
# broad pads, a wide inverted-trapezoid chest over a narrow waist, a flared hip skirt and a long straight
# sword blade at EACH wrist (vertical in the mechlab T-pose; the far one is x_katana_blade_l in the json).
# Generic lofts are planar in the sprite plane, so the 3D parts (crown, spikes) are built here.
from sculpt_kit import Kit, install_3d_lofts  # noqa: E402

install_3d_lofts(globals())

SEGS = 8         # faceted armour like the flat-shaded 1994 renders
SUB = 1
SHARP_DEG = 35

_K = Kit(HAR)
SKIP = {"horn_r", "horn_l"}


def sculpt_component(bm, comp, add):
    j = _K.j
    if comp == "head":  # V crown: two crescent horns rising out from the brow (front rows 4-11, +-4 -> +-13)
        top = j("head_top")
        for sg in (-1, 1):
            base = top + Vector((0.5, 4.0 * sg, -5.0))
            tip = top + Vector((-1.0, 15.5 * sg, 4.0))
            add(_K.loft(bm, base, tip, [(0, 8.0, 4.0, 0, 0, 1.3), (0.55, 6.0, 3.0, 1.0, 0, 1.3), (1, 0, 0)],
                        segs=4, phase=0.0), "head", "S")
    if comp in ("arm_l", "arm_r"):  # shoulder spikes: up and out of the pads (front rows 10-16)
        sd = comp[-1]
        sg = 1 if sd == "l" else -1
        sh = j(f"shoulder_{sd}")
        add(_K.loft(bm, sh + Vector((0, 1.0 * sg, 1.0)), sh + Vector((-1.0, 7.0 * sg, 7.0)),
                    [(0, 3.0, 3.0, 0, 0, 1.2), (1, 0, 0)], segs=4, phase=0.0), f"upperarm_{sd}", "S")
