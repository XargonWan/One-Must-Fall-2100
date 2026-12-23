"""Build runtime pilot portraits from the owner-made art (art_source/portraits, project-licensed).

    uv run -q --no-project --with pillow python tools/conversion/build_pilot_portraits.py

For every portrait it finds the subject (pixels differing from the background), centres
on the head (upper part of the subject) and writes crops at exactly 4x the 320x200 UI
size, so the 4x-scaled menus draw them 1:1 without runtime resampling:
  assets/pilots/portraits/<slug>_big.png    53x45 UI px  -> 212x180
  assets/pilots/portraits/<slug>_thumb.png  51x36 UI px  -> 204x144
  assets/pilots/portraits/<slug>_vs.png     64x56 UI px  -> 256x224 (VS screen bust)
  assets/pilots/portraits/<slug>_hd.png     4:3 head and shoulders -> 320x240 (HD melee player frame)
  assets/pilots/portraits/<slug>_cell.png   2:3 head and shoulders -> 128x192 (HD melee roster cell)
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
# Melee crops (big/thumb/hd/cell) only for the selectable roster: 10 original pilots + the
# OMF:2100 pilots of data/pilots/omf2100_pilots.json. Everyone else (tournament opponents,
# cameos) only needs the "vs" bust, which keeps the AppImage under its size limit.
MELEE_KINDS = {"big", "thumb", "hd", "cell"}
ORIGINAL_SLUGS = {"crystal", "steffan", "milano", "christian", "shirro", "jean_paul", "ibrahim", "angel",
                  "cossette", "raven"}
TARGETS = {"big": (53, 45, 1.7), "thumb": (51, 36, 1.7), "vs": (64, 56, 2.2),
           "hd": (80, 60, 2.6), "cell": (32, 48, 1.75)}  # w, h, crop width / head width


CANON_SLUGS = {"Old-P1": "nick", "Old-P2": "annabelle", "Old-P3": "marcus", "Old-P4": "maya"}


def slug(name: str) -> str:
    # Old-P1..Old-P4.png: the first Tournament player portraits, now canon story characters.
    if name in CANON_SLUGS:
        return CANON_SLUGS[name]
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


def bust_crop(img: Image.Image, w: int, h: int, kind: str, override: dict | None = None) -> Image.Image:
    """HD melee crops: whole head plus shoulders, never cutting forehead or chin.
    Sources are busts that fill the canvas, so the crop may run past the left/right
    edges (transparent padding); the bottom stays on the bust (no empty band below).
    hd (4:3): from just above the hair down to the bottom of the bust.
    cell (2:3): head band width + a little air, height from the aspect."""
    if override:
        return head_crop(img, w, h, 0, override)
    mask = subject_mask(img)
    x0, y0, x1, y1 = mask.getbbox() or (0, 0, img.width, img.height)
    band = mask.crop((0, y0, img.width, y0 + max(1, (y1 - y0) // 3)))
    bx0, _, bx1, _ = band.getbbox() or (x0, 0, x1, 0)
    cx = (bx0 + bx1) / 2
    if kind == "hd":
        ch = (img.height - y0) * 1.08
        cw = ch * w / h
    else:
        cw = (bx1 - bx0) * 1.08
        ch = cw * h / w
        if ch > (img.height - y0) * 1.08:
            ch = (img.height - y0) * 1.08
            cw = ch * w / h
    upper = min(y0 - ch * 0.08, img.height - ch)
    left = cx - cw / 2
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
    import sys
    only = set(sys.argv[1:])  # optional: kinds to rebuild (e.g. hd cell); default = all
    for old in DST.glob("*.png"):
        if not only or old.stem.rsplit("_", 1)[-1] in only:
            old.unlink()
    overrides = json.loads(OVERRIDES.read_text()) if OVERRIDES.exists() else {}
    roster = ORIGINAL_SLUGS | {p["slug"] for p in json.loads((ROOT / "data/pilots/omf2100_pilots.json").read_text())["pilots"]}
    for f in sorted(SRC.glob("*.png")):
        img = remove_solid_background(Image.open(f).convert("RGBA"))
        for kind, (w, h, span) in TARGETS.items():
            if only and kind not in only:
                continue
            if kind in MELEE_KINDS and slug(f.stem) not in roster:
                continue
            ov = overrides.get(slug(f.stem), {}).get(kind)
            crop = bust_crop(img, w, h, kind, ov) if kind in ("hd", "cell") else head_crop(img, w, h, span, ov)
            crop.save(DST / f"{slug(f.stem)}_{kind}.png", optimize=True)
        print(f.name, "->", slug(f.stem))


if __name__ == "__main__":
    main()
