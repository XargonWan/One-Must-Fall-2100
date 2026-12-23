"""Fight pose check: sprite | yawed model render | overlay (55% sprite over model), several frames, large.

    uv run -q --no-project --with pillow python tools/comparison/pose_sheet.py <har> <har_id> <out.png> m:f[,m:f...] [height=300]

Reads reference/local/hars/<id>/channels/mMM_fFF.png and build/<har>/p3d_m<M>_f<F>.png (render_pose3d.py).
Contains originals: keep local.
"""
import sys

from PIL import Image, ImageDraw

har, hid, out, picks = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
H = int(sys.argv[5]) if len(sys.argv) > 5 else 300
tiles = []
for mf in picks.split(","):
    m, f = (int(v) for v in mf.split(":"))
    sp = Image.open(f"reference/local/hars/{hid}/channels/m{m:02d}_f{f:02d}.png").convert("RGBA")
    md = Image.open(f"build/{har}/p3d_m{m}_f{f}.png").convert("RGBA")
    w = max(1, sp.width * H // sp.height)
    sp = sp.resize((w, H), Image.NEAREST)
    md = md.resize((w, H), Image.LANCZOS)
    bg = Image.new("RGBA", (w, H), (30, 30, 38, 255))
    a, b = bg.copy(), bg.copy()
    a.alpha_composite(sp)
    b.alpha_composite(md)
    ov = b.copy()
    s2 = sp.copy()
    s2.putalpha(s2.getchannel("A").point(lambda v: v * 55 // 100))
    ov.alpha_composite(s2)
    t = Image.new("RGB", (3 * w + 16, H + 16), (18, 18, 22))
    for i, im in enumerate((a, b, ov)):
        t.paste(im.convert("RGB"), (i * (w + 8), 16))
    ImageDraw.Draw(t).text((2, 2), f"m{m} f{f}: sprite | model | overlay", fill=(255, 255, 0))
    tiles.append(t)
sheet = Image.new("RGB", (sum(t.width + 10 for t in tiles), max(t.height for t in tiles)), (10, 10, 12))
x = 0
for t in tiles:
    sheet.paste(t, (x, 0))
    x += t.width + 10
sheet.save(out)
print("sheet", out, sheet.size)
