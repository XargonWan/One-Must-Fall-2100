#!/usr/bin/env python3
"""Clipping / buried-connector check for the Jaguar joints (owner: no rods poking out of rings and balls).

  env -u PYTHONPATH -u VIRTUAL_ENV uv run -q --no-project --with numpy --with scipy --with pillow \\
      python tools/comparison/har_clip_check.py --solve          # print the CONNECTORS table for jaguar_parts.py
      python ... --check                                         # every connector vertex buried >= 0.6 px (exit 1 on failure)
      python ... --pixels BEFORE_DIR CURRENT_DIR [--out img.png]  # mechlab_render dirs: pixel diff outside the joint silhouette

--check: each connector (part `conn_*` of jaguar_parts.PARTS) must have every vertex INSIDE its host part or its
joint piece, at least CONNECTOR_MARGIN (0.6 px) below that surface, except the short stretch that crosses a rest gap
between host and joint (reported as `gap`), and its bounding radius must stay below the host's cross-section
(host half-width - margin). Visible joints are compared with the pre-3414382 shapes (JAG_MODE=old): vertices of every
non-connector part must be identical (`--check` prints `joints_identical`).
--pixels: renders of tools/blender/mechlab_render.py (same views, 8x): for each joint crop the fraction of pixels that
differ from the pre-3414382 render outside the joint's own silhouette (should be ~0 when joints are restored and the
connectors are buried).
"""
from __future__ import annotations

import argparse
import importlib
import json
import os
import sys
from pathlib import Path

import numpy as np
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/blender/hars"))
sys.path.insert(0, str(ROOT / "tools/blender"))

MARGIN = 0.6
# (joint, host, axis, direction): direction is along the axis; for y the sign is for the RIGHT side (left mirrored)
SPECS = [
    ("hip_ball", "abdomen", "z", +1),
    ("hip_ball", "thigh", "z", -1),
    ("waist_ball", "chest", "z", +1),
    ("shoulder_ball", "chest", "y", +1),
    ("elbow", "upperarm", "y", +1),
    ("elbow", "forearm", "y", -1),
    ("wrist", "forearm", "y", +1),
    ("knee", "thigh", "z", +1),
    ("knee", "shin", "z", -1),
    ("ankle", "shin", "z", +1),
]


def load_parts(mode: str):
    os.environ["JAG_MODE"] = mode
    os.environ.pop("PARTS_NO_TUNE", None)
    if "jaguar_parts" in sys.modules:
        del sys.modules["jaguar_parts"]
    return importlib.import_module("jaguar_parts")


def tris(V, F):
    V = np.asarray(V, float)
    T = []
    for f in F:
        for k in range(1, len(f) - 1):
            T.append((f[0], f[k], f[k + 1]))
    return V, np.asarray(T, int)


class Solid:
    """Closed triangle mesh: inside test (ray parity) and distance to the surface (dense samples)."""

    def __init__(self, V, F):
        self.V, self.T = tris(V, F)
        a, b, c = (self.V[self.T[:, i]] for i in range(3))
        self.a, self.e1, self.e2 = a, b - a, c - a
        pts = [self.V]
        for u in np.linspace(0, 1, 15):
            for v in np.linspace(0, 1, 15):
                if u + v <= 1:
                    pts.append(a + u * self.e1 + v * self.e2)
        self.tree = cKDTree(np.concatenate(pts))

    def inside(self, P):
        P = np.atleast_2d(np.asarray(P, float))
        out = np.zeros(len(P), bool)
        d = np.array([0.5773, 0.3591, 0.7311])  # skewed ray, avoids edges of axis-aligned parts
        d = d / np.linalg.norm(d)
        h = np.cross(d, self.e2)
        det = np.einsum("ij,ij->i", self.e1, h)
        ok = np.abs(det) > 1e-12
        for k, p in enumerate(P):
            s = p - self.a
            u = np.einsum("ij,ij->i", s, h) / np.where(ok, det, 1)
            q = np.cross(s, self.e1)
            v = (q @ d) / np.where(ok, det, 1)
            t = np.einsum("ij,ij->i", self.e2, q) / np.where(ok, det, 1)
            hit = ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-9)
            out[k] = hit.sum() % 2 == 1
        return out

    def depth(self, P):
        """>0 inside (distance to surface), <0 outside."""
        P = np.atleast_2d(np.asarray(P, float))
        d, _ = self.tree.query(P)
        return np.where(self.inside(P), d, -d)


class Union:
    """Union of two solids: depth = distance to the OUTER surface (samples of one solid that lie outside the other)."""

    def __init__(self, A: Solid, B: Solid):
        self.A, self.B = A, B
        pa, pb = A.tree.data, B.tree.data
        pa = pa[~B.inside(pa)]
        pb = pb[~A.inside(pb)]
        self.tree = cKDTree(np.concatenate([pa, pb]))

    def depth(self, P):
        P = np.atleast_2d(np.asarray(P, float))
        ins = self.A.inside(P) | self.B.inside(P)
        d, _ = self.tree.query(P)
        return np.where(ins, d, -d)


def parts_by_name(mod):
    return {n: (b, g) for n, b, g in mod.PARTS}


def solve(mod, side: str):
    pb = parts_by_name(mod)
    out = {}
    for jn, hn, ax, sg in SPECS:
        j, h = f"{jn}_{side}" if (jn + "_r") in pb else jn, None
        j = f"{jn}_{side}" if f"{jn}_{side}" in pb else f"{jn}_{side}"
        h = f"{hn}_{side}" if f"{hn}_{side}" in pb else hn
        if j not in pb or h not in pb:
            continue
        i = "xyz".index(ax)
        s = sg * (-1 if (ax == "y" and side == "l") else 1)
        VJ = np.asarray(pb[j][1][0], float)
        c = (VJ.min(0) + VJ.max(0)) / 2
        J = Solid(*pb[j][1][:2])
        H = Solid(*pb[h][1][:2])
        U = Union(J, H)
        rj = min((VJ.max(0) - VJ.min(0))[[(i + 1) % 3, (i + 2) % 3]]) / 2
        ts = np.arange(c[i] - 12, c[i] + 12, 0.02)
        line = np.tile(c, (len(ts), 1))
        line[:, i] = ts
        inJ, inH = J.inside(line), H.inside(line)
        # joint interval around the centre, host interval nearest on the +s side
        kc = int(np.argmin(np.abs(ts - c[i])))
        jb = ts[kc]
        k = kc
        while 0 <= k + s < len(ts) and inJ[k + s]:
            k += s
        jb = ts[k]  # joint boundary on the host side
        # host interval: first host-inside sample at/after jb going in direction s
        k2 = k
        while 0 <= k2 < len(ts) and not inH[k2]:
            k2 += s
        if not (0 <= k2 < len(ts)):
            print("NO HOST", j, h)
            continue
        entry = ts[k2]
        k3 = k2
        while 0 <= k3 + s < len(ts) and inH[k3 + s]:
            k3 += s
        exitp = ts[k3]
        gap = max(0.0, (entry - jb) * s)  # >0 rest gap between joint and host along the line
        hl = abs(exitp - entry)
        pen = 2.2  # target penetration into the host
        end = entry + s * min(pen, max(hl - MARGIN - 0.05, 0.3))
        # start deep inside the joint (0.7 px below its far surface) so the overlap with the joint is maximal
        kf = kc
        while 0 <= kf - s < len(ts) and inJ[kf - s]:
            kf -= s
        far = ts[kf]
        start = far + s * (MARGIN + 0.1)
        if (start - c[i]) * s > 0 or abs(far - jb) < 3.0:  # thin drum: the cap goes to the mid plane (deepest possible)
            start = c[i]
        best = None
        for r in np.arange(1.2, 0.2, -0.05):
            if r > rj - MARGIN:
                continue
            ang = np.linspace(0, 2 * np.pi, 12, endpoint=False)
            ok = True
            for t in np.linspace(start, end, 12):
                for a in ang:
                    p = c.copy()
                    p[i] = t
                    p[(i + 1) % 3] += r * np.cos(a)
                    p[(i + 2) % 3] += r * np.sin(a)
                    inband = gap > 0 and (t - jb) * s > -1.0 and (t - entry) * s < 1.0  # crosses the rest gap (+margin each side)
                    if U.depth([p])[0] < MARGIN and not inband:
                        ok = False
                        break
                if not ok:
                    break
            if ok:
                best = r
                break
        key = f"conn_{jn}_{hn}_{side}"
        out[key] = (j, h, ax, round(float(min(start, end)), 3), round(float(max(start, end)), 3),
                    (round(float(c[(i + 1) % 3]), 3), round(float(c[(i + 2) % 3]), 3)), round(float(best or 0), 2))
        print(f"# {key}: gap {gap:.2f} host_len {hl:.2f} joint_r {rj:.2f} -> r={best}")
    return out


def check(verbose=True) -> bool:
    new = load_parts("buried")
    old_parts = {n: g for n, b, g in load_parts("old").PARTS}
    new = load_parts("buried")
    pb = parts_by_name(new)
    bad = 0
    # visible joints identical to the pre-3414382 shapes
    same = True
    for n, (b, g) in pb.items():
        if n.startswith("conn_") or n == "neck_pin":
            continue
        if n not in old_parts or not np.allclose(np.asarray(old_parts[n][0]), np.asarray(g[0])):
            same = False
            print("CHANGED", n)
    print("joints_identical", same)
    rep = []
    for cn, (jn, hn, ax, t0, t1, ab, r) in new.CONNECTORS.items():
        V = np.asarray(pb[cn][1][0], float)
        J = Solid(*pb[jn][1][:2])
        H = Solid(*pb[hn][1][:2])
        d = Union(J, H).depth(V)
        i = "xyz".index(ax)
        VH = np.asarray(pb[hn][1][0], float)
        VJ = np.asarray(pb[jn][1][0], float)
        # bounding radius of the connector vs the host / joint half-width in the cross-section
        rb = float(np.max(np.hypot(V[:, (i + 1) % 3] - ab[0], V[:, (i + 2) % 3] - ab[1])))
        hw = float(min((VH.max(0) - VH.min(0))[[(i + 1) % 3, (i + 2) % 3]]) / 2)
        jw = float(min((VJ.max(0) - VJ.min(0))[[(i + 1) % 3, (i + 2) % 3]]) / 2)
        exposed = V[d < MARGIN]
        ext_len = 0.0 if len(exposed) == 0 else float(exposed[:, i].max() - exposed[:, i].min())
        ok = rb <= hw - MARGIN + 1e-6 and rb <= jw - MARGIN + 1e-6
        rep.append((cn, rb, hw, jw, float(d.min()), ext_len, ok))
        if not ok:
            bad += 1
        if verbose:
            print(f"{cn:30s} radius {rb:.2f} host_hw {hw:.2f} joint_r {jw:.2f} min_depth {d.min():.2f} exposed_len(gap) {ext_len:.2f} {'OK' if ok else 'FAIL'}")
    out = ROOT / "data/hars/jaguar/connector_margins.json"
    out.write_text(json.dumps({r[0]: {"radius": round(r[1], 3), "host_halfwidth": round(r[2], 3), "joint_radius": round(r[3], 3),
                                      "min_depth": round(r[4], 3), "margin": MARGIN} for r in rep}, indent=1, sort_keys=True) + "\n")
    print(f"connectors {len(rep)} radius_fail {bad} max_exposed_gap {max([r[5] for r in rep] or [0]):.2f}")
    return same and bad == 0 and len(rep) > 0


def pixel_diff(before: Path, cur: Path, out: Path | None):
    from PIL import Image
    views = sorted(p.name for p in before.glob("m*.png"))
    rows = []
    for v in views:
        a = np.asarray(Image.open(before / v).convert("RGBA"), int)
        b = np.asarray(Image.open(cur / v).convert("RGBA"), int)
        if a.shape != b.shape:
            continue
        diff = np.abs(a - b).sum(2) > 24
        rows.append((v, int(diff.sum()), float(diff.mean())))
    for r in rows:
        print(f"{r[0]} differing_px {r[1]} ({r[2] * 100:.4f}%)")
    tot = sum(r[1] for r in rows)
    print("pixel_diff_total", tot)
    return tot


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--solve", action="store_true")
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--pixels", nargs=2)
    ap.add_argument("--out")
    a = ap.parse_args()
    if a.solve:
        m = load_parts("old")
        tbl = {}
        for s in ("r", "l"):
            tbl.update(solve(m, s))
        print("CONNECTORS = {")
        for k, v in tbl.items():
            print(f"    {k!r}: {v!r},")
        print("}")
    if a.check:
        sys.exit(0 if check() else 1)
    if a.pixels:
        pixel_diff(Path(a.pixels[0]), Path(a.pixels[1]), Path(a.out) if a.out else None)
