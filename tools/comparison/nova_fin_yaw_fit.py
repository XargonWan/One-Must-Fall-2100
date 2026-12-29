"""Grid search of a rigid yaw/pitch/roll (+ x shift) of the nova fin parts about the head pivot, scored on P-channel
IoU of head rows 0-14 in views 0/3/5/10.  Usage: python nova_fin_yaw_fit.py [table|search]"""
import sys, math, itertools
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import har_chan_metric as H

ax, D = H.load("nova")
VIEWS = [0, 3, 5, 10]
orig = D["PARTS"]
refs = {k: H.ref_map(H.ROOT / "reference/local/turntable/nova", k) for k in VIEWS}
PIV = np.array([0.0, 0.0, float(np.mean([v[2] for n, b, (V, F, C) in orig if n.startswith("fin") for v in V]))])


def rot(V, yaw, pit, rol, dx):
    a, b, c = map(math.radians, (yaw, pit, rol))
    Rz = np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]])
    Ry = np.array([[math.cos(b), 0, math.sin(b)], [0, 1, 0], [-math.sin(b), 0, math.cos(b)]])
    Rx = np.array([[1, 0, 0], [0, math.cos(c), -math.sin(c)], [0, math.sin(c), math.cos(c)]])
    R = Rz @ Ry @ Rx
    return (np.asarray(V, float) - PIV) @ R.T + PIV + np.array([dx, 0, 0])


def parts_with(yaw, pit, rol, dx):
    out = []
    for n, b, (V, F, C) in orig:
        if n.startswith("fin"):
            V = rot(V, yaw, pit, rol, dx)
        out.append((n, b, (V, F, C)))
    return out


def score(parts):
    D2 = dict(D); D2["PARTS"] = parts
    res = []
    for k in VIEWS:
        m, ref = refs[k]
        mod = H.render(D2, ax, k)
        y0 = m["y"]
        s = ref[y0:y0 + 15] == 1
        d = mod[y0:y0 + 15] == 1
        iou = (s & d).sum() / max((s | d).sum(), 1)
        sa = ref[y0:y0 + 15] > 0
        da = mod[y0:y0 + 15] > 0
        head = (sa & da).sum() / max((sa | da).sum(), 1)
        res.append((iou, head))
    return res


def extents(parts, k):
    D2 = dict(D); D2["PARTS"] = parts
    m, ref = refs[k]
    mod = H.render(D2, ax, k)
    y0 = m["y"]
    out = []
    for a in (ref, mod):
        cs = np.where((a[y0:y0 + 15] == 1).any(0))[0]
        out.append((int(cs.min() - ax), int(cs.max() - ax)) if len(cs) else None)
    return out


if __name__ == "__main__":
    if sys.argv[1] == "table":
        sc = score(orig)
        for k, (i, h) in zip(VIEWS, sc):
            print(f"view {k}: finP IoU {i:.3f} head IoU {h:.3f} extents sprite/model {extents(orig, k)}")
    else:
        rs = []
        for yaw in range(-20, 21, 4):
            for pit in (-4, 0, 4):
                for rol in (-4, 0, 4):
                    for dx in (-3, 0, 3):
                        sc = score(parts_with(yaw, pit, rol, dx))
                        rs.append((np.mean([s[0] for s in sc]), (yaw, pit, rol, dx), [round(s[0], 3) for s in sc], [round(s[1], 3) for s in sc]))
        rs.sort(key=lambda t: -t[0])
        for r in rs[:8]:
            print(r)
