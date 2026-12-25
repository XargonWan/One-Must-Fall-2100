"""Pyros (FIGHTR3) true-3D build hook, exec'd into build_har.py globals.

CLEAN BUILD: hand-authored low-poly parts in hars/pyros_parts.py (sculpt_clean.writer), measured on the
MECHLAB.BK turntable (anim 18). The hull (hars/pyros_hull.npz, `sculpt_hull.py carve pyros auto 15 1`) only
gives the hull->model scale/offset. The older sculpt_kit ring hook is superseded.
"""
import sys as _sys
from pathlib import Path as _Path

_sys.path.insert(0, str(_Path(__file__).resolve().parent if "__file__" in globals() else "tools/blender"))
import sculpt_hull  # noqa: E402
import sculpt_clean  # noqa: E402


def post_build(rig, info, spec):
    spec.setdefault("har", HAR)  # noqa: F821  (build_har.py global)
    sculpt_hull.hull_build_tpose(rig, info, spec, writer=sculpt_clean.writer(HAR))  # noqa: F821
    _assign_uv(rig)


def _assign_uv(rig):
    """Loft-grid UVs for chest/waist/robe (pyros_flames layout), black-pad UV for everything else (flame mask 0)."""
    import bpy
    import numpy as np
    _sys.path.insert(0, str(sculpt_clean.ROOT / "tools/blender/hars"))
    import pyros_flames
    D = sculpt_clean.load_parts("pyros")  # noqa: F821
    rects, H = D["FLAME_LAYOUT"]
    s, off = float(rig["hull_s"]), np.array(rig["hull_off"], float)
    gv, meta = [], []
    for n, _b, (V, _F, _C) in D["PARTS"]:
        if n in rects:
            N = rects[n]["N"]
            gv.append(np.asarray(V, float))
            meta += [(n, i // N, i % N) for i in range(len(V))]
    gv = np.concatenate(gv)
    black = (0.5, 1.0 - 8.0 / H)
    hit = 0
    for ob in bpy.data.objects:
        if ob.type != "MESH":
            continue
        me = ob.data
        co = (np.array([tuple(v.co) for v in me.vertices], float).reshape(-1, 3) - off) / s
        if len(co) == 0:
            continue
        near = np.full(len(co), -1)
        for a in range(0, len(co), 512):
            d = ((co[a:a + 512, None, :] - gv[None, :, :]) ** 2).sum(-1)
            j = d.argmin(1)
            ok = d[np.arange(len(j)), j] < 0.02 ** 2
            near[a:a + 512] = np.where(ok, j, -1)
        uv = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
        for p in me.polygons:
            vs = [int(near[i]) for i in p.vertices]
            ok = len(vs) == 4 and min(vs) >= 0 and len({meta[i][0] for i in vs}) == 1
            if ok:
                name = meta[vs[0]][0]
                r = rects[name]
                rows = np.array([meta[i][1] for i in vs], float)
                cols = np.array([meta[i][2] for i in vs], float)
                if cols.max() - cols.min() > r["N"] / 2:
                    cols = np.where(cols < r["N"] / 2, cols + r["N"], cols)
                u, v = pyros_flames.corner_uv(r, H, rows, cols)
                hit += 1
            for k, li in enumerate(p.loop_indices):
                uv.data[li].uv = (float(u[k]), 1.0 - float(v[k])) if ok else black
    print("PYROS_UV flame faces", hit, flush=True)
