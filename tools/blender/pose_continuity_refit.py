"""Continuity-regularised refit of selected frames of one HAR (pilot: jaguar).

    run.sh tools/blender/pose_continuity_refit.py jaguar --moves 1,9,22 [--frames 9:6,9:7] [--thresh 100] [--lam 0.05]
         [--tumble] [--jobs N] [--dry]

For every selected frame the normal silhouette fit (fit_pose_library_3d.fit_frame) is re-run with extra starts (the stored pose
and the played neighbours' poses re-expressed as local angles) and a penalty (GUARD hook) on the parent-relative rotation
distance to both played neighbours beyond FREE deg. A refit frame is accepted only if its score criterion holds:
continuity gain (max parent-relative jump to the neighbours drops) with IoU loss <= --iou-loss, or IoU gain >= --iou-gain
(falls). Writes poses.json (poses.json.bak made once by pose_continuity.py --apply or here).
"""
from __future__ import annotations

import json
import math
import shutil
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from scipy.optimize import least_squares

sys.path.insert(0, str(Path(__file__).resolve().parent))
import har_model as hm  # noqa: E402
import fit_pose_library_3d as fp  # noqa: E402
import pose_continuity as pc  # noqa: E402
from thorn_kick_overrides import q2R  # noqa: E402

ROOT, C = fp.ROOT, fp.C
FREE = 50.0
S = {}


def local_R(Lb, fr, b):
    Rw = Lb.R(fr)
    return Lb.local(Rw, b)


def to_ang(M, Rl):
    """Local rotation matrix -> (view, x, z) angles of Model.world (L = Rz Rx Rv)."""
    def res(v):
        L = np.eye(3)
        for ax, a in zip(M.axes, v):
            L = fp.rot(ax, a) @ L
        return (L - Rl).ravel()
    best = None
    for s0 in ([0, 0, 0], [1, 0, 0], [-1, 0, 0], [0, 1.2, 0], [0, -1.2, 0], [0, 0, 1.2], [0, 0, -1.2], [3, 0, 0]):
        r = least_squares(res, s0)
        if best is None or r.cost < best.cost:
            best = r
    return list(best.x)


def start_from(M, Lb, fr):
    Rw = Lb.R(fr)
    return {b: to_ang(M, Lb.local(Rw, b)) for b in M.fit}


def init(har, proxy, yaw, tumble, roll=False):
    fp._init(har, proxy, yaw, {})
    fp.TUMBLE = tumble
    fp.ROLL = roll  # chest/spine/pelvis roll grid: frees the spine curl (jump)
    S["L"] = pc.Lib(har)
    S["har"] = har


def guard_for(M, Lb, nbs, lam):
    nb_local = [{b: Lb.local(Lb.R(fr), b) for b in M.fit} for fr in nbs]

    def guard(M_, ang, off):
        w = M_.world(ang, off)
        pen = 0.0
        for b in M_.fit:
            p = M_.parent[b]
            Lc = w[b][0] if not p else w[p][0].T @ w[b][0]
            for nl in nb_local:
                a = pc.rot_angle(Lc.T @ nl[b])
                if a > FREE:
                    pen += lam * (a - FREE) / 60.0
        return pen
    return guard


def job(a):
    move, frame, nbf, lam, mode = a
    M, spec = fp.G["M"], fp.G["spec"]
    Lb = S["L"]
    lib = Lb.lib["poses"][str(move)]
    cur = lib.get(str(frame))
    ch = hm.load_channels(spec, move, frame)
    nbs = [lib[str(n)] for n in nbf if str(n) in lib]
    starts = []
    if cur:
        starts.append((start_from(M, Lb, cur), "align"))
    for fr in nbs:
        starts.append((start_from(M, Lb, fr), "align"))
    if mode == "fall":
        # lying-body starts: the stored limb shapes with the pelvis (hip pivot) rolled about the view axis by 60..120 deg both
        # ways (prone/supine is decided by the score against the sprite), plus the generic start set
        base = start_from(M, Lb, cur) if cur else {b: [0.0, 0.0, 0.0] for b in M.fit}
        for k in (-120, -105, -90, -75, -60, 60, 75, 90, 105, 120):
            a = {b: list(v) for b, v in base.items()}
            a["pelvis"][0] += math.radians(k)
            starts.append((a, "align"))
        starts += fp.starts_for(M, None, None)
    fp.GUARD = guard_for(M, Lb, nbs, lam) if nbs and lam > 0 else None
    ang, off, iou = fp.fit_frame(M, ch, starts)
    ent = fp.pack(M, ang, off, iou)
    return move, frame, ent


def jump_to(Lb, fr, nbs):
    Rw = Lb.R(fr)
    worst = 0.0
    for n in nbs:
        Rn = Lb.R(n)
        for b in Lb.bones:
            worst = max(worst, pc.rot_angle(Lb.local(Rw, b).T @ Lb.local(Rn, b)))
    return worst


def main(argv):
    har = argv[0]
    opt = {"--moves": "", "--frames": "", "--thresh": "100", "--lam": "0.05", "--jobs": "6", "--iou-loss": "0.03",
           "--iou-gain": "0.0", "--mode": "cont"}
    for i, a in enumerate(argv):
        if a in opt and i + 1 < len(argv):
            opt[a] = argv[i + 1]
    view = json.loads((ROOT / f"data/hars/{har}/view.json").read_text())
    yaw = float(view["yaw_deg"])
    proxy = str(ROOT / f"build/{har}/proxy.json")
    Lb = pc.Lib(har)
    pl = pc.played(har)
    spec = hm.load(har)
    sys.path.insert(0, str(ROOT / "tools/extraction"))
    import sprite_ref
    moves = [int(x) for x in opt["--moves"].split(",") if x]
    jobs = []
    for mv in moves:
        fr = Lb.lib["poses"].get(str(mv), {})
        seq = pc.sequence(Lb, pl, mv)
        cyc = mv in pc.CYCLIC
        sel = set()
        if opt["--frames"]:
            sel = {int(t.split(":")[1]) for t in opt["--frames"].split(",") if int(t.split(":")[0]) == mv}
        else:
            for i, f in enumerate(seq):
                nb = [seq[i - 1]] if i else ([seq[-1]] if cyc else [])
                nb += [seq[i + 1]] if i + 1 < len(seq) else ([seq[0]] if cyc else [])
                if jump_to(Lb, fr[str(f)], [fr[str(n)] for n in nb]) > float(opt["--thresh"]):
                    sel.add(f)
        for i, f in enumerate(seq):
            if f in sel:
                nb = [seq[i - 1]] if i else ([seq[-1]] if cyc else [])
                nb += [seq[i + 1]] if i + 1 < len(seq) else ([seq[0]] if cyc else [])
                jobs.append((mv, f, [n for n in nb if n != f], float(opt["--lam"]), opt["--mode"]))
    jobs = list({(j[0], j[1]): j for j in jobs}.values())
    print("frames to refit:", len(jobs), flush=True)
    sprite_ref.main(spec["id"], [(m, f) for m, f, *_ in jobs], quiet=True)
    old_iou = {(m, f): Lb.lib["poses"][str(m)][str(f)]["iou"] for m, f, *_ in jobs}
    old_j = {(m, f): jump_to(Lb, Lb.lib["poses"][str(m)][str(f)], [Lb.lib["poses"][str(m)][str(n)] for n in nb])
             for m, f, nb, *_ in jobs}
    acc = 0
    with Pool(int(opt["--jobs"]), initializer=init, initargs=(har, proxy, yaw, "--tumble" in argv, "--roll" in argv)) as pool:
        for move, frame, ent in pool.imap_unordered(job, jobs, chunksize=1):
            nb = next(j[2] for j in jobs if j[0] == move and j[1] == frame)
            lib = Lb.lib["poses"][str(move)]
            nj = jump_to(Lb, ent, [lib[str(n)] for n in nb if str(n) in lib])
            oi, oj = old_iou[(move, frame)], old_j[(move, frame)]
            ok = (nj < oj - 5 and ent["iou"] >= oi - float(opt["--iou-loss"])) or ent["iou"] >= oi + max(0.02, float(opt["--iou-gain"]))
            if opt["--mode"] == "fall":
                ok = ent["iou"] > oi
            if opt["--mode"] == "gain":  # IoU must rise >= 0.02 and the rate <= 100 deg/tick (1-tick frames: jump <= 100)
                tk = min(dict(pl[move]).get(n, 1) for n in nb + [frame]) if nb else 1
                ok = ent["iou"] >= oi + 0.02 and nj <= max(100.0 * tk, 0.0)
            print(f"m{move} f{frame}: IoU {oi:.3f}->{ent['iou']:.3f} maxjump {oj:.0f}->{nj:.0f} {'ACCEPT' if ok else 'keep'}", flush=True)
            if ok and "--dry" not in argv:
                lib[str(frame)] = ent
                acc += 1
    print("accepted", acc, "of", len(jobs))
    if "--dry" not in argv and acc:
        bak = Lb.path.with_suffix(".json.bak")
        if not bak.exists():
            shutil.copy(Lb.path, bak)
        Lb.path.write_text(json.dumps(Lb.lib, separators=(",", ":")))


if __name__ == "__main__":
    main(sys.argv[1:])
