"""Hand-authored faceted armour pieces for HAR builder modules (pure stdlib).

A HAR module (tools/blender/hars/<har>.py) defines PIECES: a list of dicts made with the helpers
below. Coordinates are pixels of the HAR's idle sprite frame (x right, y down) as read on the
zoomed original sprite, plus a depth d in px (negative = towards the camera, i.e. the near side,
matching the `_r` limbs). The builder converts them to metres and binds each piece rigidly to
its bone, so the pose library fitted on the same skeleton stays valid.

Every piece is a stack of rings (closed polygons, same vertex count) capped at both ends, so
armour is planar and faceted: `slab` = outline extruded in depth with bevelled edges (the
1994 pre-rendered look), `loft` = arbitrary rings (wedges, tapered helmets), `pin` = n-gon
cylinder along depth (joints, hinges).
"""
from __future__ import annotations

import math


def _area(poly):
    return sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1]
               for i in range(len(poly))) / 2


def inset(poly, b: float):
    """Offset a convex polygon inward by b px (mitre joins, clamped)."""
    if b <= 0:
        return [tuple(p) for p in poly]
    n = len(poly)
    sgn = 1 if _area(poly) > 0 else -1
    out = []
    for i in range(n):
        p0, p1, p2 = poly[i - 1], poly[i], poly[(i + 1) % n]
        e1 = (p1[0] - p0[0], p1[1] - p0[1])
        e2 = (p2[0] - p1[0], p2[1] - p1[1])
        l1, l2 = math.hypot(*e1) or 1, math.hypot(*e2) or 1
        # inward normals (left of edge for CCW in a y-up frame; sign handles orientation)
        n1 = (-e1[1] / l1 * sgn, e1[0] / l1 * sgn)
        n2 = (-e2[1] / l2 * sgn, e2[0] / l2 * sgn)
        bx, by = n1[0] + n2[0], n1[1] + n2[1]
        bl = math.hypot(bx, by) or 1
        bx, by = bx / bl, by / bl
        cos_half = max(0.35, bx * n1[0] + by * n1[1])
        k = b / cos_half
        out.append((p1[0] + bx * k, p1[1] + by * k))
    return out


def scale(poly, s: float, about=None):
    cx, cy = about or (sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly))
    return [(cx + (p[0] - cx) * s, cy + (p[1] - cy) * s) for p in poly]


def shift(poly, dx: float, dy: float):
    return [(p[0] + dx, p[1] + dy) for p in poly]


def piece(name, comp, bone, paint, rings, flat=True):
    return {"name": name, "component": comp, "bone": bone, "paint": paint, "rings": rings, "flat": flat}


def loft(name, comp, bone, paint, rings2d):
    """rings2d: [(polygon, d), ...] from near to far."""
    return piece(name, comp, bone, paint, [[(x, y, d) for x, y in poly] for poly, d in rings2d])


def slab(name, comp, bone, paint, outline, d0, d1, bevel=1.0, back=None, front=None, front_bevel=None):
    """Outline extruded from depth d0 (near) to d1 (far) with bevelled front/back edges.

    front/back: optional replacement outlines (same vertex count) for a tapered/wedged plate."""
    fb = bevel if front_bevel is None else front_bevel
    f = front or outline
    bk = back or outline
    rings = []
    if fb > 0:
        rings.append((inset(f, fb), d0))
    rings.append((f, d0 + fb))
    rings.append((bk, d1 - bevel))
    if bevel > 0:
        rings.append((inset(bk, bevel), d1))
    return loft(name, comp, bone, paint, rings)


def pin(name, comp, bone, paint, cx, cy, r, d0, d1, n=8, bevel=0.5):
    poly = [(cx + r * math.cos(2 * math.pi * (i + 0.5) / n), cy + r * math.sin(2 * math.pi * (i + 0.5) / n))
            for i in range(n)]
    return slab(name, comp, bone, paint, poly, d0, d1, bevel)


def mirror_depth(p, name=None):
    """Copy of a piece with depth negated (left/right counterpart sharing one outline)."""
    q = dict(p)
    q["rings"] = [[(x, y, -d) for x, y, d in r] for r in reversed(p["rings"])]
    if name:
        q["name"] = name
    return q
