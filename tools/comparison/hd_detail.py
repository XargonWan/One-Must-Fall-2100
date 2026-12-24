"""HD detail close-ups: HD remastered MECHLAB frame | Blender model (mechlab_render.py, exact MECHLAB camera) | blend.

    uv run -q --no-project --with pillow python tools/comparison/hd_detail.py <har> <mech_render_dir> <out.png> \
        <views e.g. 0,3,5,10> [--zoom r0,r1[,c0,c1]] [--halfw W] [--px 3]

Both images are at 4x the native 320x200 MECHLAB screen (extract_hd_reference.py resamples the HD art to 4x of the
native sprite; mechlab_render.py renders 1280x800), so they line up pixel for pixel without any rescale. --zoom takes
NATIVE rows of the FRONT frame f00 (same numbers as f00.json, converted per view through the screen y) and
optional cols of each view's own frame; --px is the extra upscale
of the crop. HD art is LOCAL REFERENCE ONLY: the output stays in build/ or the scratch dir, never commit it.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]


def main() -> None:
    a = [x for x in sys.argv[1:]]
    opt = {}
    for k in ("--zoom", "--px", "--halfw"):
        if k in a:
            i = a.index(k)
            opt[k] = a[i + 1]
            del a[i:i + 2]
    har, rdir, out, views = a[0], Path(a[1]), a[2], [int(v) for v in a[3].split(",")]
    px = float(opt.get("--px", 2))
    rows = []
    f0 = json.loads((ROOT / f"reference/local/turntable/{har}/f00.json").read_text())
    for k in views:
        f = json.loads((ROOT / f"reference/local/turntable/{har}/f{k:02d}.json").read_text())
        hd = Image.open(ROOT / f"reference/local/hd/{har}/turntable/f{k:02d}.png").convert("RGBA")
        rend = Image.open(rdir / f"m{k:02d}.png").convert("RGBA")
        x0, y0 = f["x"] * 4, f["y"] * 4
        model = rend.crop((x0, y0, x0 + hd.width, y0 + hd.height))
        z = [float(v) for v in opt["--zoom"].split(",")] if "--zoom" in opt else []
        # rows are FRONT-frame (f00) rows, converted through the screen so every view crops the same body band
        dy = f0["y"] - f["y"]
        r0, r1 = (z[0] + dy, z[1] + dy) if z else (0, f["h"])
        c0, c1 = (z[2], z[3]) if len(z) == 4 else (0, f["w"])
        if "--halfw" in opt:  # columns centred on the turntable axis (screen x ~155.3, same in every view)
            hw = float(opt["--halfw"])
            c0, c1 = 155.3 - f["x"] - hw, 155.3 - f["x"] + hw
        box = (int(c0 * 4), int(r0 * 4), int(c1 * 4), int(r1 * 4))
        tiles = []
        bg = Image.new("RGBA", hd.size, (34, 34, 40, 255))
        hd_c = Image.alpha_composite(bg, hd).crop(box)
        mo_c = Image.alpha_composite(bg, model).crop(box)
        tiles = [hd_c, mo_c, Image.blend(hd_c, mo_c, 0.5)]
        w, h = int(hd_c.width * px), int(hd_c.height * px)
        row = Image.new("RGB", (3 * w + 20, h + 14), (20, 20, 24))
        for i, t in enumerate(tiles):
            row.paste(t.resize((w, h), Image.NEAREST if px >= 1 else Image.LANCZOS).convert("RGB"), (i * (w + 10), 14))
        ImageDraw.Draw(row).text((2, 1), f"{har} f{k:02d}  HD | model | blend", fill=(230, 230, 90))
        rows.append(row)
    W = max(r.width for r in rows)
    sheet = Image.new("RGB", (W, sum(r.height for r in rows)), (20, 20, 24))
    y = 0
    for r in rows:
        sheet.paste(r, (0, y))
        y += r.height
    if sheet.width > 1800:
        sheet = sheet.resize((1800, int(sheet.height * 1800 / sheet.width)), Image.LANCZOS)
    sheet.save(out)
    print(out, sheet.size)


if __name__ == "__main__":
    main()
