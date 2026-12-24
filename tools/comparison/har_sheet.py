"""Per-view acceptance sheet: SPRITE | [HD] | MODEL (sprite colours) | 50% BLEND | CHANNEL DIFF.

    uv run -q --no-project --with pillow python tools/comparison/har_sheet.py <har> <mech_render_dir> <out.png> \
        [views=0,3,5,10,15] [--zoom r0,r1] [--px 1]

All tiles are 4x the native 320x200 MECHLAB screen and line up pixel for pixel (mechlab_render.py uses the exact
MECHLAB camera), cropped to the sprite's frame. The model render's preview paint is classified per pixel into its
paint channel (P red, S cream, T blue, # metal, W white) and recoloured with the sprite's mean colour of that
channel, modulated by the render's shading, so the blend compares SHAPE and COLOUR REGIONS, not the preview palette.
Diff map: grey = same channel, red = sprite only, green = model only, magenta = both but a different channel.
The header line of each row gives the per-channel mismatch (% of the sprite's pixels of that channel).
Contains original art: keep the output in build/ or the scratch dir, never commit it.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
CH_COL = {"P": (230, 40, 40), "S": (230, 210, 120), "T": (60, 110, 230), "#": (150, 150, 150), "W": (255, 255, 255)}


def classify(r: int, g: int, b: int) -> str:
    m = max(r, g, b, 1)
    if m > 200 and min(r, g, b) > 0.85 * m:
        return "W"
    if r > 1.7 * g and r > 1.7 * b:
        return "P"
    if b > 1.15 * r and b >= g:
        return "T"
    if r > 1.07 * b and g > 1.03 * b:
        return "S"
    return "#"


def main() -> None:
    a = list(sys.argv[1:])
    opt = {}
    for k in ("--zoom", "--px"):
        if k in a:
            i = a.index(k)
            opt[k] = a[i + 1]
            del a[i:i + 2]
    har, rdir, out = a[0], Path(a[1]), a[2]
    views = [int(v) for v in (a[3] if len(a) > 3 else "0,3,5,10,15").split(",")]
    px = float(opt.get("--px", 1))
    tt = ROOT / f"reference/local/turntable/{har}"
    f0 = json.loads((tt / "f00.json").read_text())
    rows, summary = [], []
    for k in views:
        f = json.loads((tt / f"f{k:02d}.json").read_text())
        W, H = f["w"], f["h"]
        spr = Image.open(tt / f"c{k:02d}.png").convert("RGBA")  # channel-coloured sprite (default scheme)
        letters = f["rows"]
        rend = Image.open(rdir / f"m{k:02d}.png").convert("RGBA")
        x0, y0 = f["x"] * 4, f["y"] * 4
        model = rend.crop((x0, y0, x0 + W * 4, y0 + H * 4))
        spr4 = spr.resize((W * 4, H * 4), Image.NEAREST)
        # sprite mean colour per channel
        acc: dict[str, list[int]] = {}
        sp = spr.load()
        for y in range(H):
            for x in range(W):
                c = letters[y][x]
                if c != "." and sp[x, y][3]:
                    t = acc.setdefault(c, [0, 0, 0, 0])
                    for i in range(3):
                        t[i] += sp[x, y][i]
                    t[3] += 1
        mean = {c: tuple(v[i] // max(v[3], 1) for i in range(3)) for c, v in acc.items()}
        mp = model.load()
        recol = Image.new("RGBA", model.size, (0, 0, 0, 0))
        rp = recol.load()
        diff = Image.new("RGB", model.size, (24, 24, 28))
        dp = diff.load()
        cnt = {c: [0, 0] for c in "PSTW#"}
        out_s = out_m = 0
        for y in range(H * 4):
            for x in range(W * 4):
                r, g, b, al = mp[x, y]
                mc = classify(r, g, b) if al > 128 else "."
                sc = letters[y // 4][x // 4]
                if mc != ".":
                    base = mean.get(mc, CH_COL[mc])
                    lum = max(r, g, b) / {"P": 115, "S": 185, "T": 95, "#": 80, "W": 255}[mc]
                    lum = max(0.45, min(1.35, lum))
                    rp[x, y] = tuple(min(255, int(v * lum)) for v in base) + (255,)
                if sc != ".":
                    cnt.setdefault(sc, [0, 0])[0] += 1
                if sc == "." and mc == ".":
                    continue
                if sc == ".":
                    dp[x, y] = (40, 220, 60)
                    out_m += 1
                elif mc == ".":
                    dp[x, y] = (230, 40, 40)
                    out_s += 1
                elif mc != sc and not (sc == "#" and mc in "#W") and not (sc == "W" and mc == "W"):
                    dp[x, y] = (230, 40, 230)
                    cnt[sc][1] += 1
                else:
                    dp[x, y] = (95, 95, 100)
        bg = Image.new("RGBA", model.size, (34, 34, 40, 255))
        s_c = Image.alpha_composite(bg, spr4)
        m_c = Image.alpha_composite(bg, recol)
        tiles = [s_c]
        hdp = ROOT / f"reference/local/hd/{har}/turntable/f{k:02d}.png"
        if hdp.exists():
            tiles.append(Image.alpha_composite(bg, Image.open(hdp).convert("RGBA").resize(model.size)))
        tiles += [m_c, Image.blend(s_c, m_c, 0.5), diff.convert("RGBA")]
        z = [float(v) for v in opt["--zoom"].split(",")] if "--zoom" in opt else []
        dy = f0["y"] - f["y"]
        box = (0, int((z[0] + dy) * 4), W * 4, int((z[1] + dy) * 4)) if z else (0, 0, W * 4, H * 4)
        tiles = [t.crop(box) for t in tiles]
        w, h = int(tiles[0].width * px), int(tiles[0].height * px)
        row = Image.new("RGB", (len(tiles) * (w + 8), h + 16), (20, 20, 24))
        for i, t in enumerate(tiles):
            row.paste(t.resize((w, h), Image.NEAREST).convert("RGB"), (i * (w + 8), 16))
        tot = sum(v[0] for v in cnt.values()) or 1
        mis = " ".join(f"{c}:{100 * v[1] / v[0]:.0f}%" for c, v in cnt.items() if v[0] > 20)
        line = (f"{har} f{k:02d} sprite|{'HD|' if hdp.exists() else ''}model|blend|diff  "
                f"spr-only {100 * out_s / tot:.0f}% mod-only {100 * out_m / tot:.0f}% ch-mismatch {mis}")
        ImageDraw.Draw(row).text((2, 2), line, fill=(230, 230, 90))
        rows.append(row)
        summary.append(line)
    W2 = max(r.width for r in rows)
    sheet = Image.new("RGB", (W2, sum(r.height for r in rows)), (20, 20, 24))
    yy = 0
    for r in rows:
        sheet.paste(r, (0, yy))
        yy += r.height
    sheet.save(out)
    print("\n".join(summary))
    print("sheet", out, sheet.size)


if __name__ == "__main__":
    main()
