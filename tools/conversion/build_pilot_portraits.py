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
OVERRIDES = SRC / "framing.json"  # per-portrait head-box fallback {"slug": {"norm": {cx, top, h}}}
NORM_DIR = ROOT / "build/portraits_norm"  # --sheet: normalized standard images for review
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


# ---- portrait standard (docs/design/PORTRAIT_STANDARD.md) ---------------------------------
# Every source is first normalized onto a square STD canvas: head (top of hair to chin)
# HEAD_H of the height, centred horizontally, eye line at EYE_Y, so all crop kinds are the
# same fixed relative boxes for every pilot (no per-kind framing).
STD = 1254
HEAD_H = 0.48
EYE_Y = 0.40
EYE_IN_HEAD = 0.55  # eye line, as a fraction of the head height from the top of the hair
HEAD_TOP = EYE_Y - EYE_IN_HEAD * HEAD_H
HEAD_BOTTOM = HEAD_TOP + HEAD_H
# kind -> (fraction of the crop height taken by the head, top margin above the hair as a
# fraction of the crop height). The crop is centred on the head.
KIND_BOX = {"big": (0.74, 0.07), "thumb": (0.80, 0.06), "vs": (0.70, 0.07),
            "hd": (0.70, 0.07), "cell": (0.66, 0.06)}
# Per-pilot crop-box overrides: Crystal's wide hair is cut by the narrow 2:3 cell box.
KIND_BOX_FIX = {("crystal", "cell"): (0.47, 0.05)}


def head_box(img: Image.Image) -> tuple[float, float, float]:
    """(centre x, top y, height) of the head from the opaque silhouette: topmost hair row,
    widest extent in the upper part, chin = where the silhouette narrows to the neck
    (head-only sources: the bottom of the image or 1.25 x the head width)."""
    a = img.getchannel("A").point(lambda v: 255 if v > 64 else 0)
    w, h = img.size
    px = a.load()
    spans = []
    for y in range(h):
        xs = [x for x in range(0, w, 2) if px[x, y]]
        spans.append((xs[0], xs[-1]) if len(xs) > w * 0.01 else None)
    y0 = next(y for y in range(h) if spans[y])
    # head width: widest row in the top quarter-ish of the subject
    upper = [spans[y][1] - spans[y][0] for y in range(y0, min(h, y0 + int(h * 0.35))) if spans[y]]
    hw = sorted(upper)[int(len(upper) * 0.8)]
    # neck: narrowest row between 0.8 and 1.6 head widths below the hair
    lo, hi = y0 + int(0.8 * hw), min(h - 1, y0 + int(1.6 * hw))
    chin = None
    if hi > lo:
        rows = [(spans[y][1] - spans[y][0], y) for y in range(lo, hi) if spans[y]]
        if rows:
            mw, my = min(rows)
            if mw < 0.8 * hw:
                chin = my - 0.03 * hw
    if chin is None:
        chin = min(h, y0 + 1.25 * hw)
    hh = chin - y0
    # horizontal centre: centroid of the face rows (middle of the head), not the hair extent
    tot = n = 0
    for y in range(int(y0 + 0.35 * hh), int(y0 + 0.85 * hh)):
        for x in range(0, w, 2):
            if px[x, y]:
                tot += x
                n += 1
    cx = tot / n if n else w / 2
    return cx, float(y0), hh


def normalize(img: Image.Image, fix: dict | None = None) -> Image.Image:
    """Source -> STD x STD standard portrait. fix (framing.json "norm", fractions of the
    source size) overrides the detected head box: {"cx", "top", "h"}, any subset."""
    cx, top, hh = head_box(img)
    if fix:
        cx = fix.get("cx", cx / img.width) * img.width
        top = fix.get("top", top / img.height) * img.height
        hh = fix.get("h", hh / img.height) * img.height
    k = HEAD_H * STD / hh
    out = Image.new("RGBA", (STD, STD), (0, 0, 0, 0))
    scaled = img.resize((round(img.width * k), round(img.height * k)), Image.Resampling.LANCZOS)
    out.paste(scaled, (round(STD / 2 - cx * k), round(HEAD_TOP * STD - top * k)), scaled)
    return out


HEAD_CAP = 0.80  # largest head height share of the crop (uniform up-scale only, never stretching)
BAND_FADE = 48  # px (norm canvas) of soft alpha gradient from the bust edge into the flat backdrop band


def bust_bottom(norm: Image.Image) -> int:
    """Lowest row of the bust: last row at least half as wide as the widest row below the head."""
    a = norm.getchannel("A").point(lambda v: 255 if v > 64 else 0)
    w, h = a.size
    px = a.load()
    cnt = [sum(1 for x in range(0, w, 2) if px[x, y]) * 2 for y in range(h)]
    top = int(HEAD_BOTTOM * STD)
    bbox_bottom = a.getbbox()[3]
    if bbox_bottom <= top + 10:  # head-only source: nothing below the head box
        return bbox_bottom
    widest = max(cnt[top:], default=0)
    return max((y for y in range(top, h) if cnt[y] >= 0.5 * widest), default=h - 1) + 1


FACE_KINDS = {"cell", "hd"}  # kinds that follow framing.json "face" (face centred in the crop)


def source_right(img: Image.Image, fix: dict | None = None) -> float:
    """Right edge of the source drawing on the normalized canvas (px)."""
    cx, _, hh = head_box(img)
    if fix:
        cx = fix.get("cx", cx / img.width) * img.width
        hh = fix.get("h", hh / img.height) * img.height
    k = HEAD_H * STD / hh
    return STD / 2 - cx * k + img.width * k


def crop_plan(norm: Image.Image, w: int, h: int, kind: str, name: str = "",
              face_x: float | None = None, max_right: float | None = None) -> dict:
    """Uniform scale only. Start from the standard head share f; while the bust ends above
    the crop bottom, grow f (same factor on x and y) up to HEAD_CAP. Whatever is still
    missing below the bust is a flat backdrop band (band px in norm-canvas px)."""
    f, m = KIND_BOX_FIX.get((name, kind), KIND_BOX[kind])
    bb = bust_bottom(norm)
    cap = max(f, HEAD_CAP)
    while True:
        ch = HEAD_H * STD / f
        top = HEAD_TOP * STD - m * ch
        if top + ch <= bb or f >= cap:
            break
        f = min(f + 0.005, cap)
    cw = ch * w / h
    left = STD / 2 - cw / 2
    if face_x is not None:  # slide the crop window right (image left) so the face is centred
        left = face_x * STD - cw / 2
        if max_right is not None:  # but never past the source's right edge (no empty band)
            left = max(STD / 2 - cw / 2, min(left, max_right - cw))  # never left of the default window
    return {"f": f, "top": top, "ch": ch, "cw": cw, "left": left, "bb": bb,
            "band": max(0, round(top + ch - bb)), "scale": ch / (h * SCALE)}


def add_band(norm: Image.Image, bb: int, bottom: int, colour: tuple) -> Image.Image:
    """Extend the canvas below the bust edge with a flat backdrop colour; alpha fades in over
    BAND_FADE px so the bust edge melts into it. No source pixels are moved or resampled."""
    out = Image.new("RGBA", (STD, max(STD, bottom + 4)), (0, 0, 0, 0))
    out.paste(norm.crop((0, 0, STD, min(bb, STD))), (0, 0))
    solid = Image.new("RGBA", (STD, out.height - bb), colour + (255,))
    ramp = Image.linear_gradient("L").resize((1, BAND_FADE)).resize((STD, BAND_FADE))  # 0 -> 255
    alpha = Image.new("L", solid.size, 255)
    alpha.paste(ramp, (0, 0))
    solid.putalpha(alpha)
    # only where the bust itself is transparent
    out.alpha_composite(solid, (0, bb))
    return out


def std_crop(norm: Image.Image, w: int, h: int, kind: str, name: str = "",
             colour: tuple = (24, 24, 28), face_x: float | None = None,
             max_right: float | None = None) -> Image.Image:
    pl = crop_plan(norm, w, h, kind, name, face_x, max_right)
    if pl["band"] > 0:
        norm = add_band(norm, pl["bb"], round(pl["top"] + pl["ch"]), colour)
    left, top, cw, ch = pl["left"], pl["top"], pl["cw"], pl["ch"]
    return norm.crop((round(left), round(top), round(left + cw), round(top + ch))).resize(
        (w * SCALE, h * SCALE), Image.Resampling.LANCZOS)


def backdrop_colour(src: Image.Image) -> tuple:
    """Average RGB of the opaque corner patches of the raw source (before background removal)."""
    px = []
    n = 24
    for x0, y0 in ((0, 0), (src.width - n, 0), (0, src.height - n), (src.width - n, src.height - n)):
        for p in src.crop((x0, y0, x0 + n, y0 + n)).getdata():
            if p[3] > 200:
                px.append(p[:3])
    if not px:
        return (24, 24, 28)
    return tuple(round(sum(c[i] for c in px) / len(px)) for i in range(3))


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
    only = set(a for a in sys.argv[1:] if not a.startswith("--"))  # optional: kinds to rebuild (e.g. hd cell); default = all
    # --pilot=jacob,akari rebuilds only those slugs (other pilots' crops are left untouched)
    pilots = set(",".join(a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--pilot=")).split(",")) - {""}
    for old in DST.glob("*.png"):
        if pilots and old.stem.rsplit("_", 1)[0] not in pilots:
            continue
        if not only or old.stem.rsplit("_", 1)[-1] in only:
            old.unlink()
    overrides = json.loads(OVERRIDES.read_text()) if OVERRIDES.exists() else {}
    roster = ORIGINAL_SLUGS | {p["slug"] for p in json.loads((ROOT / "data/pilots/omf2100_pilots.json").read_text())["pilots"]
                               if not p.get("opponent_only")}  # opponent_only (Akari): 'vs' crop only, like the TRN opponents
    for f in sorted(p for p in SRC.glob("*.png") if not p.name.startswith("_")):  # _guide.png = drawing overlay
        if pilots and slug(f.stem) not in pilots:
            continue
        raw = Image.open(f).convert("RGBA")
        colour = backdrop_colour(raw)
        img = remove_solid_background(raw)
        ov = overrides.get(slug(f.stem), {})
        norm = normalize(img, ov.get("norm"))
        face_x = ov.get("face", {}).get("x")  # face centre as a fraction of the normalized canvas
        max_right = source_right(img, ov.get("norm"))
        if "--sheet" in sys.argv:
            NORM_DIR.mkdir(parents=True, exist_ok=True)
            norm.save(NORM_DIR / f"{slug(f.stem)}.png")
        for kind, (w, h, span) in TARGETS.items():
            if only and kind not in only:
                continue
            if kind in MELEE_KINDS and slug(f.stem) not in roster:
                continue
            fx = face_x if kind in FACE_KINDS else None
            crop = std_crop(norm, w, h, kind, slug(f.stem), colour, fx, max_right)
            crop.save(DST / f"{slug(f.stem)}_{kind}.png", optimize=True)
        print(f.name, "->", slug(f.stem))


if __name__ == "__main__":
    main()
