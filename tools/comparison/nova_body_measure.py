"""Nova body measure: per body part group, model vs MECHLAB turntable sprite (T-pose views), in sprite px.

    uv run -q --no-project --with numpy --with scipy --with pillow python tools/comparison/nova_body_measure.py [--views 0,3,5,10] [--md out.md]

Per group (chest, sho_plate, upper arm, forearm, hips, thigh, shin, foot) and view: the model part mask (visible pixels, by-part buffer)
gives the part's rows/cols. Reported: model extent w x h; sprite extent inside that bbox grown by 3 px (w x h of the sprite silhouette there);
'over' = model-part px outside the sprite silhouette (too big/misplaced), 'miss' = sprite px in the grown bbox not covered by ANY model px
(too small/missing), sil IoU inside the grown bbox, colour = share of shared pixels where model channel == sprite channel (P/S/T) and
dominant channels (model/sprite). Also whole-view IoU. Local only (reads reference/local).
"""
import argparse
import runpy
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import har_chan_metric as M  # noqa: E402

ROOT = M.ROOT
sys.path.insert(0, str(ROOT / "tools/blender"))
GROUPS = {
    "chest": ("torso", "chest_plate", "spike", "back_plate", "abdomen", "codpiece", "waist_ribs"),
    "sho_plate": ("sho_plate", "sho_lip"),
    "upper_arm": ("upper_", "elbow_"),
    "forearm": ("forearm_", "wrist_", "fa_ribs", "conn_elbow", "fist", "thumb"),
    "hips": ("skirt", "groin", "hip_ball"),
    "thigh": ("thigh_",),
    "shin": ("shin_", "knee_", "kneepad", "shin_ribs"),
    "foot": ("cuff", "wing_", "boot", "toe"),
}
CH = "?PST"


def measure(D, k, ax):
    names = [p[0] for p in D["PARTS"]]
    bp = M.render(D, ax, k, by_part=True)
    ch = M.render(D, ax, k)
    _m, ref = M.ref_map(ROOT / "reference/local/turntable/nova", k)
    sp, mo = ref > 0, ch > 0
    out = {"_iou": (sp & mo).sum() / max((sp | mo).sum(), 1)}
    for g, pre in GROUPS.items():
        sel = [i + 1 for i, n in enumerate(names) if n.startswith(pre)]
        pm = np.isin(bp, sel)
        if not pm.any():
            continue
        ys, xs = np.where(pm)
        y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
        box = np.zeros_like(pm)
        box[max(y0 - 3, 0):y1 + 4, max(x0 - 3, 0):x1 + 4] = True
        s = sp & box
        sy, sx = np.where(s)
        both = pm & sp
        agree = ((ch == ref) & both).sum() / max(both.sum(), 1)
        dom = lambda a, m: CH[np.bincount(a[m & (a > 0) & (a < 4)], minlength=4).argmax()] if (m & (a > 0) & (a < 4)).any() else "-"  # noqa: E731
        out[g] = dict(mw=x1 - x0 + 1, mh=y1 - y0 + 1, sw=(sx.max() - sx.min() + 1) if len(sx) else 0, sh=(sy.max() - sy.min() + 1) if len(sy) else 0,
                      over=(pm & ~sp).sum() / pm.sum(), miss=(s & ~mo).sum() / max(s.sum(), 1),
                      iou=((mo & box) & s).sum() / max(((mo & box) | s).sum(), 1), col=agree, dm=dom(ch, pm), ds=dom(ref, both | (s & pm)))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--views", default="0,3,5,10")
    ap.add_argument("--md")
    ap.add_argument("--parts", default=str(ROOT / "tools/blender/hars/nova_parts.py"), help="alternative nova_parts.py (before/after trials)")
    a = ap.parse_args()
    D = runpy.run_path(a.parts)
    ax = float(np.load(ROOT / "tools/blender/hars/nova_hull.npz")["ax"]) if (ROOT / "tools/blender/hars/nova_hull.npz").exists() else 155.2
    lines = ["| view | part | model w x h | sprite w x h (in bbox+3) | over | miss | IoU | colour agree | chan model/sprite |", "|---|---|---|---|---|---|---|---|---|"]
    for k in [int(v) for v in a.views.split(",")]:
        r = measure(D, k, ax)
        print(f"view {k}: whole IoU {r['_iou']:.3f}")
        for g, v in r.items():
            if g == "_iou":
                continue
            s = f"| {k} | {g} | {v['mw']} x {v['mh']} | {v['sw']} x {v['sh']} | {v['over']:.2f} | {v['miss']:.2f} | {v['iou']:.2f} | {v['col']:.2f} | {v['dm']}/{v['ds']} |"
            lines.append(s)
            print("  ", s)
    if a.md:
        Path(a.md).write_text("\n".join(lines) + "\n")


main()
