"""Pyros painted flames as a smooth texture (decal mask), a faithful HD copy of the SPRITE's flames.

The chest, belt and robe (parts `chest`, `waist`, `robe`, all lofts from sculpt_paint.ploft) carry a UV layout
that is exactly their loft grid (u = ring column j/N around, v = ring k up), each part in its own atlas rect with
T texels per grid cell and a black pad around it. Every texel is projected into the 20 turntable views (visible,
facing weighted) and reads the sprite's P (tertiary) / T pixels bilinearly: the vote map is smoothed ~0.5 sprite px and
thresholded at 50% with an antialiased edge, so the flame outlines are the original's jagged tongues, only sharp.
R = coverage, G = shade band of the sprite flame (sprite palette index minus its broad lighting trend; the shader shifts
the flame ramp (sprite channel P = the game's tertiary colour) by (G - 0.45) * 5 steps). No invented shapes, no outline.

    layout(parts)  -> ({part: dict(N, rings, x, y, w, h)}, atlas_h)   (no sprites needed: Blender build hook)
    bake(parts, out_png, ax)                                           (needs the git-ignored turntable sprites)
"""
from __future__ import annotations

import json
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


CH_IDX = "reference/local/turntable/{har}/f{k:02d}_idx.json"
SIGMA_PX = 0.55   # smoothing of the sprite vote map (sprite pixels) before the contour threshold
BAND_SIGMA = 3.0  # cells: the broad lighting trend removed from the sprite shade (what stays = flame bands)
BAND_CLAMP = (-2.0, 2.5)   # shade bands (ramp steps) kept, G = 0.45 + band / 5 (shader shift = (G - 0.45) * 5)


def _grid_points(V, N, R, rect):
    """Surface position of every texel centre of the rect: bilinear on the loft grid (u wraps), and a normal."""
    h, w = rect["h"], rect["w"]
    Vg = np.asarray(V, float).reshape(R, N, 3)
    col = (np.arange(w) + 0.5) / T
    ring = (R - 1) - (np.arange(h) + 0.5) / T
    c0 = np.floor(col).astype(int)
    fc = (col - c0)[None, :, None]
    r0 = np.clip(np.floor(ring).astype(int), 0, R - 2)
    fr = (ring - r0)[:, None, None]
    c0, c1 = c0 % N, (c0 + 1) % N
    P = ((1 - fr) * ((1 - fc) * Vg[r0][:, c0] + fc * Vg[r0][:, c1]) +
         fr * ((1 - fc) * Vg[r0 + 1][:, c0] + fc * Vg[r0 + 1][:, c1]))
    du = Vg[r0][:, c1] - Vg[r0][:, c0]
    dv = Vg[r0 + 1][:, c0] - Vg[r0][:, c0]
    nor = np.cross(du, dv)
    nor /= np.maximum(np.linalg.norm(nor, axis=2, keepdims=True), 1e-9)
    return P, nor


def sprite_maps(parts, ax, har="pyros"):
    """Per flame part, per texel: (P share 0..1 among P/T sprite pixels, P shade index, weight) read straight from
    the turntable sprites (bilinear at texel resolution, no per-face quantisation). None without sprites."""
    from scipy import ndimage
    views = SP._load_views(har)
    if views is None:
        return None
    rects, _H = layout(parts)
    idxs = {}
    for k, (fx, fy, g) in views.items():
        d = json.loads((SP.ROOT / CH_IDX.format(har=har, k=k)).read_text())
        idxs[k] = np.asarray(d["idx"], float).reshape(d["h"], d["w"])
    tex = {}
    pts = []
    for n, _b, (V, F, _C) in parts:
        Va = np.asarray(V, float)
        pts.append(Va)
        pts.append(np.array([Va[f].mean(0) for f in F]))
        if n in rects:
            N, R = rects[n]["N"], rects[n]["rings"]
            tex[n] = _grid_points(V, N, R, rects[n])
            pts.append(tex[n][0].reshape(-1, 3))
    pts = np.concatenate(pts)
    zb = {}
    for k in views:
        X, Y, Z = SP._project(pts, k, ax)
        ix, iy = np.floor(X * 2).astype(int), np.floor(Y * 2).astype(int)
        buf = np.full((400, 640), -1e9)
        ok = (ix >= 0) & (ix < 640) & (iy >= 0) & (iy < 400)
        np.maximum.at(buf, (iy[ok], ix[ok]), Z[ok])
        zb[k] = buf
    out = {}
    for n, (P, nor) in tex.items():
        h, w = P.shape[:2]
        Pf, Nf = P.reshape(-1, 3), nor.reshape(-1, 3)
        num = np.zeros(len(Pf)); den = np.zeros(len(Pf)); shn = np.zeros(len(Pf)); shd = np.zeros(len(Pf))
        for k, (fx, fy, g) in views.items():
            sc = Nf @ SP._toward(k)
            X, Y, Z = SP._project(Pf, k, ax)
            ix2, iy2 = np.floor(X * 2).astype(int), np.floor(Y * 2).astype(int)
            inb = (ix2 >= 0) & (ix2 < 640) & (iy2 >= 0) & (iy2 < 400)
            vis = np.zeros(len(Pf), bool)
            vis[inb] = Z[inb] >= zb[k][iy2[inb], ix2[inb]] - 1.2
            wt = np.where((sc > 0.2) & vis, np.clip(sc, 0, 1) ** 4.0, 0.0)
            if not wt.any():
                continue
            isp = (g == 1).astype(float)
            ist = ((g == 1) | (g == 3)).astype(float)
            ish = isp * idxs[k]
            # pixel centres are at +0.5: texel (X - fx) lies in pixel floor(X - fx)
            co = [Y - fy - 0.5, X - fx - 0.5]
            a = ndimage.map_coordinates(isp, co, order=1, mode="constant")
            b = ndimage.map_coordinates(ist, co, order=1, mode="constant")
            s = ndimage.map_coordinates(ish, co, order=1, mode="constant")
            num += wt * a; den += wt * b; shn += wt * s; shd += wt * a
        share = np.where(den > 1e-6, num / np.maximum(den, 1e-9), 0.0)
        shade = np.where(shd > 1e-6, shn / np.maximum(shd, 1e-9), np.nan)
        out[n] = (share.reshape(h, w), shade.reshape(h, w), (den > 1e-6).reshape(h, w))
    return out


def bake(parts, out_png, ax, har="pyros"):
    """R = flame coverage (sprite P region, smooth AA contour), G = shade band of the sprite flame."""
    from PIL import Image
    from scipy import ndimage
    rects, H = layout(parts)
    maps = sprite_maps(parts, ax, har)
    if maps is None:
        print("pyros_flames: no turntable sprites, mask not baked")
        return None
    atlas_a = np.zeros((H, ATLAS_W), np.float32)
    atlas_h = np.zeros((H, ATLAS_W), np.float32)
    for n, _b, (V, F, C) in parts:
        if n not in rects:
            continue
        r = rects[n]
        share, shade, seen = maps[n]
        Va = np.asarray(V, float).reshape(r["rings"], r["N"], 3)
        cw = np.linalg.norm(Va - np.roll(Va, -1, axis=1), axis=2).mean() / T    # px per texel
        sig = SIGMA_PX / cw
        # texels no view saw (hidden under the belt/arms): take the nearest seen texel instead of a hole
        ind = ndimage.distance_transform_edt(~seen, return_distances=False, return_indices=True)
        share = share[tuple(ind)]
        shade = np.where(np.isnan(shade), np.nan, shade)
        wrap = ("nearest", "wrap")
        sm = ndimage.gaussian_filter(share, sigma=sig, mode=wrap)
        a = np.clip((sm - 0.5) / 0.1 + 0.5, 0.0, 1.0)          # AA contour at the 50% vote line (~1.5 texel edge)
        a = a * a * (3 - 2 * a)
        lab, nl = ndimage.label(a > 0.5)   # drop specks smaller than ~2 x 2 sprite pixels
        if nl:
            area = ndimage.sum(np.ones_like(a), lab, index=np.arange(1, nl + 1))
            a = a * np.concatenate([[False], area >= 4.0 / (cw * cw)])[lab]
        # shade band: sprite P shade minus its broad (lighting) trend, only where the sprite shows flame
        ok = (a > 0.05) & ~np.isnan(shade)
        s0 = np.where(ok, shade, 0.0)
        bs = BAND_SIGMA * T
        trend = ndimage.gaussian_filter(s0, bs, mode=wrap) / np.maximum(ndimage.gaussian_filter(ok.astype(float), bs, mode=wrap), 1e-6)
        band = ndimage.gaussian_filter(np.where(ok, s0 - trend, 0.0), sig, mode=wrap) / np.maximum(
            ndimage.gaussian_filter(ok.astype(float), sig, mode=wrap), 1e-6)
        band = np.clip(band, *BAND_CLAMP)
        heat = np.where(ok, 0.45 + band / 5.0, 0.5)
        x0, y0, w, h = r["x"], r["y"], r["w"], r["h"]
        for atl, val in ((atlas_a, a), (atlas_h, heat)):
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
