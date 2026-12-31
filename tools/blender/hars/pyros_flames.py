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
from math import ceil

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


SS = 4            # supersampling of the decal rasteriser (anti-aliased edges)
SWEEP = 1.0       # tongues lean towards +u (all the same way, hot-rod style)
BODY_G, CORE_G, LINE_G = 0.5, 1.0, 0.0   # heat channel: shader shifts the primary ramp by (G - 0.45) * 5 shades
LINE_W = 2.6      # outline width in texels


def _bez(p0, p1, p2, p3, n=40):
    t = np.linspace(0, 1, n)[:, None]
    p0, p1, p2, p3 = (np.asarray(q, float) for q in (p0, p1, p2, p3))
    return (1 - t) ** 3 * p0 + 3 * (1 - t) ** 2 * t * p1 + 3 * (1 - t) * t ** 2 * p2 + t ** 3 * p3


def tongue(uc, v0, hgt, wid, lean, px, py):
    """Hot-rod flame tongue polygon in texel coords: base centred on uc at row v0 (width wid, height hgt, both
    physical px), tip leaning by `lean` * hgt towards +u. Convex leading edge, concave trailing edge, thin curled tip.
    """
    H = hgt / py
    W = wid / px
    L = lean * hgt / px
    a = _bez((uc - W / 2, v0), (uc - W / 2 - 0.05 * W, v0 - 0.45 * H), (uc + 0.30 * L, v0 - 0.78 * H),
             (uc + L, v0 - H))
    b = _bez((uc + L, v0 - H), (uc + 0.80 * L + 0.10 * W, v0 - 0.62 * H), (uc + W / 2 + 0.10 * L, v0 - 0.40 * H),
             (uc + W / 2, v0))
    return np.concatenate([a, b[1:]])


def decal(region, px, py):
    """Replace the sprite orange `region` (bool [h, w], u wraps) by car-flame decal tongues.

    Region -> per column top/bottom, a smooth base band at the valley line, tongues (bezier polygons) at the
    region's peaks, a cluster of 2-3 shorter tongues behind each tall one, a lighter core tongue and a dark outline.
    Returns (coverage, heat) float32 [h, w], anti-aliased (SS x supersampled).
    """
    from PIL import Image, ImageDraw
    from scipy import ndimage, signal
    h, w = region.shape
    cell = float(T)
    cols = region.any(axis=0)
    top = np.where(cols, region.argmax(axis=0), h).astype(float)
    bot = np.where(cols, h - 1 - region[::-1].argmax(axis=0), -1).astype(float)
    if not cols.any():
        return np.zeros((h, w), np.float32), np.zeros((h, w), np.float32)
    # fill the invalid columns so the filters below do not see 'h'
    valid = cols.copy()
    ts = ndimage.gaussian_filter1d(np.where(valid, top, np.nan_to_num(np.nanmean(np.where(valid, top, np.nan)))),
                                   0.8 * cell, mode="wrap")
    ts = np.where(valid, ts, top)
    bs = ndimage.gaussian_filter1d(np.where(valid, bot, h - 1), 1.0 * cell, mode="wrap")
    # base band: a smooth strip along the bottom edge (~30% of the tallest local flame), tongues rise out of it
    hc = np.where(valid, bs - ts, 0.0)
    hloc = ndimage.gaussian_filter1d(ndimage.maximum_filter1d(hc, int(8 * cell), mode="wrap"), 2.0 * cell, mode="wrap")
    v0 = np.minimum(bs - 0.30 * hloc, ts + 0.0 * cell + 1e9)
    v0 = np.where(valid, np.maximum(v0, ts), ts)
    # peaks (wrap: search on 3 copies)
    sig = np.where(valid, -ts, -h)
    pk, _ = signal.find_peaks(np.tile(sig, 3), prominence=0.7 * cell, distance=int(2.5 * cell))
    pk = pk[(pk >= w) & (pk < 2 * w)] - w
    big = np.zeros((h * SS, w * SS), np.uint8)
    core = np.zeros_like(big)
    img = Image.fromarray(big)
    cimg = Image.fromarray(core)
    dr, dc = ImageDraw.Draw(img), ImageDraw.Draw(cimg)

    def poly(d, pts, off):
        d.polygon([((x + off) * SS, y * SS) for x, y in pts], fill=255)

    # base band: columns of valid runs, between valley line and bottom
    for off in (-w, 0, w):
        idx = np.nonzero(valid)[0]
        runs = np.split(idx, np.nonzero(np.diff(idx) > 1)[0] + 1)
        for r in runs:
            if len(r) < 2:
                continue
            up = [(float(u) + e, float(v0[u])) for u in r for e in (0.0, 1.0)]
            dn = [(float(u) + e, float(bs[u])) for u in r[::-1] for e in (1.0, 0.0)]
            poly(dr, up + dn, off)
    rng = np.random.RandomState(7)
    for u in pk:
        hgt = (v0[u] - ts[u]) * py * 1.05
        if hgt < 1.0 * cell * py:
            continue
        wid = min(max(0.5 * hgt, 3.0 * cell * px), 6.0 * cell * px)
        for off in (-w, 0, w):
            poly(dr, tongue(u, v0[u] + 0.6 * cell, hgt, wid, 0.55 * SWEEP, px, py), off)
            poly(dc, tongue(u + 0.04 * wid / px, v0[u] + 0.2 * cell, 0.62 * hgt, 0.42 * wid, 0.55 * SWEEP, px, py), off)
        # trailing cluster behind the lead tongue (-u side): shorter, slimmer
        k = 1
        for frac, wf in ((0.62, 0.8), (0.38, 0.65)):
            if hgt * frac < 2.0 * cell * py:
                break
            uc = u - 0.85 * k * wid / px * (0.8 + 0.1 * rng.rand())
            hk = hgt * frac * (0.92 + 0.16 * rng.rand())
            vb = v0[int(uc) % w] + 0.6 * cell
            for off in (-w, 0, w):
                poly(dr, tongue(uc, vb, hk, wid * wf, 0.55 * SWEEP, px, py), off)
                if k == 1:
                    poly(dc, tongue(uc + 0.04 * wid / px, vb - 0.4 * cell, 0.6 * hk, 0.4 * wid * wf, 0.55 * SWEEP, px, py), off)
            k += 1
    m = np.asarray(img, np.float32) / 255.0
    c = np.asarray(cimg, np.float32) / 255.0
    cov = m.reshape(h, SS, w, SS).mean(axis=(1, 3))
    core = (c * m).reshape(h, SS, w, SS).mean(axis=(1, 3))
    # outline: distance from the coverage edge (wrap in u, replicate in v so rect borders carry no outline)
    inside = cov > 0.5
    pad = int(LINE_W * 3)
    t3 = np.concatenate([inside] * 3, axis=1)
    t3 = np.pad(t3, ((pad, pad), (0, 0)), mode="edge")
    dist = ndimage.distance_transform_edt(t3)[pad: pad + h, w: 2 * w]
    dist = dist - 0.5 + (cov - 0.5)  # sub-texel: AA coverage pulls the line edge smoothly
    line = np.clip((dist - LINE_W) / 1.0, 0.0, 1.0)
    cn = np.where(cov > 0, core / np.maximum(cov, 1e-6), 0.0)
    heat = BODY_G + (CORE_G - BODY_G) * np.clip(cn, 0, 1)
    heat = LINE_G + (heat - LINE_G) * line
    return cov.astype(np.float32), heat.astype(np.float32)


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
        Va = np.asarray(V, float).reshape(R, N, 3)
        cw = np.linalg.norm(Va - np.roll(Va, -1, axis=1), axis=2).mean()   # physical cell width / height (px)
        ch = np.linalg.norm(Va[1:] - Va[:-1], axis=2).mean()
        a, heat = decal(a > 0.5, cw / T, ch / T)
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
