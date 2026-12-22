"""Build runtime pilot portraits from the owner-made art (art_source/portraits, project-licensed).

    uv run -q --no-project --with pillow python tools/conversion/build_pilot_portraits.py

For every portrait it finds the subject (pixels differing from the background), centres
on the head (upper part of the subject) and writes crops at exactly 4x the 320x200 UI
size, so the 4x-scaled menus draw them 1:1 without runtime resampling:
  assets/pilots/portraits/<slug>_big.png    53x45 UI px  -> 212x180
  assets/pilots/portraits/<slug>_thumb.png  51x36 UI px  -> 204x144
  assets/pilots/portraits/<slug>_vs.png     64x56 UI px  -> 256x224 (VS screen bust)
"""
import json
import re
from pathlib import Path

from PIL import Image, ImageChops, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art_source/portraits"
DST = ROOT / "assets/pilots/portraits"
OVERRIDES = SRC / "framing.json"  # per-portrait manual framing (face centre + width)
SCALE = 4
TARGETS = {"big": (53, 45, 1.7), "thumb": (51, 36, 1.7), "vs": (64, 56, 2.2)}  # w, h, crop width / head width


def slug(name: str) -> str:
    return re.sub(r"[^a-z0-9]+", "_", name.lower()).strip("_")


def subject_mask(img: Image.Image) -> Image.Image:
    rgb = img.convert("RGB")
    bg = Image.new("RGB", rgb.size, rgb.getpixel((2, 2)))
    m = ImageChops.difference(rgb, bg).convert("L").point(lambda v: 255 if v > 24 else 0)
    if img.mode == "RGBA":
        m = ImageChops.multiply(m, img.getchannel("A").point(lambda v: 255 if v > 16 else 0))
    return m


def head_crop(img: Image.Image, w: int, h: int, span: float, override: dict | None = None) -> Image.Image:
    if override:
        # Manual framing: face centre (fx, fy) and crop width fw as fractions of the source image.
        cw = override["fw"] * img.width
        ch = cw * h / w
        cx, cy = override["fx"] * img.width, override["fy"] * img.height
        left = min(max(0.0, cx - cw / 2), img.width - cw)
        upper = min(max(0.0, cy - ch / 2), img.height - ch)
        return img.crop((round(left), round(upper), round(left + cw), round(upper + ch))).resize(
            (w * SCALE, h * SCALE), Image.Resampling.LANCZOS)
    mask = subject_mask(img)
    x0, y0, x1, y1 = mask.getbbox() or (0, 0, img.width, img.height)
    # Head band: the top third of the subject; its horizontal extent gives centre and width.
    band = mask.crop((0, y0, img.width, y0 + max(1, (y1 - y0) // 3)))
    bx0, _, bx1, _ = band.getbbox() or (x0, 0, x1, 0)
    cx = (bx0 + bx1) / 2
    cw = min(float(img.width), max(16.0, (bx1 - bx0) * span))
    ch = cw * h / w
    if ch > img.height:
        ch, cw = float(img.height), img.height * w / h
    # Top of the crop slightly above the top of the hair.
    upper = min(max(0.0, y0 - ch * 0.06), img.height - ch)
    left = min(max(0.0, cx - cw / 2), img.width - cw)
    return img.crop((round(left), round(upper), round(left + cw), round(upper + ch))).resize(
        (w * SCALE, h * SCALE), Image.Resampling.LANCZOS)


def remove_solid_background(img: Image.Image, tol: int = 10) -> Image.Image:
    """Opaque sources with a near-black backdrop: make the border-connected backdrop
    transparent (flood fill from all edges), keep everything else, feather the edge 1px."""
    a = img.getchannel("A")
    corners = [a.getpixel(p) for p in ((0, 0), (img.width - 1, 0), (0, img.height - 1), (img.width - 1, img.height - 1))]
    if min(corners) < 128:
        return img  # already transparent
    lum = img.convert("L")
    w, h = img.size
    # Candidate backdrop = near-black. Thin black line art (hair strands, outlines) also
    # matches, so erode first: only wide dark areas can carry the flood fill from the edges.
    cand = lum.point(lambda v: 255 if v <= tol else 0)
    core = cand.filter(ImageFilter.MinFilter(9))
    px = core.load()
    bg = bytearray(w * h)
    # Seed from top and the upper 60% of the sides only: busts touch the bottom edge
    # (dark clothes there must not be treated as backdrop).
    stack = [(x, 0) for x in range(w)] + [(x, y) for y in range(int(h * 0.6)) for x in (0, w - 1)]
    while stack:
        x, y = stack.pop()
        i = y * w + x
        if bg[i] or px[x, y] == 0:
            continue
        bg[i] = 1
        if x > 0: stack.append((x - 1, y))
        if x < w - 1: stack.append((x + 1, y))
        if y > 0: stack.append((x, y - 1))
        if y < h - 1: stack.append((x, y + 1))
    grown = Image.frombytes("L", (w, h), bytes(255 if v else 0 for v in bg)).filter(ImageFilter.MaxFilter(9))
    bgmask = ImageChops.multiply(grown, cand)  # restore the eroded border, only where dark
    mask = ImageChops.invert(bgmask).filter(ImageFilter.GaussianBlur(1.2))
    out = img.copy()
    out.putalpha(ImageChops.multiply(a, mask))
    return out


def main() -> None:
    DST.mkdir(parents=True, exist_ok=True)
    for old in DST.glob("*.png"):
        old.unlink()
    overrides = json.loads(OVERRIDES.read_text()) if OVERRIDES.exists() else {}
    for f in sorted(SRC.glob("*.png")):
        img = remove_solid_background(Image.open(f).convert("RGBA"))
        for kind, (w, h, span) in TARGETS.items():
            ov = overrides.get(slug(f.stem), {}).get(kind)
            head_crop(img, w, h, span, ov).save(DST / f"{slug(f.stem)}_{kind}.png", optimize=True)
        print(f.name, "->", slug(f.stem))


if __name__ == "__main__":
    main()
