"""Chronos head/neck pose pass: re-solve neck + head of every frame from the sprites (same structure as fit_chronos_legs.py).

    uv run -q --no-project --with numpy --with scipy --with pillow python tools/blender/fit_chronos_head.py \
        [--moves 42,..] [--proxy build/chronos/proxy.json] [--dry] [--out file] [--jobs 3] [--report]

Neck and head local rotations (3 axes: view axis, model front, model up; same convention as the 3D fitter) are searched by
coordinate descent from three starts (current pose, upright, previous frame) under per-bone limits LIMIT (total angle),
scoring the posed head/neck points against the sprite (head T pixels, eye pixels S) plus the reverse chamfer of the sprite
pixels that no other bone explains (so the head follows the sprite's head box). Writes only neck + head. `--report`
prints, per frame, the eye-centroid error (px) before/after and the changed local angles.
"""
from __future__ import annotations

import json
import math
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fit_pose_library_3d as F  # noqa: E402
import fit_pyros_tubes as TB  # noqa: E402
import har_model as hm  # noqa: E402

ROOT = hm.ROOT
C = F.C
LIMIT = {"neck": 20.0, "head": 25.0}  # degrees, total local angle
CODE = {".": 0, "P": 1, "S": 2, "T": 3, "#": 4}
G = {}


def val(code, want):
    want = np.where(want == 6, 2, want)
    arm = (code == 1) | (code == 3)
    wantarm = (want == 1) | (want == 3)
    return np.where(code == want, 1.0, np.where(arm & wantarm, 0.4, np.where((code == 2) | (code == 4), 0.05, -0.8)))


def lookup(img, ch, P):
    w, h = img.shape[1], img.shape[0]
    px = np.floor(P[..., 0] - ch["x"]).astype(int)
    py = np.floor(-P[..., 2] - ch["y"]).astype(int)
    ok = (px >= 0) & (px < w) & (py >= 0) & (py < h)
    out = np.full(px.shape, -1, np.int8)
    out[ok] = img[py[ok], px[ok]]
    return out


class Head:
    def __init__(self, proxy, yaw):
        self.M = F.Model(proxy, yaw)
        self.V = self.M.V
        self.head = self.M.head
        self.axes = self.M.axes
        pts = self.M.pts
        self.sub = {b: (pts[b][:: 3 if b == "head" else 2], self.M.pch[b][:: 3 if b == "head" else 2]) for b in ("neck", "head")}
        self.eyes = {b: pts[b][self.M.pch[b] == 6] for b in ("head",)}

    def glob(self, b, pose):
        e = pose["b"].get(b)
        if e is None:
            return np.eye(3), np.zeros(3)
        return TB.q2R(e[:4]), (C.T @ np.array(e[4:7])) / hm.PX

    def local(self, a):
        L = np.eye(3)
        for ax, v in zip(self.axes, a):
            if v:
                L = F.rot(ax, v) @ L
        return L

    def chain(self, pose, an, ah):
        Rc, dc = self.glob("chest", pose)
        pc = self.head["chest"] + dc
        Rn = Rc @ self.local(an)
        pn = pc + Rc @ (self.head["neck"] - self.head["chest"])
        Rh = Rn @ self.local(ah)
        ph = pn + Rn @ (self.head["head"] - self.head["neck"])
        return (Rn, pn), (Rh, ph)

    def body_mask(self, pose, ch):
        w, h = ch["w"], ch["h"]
        m = np.zeros((h, w), bool)
        for b in self.M.bones:
            if b in ("neck", "head") or b not in self.M.pts:
                continue
            R, d = self.glob(b, pose)
            P = ((self.M.pts[b][::2] @ R.T + self.head[b] + d)) @ self.V.T
            px = np.floor(P[:, 0] - ch["x"]).astype(int)
            py = np.floor(-P[:, 2] - ch["y"]).astype(int)
            ok = (px >= 0) & (px < w) & (py >= 0) & (py < h)
            m[py[ok], px[ok]] = True
        return ndimage.binary_closing(ndimage.binary_dilation(m, iterations=1), iterations=1)

    def eye_pts(self, pose, an, ah):
        (Rn, pn), (Rh, ph) = self.chain(pose, an, ah)
        e = self.eyes["head"]
        return (e @ Rh.T + ph) @ self.V.T if len(e) else np.zeros((0, 3))


def clamp(a, lim):
    n = float(np.linalg.norm(a))
    l = math.radians(lim)
    return a if n <= l else a * (l / n)


def local_from(A, pose):
    """current local angles (axis-wise decomposition is not unique: use the rotation vector projected on the 3 axes)."""
    Rc, _ = A.glob("chest", pose)
    Rn, _ = A.glob("neck", pose)
    Rh, _ = A.glob("head", pose)
    out = []
    for Rp, Rb in ((Rc, Rn), (Rn, Rh)):
        L = Rp.T @ Rb
        v = np.array(rotvec(L))
        out.append(np.array([float(v @ ax) for ax in A.axes]))
    return out


def rotvec(R):
    q = F.quat(R)
    ang = 2 * math.atan2(float(np.linalg.norm(q[:3])), q[3])
    n = float(np.linalg.norm(q[:3]))
    if n < 1e-9:
        return (0.0, 0.0, 0.0)
    ang = (ang + math.pi) % (2 * math.pi) - math.pi
    return tuple(np.array(q[:3]) / n * ang)


def score(A, pose, ch, img, U, Uscr, an, ah, prior, w_cov=1.4, w_prior=0.15):
    (Rn, pn), (Rh, ph) = A.chain(pose, an, ah)
    pnk, cnk = A.sub["neck"]
    phd, chd = A.sub["head"]
    P1 = (pnk @ Rn.T + pn) @ A.V.T
    P2 = (phd @ Rh.T + ph) @ A.V.T
    m = 0.2 * val(lookup(img, ch, P1), cnk).mean() + 0.8 * val(lookup(img, ch, P2), chd).mean()
    cc = 0.0
    if len(Uscr):
        S = np.concatenate([P1[::3][:, [0, 2]], P2[::4][:, [0, 2]]])
        d2 = ((Uscr[:, None, :] - S[None, :, :]) ** 2).sum(-1).min(1)
        cc = float(np.exp(-d2 / 4.0).mean())
    t = m + w_cov * cc
    if prior is not None:
        t -= w_prior * (np.linalg.norm(an - prior[0]) + np.linalg.norm(ah - prior[1]))
    return t


def solve(A, pose, ch, img, prior):
    U = ((img == 1) | (img == 2) | (img == 3)) & ~A.body_mask(pose, ch)
    Uxy = np.argwhere(U)
    if len(Uxy) > 150:
        Uxy = Uxy[:: len(Uxy) // 150 + 1]
    Uscr = np.stack([Uxy[:, 1] + ch["x"] + 0.5, -(Uxy[:, 0] + ch["y"] + 0.5)], 1) if len(Uxy) else np.zeros((0, 2))
    cur = local_from(A, pose)
    starts = [(clamp(cur[0], LIMIT["neck"]), clamp(cur[1], LIMIT["head"])), (np.zeros(3), np.zeros(3))]
    if prior is not None:
        starts.append(prior)
    best = None
    for an, ah in starts:
        an, ah = an.copy(), ah.copy()
        t = score(A, pose, ch, img, U, Uscr, an, ah, prior)
        for step in (8.0, 4.0, 2.0, 1.0):
            s = math.radians(step)
            improved = True
            while improved:
                improved = False
                for which in (0, 1):
                    for k in range(3):
                        for sg in (1, -1):
                            a = [an.copy(), ah.copy()]
                            a[which][k] += sg * s
                            a[which] = clamp(a[which], LIMIT["neck" if which == 0 else "head"])
                            tt = score(A, pose, ch, img, U, Uscr, a[0], a[1], prior)
                            if tt > t + 1e-6:
                                t, an, ah, improved = tt, a[0], a[1], True
        if best is None or t > best[0]:
            best = (t, an, ah)
    return best, score(A, pose, ch, img, U, Uscr, cur[0], cur[1], prior), U, Uscr


def eye_error(A, pose, ch, img, an, ah):
    E = A.eye_pts(pose, an, ah)
    S = np.argwhere(img == 2)
    S = S[S[:, 0] < (S[:, 0].min() + 8)] if len(S) else S  # topmost S blob = eyes
    if not len(E) or not len(S):
        return float("nan")
    sc = np.array([S[:, 1].mean() + ch["x"] + 0.5, -(S[:, 0].mean() + ch["y"] + 0.5)])
    mc = np.array([E[:, 0].mean(), E[:, 2].mean()])
    return float(np.linalg.norm(sc - mc))


def write_head(A, pose, an, ah):
    (Rn, pn), (Rh, ph) = A.chain(pose, an, ah)
    for b, R, p in (("neck", Rn, pn), ("head", Rh, ph)):
        q = F.quat(C @ R @ C.T)
        d = C @ ((p - A.head[b]) * hm.PX)
        pose["b"][b] = [round(float(v), 4) for v in (*q, *d)]


def init(proxy_path, yaw):
    G["A"] = Head(json.loads(Path(proxy_path).read_text()), yaw)


def run_move(args):
    mv, poses = args
    A = G["A"]
    chdir = ROOT / "reference/local/hars/9/channels"
    prior = None
    out, rep = {}, []
    for fr in sorted(poses, key=int):
        pose = json.loads(json.dumps(poses[fr]))
        f = chdir / f"m{int(mv):02d}_f{int(fr):02d}.json"
        if not f.exists():
            out[fr] = pose
            continue
        ch = json.loads(f.read_text())
        img = np.array([[CODE.get(c, 0) for c in r] for r in ch["rows"]], np.int8)
        cur = local_from(A, pose)
        e0 = eye_error(A, pose, ch, img, cur[0], cur[1])
        (t, an, ah), t0, _, _ = solve(A, pose, ch, img, prior)
        e1 = eye_error(A, pose, ch, img, an, ah)
        # keep the old head when the new one is not clearly better (score margin)
        if t > t0 + 0.02:
            write_head(A, pose, an, ah)
            prior = (an, ah)
            changed = True
        else:
            prior = (cur[0], cur[1])
            changed = False
        rep.append((mv, fr, round(e0, 1), round(e1, 1), round(t0, 3), round(t, 3), changed,
                    [round(math.degrees(float(np.linalg.norm(v))), 1) for v in (an, ah)]))
        out[fr] = pose
    return mv, out, rep


def main(argv):
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--moves")
    ap.add_argument("--proxy", default=str(ROOT / "build/chronos/proxy.json"))
    ap.add_argument("--src", default=str(ROOT / "data/hars/chronos/poses.json"))
    ap.add_argument("--dry", action="store_true")
    ap.add_argument("--out")
    ap.add_argument("--jobs", type=int, default=3)
    ap.add_argument("--report")
    a = ap.parse_args(argv)
    lib = json.loads(Path(a.src).read_text())
    moves = a.moves.split(",") if a.moves else list(lib["poses"])
    jobs = [(mv, lib["poses"][mv]) for mv in moves]
    allrep = []
    with Pool(a.jobs, initializer=init, initargs=(a.proxy, lib["yaw_deg"])) as pool:
        for mv, out, rep in pool.imap_unordered(run_move, jobs):
            lib["poses"][mv] = out
            allrep += rep
            print("move", mv, len(rep), "changed", sum(r[6] for r in rep), flush=True)
    if a.report:
        Path(a.report).write_text(json.dumps(allrep))
    if a.out:
        Path(a.out).write_text(json.dumps(lib, separators=(",", ":")))
        print("wrote", a.out)
    elif not a.dry:
        Path(a.src).write_text(json.dumps(lib, separators=(",", ":")))


if __name__ == "__main__":
    main(sys.argv[1:])
