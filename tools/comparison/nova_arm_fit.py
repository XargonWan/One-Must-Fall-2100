import sys, math, time, json
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import har_chan_metric as H

ax, D = H.load("nova")
Y_SHO, Z_SHO = D["Y_SHO"], D["Z_SHO"]
ARMB = {"upperarm", "forearm", "hand"}
orig = D["PARTS"]
VIEWS = [0, 3, 5, 10]
R0, R1 = 14, 41
refs = {k: H.ref_map(H.ROOT / "reference/local/turntable/nova", k) for k in VIEWS}


def rot_parts(yl, pl, yr, pr):
    """yaw (deg, about z; + = forward) and pitch (deg, + = droop) per side; l = +Y, r = -Y."""
    out = []
    for n, b, (V, F, C) in orig:
        V = np.asarray(V, float)
        if b.split("_")[0] in ARMB or b in ARMB:
            pass
        if any(b == a for a in ARMB) or any(b.startswith(a) for a in ARMB):
            # side by mean Y
            g = 1 if V[:, 1].mean() > 0 else -1
            yw, pt = (yl, pl) if g > 0 else (yr, pr)
            c = np.array([0, g * Y_SHO, Z_SHO])
            q = V - c
            a = math.radians(yw * g)  # mirror: positive = forward on both
            ca, sa = math.cos(a), math.sin(a)
            q = np.stack([ca * q[:, 0] - sa * q[:, 1], sa * q[:, 0] + ca * q[:, 1], q[:, 2]], 1)
            p = math.radians(pt)
            cp, sp = math.cos(p), math.sin(p)
            # droop: rotate about x so outward (g*y) goes down (z-)
            y, z = q[:, 1], q[:, 2]
            q = np.stack([q[:, 0], cp * y - sp * g * z * 0 + 0, z], 1) if False else np.stack(
                [q[:, 0], y * cp + (-g * sp) * 0 + 0, z - sp * g * y], 1)
            V = q + c
        out.append((n, b, (V, F, C)))
    return out


def edges(mod, ref, y0):
    res = {}
    cols = np.arange(320)
    for nm, a in (("sprite", ref), ("model", mod)):
        reg = a[y0 + R0:y0 + R1] > 0
        cs = np.where(reg.any(0))[0]
        res[nm] = (int(cs.max() - ax), int(cs.min() - ax))
    return res


def score(parts, ks=VIEWS, detail=False):
    D2 = dict(D); D2["PARTS"] = parts
    tot = []
    for k in ks:
        m, ref = refs[k]
        mod = H.render(D2, ax, k)
        y0 = m["y"]
        s = ref[y0 + R0:y0 + R1] > 0
        d = mod[y0 + R0:y0 + R1] > 0
        # outside torso
        s = s.copy(); d = d.copy()
        s[:, int(ax) - 14:int(ax) + 15] = False; d[:, int(ax) - 14:int(ax) + 15] = False
        iou = (s & d).sum() / max((s | d).sum(), 1)
        full = ((ref > 0) & (mod > 0)).sum() / max(((ref > 0) | (mod > 0)).sum(), 1)
        tot.append((iou, full, edges(mod, ref, y0)))
    return tot


if __name__ == "__main__":
    mode = sys.argv[1]
    if mode == "table":
        for tag, p in (("rest", orig),):
            for k, (i, f, e) in zip(VIEWS, score(p)):
                print(f"view {k}: armIoU {i:.3f} fullIoU {f:.3f} sprite R/L {e['sprite']} model R/L {e['model']}")
    else:
        t = time.time()
        best = []
        yaws = [-12, -8, -4, 0, 4, 8, 12]
        pits = [-8, -4, 0, 4, 8]
        for yl in yaws:
            for pl in pits:
                sc = score(rot_parts(yl, pl, yl, pl))
                best.append((np.mean([s[0] for s in sc]), yl, pl, [round(s[0], 3) for s in sc], [round(s[1], 3) for s in sc]))
        best.sort(reverse=True)
        for b in best[:6]:
            print(b)
        print("time", time.time() - t)
