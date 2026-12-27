"""Gargoyle hands + feet: sprite vs model crops at 8x (MECHLAB views), outline/size numbers, channel numbers.

    uv run -q --no-project --with numpy --with pillow python tools/comparison/gargoyle_hand_foot.py <out.png> [views=0,5,10] [--ascii]

The crop box of each part group (hands / feet) comes from the MODEL part pixels (parts named pincer*/hand*, talon*/spur*/ankle*/foot*),
grown by a margin; the sprite is cropped in the same box. Sheet rows: hand|foot, columns: sprite | model | 50% blend (8x, nearest).
Numbers: pixels of the part group in the sprite crop (channel S/P/T counts) vs the model's, bbox size, silhouette mismatch %.
Contains original art: keep the PNG local.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
import har_chan_metric as M

COL = {0: (24, 24, 24), 1: (230, 190, 40), 2: (225, 50, 50), 3: (60, 100, 235), 9: (240, 240, 240)}
GROUPS = {"hand": ("pincer", "hand", "wrist"), "foot": ("talon", "spur", "ankle", "foot", "pad")}
CH = ".PSTw"


def rgb(a):
    o = np.zeros(a.shape + (3,), np.uint8)
    for k, c in COL.items():
        o[a == k] = c
    return o


def group_mask(D, ax, k, prefixes):
    """Pixels owned by the group's parts (part-index buffer), painter's order."""
    buf = M.render(D, ax, k, by_part=True)
    idx = [i + 1 for i, (n, _b, _p) in enumerate(D["PARTS"]) if n.startswith(prefixes)]
    return np.isin(buf, idx)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    out = args[0]
    views = [int(v) for v in args[1].split(",")] if len(args) > 1 else [0, 5, 10]
    ax, D = M.load("gargoyle")
    src = M.ROOT / "reference/local/turntable/gargoyle"
    rows = []
    for g, pre in GROUPS.items():
        for k in views:
            m, ref = M.ref_map(src, k)
            mod = M.render(D, ax, k)
            gm = group_mask(D, ax, k, pre)
            if not gm.any():
                continue
            ys, xs = np.nonzero(gm)
            M_ = 7
            y0, y1, x0, x1 = max(ys.min() - M_, 0), ys.max() + M_ + 1, max(xs.min() - M_, 0), xs.max() + M_ + 1
            # the sprite part = pixels of the sprite in the crop that are NOT body: use the same box on both
            rs, ms = ref[y0:y1, x0:x1], mod[y0:y1, x0:x1]
            gcrop = gm[y0:y1, x0:x1]
            # group footprint in the sprite: red/white/gold pixels inside the model group's dilated box ~ use channel S (red) + 9
            sp_grp = ((rs == 2) | (rs == 9)) if g == "foot" else (rs == 2)
            md_grp = gcrop
            def bb(a):
                yy, xx = np.nonzero(a)
                return (int(xx.max() - xx.min() + 1), int(yy.max() - yy.min() + 1)) if len(yy) else (0, 0)
            union = (sp_grp | md_grp).sum()
            mism = 100.0 * (sp_grp ^ md_grp).sum() / max(union, 1)
            cnt = lambda a, msk: " ".join(f"{n}:{int(((a == v) & msk).sum())}" for n, v in (("P", 1), ("S", 2), ("T", 3), ("W", 9)))
            print(f"{g} view {k}: crop x{x0}-{x1} y{y0}-{y1} | sprite S/W px {int(sp_grp.sum())} bbox {bb(sp_grp)} ch[{cnt(rs, rs > 0)}] "
                  f"| model group px {int(md_grp.sum())} bbox {bb(md_grp)} ch[{cnt(ms, md_grp)}] | mismatch {mism:.0f}%")
            if "--ascii" in sys.argv:
                for nm, a in (("sprite", rs), ("model", ms)):
                    print(nm)
                    for r in a:
                        print("".join(CH[v] if v < 4 else "w" for v in r))
            A, B = rgb(rs), rgb(ms)
            rd = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--render=")), None)
            if rd:  # Blender mechlab_render (4x supersampled RGBA): box-downsample to native px
                im = np.asarray(Image.open(Path(rd) / f"m{k:02d}.png").convert("RGBA"), float)
                ss = im.shape[1] // 320
                im = im.reshape(200, ss, 320, ss, 4).mean((1, 3))
                a = im[..., 3:4] / 255.0
                B = (im[y0:y1, x0:x1, :3] * a[y0:y1, x0:x1] + 24 * (1 - a[y0:y1, x0:x1])).astype(np.uint8)
            Cc = (A.astype(int) + B.astype(int)) // 2
            row = np.concatenate([A, np.full((A.shape[0], 1, 3), 90, np.uint8), B, np.full((A.shape[0], 1, 3), 90, np.uint8),
                                  Cc.astype(np.uint8)], 1)
            rows.append(Image.fromarray(row).resize((row.shape[1] * 8, row.shape[0] * 8), Image.NEAREST))
    W = max(r.width for r in rows)
    H = sum(r.height + 6 for r in rows)
    sheet = Image.new("RGB", (W, H), (70, 70, 70))
    y = 0
    for r in rows:
        sheet.paste(r, (0, y))
        y += r.height + 6
    sheet.save(out)
    print("sheet", out, sheet.size)


if __name__ == "__main__":
    main()
