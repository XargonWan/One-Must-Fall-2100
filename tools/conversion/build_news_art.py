#!/usr/bin/env python3
"""Build the HD newsroom assets from the owner's art in art_source/news/.

Inputs (owner art): 'Retro Cyberpunk Newsroom Set.png' (studio, TV screen top right),
'news reporter.png' (anchor, RGBA), 'eyes.png' (10 single eyes = 5 left/right pairs),
'mouth.png' (12 mouth shapes, 2 rows of 6).

Outputs in assets/ui/news/:
  set.webp                 studio background
  reporter.webp            anchor with the drawn eyes and mouth painted out (inpainted skin)
  eyes_<n>.webp            opaque face patches for eye pair n (0 open, 1 narrowed, 2 closed,
                           3 narrowed, 4 open wide), hair restored on top
  mouth_<n>.webp           opaque face patches for mouth shape n (0..11)
  news_art.json            patch rects (reporter px), TV screen rect (set px), viseme map

Sheets are sliced by alpha bounding boxes. Eye placement and scale were found by masked SSD
template matching of the open pair against the base face (--match reruns it); the mouth uses
the closed shape's match and keeps each frame's offset from its sheet row centre.

Run: env -u PYTHONPATH -u VIRTUAL_ENV uv run -q --no-project --with pillow --with numpy \
     --with scipy python tools/conversion/build_news_art.py [--sheet out.png]
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / 'art_source/news'
OUT = ROOT / 'assets/ui/news'

EYE_SCALE = 0.825
EYE_POS = [(477, 399), (692, 399)]          # top-left of the placed open pair (match result)
MOUTH_SCALE = 0.38
MOUTH_CENTRE = (663, 636)                   # centre of the placed closed mouth (match result)
BROW_CUT = 0.30
EYE_PATCH = (440, 360, 880, 500)            # x0, y0, x1, y1 in reporter px
MOUTH_PATCH = (590, 580, 740, 700)
REPORTER_W = 900                            # shipped reporter width (source 1281)
# Eye pair order in eyes.png (pairs of image-left/right eye).
EYE_NAMES = ['open', 'narrow', 'closed', 'narrow2', 'wide']
# Mouth shapes (inspected): 0 closed relaxed, 1 slightly open teeth, 2 mid open, 3 open,
# 4 wide open (A), 5 round (O/U), 6 big open, 7 open smile (E), 8 wide teeth (I/Y),
# 9 teeth slit (F/V), 10 nearly closed (transition), 11 lips pressed (M/B/P).
VISEMES = {
    'rest': 0, 'A': 4, 'E': 7, 'I': 8, 'O': 5, 'U': 5, 'Y': 8,
    'MBP': 11, 'FV': 9, 'LTDNS': 1, 'RW': 5, 'other': 2, 'trans': 10,
}
# Studio TV screen (inner black area) in set px, measured by find_tv().
SET_W = 1589


def items(name):
    im = Image.open(SRC / name).convert('RGBA')
    a = np.asarray(im)[:, :, 3] > 16
    lab, _ = ndimage.label(ndimage.binary_dilation(a, iterations=3))
    boxes = []
    for s in ndimage.find_objects(lab):
        b = (s[1].start, s[0].start, s[1].stop, s[0].stop)
        if (b[2] - b[0]) * (b[3] - b[1]) > 400:
            boxes.append(b)
    boxes.sort(key=lambda b: (b[1] // 200, b[0]))
    return im, boxes


def scaled(im, box, s):
    t = im.crop(box)
    return t.resize((max(1, round(t.width * s)), max(1, round(t.height * s))), Image.LANCZOS)


def brow_cut(t):
    """Fade out the frame's eyebrow (top ~third): the base face keeps its own brow and the hair
    bangs that fall over it, so only lids/eye are replaced."""
    a = np.asarray(t).copy()
    h = a.shape[0]
    ramp = np.clip((np.arange(h) / h - BROW_CUT) / 0.12, 0.0, 1.0)
    a[:, :, 3] = (a[:, :, 3] * ramp[:, None]).astype(np.uint8)
    return Image.fromarray(a, 'RGBA')


def find_tv(bg):
    """Largest near-black connected area = TV screen."""
    a = np.asarray(bg.convert('RGB')).astype(int)
    dark = a.sum(axis=2) < 40
    lab, n = ndimage.label(dark)
    sizes = ndimage.sum(dark, lab, range(1, n + 1))
    k = int(np.argmax(sizes)) + 1
    s = ndimage.find_objects(lab)[k - 1]
    return [s[1].start, s[0].start, s[1].stop - s[1].start, s[0].stop - s[0].start]


def hair_mask(rgb):
    r, g, b = rgb[..., 0].astype(int), rgb[..., 1].astype(int), rgb[..., 2].astype(int)
    lum = (r * 3 + g * 6 + b) / 10
    return (r > g + 12) & (g >= b - 5) & (lum < 125) & (lum > 25)


def placements():
    e, eb = items('eyes.png')
    m, mb = items('mouth.png')
    eyes = []
    for p in range(5):
        pair = []
        for k in range(2):
            t = brow_cut(scaled(e, eb[p * 2 + k], EYE_SCALE))
            # keep each eye's offset relative to the open frame (same row top in the sheet)
            dy = round((eb[p * 2 + k][1] - eb[k][1]) * EYE_SCALE)
            dx = round(((eb[p * 2 + k][2] - eb[p * 2 + k][0]) - (eb[k][2] - eb[k][0])) * EYE_SCALE / -2)
            pair.append((t, (EYE_POS[k][0] + dx, EYE_POS[k][1] + dy)))
        eyes.append(pair)
    rows = [mb[:6], mb[6:]]
    mouths = []
    ref = mb[0]
    for ri, row in enumerate(rows):
        cy = sum((b[1] + b[3]) / 2 for b in row) / len(row)
        for b in row:
            t = scaled(m, b, MOUTH_SCALE)
            ox = MOUTH_CENTRE[0] - t.width / 2
            # row-relative vertical offset, anchored so the closed shape sits on the match
            row0cy = sum((bb[1] + bb[3]) / 2 for bb in rows[0]) / 6
            dy = ((b[1] + b[3]) / 2 - cy) - ((ref[1] + ref[3]) / 2 - row0cy)
            oy = MOUTH_CENTRE[1] + dy * MOUTH_SCALE - t.height / 2
            mouths.append((t, (round(ox), round(oy))))
    return eyes, mouths


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    rep = Image.open(SRC / 'news reporter.png').convert('RGBA')
    base = np.asarray(rep).copy()
    eyes, mouths = placements()
    h, w = base.shape[:2]
    rgb = base[..., :3]
    hair = hair_mask(rgb)
    # paint out the drawn eyes (whites/iris/lashes) and mouth
    mask = np.zeros((h, w), bool)
    for t, (x, y) in eyes[0]:
        a = np.asarray(t)[:, :, 3] > 40
        mask[y:y + a.shape[0], x:x + a.shape[1]] |= a
    x0, y0, x1, y1 = EYE_PATCH
    reg = np.zeros((h, w), bool)
    reg[y0:y1, x0:x1] = True
    mask = ndimage.binary_dilation(mask, iterations=10) & reg
    mm = np.zeros((h, w), bool)
    for t, (x, y) in [mouths[0]]:
        a = np.asarray(t)[:, :, 3] > 40
        mm[y:y + a.shape[0], x:x + a.shape[1]] |= a
    r_, g_, b_ = [rgb[..., i].astype(int) for i in range(3)]
    lips = (r_ > 140) & (r_ - g_ > 45) & (r_ - b_ > 45)
    teeth = (r_ > 200) & (g_ > 200) & (b_ > 190)
    dark = (r_ + g_ + b_) < 200
    x0, y0, x1, y1 = MOUTH_PATCH
    mreg = np.zeros((h, w), bool)
    mreg[y0 + 8:y1 - 25, x0 + 15:x1 - 15] = True
    mm = ndimage.binary_dilation(mm | ((lips | teeth | dark) & mreg), iterations=5) & mreg
    eye_mask = mask.copy()
    mask |= mm
    # bangs = hair components reaching the top of the eye patch; they stay in front of the eyes
    lab, _ = ndimage.label(hair & reg)
    top = set(np.unique(lab[EYE_PATCH[1], EYE_PATCH[0]:EYE_PATCH[2]])) - {0}
    bangs = np.isin(lab, list(top))
        # skin fill by normalized convolution over bright skin pixels only, so dark lashes, brows and
    # hair at the mask border do not bleed into the patch (cv2.inpaint smeared them)
    lum = rgb.astype(np.float32) @ np.array([0.3, 0.6, 0.1], np.float32)
    wgt = ((~mask) & (lum > 150) & ~hair).astype(np.float32)
    clean = rgb.copy()
    done = np.zeros_like(mask)
    for sigma in (6, 14, 30):
        num = np.stack([ndimage.gaussian_filter(rgb[..., c].astype(np.float32) * wgt, sigma) for c in range(3)], -1)
        den = ndimage.gaussian_filter(wgt, sigma)[..., None]
        fill = np.where(den > 1e-3, num / np.maximum(den, 1e-6), 0)
        sel = mask & (den[..., 0] > 0.05) & ~done
        clean[sel] = fill[sel].astype(np.uint8)
        done |= sel
    out = base.copy()
    out[..., :3] = clean
    clean_im = Image.fromarray(out, 'RGBA')
    # owner: eyebrows were cut by the erase patch -> keep the base face's own brows in front
    # (dark strokes above the open-eye frames inside the erase mask)
    eye_top = min(y for _t, (_x, y) in eyes[0])
    rows = np.arange(h)[:, None]
    brows = mask & (lum < 120) & (rows < eye_top + 4) & ~bangs
    brows = ndimage.binary_dilation(brows, iterations=1) & mask
    hair_im = Image.fromarray(np.where(((bangs | brows) & mask)[..., None], base, 0).astype(np.uint8), 'RGBA')
    scale = REPORTER_W / w

    def save(im, name, q=88):
        im.save(OUT / name, 'WEBP', quality=q, method=6)

    def shrink(im):
        return im.resize((max(1, round(im.width * scale)), max(1, round(im.height * scale))), Image.LANCZOS)

    clean_im.alpha_composite(hair_im)
    # shipped base keeps its own drawn (open) eyes, so the open state is pixel-identical to the
    # owner art; only the mouth is painted out (mouth patches are always drawn over it)
    rep_out = base.copy()
    rep_out[mm] = np.asarray(clean_im)[mm]
    save(shrink(Image.fromarray(rep_out, 'RGBA')), 'reporter.webp')
    meta = {'reporter_size': [REPORTER_W, round(h * scale)], 'eyes': [], 'mouths': []}

    def patch(rect, layers, restore_hair):
        im = clean_im.copy()
        for t, pos in layers:
            im.alpha_composite(t, pos)
        if restore_hair:
            im.alpha_composite(hair_im)
        return im.crop(rect)

    sx = lambda r: [round(r[0] * scale), round(r[1] * scale), round((r[2] - r[0]) * scale), round((r[3] - r[1]) * scale)]
    ex0, ey0, ex1, ey1 = EYE_PATCH
    for i, pair in enumerate(eyes):
        p = patch(EYE_PATCH, pair, True)
        # feathered alpha: base eyes erased + this frame's own pixels; outside the erase mask the
        # patch equals the base, so the soft edge never shows a seam
        fm = eye_mask.copy()
        for t, (x, y) in pair:
            a = np.asarray(t)[:, :, 3] > 8
            fm[y:y + a.shape[0], x:x + a.shape[1]] |= a
        fm = ndimage.gaussian_filter(ndimage.binary_dilation(fm, iterations=3).astype(np.float32), 2.0)
        pa = np.asarray(p).copy()
        pa[:, :, 3] = (np.clip(fm[ey0:ey1, ex0:ex1] * 1.6, 0, 1) * 255).astype(np.uint8)
        save(shrink(Image.fromarray(pa, 'RGBA')), 'eyes_%d.webp' % i, 92)
    for i, mo in enumerate(mouths):
        p = patch(MOUTH_PATCH, [mo], False)
        save(shrink(p), 'mouth_%d.webp' % i)
    meta['eye_rect'] = sx(EYE_PATCH)
    meta['mouth_rect'] = sx(MOUTH_PATCH)
    meta['eye_names'] = EYE_NAMES
    meta['visemes'] = VISEMES
    bg = Image.open(SRC / 'Retro Cyberpunk Newsroom Set.png').convert('RGB')
    meta['set_size'] = list(bg.size)
    meta['tv_rect'] = find_tv(bg)
    bg.save(OUT / 'set.webp', 'WEBP', quality=85, method=6)
    (OUT / 'news_art.json').write_text(json.dumps(meta, indent=1) + '\n')
    print(json.dumps({k: meta[k] for k in ('eye_rect', 'mouth_rect', 'tv_rect', 'reporter_size')}))
    if '--sheet' in sys.argv:
        dst = sys.argv[sys.argv.index('--sheet') + 1]
        tiles = [rep.crop(EYE_PATCH), clean_im.crop(EYE_PATCH)] + [patch(EYE_PATCH, e_, True) for e_ in eyes]
        mt = [rep.crop(MOUTH_PATCH), clean_im.crop(MOUTH_PATCH)] + [patch(MOUTH_PATCH, [m_], False) for m_ in mouths]
        ew, eh = tiles[0].size
        mw, mh = mt[0].size
        sheet = Image.new('RGBA', (ew * 2 + mw * 2, max(eh * 4, mh * 7)), (40, 40, 40, 255))
        for i, t in enumerate(tiles):
            sheet.alpha_composite(t, ((i % 2) * ew, (i // 2) * eh))
        for i, t in enumerate(mt):
            sheet.alpha_composite(t, (ew * 2 + (i % 2) * mw, (i // 2) * mh))
        sheet.save(dst)


if __name__ == '__main__':
    main()
