"""Triangulate the nova blade tip from the turntable sprite views 0/10 (front/back) and 3 (54 deg), least squares.

    uv run -q --no-project --with numpy --with scipy --with pillow python tools/comparison/nova_fin_triangulate.py

Tip pixel per view = topmost row of the outer P blob (sprite) / of our fin part (model), left (y<0 ... image left in
view 0) and right.  Unknown: tip (x depth, |y| lateral, z up) of a blade, mirrored for the other one.  Uses the
har_chan_metric projection (15 deg elevation, perspective).  Also prints the model tips and residuals.
"""
import sys
from pathlib import Path

import numpy as np
from scipy.optimize import least_squares

sys.path.insert(0, str(Path(__file__).resolve().parent))
import har_chan_metric as H  # noqa: E402

ax, D = H.load("nova")
src = H.ROOT / "reference/local/turntable/nova"
names = [p[0] for p in D["PARTS"]]


def tip(mask, y0, side, c_lo, c_hi):
    """Outermost-top pixel of the mask inside cols [c_lo, c_hi): the topmost row, then the outermost col on `side`."""
    m = mask.copy(); m[:, :c_lo] = False; m[:, c_hi:] = False; m[y0 + 20:] = False
    rows = np.nonzero(m.any(1))[0]
    r = rows.min()
    cs = np.nonzero(m[r])[0]
    c = cs.min() if side < 0 else cs.max()
    return c + 0.5, r + 0.5


obs = []  # (view, sign_y (+1 = hull y>0), col, row, kind)
for k, lo_l, hi_l, lo_r, hi_r in ((0, 100, 140, 170, 215), (10, 100, 140, 170, 215), (3, 100, 150, 172, 200)):
    m, ref = H.ref_map(src, k)
    mod = H.render(D, ax, k, by_part=True)
    fin_ids = [i + 1 for i, n in enumerate(names) if n.startswith("fin")]
    fm = np.isin(mod, fin_ids)
    for who, mask in (("sprite", ref == 1), ("model", fm)):
        for lo, hi, side in ((lo_l, hi_l, -1), (lo_r, hi_r, 1)):
            c, r = tip(mask, m["y"], side, lo, hi)
            obs.append((who, k, side, c, r))
for o in obs:
    print(o)


def solve(who):
    O = [o for o in obs if o[0] == who and not (o[1] == 3 and False)]

    def res(p):
        x, y, z = p
        out = []
        for _w, k, side, c, r in O:
            # side -1 = image-left in view 0 = hull y>0 (front view: y = HAR's left = image right?) -> test both
            sy = -side if k in (0,) else (-side if k == 10 else -side)
            P = np.array([[x, sy * y, z]])
            # in the back view the image is mirrored: left image = y<0
            if k == 10:
                P = np.array([[x, -sy * y, z]])
            Q = H.project(P, k, ax)[0]
            out += [Q[0] - c, Q[1] - r]
        return out
    best = None
    for y0 in (40, 44, 48):
        s = least_squares(res, [0.0, y0, 55.0])
        if best is None or s.cost < best.cost:
            best = s
    return best, O


for who in ("sprite", "model"):
    s, O = solve(who)
    r = np.array(s.fun).reshape(-1, 2)
    print(f"{who}: tip x={s.x[0]:.2f} |y|={s.x[1]:.2f} z={s.x[2]:.2f}  rms residual {np.sqrt((r ** 2).mean()):.2f} px")
    print("   residuals (dc,dr) per obs:", [(o[1], o[2], round(a, 1), round(b, 1)) for o, (a, b) in zip(O, r)])
