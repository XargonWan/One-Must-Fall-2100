"""Acceptance sheet: HD MECHLAB frame | Blender model (mechlab_render.py, exact camera) | 50% blend | colour diff.

    uv run -q --no-project --with numpy --with pillow python tools/comparison/region_diff.py <har> <mech_dir> <out.png> \
        <views e.g. 0,3,5,10,15> [--bands 0,12,39,47,84]

Like hd_detail.py (same 4x scale, no rescale), plus a per-pixel colour-difference map at native resolution
(both images box-averaged to 1 px; black = same colour, yellow -> red = growing chromaticity distance (shading
removed: rgb / (r+g+b), so lighting differences do not count), magenta = only the
sprite, cyan = only the model) and the mean RGB distance per body band (front f00 rows, converted per view).
The model must be rendered with the HAR's default-scheme preview colours (<har>.json preview_colors) so colour
regions are comparable. HD art is LOCAL REFERENCE ONLY: never commit the output.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]


def main() -> None:
    a = list(sys.argv[1:])
    bands = [0, 12, 39, 47, 84]
    if "--bands" in a:
        i = a.index("--bands")
        bands = [int(v) for v in a[i + 1].split(",")]
        del a[i:i + 2]
    har, rdir, out, views = a[0], Path(a[1]), a[2], [int(v) for v in a[3].split(",")]
    f0 = json.loads((ROOT / f"reference/local/turntable/{har}/f00.json").read_text())
    rows, report = [], []
    for k in views:
        f = json.loads((ROOT / f"reference/local/turntable/{har}/f{k:02d}.json").read_text())
        hd = Image.open(ROOT / f"reference/local/hd/{har}/turntable/f{k:02d}.png").convert("RGBA")
        rend = Image.open(rdir / f"m{k:02d}.png").convert("RGBA")
        x0, y0 = f["x"] * 4, f["y"] * 4
        model = rend.crop((x0, y0, x0 + hd.width, y0 + hd.height))
        bg = Image.new("RGBA", hd.size, (34, 34, 40, 255))
        hd_c, mo_c = Image.alpha_composite(bg, hd), Image.alpha_composite(bg, model)
        H = np.asarray(hd, float).reshape(hd.height // 4, 4, hd.width // 4, 4, 4).mean((1, 3))
        M = np.asarray(model, float).reshape(hd.height // 4, 4, hd.width // 4, 4, 4).mean((1, 3))
        sh, sm = H[..., 3] > 128, M[..., 3] > 128
        # shading-insensitive colour distance: chromaticity (rgb / brightness) scaled to 0-255
        def chroma(X):
            return X[..., :3] / np.maximum(X[..., :3].sum(2, keepdims=True), 1.0) * 255.0
        d = np.linalg.norm(chroma(H) - chroma(M), axis=2)
        img = np.zeros(H.shape[:2] + (3,), np.uint8)
        both = sh & sm
        t = np.clip(d / 60.0, 0, 1)
        img[both] = np.stack([np.clip(t * 2, 0, 1) * 255, np.clip(2 - t * 2, 0, 1) * 255 * (t > 0.25),
                              np.zeros_like(t)], -1)[both].astype(np.uint8)
        img[sh & ~sm] = (255, 0, 255)
        img[sm & ~sh] = (0, 200, 255)
        dm = Image.fromarray(img).resize(hd.size, Image.NEAREST)
        dy = f0["y"] - f["y"]
        txt = []
        for b0, b1 in zip(bands, bands[1:]):
            r0, r1 = max(0, b0 + dy), max(0, b1 + dy)
            m = both[r0:r1]
            u = (sh | sm)[r0:r1]
            if u.sum():
                txt.append(f"r{b0}-{b1}: d{d[r0:r1][m].mean() if m.sum() else 0:.0f} iou{m.sum() / u.sum():.2f}")
        allm = f"all: d{d[both].mean():.0f} iou{both.sum() / (sh | sm).sum():.2f}"
        report.append(f"f{k:02d} {allm} | " + " | ".join(txt))
        tiles = [hd_c, mo_c, Image.blend(hd_c, mo_c, 0.5), dm]
        w, h = hd.size
        row = Image.new("RGB", (4 * w + 30, h + 14), (20, 20, 24))
        for i, tl in enumerate(tiles):
            row.paste(tl.convert("RGB"), (i * (w + 10), 14))
        ImageDraw.Draw(row).text((2, 1), f"{har} f{k:02d}  HD | model | blend | colour diff   {allm}  " +
                                 "  ".join(txt), fill=(230, 230, 90))
        rows.append(row)
    W = max(r.width for r in rows)
    sheet = Image.new("RGB", (W, sum(r.height for r in rows)), (20, 20, 24))
    y = 0
    for r in rows:
        sheet.paste(r, (0, y))
        y += r.height
    if sheet.width > 2400:
        sheet = sheet.resize((2400, int(sheet.height * 2400 / sheet.width)), Image.LANCZOS)
    sheet.save(out)
    print(out, sheet.size)
    print("\n".join(report))


if __name__ == "__main__":
    main()
