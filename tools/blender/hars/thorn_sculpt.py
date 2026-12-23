# Thorn sculpt hook, exec'd into build_har.py globals (see the hook at the end of build_har.py).
# MECHLAB.BK turntable (anim 17): boxy head, a V chest with rib lines, two huge spikes sweeping out
# sideways from the shoulders (front view: tips at +-75 px), arms whose forearms hang straight down with
# claws, thin legs with knee pads and wide three-talon feet. The fight sprite (3/4 view) only shows the
# far spike going up/back; here both are 3D blades swept out and back so both views work.
from sculpt_kit import Kit, install_3d_lofts  # noqa: E402

install_3d_lofts(globals())

_K = Kit(HAR)
SKIP = {"spike"}
SEGS = 10
SHARP_DEG = 40


def sculpt_component(bm, comp, add):
    j = _K.j
    if comp == "torso":
        # Both spikes project onto the sprite's far-spike line (root at the far shoulder, tip at the
        # sprite's top-left corner) and spread laterally to the MECHLAB front-view span (+-75 px).
        # far spike (+depth) on the sprite line; the near one is hidden in the sprite, so it is swept
        # out laterally with little backward rake (better turntable side views).
        add(_K.loft(bm, j("spk_l_a"), j("spk_l_b"),
                    [(0, 8.0, 6.0, 0, 0, 1.3), (0.5, 4.6, 3.4, 0, 0, 1.3), (1, 0, 0)], segs=4, phase=0.0),
            "x_thorn_spike_l", "S")  # own bone: the turntable T-pose swings it out sideways
        add(_K.loft(bm, _K.sp(52.0, 17.0, -12.0), _K.sp(62.0, 10.0, -92.0),
                    [(0, 8.0, 6.0, 0, 0, 1.3), (0.5, 4.6, 3.4, 0, 0, 1.3), (1, 0, 0)], segs=4, phase=0.0),
            "x_thorn_spike", "S")
    if comp in ("leg_l", "leg_r"):  # wide talons: two side toes splayed out from the ankle (front rows 73-81)
        sd = comp[-1]
        an = j(f"ankle_{sd}")
        for sg in (-1, 1):
            add(_K.loft(bm, an + Vector((1.0, 0, -1.0)), an + Vector((5.0, 9.0 * sg, -5.0)),
                        [(0, 2.4, 2.4, 0, 0, 1.3), (1, 0, 0)], segs=4, phase=0.0), f"foot_{sd}", "S")
