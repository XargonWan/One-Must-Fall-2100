"""Pyros painted flames as a smooth texture (decal mask) instead of per-face colour.

The chest, belt and robe (parts `chest`, `waist`, `robe`, all lofts from sculpt_paint.ploft) carry a UV layout
that is exactly their loft grid (u = ring column j/N around, v = ring k up), each part in its own atlas rect with
T texels per grid cell and a black pad around it. The flame mask is baked from the same sprite votes the old
vertex paint used (share of primary-colour votes per quad), but as a *soft* field: grid-domain gaussian blur
(physical, ~1 quad), cubic upsample to texel resolution, smoothstep threshold = clean antialiased flame tongues.
R = coverage, G = heat (distance inside the flame, drives a core-to-edge gradient in har_recolor.gdshader).
The shader colours the mask with the PRIMARY ramp over the tertiary body, so the game's paint scheme still applies.

    layout(parts)  -> ({part: dict(N, rings, x, y, w, h)}, atlas_h)   (no sprites needed: Blender build hook)
    bake(parts, out_png)                                               (needs the git-ignored turntable sprites)
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import sculpt_paint as SP  # noqa: E402

NAMES = ("chest", "waist", "robe")
T = 16            # texels per loft cell
PAD = 24          # pad around every rect (black above the atlas for the 'no decal' UV)
EDGE = 8          # replicated edge rows above/below a rect
ATLAS_W = 2048


def grid_dims(V, F):
    """ploft(caps=True) layout: V = rings*N, F = (rings-1)*N + 2."""
    N = len(V) - (len(F) - 2)
    return N, len(V) // N


def layout(parts):
    """Atlas rects per flame part, stacked top to bottom."""
    out = {}
    y = PAD
    for n, _b, (V, F, _C) in parts:
        if n not in NAMES:
            continue
        N, R = grid_dims(V, F)
        w, h = N * T, (R - 1) * T
        assert w <= ATLAS_W - 2 * PAD, (n, w)
        out[n] = dict(N=N, rings=R, x=PAD, y=y, w=w, h=h)
        y += h + PAD
    return out, int(np.ceil((y + PAD) / 64.0) * 64)


def corner_uv(rect, atlas_h, rows, cols):
    """UV (glTF top-left origin) of loft vertex (ring k, column j); `cols` already unwrapped (j may be N)."""
    u = (rect["x"] + np.asarray(cols, float) * T) / ATLAS_W
    v = (rect["y"] + (rect["rings"] - 1 - np.asarray(rows, float)) * T) / atlas_h  # ring 0 = lowest
    return u, v


def soft_votes(parts, ax, har="pyros"):
    """{part: share of primary-colour votes per face (0..1)} from the turntable sprites; None without sprites."""
    views = SP._load_views(har)
    if views is None:
        return None
    pts = []
    for _n, _b, (V, F, _C) in parts:
        Va = np.asarray(V, float)
        pts.append(Va)
        pts.append(np.array([Va[f].mean(0) for f in F]))
    pts = np.concatenate(pts)
    zb = {}
    for k in views:
        X, Y, Z = SP._project(pts, k, ax)
        ix, iy = np.floor(X * 2).astype(int), np.floor(Y * 2).astype(int)
        buf = np.full((400, 640), -1e9)
        ok = (ix >= 0) & (ix < 640) & (iy >= 0) & (iy < 400)
        np.maximum.at(buf, (iy[ok], ix[ok]), Z[ok])
        zb[k] = buf
    res = {}
    for n, _b, (V, F, C) in parts:
        if n not in NAMES:
            continue
        Va = np.asarray(V, float)
        cen = np.array([Va[f].mean(0) for f in F])
        nor = np.array([np.cross(Va[f[2]] - Va[f[0]], Va[f[-1]] - Va[f[1]]) if len(f) == 4 else
                        np.cross(Va[f[1]] - Va[f[0]], Va[f[2]] - Va[f[0]]) for f in F])
        nor /= np.maximum(np.linalg.norm(nor, axis=1, keepdims=True), 1e-9)
        votes = np.zeros((len(F), 4))
        for k, (fx, fy, g) in views.items():
            sc = nor @ SP._toward(k)
            X, Y, Z = SP._project(cen, k, ax)
            ix2, iy2 = np.floor(X * 2).astype(int), np.floor(Y * 2).astype(int)
            inb = (ix2 >= 0) & (ix2 < 640) & (iy2 >= 0) & (iy2 < 400)
            vis = np.zeros(len(F), bool)
            vis[inb] = Z[inb] >= zb[k][iy2[inb], ix2[inb]] - 1.2
            px, py = np.floor(X - fx).astype(int), np.floor(Y - fy).astype(int)
            h, w = g.shape
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    qx, qy = px + dx, py + dy
                    ins = (qx >= 0) & (qx < w) & (qy >= 0) & (qy < h)
                    chv = np.zeros(len(F), int)
                    chv[ins] = g[qy[ins], qx[ins]]
                    use = (sc > 0.2) & vis & (chv > 0)
                    wt = np.where(use, np.clip(sc, 0, 1) ** 4.0, 0.0) * (1.0 if dx == dy == 0 else 0.35)
                    for c in (1, 3):
                        votes[:, c] += np.where(chv == c, wt, 0.0)
        tot = votes[:, 1] + votes[:, 3]
        auth = np.array([1.0 if c == 1 else 0.0 for c in C])
        res[n] = np.where(tot > 0, votes[:, 1] / np.maximum(tot, 1e-9), auth)
    return res


def bake(parts, out_png, ax, har="pyros"):
    from PIL import Image
    from scipy import ndimage
    rects, H = layout(parts)
    soft = soft_votes(parts, ax, har)
    if soft is None:
        print("pyros_flames: no turntable sprites, mask not baked")
        return None
    atlas_a = np.zeros((H, ATLAS_W), np.float32)
    atlas_h = np.zeros((H, ATLAS_W), np.float32)
    for n, _b, (V, F, C) in parts:
        if n not in rects:
            continue
        r = rects[n]
        N, R = r["N"], r["rings"]
        g = soft[n][: (R - 1) * N].reshape(R - 1, N)  # [ring k, column j]; k = 0 lowest
        g = g[::-1]                                    # image rows: top = highest ring
        g = ndimage.gaussian_filter(g, sigma=(0.75, 0.75), mode=("nearest", "wrap"))
        gp = np.pad(g, ((2, 2), (2, 2)), mode="wrap")
        up = ndimage.zoom(gp, T, order=3, mode="nearest", grid_mode=True)
        up = np.clip(up[2 * T: 2 * T + r["h"], 2 * T: 2 * T + r["w"]], 0.0, 1.0)
        a = np.clip((up - 0.42) / 0.16, 0.0, 1.0)
        a = a * a * (3 - 2 * a)
        lab, nl = ndimage.label(a > 0.5)  # drop tiny specks (< ~4 cells)
        if nl:
            area = ndimage.sum(np.ones_like(a), lab, index=np.arange(1, nl + 1))
            keep = np.concatenate([[False], area >= 4 * T * T])
            a = a * keep[lab]
        inside = a > 0.5
        tiled = np.concatenate([inside, inside, inside], axis=1)  # wrap in u
        dist = ndimage.distance_transform_edt(tiled)[:, r["w"]: 2 * r["w"]]
        heat = np.clip(dist / (1.7 * T), 0.0, 1.0) ** 0.8
        for atl, val in ((atlas_a, a), (atlas_h, heat)):
            x0, y0, w, h = r["x"], r["y"], r["w"], r["h"]
            atl[y0: y0 + h, x0: x0 + w] = val
            atl[y0: y0 + h, x0 - PAD: x0] = val[:, w - PAD:]        # u wraps: pad with the opposite edge so
            atl[y0: y0 + h, x0 + w: x0 + w + PAD] = val[:, :PAD]    # filtering at the seam stays continuous
            atl[y0 - EDGE: y0, x0 - PAD: x0 + w + PAD] = atl[y0, x0 - PAD: x0 + w + PAD]   # v: replicate edge rows
            atl[y0 + h: y0 + h + EDGE, x0 - PAD: x0 + w + PAD] = atl[y0 + h - 1, x0 - PAD: x0 + w + PAD]
    img = np.zeros((H, ATLAS_W, 3), np.uint8)
    img[..., 0] = np.round(atlas_a * 255)
    img[..., 1] = np.round(atlas_h * 255)
    Image.fromarray(img, "RGB").save(out_png, optimize=True)
    print("pyros_flames: wrote", out_png, img.shape, {n: (r["N"], r["rings"]) for n, r in rects.items()})
    return rects, H
