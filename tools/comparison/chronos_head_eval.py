"""Head-window IoU per frame for two Chronos pose libraries rendered with render_pose3d_batch.py; writes the merged library.

    uv run -q --no-project --with numpy --with pillow python tools/comparison/chronos_head_eval.py \
        <poses_a.json> <render_dir_a> <poses_b.json> <render_dir_b> <out_poses.json> <report.json>

For every frame the window is 26x26 sprite px around the projected head-bone head of library B (silhouette: sprite alpha vs
render alpha, at sprite resolution). A is kept for a frame when B's head window IoU is lower by more than 0.01 (so the
head pass can never make a frame worse). Needs the local sprites (reference/local/hars/9/channels).
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "blender"))
import fit_chronos_head as H  # noqa: E402

pa, da, pb, db, out, rep = sys.argv[1:7]
A_, B_ = json.loads(Path(pa).read_text()), json.loads(Path(pb).read_text())
hd = H.Head(json.loads((H.ROOT / "build/chronos/proxy.json").read_text()), B_["yaw_deg"])
chd = H.ROOT / "reference/local/hars/9/channels"
HW = 13
report, merged = [], json.loads(json.dumps(B_))


def sil(path, w, h):
    return np.asarray(Image.open(path).convert("RGBA").resize((w, h), Image.BOX))[:, :, 3] > 127


for mv in sorted(B_["poses"], key=int):
    for fr in sorted(B_["poses"][mv], key=int):
        fch = chd / f"m{int(mv):02d}_f{int(fr):02d}.json"
        ra, rb = Path(da) / f"p3d_m{mv}_f{fr}.png", Path(db) / f"p3d_m{mv}_f{fr}.png"
        if not (fch.exists() and ra.exists() and rb.exists()):
            continue
        ch = json.loads(fch.read_text())
        w, h = ch["w"], ch["h"]
        sp = np.asarray(Image.open(chd / f"m{int(mv):02d}_f{int(fr):02d}.png").convert("RGBA"))[:, :, 3] > 40
        pose = B_["poses"][mv][fr]
        e = pose["b"].get("head")
        if e is None:
            continue
        p = hd.head["head"] + (H.C.T @ np.array(e[4:7])) / H.hm.PX
        P = hd.V @ p
        cx, cy = int(P[0] - ch["x"]), int(-P[2] - ch["y"])
        x0, x1, y0, y1 = max(0, cx - HW), min(w, cx + HW), max(0, cy - HW), min(h, cy + HW)
        if x1 <= x0 or y1 <= y0:
            continue
        s = sp[y0:y1, x0:x1]

        def iou(r):
            m = sil(r, w, h)[y0:y1, x0:x1]
            return float((s & m).sum() / max((s | m).sum(), 1))

        ia, ib = iou(ra), iou(rb)
        keep_a = ib < ia - 0.01
        if keep_a:
            for b in ("neck", "head"):
                if b in A_["poses"][mv][fr]["b"]:
                    merged["poses"][mv][fr]["b"][b] = A_["poses"][mv][fr]["b"][b]
        report.append((mv, fr, round(ia, 3), round(ib, 3), keep_a))
Path(out).write_text(json.dumps(merged, separators=(",", ":")))
Path(rep).write_text(json.dumps(report))
ia = np.mean([r[2] for r in report])
ib = np.mean([r[3] for r in report])
im = np.mean([max(r[2], r[3]) if True else 0 for r in report])
print(f"frames {len(report)} head-window IoU old {ia:.3f} new {ib:.3f} merged {np.mean([r[2] if r[4] else r[3] for r in report]):.3f}; kept old head in {sum(r[4] for r in report)}")
