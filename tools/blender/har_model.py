"""Data-driven HAR model description shared by the Blender builder and the 2D pose fitter.

Pure stdlib so it runs both inside Blender and in plain python3.

Coordinates: a HAR parameter file (tools/blender/hars/<har>.json) gives joints in
pixels of the idle sprite frame (x right, y down), as measured on the original
OMF:2097 sprite. They are converted to "origin space" with the frame offset
(sprite x/y from the AF file), so the ground-centre of the HAR is (0, 0), then
to metres (1 sprite px = PX m). Blender: X right (facing +X), Z up, Y depth
(-Y = towards the camera, i.e. the near-side limbs, suffix _r).
"""
from __future__ import annotations

import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PX = 0.05

# Common base skeleton: bone -> (head joint, tail joint, parent)
BASE_BONES = {
    "root": ("root", "pelvis", None),
    "pelvis": ("pelvis", "spine", "root"),
    "spine": ("spine", "chest", "pelvis"),
    "chest": ("chest", "neck", "spine"),
    "neck": ("neck", "head", "chest"),
    "head": ("head", "head_top", "neck"),
}
for _s in ("l", "r"):
    BASE_BONES |= {
        f"shoulder_{_s}": ("neck", f"shoulder_{_s}", "chest"),
        f"upperarm_{_s}": (f"shoulder_{_s}", f"elbow_{_s}", f"shoulder_{_s}"),
        f"forearm_{_s}": (f"elbow_{_s}", f"wrist_{_s}", f"upperarm_{_s}"),
        f"hand_{_s}": (f"wrist_{_s}", f"hand_end_{_s}", f"forearm_{_s}"),
        f"thigh_{_s}": (f"hip_{_s}", f"knee_{_s}", "pelvis"),
        f"shin_{_s}": (f"knee_{_s}", f"ankle_{_s}", f"thigh_{_s}"),
        f"foot_{_s}": (f"ankle_{_s}", f"toe_{_s}", f"shin_{_s}"),
    }
# component -> bone whose head is the socket pivot
SOCKETS = {"pelvis": "pelvis", "torso": "spine", "head": "neck", "arm_l": "shoulder_l", "arm_r": "shoulder_r",
           "leg_l": "thigh_l", "leg_r": "thigh_r"}
CHANNELS = {"P": "primary", "S": "secondary", "T": "tertiary", "#": "fixed"}


def load(har: str) -> dict:
    spec = json.loads((ROOT / f"tools/blender/hars/{har}.json").read_text())
    ch = json.loads((ROOT / f"reference/local/hars/{spec['id']}/channels/m{spec['idle'][0]:02d}_f{spec['idle'][1]:02d}.json").read_text())
    spec["idle_map"] = ch
    spec["bones"] = {**BASE_BONES, **{k: tuple(v) for k, v in spec.get("extra_bones", {}).items()}}
    side_depth = spec.get("side_depth", {"l": 6, "r": -6})
    joints = {}
    for name, v in spec["joints"].items():
        x, y = v[0], v[1]
        if len(v) > 2:
            d = v[2]
        else:
            side = name.rsplit("_", 1)[-1] if "_" in name else ""
            d = side_depth.get(side, 0.0)
        joints[name] = (x + ch["x"], d, -(y + ch["y"]))  # origin-space px (X, Y depth, Z up)
    spec["J"] = joints
    return spec


def joint_m(spec: dict, name: str) -> tuple[float, float, float]:
    x, y, z = spec["J"][name]
    return (x * PX, y * PX, z * PX)


def part_bone(spec: dict, part: dict) -> str:
    return part["bone"]


def section_frame(spec: dict, part: dict):
    """2D axis of a lofted part in origin-space px (X, Z): start point, unit dir, normal (CCW), length."""
    a, b = spec["J"][part["a"]], spec["J"][part["b"]]
    ax, az, bx, bz = a[0], a[2], b[0], b[2]
    dx, dz = bx - ax, bz - az
    ln = math.hypot(dx, dz)
    if ln < 1e-6:
        dx, dz, ln = 0.0, 1.0, 1.0
    else:
        dx, dz = dx / ln, dz / ln
    return (ax, az), (dx, dz), (-dz, dx), ln


def part_depth(spec: dict, part: dict) -> float:
    a, b = spec["J"][part["a"]], spec["J"][part.get("b", part["a"])]
    return (a[1] + b[1]) / 2 + part.get("dy", 0.0)


def outline2d(spec: dict, part: dict) -> list[list[tuple[float, float]]]:
    """Convex polygons (origin-space px X,Z) covering the part's projection, rest pose."""
    shape = part.get("shape", "loft")
    if shape in ("hinge", "ball"):
        c = spec["J"][part["a"]]
        ox, oz = part.get("off", [0, 0])
        r = part["r"]
        return [[(c[0] + ox + r * math.cos(i * math.pi / 6), c[2] + oz + r * math.sin(i * math.pi / 6)) for i in range(12)]]
    (ax, az), (dx, dz), (nx, nz), ln = section_frame(spec, part)
    pts = []
    for s in part["sections"]:
        t, w = s[0], s[1]
        o = s[3] if len(s) > 3 else 0.0
        cx, cz = ax + dx * t * ln + nx * o, az + dz * t * ln + nz * o
        pts.append(((cx + nx * w / 2, cz + nz * w / 2), (cx - nx * w / 2, cz - nz * w / 2)))
    return [[pts[i][0], pts[i + 1][0], pts[i + 1][1], pts[i][1]] for i in range(len(pts) - 1)]


# ---------------------------------------------------------------- 2D forward kinematics
def bone_order(spec: dict) -> list[str]:
    order, seen = [], set()
    bones = spec["bones"]
    while len(order) < len(bones):
        for n, (_, _, p) in bones.items():
            if n not in seen and (p is None or p in seen):
                order.append(n)
                seen.add(n)
    return order


def bone_world(spec: dict, angles: dict, offset=(0.0, 0.0)):
    """Per bone: (pivot rest X,Z, cumulative angle, translation) so a rest point p of the bone maps to
    R(cum) (p - pivot_rest) + pivot_posed."""
    out = {}
    for n in bone_order(spec):
        h, _, p = spec["bones"][n]
        hx, _, hz = spec["J"][h]
        if p is None:
            out[n] = (hx, hz, angles.get(n, 0.0), hx + offset[0], hz + offset[1])
            continue
        px_, pz_, pa, ppx, ppz = out[p]
        c, s = math.cos(pa), math.sin(pa)
        rx, rz = hx - px_, hz - pz_
        out[n] = (hx, hz, pa + angles.get(n, 0.0), ppx + c * rx - s * rz, ppz + s * rx + c * rz)
    return out


def posed_polys(spec: dict, angles: dict, offset=(0.0, 0.0)):
    bw = bone_world(spec, angles, offset)
    res = []
    for part in spec["parts"]:
        hx, hz, a, tx, tz = bw[part["bone"]]
        c, s = math.cos(a), math.sin(a)
        for poly in outline2d(spec, part):
            res.append([(tx + c * (x - hx) - s * (z - hz), tz + s * (x - hx) + c * (z - hz)) for x, z in poly])
    return res


def raster(polys, x0: int, z0: int, w: int, h: int) -> list[bytearray]:
    """Mask rows (frame pixels, y down) for polygons in origin-space px. Frame pixel (px,py) centre is
    origin-space (x0 + px + .5, -(z0 + py + .5))."""
    rows = [bytearray(w) for _ in range(h)]
    for poly in polys:
        xs = [p[0] for p in poly]
        zs = [p[1] for p in poly]
        pyx0 = max(0, int(math.floor(-max(zs) - z0)))
        pyx1 = min(h - 1, int(math.ceil(-min(zs) - z0)))
        n = len(poly)
        for py in range(pyx0, pyx1 + 1):
            zc = -(z0 + py + 0.5)
            cuts = []
            for i in range(n):
                (xa, za), (xb, zb) = poly[i], poly[(i + 1) % n]
                if (za <= zc < zb) or (zb <= zc < za):
                    cuts.append(xa + (zc - za) * (xb - xa) / (zb - za))
            if len(cuts) < 2:
                continue
            lo, hi = min(cuts), max(cuts)
            pa = max(0, int(math.ceil(lo - x0 - 0.5)))
            pb = min(w - 1, int(math.floor(hi - x0 - 0.5)))
            r = rows[py]
            for px in range(pa, pb + 1):
                r[px] = 1
    return rows


def sprite_mask(ch: dict) -> list[bytearray]:
    return [bytearray(c != "." for c in r) for r in ch["rows"]]


def iou(a, b) -> float:
    inter = union = 0
    for ra, rb in zip(a, b):
        for x, y in zip(ra, rb):
            inter += x & y
            union += x | y
    return inter / union if union else 0.0


def load_channels(spec: dict, move: int, frame: int) -> dict:
    return json.loads((ROOT / f"reference/local/hars/{spec['id']}/channels/m{move:02d}_f{frame:02d}.json").read_text())


def frame_iou(spec, ch, angles, offset=(0.0, 0.0), target=None):
    target = target or sprite_mask(ch)
    return iou(raster(posed_polys(spec, angles, offset), ch["x"], ch["y"], ch["w"], ch["h"]), target)


FIT_BONES = ["pelvis", "spine", "chest", "neck", "upperarm_r", "forearm_r", "hand_r", "upperarm_l", "forearm_l",
             "hand_l", "thigh_r", "shin_r", "foot_r", "thigh_l", "shin_l", "foot_l"]


def fit_pose(spec: dict, ch: dict, rounds: int = 3) -> tuple[dict, tuple, float]:
    """Coordinate descent on bone angles (screen plane) + root offset to maximise silhouette IoU."""
    target = sprite_mask(ch)
    ang = {b: 0.0 for b in FIT_BONES if b in spec["bones"]}
    off = [0.0, 0.0]
    best = frame_iou(spec, ch, ang, off, target)

    def trial(b, v):
        nonlocal best
        old = ang[b]
        ang[b] = v
        sc = frame_iou(spec, ch, ang, off, target)
        if sc > best + 1e-6:
            best = sc
            return True
        ang[b] = old
        return False

    # coarse global search over each limb chain as a pair (big poses: kicks, punches)
    for _ in range(2):
        for b1, b2 in (("thigh_r", "shin_r"), ("thigh_l", "shin_l"), ("upperarm_r", "forearm_r"),
                       ("upperarm_l", "forearm_l")):
            if b1 in ang and b2 in ang:
                base1, base2 = ang[b1], ang[b2]
                for k1 in range(-6, 7):
                    for k2 in range(-4, 5):
                        o1, o2 = ang[b1], ang[b2]
                        ang[b1], ang[b2] = base1 + math.radians(30 * k1), base2 + math.radians(30 * k2)
                        sc = frame_iou(spec, ch, ang, off, target)
                        if sc > best + 1e-6:
                            best = sc
                        else:
                            ang[b1], ang[b2] = o1, o2
    for step in [20, 10, 5, 2.5, 1.25][: rounds + 2]:
        for _ in range(2):
            for i in range(2):
                for sgn in (1, -1):
                    off[i] += sgn * step / 4
                    sc = frame_iou(spec, ch, ang, off, target)
                    if sc > best + 1e-6:
                        best = sc
                    else:
                        off[i] -= sgn * step / 4
            for b in ang:
                for sgn in (1, -1):
                    while trial(b, ang[b] + sgn * math.radians(step)):
                        pass
    return ang, tuple(off), best
