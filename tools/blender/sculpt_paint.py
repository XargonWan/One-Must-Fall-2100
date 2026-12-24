"""Dense lofts + sprite-projected paint for clean-authored HAR parts (painted markings as colour regions).

Owner rule: painted markings (flames, stripes, panel lines, flat logos) are colour regions on the surface, not
geometry. Parts stay simple low-poly shapes; `ploft` resamples a loft into a watertight grid of ~`res` px quads
(no T-junctions: intermediate rings + the same edge split on every ring), and `paint` gives every quad of the
painted parts the channel the MECHLAB turntable sprites show there: each quad centre is projected into the 20
calibrated views (same camera as parts_overlay/mechlab_render), views that see the quad (facing score, point
z-buffer of all parts) vote with weight score^4. Without the git-ignored sprites (CI) the authored channel stays.

    from sculpt_paint import ploft, ering, paint
"""
from __future__ import annotations

import json
import math
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
_AX = {"x": 0, "y": 1, "z": 2}
CH = {"P": 1, "S": 2, "T": 3}
PHI = math.radians(15.0)


def ering(ca, cb, ra, rb, n=12, p=2.0, rot=0.0, flute=0.0):
    """Ring for a loft: superellipse |a/ra|^p + |b/rb|^p = 1 (p=2 ellipse, p>2 rounded box), n verts;
    flute > 0 pulls every other vertex in by that fraction (pleats/folds)."""
    out = []
    for k in range(n):
        t = 2 * math.pi * k / n + math.pi / n + rot
        c, s = math.cos(t), math.sin(t)
        f = 1.0 - flute * (k % 2)
        out.append((ca + f * ra * math.copysign(abs(c) ** (2 / p), c),
                    cb + f * rb * math.copysign(abs(s) ** (2 / p), s)))
    return out


def _coords(axis, t, a, b):
    i = _AX[axis]
    p = [0.0, 0.0, 0.0]
    p[i], p[(i + 1) % 3], p[(i + 2) % 3] = t, a, b
    return p


def ploft(axis, sections, ch=3, res=1.2, caps=True):
    """Closed loft resampled to ~res px quads. sections [(t, ring)], rings same vertex count."""
    secs = [(float(t), np.asarray(r, float)) for t, r in sections]
    n = len(secs[0][1])
    # split every ring edge j into m_j pieces (same on all rings -> no T-junctions)
    m = []
    for j in range(n):
        j2 = (j + 1) % n
        L = max(np.linalg.norm(r[j2] - r[j]) for _t, r in secs)
        m.append(max(1, int(math.ceil(L / res))))
    dense = []
    for t, r in secs:
        pts = []
        for j in range(n):
            j2 = (j + 1) % n
            for q in range(m[j]):
                pts.append(r[j] + (r[j2] - r[j]) * q / m[j])
        dense.append((t, np.asarray(pts)))
    # intermediate rings along the loft
    rings = [dense[0]]
    for (t0, r0), (t1, r1) in zip(dense, dense[1:]):
        L = max(abs(t1 - t0), float(np.max(np.linalg.norm(r1 - r0, axis=1))))
        k = max(1, int(math.ceil(L / res)))
        for q in range(1, k + 1):
            u = q / k
            rings.append((t0 + (t1 - t0) * u, r0 + (r1 - r0) * u))
    N = len(rings[0][1])
    V, F = [], []
    for t, r in rings:
        for a, b in r:
            V.append(_coords(axis, t, a, b))
    for k in range(len(rings) - 1):
        for j in range(N):
            j2 = (j + 1) % N
            F.append([k * N + j, k * N + j2, (k + 1) * N + j2, (k + 1) * N + j])
    if caps:
        F.append(list(range(N))[::-1])
        M = len(rings) - 1
        F.append([M * N + j for j in range(N)])
    V, F = _orient(V, F)
    return V, F, [ch] * len(F)


def _orient(V, F):
    Va = np.asarray(V, float)
    vol = 0.0
    for f in F:
        for k in range(1, len(f) - 1):
            vol += np.dot(Va[f[0]], np.cross(Va[f[k]], Va[f[k + 1]]))
    if vol < 0:
        F = [f[::-1] for f in F]
    return [list(map(float, v)) for v in V], F


def _project(P, k, ax):
    th = -math.radians(18 * k)
    c, s = math.cos(th), math.sin(th)
    qx = c * P[:, 0] - s * P[:, 1]
    qy = s * P[:, 0] + c * P[:, 1]
    return qy + ax, 60.0 - (P[:, 2] * math.cos(PHI) - qx * math.sin(PHI)), qx * math.cos(PHI) + P[:, 2] * math.sin(PHI)


def _toward(k):
    th = -math.radians(18 * k)
    c, s = math.cos(th), math.sin(th)
    return np.array([math.cos(PHI) * c, -math.cos(PHI) * s, math.sin(PHI)])


def _load_views(har):
    views = {}
    for k in range(20):
        p = ROOT / f"reference/local/turntable/{har}/f{k:02d}.json"
        if not p.exists():
            return None
        d = json.loads(p.read_text())
        g = np.array([[CH.get(ch, 0) for ch in row] for row in d["rows"]], int)
        # drop isolated pixels (anti-alias/highlight specks): all 8 neighbours one other channel
        h, w = g.shape
        pad = np.pad(g, 1)
        nb = np.stack([pad[1 + dy:1 + dy + h, 1 + dx:1 + dx + w] for dy in (-1, 0, 1) for dx in (-1, 0, 1)
                       if dy or dx])
        same = (nb == nb[0]).all(0) & (nb[0] > 0) & (g > 0) & (nb[0] != g)
        g = np.where(same, nb[0], g)
        views[k] = (d["x"], d["y"], g)
    return views


def paint(parts, har, ax, names, allowed=None, power=4.0, min_score=0.2, tol=1.2):
    """Repaint the faces of the parts whose name is in `names` from the sprites. allowed {name: 'PT'} limits the
    channels a part may take (others fall back to the next best vote / its authored channel)."""
    views = _load_views(har)
    if views is None:
        print("sculpt_paint: no turntable sprites, authored channels kept")
        return parts
    allowed = allowed or {}
    # point z-buffer of every part (face centres + vertices), per view, at 2x sprite resolution
    pts = []
    for _n, _b, (V, F, _C) in parts:
        Va = np.asarray(V, float)
        pts.append(Va)
        pts.append(np.array([Va[f].mean(0) for f in F]))
    pts = np.concatenate(pts)
    zb = {}
    for k in views:
        X, Y, Z = _project(pts, k, ax)
        ix, iy = np.floor(X * 2).astype(int), np.floor(Y * 2).astype(int)
        buf = np.full((400, 640), -1e9)
        ok = (ix >= 0) & (ix < 640) & (iy >= 0) & (iy < 400)
        np.maximum.at(buf, (iy[ok], ix[ok]), Z[ok])
        zb[k] = buf
    out = []
    for n, b, (V, F, C) in parts:
        if n not in names:
            out.append((n, b, (V, F, C)))
            continue
        Va = np.asarray(V, float)
        cen = np.array([Va[f].mean(0) for f in F])
        nor = np.array([np.cross(Va[f[2]] - Va[f[0]], Va[f[-1]] - Va[f[1]]) if len(f) == 4 else
                        np.cross(Va[f[1]] - Va[f[0]], Va[f[2]] - Va[f[0]]) for f in F])
        nor /= np.maximum(np.linalg.norm(nor, axis=1, keepdims=True), 1e-9)
        votes = np.zeros((len(F), 4))
        for k, (fx, fy, g) in views.items():
            sc = nor @ _toward(k)
            X, Y, Z = _project(cen, k, ax)
            ix2, iy2 = np.floor(X * 2).astype(int), np.floor(Y * 2).astype(int)
            inb = (ix2 >= 0) & (ix2 < 640) & (iy2 >= 0) & (iy2 < 400)
            vis = np.zeros(len(F), bool)
            vis[inb] = Z[inb] >= zb[k][iy2[inb], ix2[inb]] - tol
            px, py = np.floor(X - fx).astype(int), np.floor(Y - fy).astype(int)
            ins = (px >= 0) & (px < g.shape[1]) & (py >= 0) & (py < g.shape[0])
            chv = np.zeros(len(F), int)
            chv[ins] = g[py[ins], px[ins]]
            use = (sc > min_score) & vis & (chv > 0)
            w = np.where(use, np.clip(sc, 0, 1) ** power, 0.0)
            for c in (1, 2, 3):
                votes[:, c] += np.where(chv == c, w, 0.0)
        al = allowed.get(n)
        if al:
            for c, L in ((1, "P"), (2, "S"), (3, "T")):
                if L not in al:
                    votes[:, c] = 0
        best = votes.argmax(1)
        C2 = [int(bc) if votes[i, bc] > 0 else c0 for i, (bc, c0) in enumerate(zip(best, C))]
        out.append((n, b, (V, F, C2)))
    return out
