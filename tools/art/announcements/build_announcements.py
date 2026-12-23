"""Build HD (4x) arena announcement graphics: READY, ROUND, digits 1-7, FIGHT, YOU WIN, YOU LOSE.

Own art for OMF:2100: chrome bevelled lettering (Russo One, OFL) shaded with a signed-distance bevel
and a chrome horizon gradient, plus faceted dark-metal ornaments, laid out in the same logical boxes
as the 2097 ARENA*.BK announcement sprites (anims 6-11) so the BK animation player can draw them in
place of the original sprite with the same index. No original pixels are read.

Run: uv run -q --no-project --with pillow --with numpy --with scipy \
       python tools/art/announcements/build_announcements.py [out_dir]
Output: <out_dir>/bk<anim>_<sprite>.png, size = 4 x original sprite size.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[3]
FONT = ROOT / "assets/fonts/russo_one/RussoOne-Regular.ttf"
S = 4  # HD scale over the 320x200 logical screen
ROW_H = 19  # logical letter row height used by every 2097 announcement

# Chrome ramp over the letter height (t 0..1): red sky, dark horizon with a red glint, grey-white ground.
RAMP = [
    (0.00, (120, 0, 0)), (0.06, (235, 20, 16)), (0.17, (170, 6, 6)), (0.24, (90, 6, 6)),
    (0.30, (45, 12, 12)), (0.355, (40, 14, 14)), (0.375, (150, 14, 12)), (0.41, (40, 12, 12)),
    (0.47, (26, 26, 28)), (0.53, (62, 62, 64)), (0.66, (110, 110, 112)), (0.80, (170, 170, 172)),
    (0.93, (238, 238, 240)), (1.00, (175, 175, 178)),
]
# Green holo variant (owner test): same chrome, green sky/glint matching MenuHud.GREEN.
RAMP_GREEN = [
    (0.00, (0, 90, 30)), (0.06, (70, 255, 140)), (0.17, (10, 170, 70)), (0.24, (6, 90, 36)),
    (0.30, (10, 42, 22)), (0.355, (12, 40, 22)), (0.375, (60, 220, 120)), (0.41, (10, 40, 20)),
    (0.47, (24, 28, 26)), (0.53, (60, 66, 62)), (0.66, (108, 116, 110)), (0.80, (168, 178, 170)),
    (0.93, (236, 244, 238)), (1.00, (172, 180, 175)),
]
if "--green" in sys.argv:
    RAMP = RAMP_GREEN
    sys.argv.remove("--green")
OUTLINE = (22, 22, 26)
BOLD = 5

# sprite key -> (logical w, h, text rows [(text, x0, y0, x1, y1)], ornaments)
SPRITES: dict[str, tuple] = {
    "bk6_0": (112, 28, [("ROUND", 0, 0, 112, 19)], [("fan_down", 3, 18, 109, 18, 56, 27)]),
    "bk8_0": (90, 56, [("YOU", 11, 0, 80, 19), ("LOSE", 0, 37, 90, 56)], [("x", 12, 18, 79, 18, 45, 28, 0, 37, 89, 37)]),
    "bk9_0": (69, 56, [("YOU", 0, 0, 69, 19), ("WIN", 1, 37, 67, 56)], [("x", 6, 18, 63, 18, 35, 28, 2, 37, 66, 37)]),
    "bk10_0": (102, 20, [("FIGHT", 0, 0, 102, 19)], []),
    "bk11_0": (112, 20, [("READY", 0, 0, 112, 19)], []),
}
# ROUND number digits (BK anim 7, sprite n-1 = digit n): spike above, glyph rows 8..26
for _i, (_w, _gx0, _gx1) in enumerate([(11, 1, 11), (20, 0, 19), (18, 0, 18), (23, 1, 23), (19, 0, 19), (20, 0, 20), (19, 0, 18)]):
    _c = _w / 2.0
    SPRITES["bk7_%d" % _i] = (_w, 27, [(str(_i + 1), _gx0, 8, _gx1, 27)], [("spike", _c - 3.5, 9, _c + 3.5, 9, _c, 0)])


def ramp(t: np.ndarray) -> np.ndarray:
    xs = np.array([p[0] for p in RAMP])
    cols = np.array([p[1] for p in RAMP], dtype=float)
    return np.stack([np.interp(t, xs, cols[:, c]) for c in range(3)], -1)


def text_mask(text: str, w: int, h: int) -> np.ndarray:
    """Glyph coverage stretched into a w x h HD box (anti-aliased)."""
    font = ImageFont.truetype(str(FONT), 400)
    l, t, r, b = font.getbbox(text)
    big = Image.new("L", (r - l + 20, b - t + 20), 0)
    ImageDraw.Draw(big).text((10 - l, 10 - t), text, font=font, fill=255)
    big = big.crop(big.getbbox())
    return np.asarray(big.resize((w, h), Image.LANCZOS), dtype=float) / 255.0


def facet_tris(o: tuple) -> list[tuple]:
    kind = o[0]
    p = [v * S for v in o[1:]]
    if kind == "fan_down":
        (ax, ay, bx, by, cx, cy) = p
        return [((ax, ay), (bx, by), (cx, cy))]
    if kind == "spike":
        (ax, ay, bx, by, cx, cy) = p
        return [((ax, ay), (bx, by), (cx, cy))]
    (ax, ay, bx, by, cx, cy, dx, dy, ex, ey) = p  # x: fan down to the centre, fan up to the lower row
    return [((ax, ay), (bx, by), (cx, cy)), ((dx, dy), (ex, ey), (cx, cy))]


def draw_ornaments(img: np.ndarray, alpha: np.ndarray, orns: list) -> None:
    """Faceted dark-metal triangles: each split from its apex into facets with alternating gradients."""
    hh, ww = alpha.shape
    yy, xx = np.mgrid[0:hh, 0:ww].astype(float) + 0.5
    for o in orns:
        for (a, b, c) in facet_tris(o):
            n = 6 if o[0] != "spike" else 2
            for k in range(n):
                p0 = (a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n)
                p1 = (a[0] + (b[0] - a[0]) * (k + 1) / n, a[1] + (b[1] - a[1]) * (k + 1) / n)
                im = Image.new("L", (ww * 4, hh * 4), 0)
                ImageDraw.Draw(im).polygon([(p0[0] * 4, p0[1] * 4), (p1[0] * 4, p1[1] * 4), (c[0] * 4, c[1] * 4)], fill=255)
                m = np.asarray(im.resize((ww, hh), Image.BOX), dtype=float) / 255.0
                # gradient along the facet from base to apex; neighbours alternate light/dark
                base = ((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2)
                vx, vy = c[0] - base[0], c[1] - base[1]
                ln = max(1e-6, vx * vx + vy * vy)
                u = np.clip(((xx - base[0]) * vx + (yy - base[1]) * vy) / ln, 0, 1)
                side = abs((k + 0.5) / n - 0.5) * 2  # 0 centre .. 1 outer
                lit = 0.45 + 0.55 * (k % 2) if o[0] != "spike" else (0.35 if k == 0 else 0.95)
                g = (26 + 95 * lit * (1 - 0.6 * u) * (1 - 0.35 * side))[..., None]
                col = np.concatenate([g, g, g * 1.04 + 2], -1)
                img[:] = img * (1 - m[..., None]) + col * m[..., None]
                alpha[:] = np.maximum(alpha, m)
    # thin dark seams between facets come from the alternating shades; add a dark rim
    rim = ndimage.binary_dilation(alpha > 0.5, iterations=2) & ~(alpha > 0.5)
    img[rim] = OUTLINE
    alpha[rim] = np.maximum(alpha[rim], 1.0)


def build(key: str, out: Path) -> None:
    w, h, rows, orns = SPRITES[key]
    W, H = w * S, h * S
    img = np.zeros((H, W, 3))
    alpha = np.zeros((H, W))
    draw_ornaments(img, alpha, orns)
    for (text, x0, y0, x1, y1) in rows:
        bw, bh = (x1 - x0) * S, (y1 - y0) * S
        pad = 3  # outline thickness in HD px, kept inside the logical box
        g = BOLD  # embolden: 2097 letters are heavier than the font, grow strokes by g HD px
        m = text_mask(text, bw - 2 * (pad + g), bh - 2 * (pad + g))
        full = np.zeros((bh, bw))
        full[pad + g:pad + g + m.shape[0], pad + g:pad + g + m.shape[1]] = m
        full = np.clip(g + 0.5 - ndimage.distance_transform_edt(full < 0.5), 0, 1)
        inside = full > 0.5
        d_in = ndimage.distance_transform_edt(inside)
        ds = ndimage.gaussian_filter(np.minimum(d_in, 8.0), 1.2)
        gy, gx = np.gradient(ds)
        nrm = np.hypot(gx, gy) + 1e-6
        # outward face normal = -grad; light from the top, slightly left
        lx, ly = -0.35, -0.94
        k = ((-gx / nrm) * lx + (-gy / nrm) * ly)
        t = (np.arange(bh)[:, None] + 0.5) / bh * np.ones((1, bw))
        col = ramp(t)
        bevel = np.clip(1.0 - d_in / 5.5, 0, 1)[..., None]
        # chrome bevel: lit edges pick the bright end of the ramp, shadowed edges go dark steel
        lit = ramp(np.clip(t - 0.25 * k, 0, 1)) * (0.75 + 0.45 * np.clip(k, 0, 1))[..., None]
        shade = np.where((k > 0)[..., None], np.clip(lit, 0, 255), col * (0.45 + 0.35 * (1 + k))[..., None])
        col = col * (1 - bevel) + shade * bevel
        # outline ring
        ring = ndimage.binary_dilation(inside, iterations=pad) & ~inside
        a = np.clip(full * 1.0, 0, 1)
        sub = (slice(y0 * S, y0 * S + bh), slice(x0 * S, x0 * S + bw))
        reg, ra = img[sub], alpha[sub]
        reg[ring] = OUTLINE
        ra[ring] = 1.0
        reg[:] = reg * (1 - a[..., None]) + col * a[..., None]
        ra[:] = np.maximum(ra, a)
    rgba = np.concatenate([np.clip(img, 0, 255), alpha[..., None] * 255], -1).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").quantize(colors=128, method=Image.Quantize.FASTOCTREE).save(out / f"{key}.png", optimize=True)


def main() -> None:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "assets/ui/announcements"
    out.mkdir(parents=True, exist_ok=True)
    for key in SPRITES:
        build(key, out)
        print("wrote", out / f"{key}.png")


if __name__ == "__main__":
    main()
