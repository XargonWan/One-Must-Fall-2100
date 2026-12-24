"""Flail (FIGHTR7) clean low-poly parts, measured on the MECHLAB turntable (anim 22) like blueprints.

Edit by hand. Units = MECHLAB px, hull frame (x front, y = HAR's left = image right in the front view, z up).
Front view f00 at frame (96, 10), side view f05 at frame (131, 4) (side row s = front row s + 6 - 0 -> front row =
side row - 6), turntable axis column 153.64 (flail_hull.npz).
Flail: a wide flat dome body (head and torso in one, cream visor arc, red centre emblem) carrying two red posts
with blue ball tops, bent arms (upper arm out, forearm down) ending in cream cuffs, a red hip column, thin leg
struts and two spiked wheels on a blue axle. The chains/maces of the fight sprites are not in the MECHLAB pose
and are not modelled.
Right-side parts are authored (y < 0, image left in the front view) and mirrored to the left.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sculpt_clean import P, S, T, adder, apply_tune, box, group_of, joint, load_tune, loft, prism, rect  # noqa: E402,F401

AX = 153.64
COS = math.cos(math.radians(15))


def YL(c):
    return c + 96 - AX


def YR(c):
    return c + 97 - AX


def FT(r):
    return (60 - (10 + r)) / COS


def FB(r):
    return FT(r + 1)


def FR(r):
    return FT(r + 0.5)


def XF(c):
    return AX - (131 + c)


def XB(c):
    return AX - (131 + c + 1)


Z_TOP = FT(23)
Z_CHIN = FR(30.0)
Z_NECK = FR(33.0)
Z_SHO = FR(38.0)
Z_WAIST = FR(42.0)
Z_HIPJ = FR(46.0)
Z_KNEE = FR(54.0)
Z_ANKLE = FR(63.5)
Z_SOLE = FB(75)
Y_SHO = 38.0
Y_ELB = 52.0
Z_WRI = FR(48.0)
Z_HAND = FR(56.0)
Y_HIP = 26.0
Y_WHEEL = 19.5

BONES = {
    "pelvis": ((0, 0, FR(50.0)), (0, 0, Z_HIPJ)),
    "spine": ((0, 0, Z_HIPJ), (0, 0, Z_WAIST)),
    "chest": ((0, 0, Z_WAIST), (0, 0, Z_NECK)),
    "neck": ((0, 0, Z_NECK), (0, 0, Z_CHIN)),
    "head": ((0, 0, Z_CHIN), (0, 0, Z_TOP)),
}
for _s, _g in (("r", -1), ("l", 1)):
    BONES.update({
        f"shoulder_{_s}": ((0, _g * 20.0, Z_SHO + 1.0), (0, _g * Y_SHO, Z_SHO)),
        f"upperarm_{_s}": ((0, _g * Y_SHO, Z_SHO), (0, _g * Y_ELB, Z_SHO)),
        f"forearm_{_s}": ((0, _g * Y_ELB, Z_SHO), (0, _g * Y_ELB, Z_WRI)),
        f"hand_{_s}": ((0, _g * Y_ELB, Z_WRI), (0, _g * Y_ELB, Z_HAND)),
        f"thigh_{_s}": ((0, _g * Y_HIP, Z_HIPJ), (0, _g * Y_HIP, Z_KNEE)),
        f"shin_{_s}": ((0, _g * Y_HIP, Z_KNEE), (0, _g * Y_WHEEL, Z_ANKLE)),
        f"foot_{_s}": ((0, _g * Y_WHEEL, Z_ANKLE), (6.0, _g * Y_WHEEL, Z_ANKLE)),
    })

PARTS = []
add = adder(PARTS)

# ---------------------------------------------------------------- dome body (head + chest): rows 23-42
# front: row 23 cols 50-64, row 25 46-69, row 27 44-71, rows 28-34 cols 18-95, rows 35-41 cols 20-94;
# side (front row = side row - 6 + 10 - 4): body cols 10-33 (x 12.6..-10.4)
add("dome", "head", loft("z", [
    (FB(30), rect(XF(10), XB(32), YL(30), YR(85), 3.0)),
    (FT(28), rect(XF(11), XB(31), YL(38), YR(77), 4.0)),
    (FT(25.5), rect(XF(13), XB(29), YL(45), YR(70), 4.0)),
    (FT(23.5), rect(XF(16), XB(27), YL(50), YR(64), 3.0)),
], T))
add("body", "chest", loft("z", [
    (FB(42), rect(XF(12), XB(31), YL(22), YR(92), 3.0)),
    (FT(35), rect(XF(10), XB(32), YL(18), YR(96), 3.0)),
    (FT(30.5), rect(XF(10), XB(32), YL(18), YR(96), 3.0)),
], T))
add("visor", "head", prism("x", XF(11) - 0.6, XF(10) + 0.5, [(YL(46), FT(31)), (YL(53), FT(30)), (YR(62), FT(30)),
                                                              (YR(70), FT(31)), (YR(70), FB(31.5)), (YL(46), FB(31.5))],
                           S))
add("emblem", "chest", prism("x", XF(11) - 0.6, XF(10) + 0.6, [(YL(56), FT(33)), (YR(59), FT(33)), (YR(58), FB(40)),
                                                                (YL(57), FB(40))], P))
# posts (P) cols 26-30 rows 6-27, blue ball tops rows 0-5 cols 24-31; side cols 20-26
add("post", "chest", loft("z", [
    (FB(30), rect(XF(21), XB(24), YL(26), YR(30), 0.8)),
    (FT(6), rect(XF(21), XB(24), YL(26), YR(30), 0.8)),
], P), both=True)
add("post_ball", "chest", loft("z", [
    (FB(5.5), rect(XF(21), XB(24), YL(26), YR(30), 1.0)),
    (FT(3.5), rect(XF(20), XB(25), YL(24), YR(32), 2.0)),
    (FT(0), rect(XF(21), XB(24), YL(26), YR(29), 1.2)),
], T), both=True)

# ---------------------------------------------------------------- arms (right authored, mirrored)
# upper arm T rows 35-41 from the body (col 18) out to col 2, red underside rows 39-41 cols 7-23
add("upperarm", "upperarm", loft("y", [
    (YR(20), rect(FB(41), FT(35), -3.5, 3.5, 1.0)),
    (YL(3), rect(FB(41), FT(35.5), -3.0, 3.0, 1.0)),
], P), both=True)  # owner close-up: the arms are red in the sprite
add("arm_p", "upperarm", box((-3.8, YL(7), FB(41.3)), (3.8, YR(23), FT(39)), P), both=True)
add("elbow", "forearm", joint((0, -Y_ELB, Z_SHO), 3.0, "y", S, hl=2.5), both=True)
# forearm down rows 41-49 cols 2-8 (red P cols 6-8)
add("forearm", "forearm", loft("z", [
    (FB(49), rect(-2.8, 2.8, YL(2), YR(8), 0.8)),
    (FT(41), rect(-3.0, 3.0, YL(2), YR(8), 0.8)),
], T), both=True)
add("fore_p", "forearm", prism("x", 2.6, 3.3, [(YL(6), FT(41)), (YR(8), FT(41)), (YR(8), FB(49)), (YL(6), FB(49))], P),
    both=True)
# cuff S rows 48-58 cols 0-13 (blue bands rows 53-55)
add("cuff", "hand", loft("z", [
    (FB(58), rect(-4.0, 4.0, YL(1), YR(12), 1.0)),
    (FT(50), rect(-4.5, 4.5, YL(0), YR(13), 1.0)),
    (FT(48), rect(-3.5, 3.5, YL(1), YR(11), 1.0)),
], S), both=True)
add("cuff_band", "hand", loft("z", [
    (FB(55), rect(-4.6, 4.6, YL(1) - 0.2, YR(12) + 0.2, 1.0)),
    (FT(53), rect(-4.7, 4.7, YL(0) - 0.2, YR(13) + 0.2, 1.0)),
], T), both=True)

# ---------------------------------------------------------------- hip column (P) rows 42-62 and axle (T)
add("hip", "pelvis", loft("z", [
    (FB(62), rect(XF(17), XB(25), YL(53), YR(62), 1.2)),
    (FT(51), rect(XF(16), XB(26), YL(53), YR(62), 1.2)),
    (FB(50), rect(XF(14), XB(28), YL(46), YR(70), 2.0)),
    (FT(42), rect(XF(13), XB(29), YL(47), YR(68), 2.0)),
], P))
add("axle", "pelvis", loft("y", [(YL(42), rect(FB(67), FT(63), XF(19), XB(23), 0.6)),
                                  (YR(73), rect(FB(67), FT(63), XF(19), XB(23), 0.6))], T))
# leg struts T: rows 42-51 cols 29-33 from the body rim down to the wheel hub
add("strut", "thigh", loft("z", [
    (FB(51), rect(XF(19), XB(23), YL(30), YR(33), 0.6)),
    (FT(42), rect(XF(19), XB(23), YL(29), YR(32), 0.6)),
], T), both=True)
# spiked wheels: rows 55-75 cols 29-48 (centre col 38.5 row 63, ~20 wide in the front view), side ~30 incl. spikes; blue rim, red spikes
_wc = (XB(21.5), YL(38.5) + 0.5, FR(63.0))
add("wheel", "shin", joint(_wc, 10.0, "y", T, sides=8, hl=9.8), both=True)
add("hub", "shin", joint(_wc, 4.5, "y", P, sides=6, hl=10.4), both=True)
for _k in range(8):  # spikes radiating in the x-z plane
    a = 2 * math.pi * (_k + 0.5) / 8
    ca, sa = math.cos(a), math.sin(a)
    tip = (_wc[0] + 14.0 * ca, _wc[2] + 14.0 * sa)
    b0 = (_wc[0] + 9.0 * math.cos(a - 0.22), _wc[2] + 9.0 * math.sin(a - 0.22))
    b1 = (_wc[0] + 9.0 * math.cos(a + 0.22), _wc[2] + 9.0 * math.sin(a + 0.22))
    add(f"spike{_k}", "shin", prism("y", _wc[1] - 9.5, _wc[1] + 9.5, [(b0[1], b0[0]), (b1[1], b1[0]), (tip[1], tip[0])],
                                    P), both=True)

# HD detail: the gold hip column is ribbed (dark T grooves between the gold drums)
for _k, _r in enumerate((54.0, 57.0, 60.0)):
    add(f"hip_rib{_k}", "pelvis", loft("z", [(FB(_r + 0.5), rect(XF(16.6), XB(25.4), YL(52.6), YR(62.4), 1.2)),
                                             (FT(_r - 0.5), rect(XF(16.6), XB(25.4), YL(52.6), YR(62.4), 1.2))], T))
# HD detail: chains hang from the body rim down to the top of each wheel (front view col ~34, rows 42-54);
# alternate links (one flat across y, one flat across x) bound to the leg strut so they follow the wheel
for _k, _z in enumerate([FT(42.5) - 2.2 * _i for _i in range(6)]):
    _cy = YL(34.5)
    if _k % 2 == 0:
        _lk = box((_wc[0] - 1.1, _cy - 0.45, _z - 2.0), (_wc[0] + 1.1, _cy + 0.45, _z), T, chamfer=0.3)
    else:
        _lk = box((_wc[0] - 0.45, _cy - 1.1, _z - 2.0), (_wc[0] + 0.45, _cy + 1.1, _z), T, chamfer=0.3)
    add(f"chain{_k}", "thigh", _lk, both=True)

# ---------------------------------------------------------------- blueprint fit (per part group, parts_fit.py)
CARRIER = {"visor": "dome", "emblem": "body", "arm_p": "upperarm", "fore_p": "forearm", "cuff_band": "cuff",
           "hub": "wheel", **{f"spike{k}": "wheel" for k in range(8)}, **{f"hip_rib{k}": "hip" for k in range(3)},
           **{f"chain{k}": "strut" for k in range(6)}}
PARTS = apply_tune(PARTS, load_tune("flail"), CARRIER)
