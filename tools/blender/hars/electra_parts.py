"""Electra (FIGHTR4) clean low-poly parts, measured on the MECHLAB turntable (anim 19) like blueprints.

Edit by hand. Units = MECHLAB px, hull frame (x front, y = HAR's left = image right in the front view, z up).
Front view f00 at frame (85, 8), side view f05 at frame (145, 6) (side row s = front row s - 2), turntable axis
column 155.61 (electra_hull.npz).
Electra is sharp and flat-faceted: a cream V crown with a red nose wedge, a blue inverted-triangle chest with
up-swept shoulder fins over separate cream thigh plates, overlapping cream arm crystals ending
in red lightning-bolt forearms, and red spike legs with outer fins and splayed pointed feet.
Right-side parts are authored (y < 0, image left in the front view) and mirrored to the left.
"""
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sculpt_clean import F, P, S, T, adder, _orient  # noqa: E402,F401

AX = 155.61
COS = math.cos(math.radians(15))


def YL(c):
    return c + 85 - AX


def YR(c):
    return c + 86 - AX


def FT(r):
    return (60 - (8 + r)) / COS


def FB(r):
    return FT(r + 1)


def FR(r):
    return FT(r + 0.5)


def XF(c):
    return AX - (145 + c)


def XB(c):
    return AX - (145 + c + 1)


Z_TOP = FT(0)
Z_CHIN = FR(13.0)
Z_NECK = FR(15.0)
Z_SHO = FR(20.5)
Z_WAIST = FR(40.0)
Z_HIPJ = FR(52.0)
Z_LHIP = FR(47.5)  # leg hip joint inside the V (sprite leg starts at row ~47); pelvis/spine pivot stays at Z_HIPJ
Z_KNEE = FR(62.5)
Z_ANKLE = FR(74.5)
Z_SOLE = FB(79)
X_ARM = 2.5
Y_SHO = 20.0  # outside the chest edge (|y| ~15.5), at the fin tip (sprite shoulder blob cols 40-49)
Y_ELB = 32.0
Y_WRI = 42.0
Y_HAND = 70.0
Y_LEG = 5.5

BONES = {
    "pelvis": ((0, 0, FR(56.0)), (0, 0, Z_HIPJ)),
    "spine": ((0, 0, Z_HIPJ), (0, 0, Z_WAIST)),
    "chest": ((0, 0, Z_WAIST), (0, 0, Z_NECK)),
    "neck": ((0, 0, Z_NECK), (0, 0, Z_CHIN)),
    "head": ((0, 0, Z_CHIN), (0, 0, Z_TOP)),
}
for _s, _g in (("r", -1), ("l", 1)):
    BONES.update({
        f"shoulder_{_s}": ((X_ARM, _g * 6.0, Z_SHO + 1.0), (X_ARM, _g * Y_SHO, Z_SHO)),
        f"upperarm_{_s}": ((X_ARM, _g * Y_SHO, Z_SHO), (X_ARM, _g * Y_ELB, Z_SHO)),
        f"forearm_{_s}": ((X_ARM, _g * Y_ELB, Z_SHO), (X_ARM, _g * Y_WRI, Z_SHO)),
        f"hand_{_s}": ((X_ARM, _g * Y_WRI, Z_SHO), (X_ARM, _g * Y_HAND, Z_SHO)),
        f"thigh_{_s}": ((0, _g * Y_LEG, Z_LHIP), (0, _g * Y_LEG, Z_KNEE)),
        f"shin_{_s}": ((0, _g * Y_LEG, Z_KNEE), (0, _g * Y_LEG, Z_ANKLE)),
        f"foot_{_s}": ((0, _g * Y_LEG, Z_ANKLE), (4.0, _g * Y_LEG, Z_SOLE + 1.0)),
    })

PARTS = []
add = adder(PARTS)


def shard(name, bone, paint, start, end, width, depth, peak=.45, both=True, normal=(1, 0, 0)):
    """Kite with staggered corners and a biased keel on each side. Tips extend past pivots."""
    a = np.array(start, float)
    axis = np.subtract(end, a)
    across = np.cross(normal, axis)
    across /= np.linalg.norm(across)
    front = np.cross(axis, across) / np.linalg.norm(axis)
    centre = a + peak * axis
    verts = [a, centre + width * across, end,
             centre - .86 * width * across + .12 * axis,
             centre + depth * front + .15 * width * across + .04 * axis,
             centre - .85 * depth * front - .09 * width * across + .08 * axis]
    faces = [(i, (i + 1) % 4, 4) for i in range(4)] + [((i + 1) % 4, i, 5) for i in range(4)]
    add(name, bone, _orient(verts, faces, [paint] * len(faces)), both=both)


# Forked crown and short projecting beak, with the occipital diamond behind it.
shard('crown', 'head', S, (-2, -12, Z_TOP), (0, 2, FT(16)), 5, 3.2, .53)
shard('face', 'head', P, (1, 0, FT(8)), (2, 0, FT(15)), 7, 4, .58, False)
shard('nape', 'head', P, (-2, 0, FT(8)), (-2, 0, FT(18)), 7, 2.5, .47, False)

# Three overlapping blue leaves. The outer pair sweep up past the shoulder roots;
# their lower edges cross the keel, not a second contrasting breastplate.
shard('keel', 'chest', T, (0, 0, FT(12)), (-1, 0, FT(47)), 10, 5, .25, False)
shard('mantle', 'chest', T, (-1, -22, FT(11)), (-1, 0, FT(42)), 8, 4.7, .36)
shard('flank', 'chest', S, (-2, -17, FT(17)), (-2, 0, FT(50)), 6, 3.6, .35)
shard('waist', 'spine', S, (-2, 0, FT(30)), (0, 0, FT(54)), 6, 4, .55, False)
shard('hip', 'pelvis', S, (-1, 0, FT(40)), (0, 0, FT(55)), 10, 4, .42, False)
# The discharge stance carries the thigh forward and out from its rest pivot.
shard('haunch', 'pelvis', S, (0, 0, FT(43)), (3, -11, FT(54)), 4, 4, .53)
shard('inset', 'chest', F, (4.4, 0, FT(19)), (4.4, 0, FT(22)), 1, .6, both=False)

# Alternating rake along the arm and the two lobes of the lightning blade.
def arm(name, bone, paint, root, tip, width, depth, peak):
    def point(pair):
        return X_ARM, -pair[0], Z_SHO + pair[1]
    shard(name, bone, paint, point(root), point(tip), width, depth, peak)


arm('shoulder', 'shoulder', S, (-1, 1), (26, -1), 5, 3.8, .58)
arm('bicep', 'upperarm', S, (15, -1), (37, 1), 4, 3, .40)
arm('fore', 'forearm', S, (28, 1), (46, -1), 3.2, 2.5, .36)
arm('bolt', 'hand', P, (38, -.4), (58, .6), 4, 3, .45)
arm('tip', 'hand', P, (50, 1.4), (Y_HAND, -1), 3.1, 2.4, .42)

# The cream leaves belong to individual thighs. Each red core overlaps the
# following shard on the actual hip/knee/ankle axis, even as the legs split.
shard('plate', 'thigh', S, (3, -6, FT(41)), (4, -4, FT(63)), 5.7, 4.6, .37)
shard('thigh', 'thigh', P, (0, -6, FT(42)), (0, -5, FT(69)), 6.2, 5.5, .53)
shard('spur', 'thigh', P, (0, -12, FT(45)), (1, -6, FT(64)), 3.3, 3, .43)
shard('shin', 'shin', P, (0, -6, FT(56)), (0, -5, FT(79)), 5.2, 5.5, .35)
for i, (x, y) in enumerate(((8.6, -4.5), (-6.4, -4.5), (1.2, -6))):
    shard(f'toe{i}', 'foot', P, (0, -Y_LEG, FT(71)), (x, y, FB(79.5)), 2.3, 2, .40, normal=(0, 1, 0))

FLAT_PARTS = {name.split('_')[0] for name, _, _ in PARTS}
CARRIER = {}
