"""Katana head close-up: 8x sprite | Blender mechlab render | 55% blend | diff, views 0,3,5,10, plus bbox numbers.

    uv run -q --no-project --with numpy --with pillow python tools/comparison/katana_head_sheet.py <out.png>

Reads reference/local/turntable/katana/c*.png (sprite) and build/katana/mech/m*.png (Blender render with the exact
MECHLAB camera). Window = absolute MECHLAB rows 0-19, columns axis +-17. Prints per view the sprite/model bbox, the
horn tip row (min row of S-coloured sprite pixels / model pixels), front width and side depth (px, sprite minus model).
Contains originals: keep local.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "reference/local/turntable/katana"
REN = ROOT / "build/katana/mech"
AX = 155
R0, R1, C0, C1 = 0, 19, AX - 17, AX + 17
VIEWS = (0, 3, 5, 10)
SC = 8


def masks(k):
    meta = json.loads((SRC / f"f{k:02d}.json").read_text())
    sp = Image.open(SRC / f"c{k:02d}.png").convert("RGBA")
    full = Image.new("RGBA", (320, 200), (0, 0, 0, 0))
    full.alpha_composite(sp, (meta["x"], meta["y"]))
    md = Image.open(REN / f"m{k:02d}.png").convert("RGBA").resize((320, 200), Image.BOX)
    return full.crop((C0, R0, C1, R1)), md.crop((C0, R0, C1, R1))


def bbox(m):
    ys, xs = np.nonzero(m)
    return (int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())) if len(xs) else None


def main():
    out = sys.argv[1]
    tiles = []
    for k in VIEWS:
        sa, md = masks(k)
        ms, mm = np.asarray(sa)[:, :, 3] > 40, np.asarray(md)[:, :, 3] > 127
        bs, bm = bbox(ms), bbox(mm)
        iou = (ms & mm).sum() / max((ms | mm).sum(), 1)
        print(f"view {k:2d} IoU {iou:.3f} sprite bbox {bs} model bbox {bm}  "
              f"top(sprite-model) {bs[1] - bm[1]:+d}  width {bs[2] - bs[0] + 1}/{bm[2] - bm[0] + 1} "
              f"(d {(bs[2] - bs[0]) - (bm[2] - bm[0]):+d})  height {bs[3] - bs[1] + 1}/{bm[3] - bm[1] + 1}  "
              f"area {int(ms.sum())}/{int(mm.sum())}")
        bg = Image.new("RGBA", sa.size, (40, 40, 46, 255))
        a = bg.copy(); a.alpha_composite(sa)
        b = bg.copy(); b.alpha_composite(md)
        s2 = sa.copy(); s2.putalpha(Image.fromarray((np.asarray(sa)[:, :, 3] * 0.55).astype(np.uint8)))
        o = b.copy(); o.alpha_composite(s2)
        dif = np.zeros(ms.shape + (3,), np.uint8); dif[:] = (30, 30, 34)
        dif[ms & mm] = (230, 210, 40); dif[ms & ~mm] = (220, 40, 40); dif[mm & ~ms] = (40, 200, 60)
        w, h = sa.size
        t = Image.new("RGB", (w * 4 + 12, h + 1), (20, 20, 24))
        for i, im in enumerate((a, b, o, Image.fromarray(dif))):
            t.paste(im.convert("RGB"), (i * (w + 4), 0))
        t = t.resize((t.width * SC, t.height * SC), Image.NEAREST)
        ImageDraw.Draw(t).text((4, 2), f"view {k} {k * 18}deg IoU {iou:.3f}", fill=(255, 255, 0))
        tiles.append(t)
    sheet = Image.new("RGB", (tiles[0].width, sum(t.height + 4 for t in tiles)), (10, 10, 12))
    y = 0
    for t in tiles:
        sheet.paste(t, (0, y)); y += t.height + 4
    sheet.save(out)


main()
