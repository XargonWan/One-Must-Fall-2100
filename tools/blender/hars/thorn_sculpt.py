# Thorn sculpt hook, exec'd into build_har.py globals (see the hook at the end of build_har.py).
# MECHLAB.BK turntable (anim 17): boxy head, a V chest with rib lines, two huge spikes sweeping out
# sideways from the shoulders (front view: tips at +-75 px), arms whose forearms hang straight down with
# claws, thin legs with knee pads and wide three-talon feet. The fight sprite (3/4 view) only shows the
# far spike going up/back; here both are 3D blades swept out and back so both views work.
from sculpt_kit import Kit  # noqa: E402

_K = Kit(HAR)
SKIP = {"spike"}
SEGS = 10
SHARP_DEG = 40


def sculpt_component(bm, comp, add):
    j = _K.j
    if comp == "torso":
        base = j("spike_a")
        base = Vector((j("chest").x + 2.0, 0.0, base.z - 2.0))
        for sg in (-1, 1):
            root = base + Vector((0, 14.0 * sg, 0))
            tip = base + Vector((-24.0, 60.0 * sg, 2.0))
            add(_K.loft(bm, root, tip, [(0, 6.0, 4.0, 0, 0, 1.3), (0.5, 3.6, 2.4, 0, 0, 1.3), (1, 0, 0)],
                        segs=4, phase=0.0), "x_thorn_spike", "S")
    if comp in ("leg_l", "leg_r"):  # wide talons: two side toes splayed out from the ankle (front rows 73-81)
        sd = comp[-1]
        an = j(f"ankle_{sd}")
        for sg in (-1, 1):
            add(_K.loft(bm, an + Vector((1.0, 0, -1.0)), an + Vector((5.0, 9.0 * sg, -5.0)),
                        [(0, 2.4, 2.4, 0, 0, 1.3), (1, 0, 0)], segs=4, phase=0.0), f"foot_{sd}", "S")
