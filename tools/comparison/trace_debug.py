"""Trace debug view: sprite (8x) with the current pose's projected skeleton and the traced 2D targets.

    uv run -q --no-project --with numpy --with pillow python tools/comparison/trace_debug.py <har> <move> <frames|all> <out.png> [targets.json]

Model bones are drawn as lines head->child head (near side r = cyan, far side l = magenta, body white), joint
balls as small circles; traced targets (from trace_pose_3d.py --targets) as yellow crosses with the label.
A light model splat (green) is drawn under the sprite outline. Contains originals: keep local.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "blender"))
import har_model as hm  # noqa: E402
import trace_pose_3d as tp  # noqa: E402
import fit_pose_library_3d as fp  # noqa: E402

har, move, frs, out = sys.argv[1:5]
tg = json.loads(Path(sys.argv[5]).read_text()).get(move, {}) if len(sys.argv) > 5 else {}
lib = json.loads((hm.ROOT / f"data/hars/{har}/poses.json").read_text())
spec = hm.load(har)
M = fp.Model(json.loads((hm.ROOT / f"build/{har}/proxy.json").read_text()), lib["yaw_deg"])
tr = tp.Tracer(M)
frames = sorted(lib["poses"][move], key=int) if frs == "all" else frs.split(",")
K = 6
tiles = []
for f in frames:
    ch = hm.load_channels(spec, int(move), int(f))
    W, H = ch["w"], ch["h"]
    pad = 12
    sp = Image.open(hm.ROOT / f"reference/local/hars/{spec['id']}/channels/m{int(move):02d}_f{int(f):02d}.png").convert("RGBA")
    fr = hm.ROOT / f"reference/local/hars/{spec['id']}/frames/m{int(move):02d}_f{int(f):02d}.png"
    if fr.exists() and Image.open(fr).size == sp.size:  # true-colour frame reads better than the channel map
        sp = Image.open(fr).convert("RGBA")
    img = Image.new("RGBA", ((W + 2 * pad) * K, (H + 2 * pad) * K + 14), (24, 24, 28, 255))
    L, off = tr.from_entry(lib["poses"][move][f])
    w = tr.world(L, off)
    P = tr.points(w)
    sx = lambda x: (x - ch["x"] + pad) * K  # noqa: E731
    sy = lambda y: (y - ch["y"] + pad) * K  # noqa: E731
    m = np.zeros(((H + 2 * pad), (W + 2 * pad)), bool)
    px = np.floor(P[:, 0] - ch["x"] + pad).astype(int)
    py = np.floor(-P[:, 2] - ch["y"] + pad).astype(int)
    ok = (px >= 0) & (px < W + 2 * pad) & (py >= 0) & (py < H + 2 * pad)
    m[py[ok], px[ok]] = True
    g = np.zeros((m.shape[0], m.shape[1], 4), np.uint8)
    g[m] = (40, 120, 50, 255)
    img.alpha_composite(Image.fromarray(g).resize((m.shape[1] * K, m.shape[0] * K), Image.NEAREST), (0, 0))
    s2 = sp.resize((W * K, H * K), Image.NEAREST)
    s2.putalpha(s2.getchannel("A").point(lambda v: v * 85 // 100))
    img.alpha_composite(s2, (pad * K, pad * K))
    d = ImageDraw.Draw(img)
    for c in range(0, max(W, H) + 1, 5):  # sprite pixel grid (col/row labels every 10)
        gc = (70, 70, 80) if c % 10 else (110, 110, 130)
        if c <= W:
            d.line([((c + pad) * K, 0), ((c + pad) * K, (H + 2 * pad) * K)], fill=gc, width=1)
            if c % 10 == 0:
                d.text(((c + pad) * K + 2, 2), str(c), fill=(200, 200, 220))
        if c <= H:
            d.line([(0, (c + pad) * K), ((W + 2 * pad) * K, (c + pad) * K)], fill=gc, width=1)
            if c % 10 == 0:
                d.text((2, (c + pad) * K + 2), str(c), fill=(200, 200, 220))
    V = M.V
    def scr(p):
        s = V @ p
        return sx(s[0]), sy(-s[2])
    for b, (R, h) in w.items():
        p = M.parent[b]
        if p is None or b.startswith("x_") or b in ("shoulder_l", "shoulder_r"):
            continue
        a = scr(w[p][1]) if p not in ("shoulder_l", "shoulder_r") else scr(w[M.parent[p]][1])
        col = (0, 230, 255) if b.endswith("_r") else (255, 60, 255) if b.endswith("_l") else (255, 255, 255)
        d.line([a, scr(h)], fill=col, width=3)
        x, y = scr(h)
        d.ellipse([x - 5, y - 5, x + 5, y + 5], outline=col, width=2)
    j = tr.joints2d(w)
    for t in ("tip_r", "tip_l"):
        if t in j:
            x, y = sx(j[t][0]), sy(j[t][1])
            col = (0, 230, 255) if t.endswith("r") else (255, 60, 255)
            d.line([scr(w["hand_" + t[-1]][1]), (x, y)], fill=col, width=3)
    for k, v in tg.get(str(f), {}).items():
        x, y = (v[0] + pad + 0.5) * K, (v[1] + pad + 0.5) * K
        d.line([x - 6, y - 6, x + 6, y + 6], fill=(255, 240, 0), width=2)
        d.line([x - 6, y + 6, x + 6, y - 6], fill=(255, 240, 0), width=2)
        d.text((x + 6, y - 4), k.replace("upperarm", "sh").replace("forearm", "el").replace("hand", "wr"), fill=(255, 240, 0))
    d.text((4, (H + 2 * pad) * K), f"m{move} f{f}", fill=(255, 255, 0))
    tiles.append(img)
cols = min(len(tiles), 3)
rows = -(-len(tiles) // cols)
cw = max(t.width for t in tiles); chh = max(t.height for t in tiles)
sheet = Image.new("RGB", (cw * cols, chh * rows), (8, 8, 10))
for i, t in enumerate(tiles):
    sheet.paste(t.convert("RGB"), ((i % cols) * cw, (i // cols) * chh))
if sheet.width > 1600:
    k = 1600 / sheet.width
    sheet = sheet.resize((1600, int(sheet.height * k)), Image.LANCZOS)
sheet.save(out)
