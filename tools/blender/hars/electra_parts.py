"""Electra (FIGHTR4) clean low-poly parts, measured on the MECHLAB turntable (anim 19) like blueprints.

Edit by hand. Units = MECHLAB px, hull frame (x front, y = HAR's left = image right in the front view, z up).
Front view f00 at frame (85, 8), side view f05 at frame (145, 6) (side row s = front row s - 2), turntable axis
column 155.61 (electra_hull.npz).
Electra is sharp and flat-faceted: a cream V crown with a red nose wedge, a blue inverted-triangle chest with
up-swept shoulder fins over separate cream thigh plates, cream upper arms ending
in red forearms, and red spike legs and splayed pointed feet.
Right-side parts are authored (y < 0, image left in the front view) and mirrored to the left.
"""
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sculpt_clean import P, S, T, adder, mirror, _orient  # noqa: E402,F401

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


# Numbers refer to the owner's marked discharge frame (28:10).
# 1–2: the foot is the lower edge of the shin, cut into three points.
# The opposing ridges meet the same perimeter; no toe or ankle caps.
def crystal(name, bone, paint, outline, front, back, both=True):
    n = len(outline)
    faces = [(i, (i + 1) % n, n) for i in range(n)]
    faces += [((i + 1) % n, i, n + 1) for i in range(n)]
    add(name, bone, _orient(outline + [front, back], faces, [paint] * len(faces)), both=both)


# Sweep the rear tine outwards so the extended leg reads as a long fork.
# Keep the clefts and their ridges together on the foot side of the pivot.
def lower_leg(extended):
    # The sole splits along two shared edges, not three separate toe meshes.
    ankle = [(-10 if extended else -6, -6), (-2, -9), (2, -9), (6, -6), (2, -3), (-2, -3)]
    verts = [(x, y, FT(75.1)) for x, y in ankle]
    # Splay the middle point into the front tine in the discharge view.
    toes = [(-13, -10), (3, -4), (7, -6)] if extended else [(-8, -5), (0, -6), (9, -6)]
    verts += [(x, y, Z_SOLE) for x, y in toes]
    faces = []
    for tip, base in [(6, (0, 5, 1)), (7, (1, 5, 4, 2)), (8, (2, 4, 3))]:
        faces.extend((a, b, tip) for a, b in zip(base, base[1:] + base[:1]))
    inner = -4 if extended else -1
    calf = [(-4, -6), (-1, -11), (2, -11), (5, -6), (2, inner), (-1, inner)]
    verts += [(x, y, FT(67)) for x, y in calf]
    verts.append((-1, -6, FT(58)))
    for i in range(6):
        j = (i + 1) % 6
        faces.extend([(i, j, j + 9), (i, j + 9, i + 9), (i + 9, j + 9, 15)])
    return _orient(verts, faces, [P] * len(faces))


add('shin_r', 'shin_r', lower_leg(True))
add('shin_l', 'shin_l', mirror(lower_leg(False)))

# 3–4: each ivory spear projects through the knee and into the torso.
shard('thigh', 'thigh', S, (-.5, -4, FT(34)), (2, -6, FT(71)), 6.7, 6, .51)

# 5: one blue shield, from both swept points down to the hip pivot.
crystal('shield', 'chest', T, [
    (0, -22, FT(11)), (0, -9, FT(16)), (0, 0, FT(12)),
    (0, 9, FT(16)), (0, 22, FT(11)), (0, 15, FT(32)),
    (0, 7, FT(46)), (0, 0, FT(54)), (0, -7, FT(46)), (0, -15, FT(32))],
    (8, 0, FT(29)), (-7, 0, FT(29)), both=False)

# 6–9: continuous silhouettes across the shoulder and wrist pivots.
shard('arm', 'upperarm', S, (X_ARM, -3, Z_SHO), (X_ARM, -40, Z_SHO), 5.8, 4.7, .39)
shard('blade', 'forearm', P, (X_ARM, -28, Z_SHO), (X_ARM, -Y_HAND, Z_SHO), 4.5, 4, .38)

# 10–12: small red triangle nested between two independent ivory fins.
crystal('face', 'head', P, [(2, -7, FT(15)), (2, 0, FT(10)), (2, 7, FT(15))],
        (5, 0, FT(13)), (-3, 0, FT(13)), both=False)
shard('fin', 'head', S, (-2, -12, FT(3)), (0, 2, FT(16)), 4.8, 3.2, .60)

FLAT_PARTS = {name.split('_')[0] for name, _, _ in PARTS}
CARRIER = {}
