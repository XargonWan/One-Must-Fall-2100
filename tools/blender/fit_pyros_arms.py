"""Pyros arm pose pass: re-solve upperarm (red rod bundle), forearm (gold gauntlet) and hand (stub) of every frame.

    uv run -q --no-project --with numpy --with scipy --with pillow python tools/blender/fit_pyros_arms.py \
        [--moves 11,1,..] [--proxy build/pyros/proxy.json] [--dry]

The arm is two rigid segments (sprites: S rod bundle 22 px, bend, P gold gauntlet ~30 px). All other bones of
data/hars/pyros/poses.json are kept (body, legs, flame tubes). For each frame and side the solver picks the 3D
direction of the rods and then of the gauntlet (6 deg sphere grid + refinement) so that

  * every posed rod point lands on an S pixel and every gauntlet point on a P pixel of the original sprite
    (T = occluded/neutral, empty = penalty),
  * the sprite's S/P pixels not explained by the body/tubes are covered by the arm (reverse chamfer),
  * the arm does not cross the body (lateral prior; resolves the depth sign the silhouette cannot see),
  * the elbow stays within 125 deg, and the direction follows the previous frame of the move (continuity).

Roll: the rod stack / blade fan stays vertical (shortest twist from the world up axis). Writes only the six
arm bones (upperarm/forearm/hand l+r).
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
ARM = {"l": ("shoulder_l", "upperarm_l", "forearm_l", "hand_l", 1.0),
       "r": ("shoulder_r", "upperarm_r", "forearm_r", "hand_r", -1.0)}
ARM_BONES = ["upperarm_l", "forearm_l", "hand_l", "upperarm_r", "forearm_r", "hand_r"]
DIRS6 = TB.sphere_dirs(6.0)
DIRS9 = TB.sphere_dirs(9.0)
CODE = {".": 0, "P": 1, "S": 2, "T": 3, "#": 4}
G = {}


def frame_R(u, g):
    """Rotation taking the rest arm axis (0,g,0) to u, roll chosen so rest +Z stays close to world up."""
    u = u / np.linalg.norm(u)
    z = np.array([0, 0, 1.0]) - u[2] * u
    if np.linalg.norm(z) < 0.2:
        z = np.array([1.0, 0, 0]) - u[0] * u
    z /= np.linalg.norm(z)
    T = np.stack([u, z, np.cross(u, z)], 1)
    a = np.array([0, g, 0.0])
    ez = np.array([0, 0, 1.0])
    S = np.stack([a, ez, np.cross(a, ez)], 1)
    return T @ S.T


def batch_R(us, g):
    return np.array([frame_R(u, g) for u in us])


class Arms:
    def __init__(self, proxy, yaw):
        self.M = F.Model(proxy, yaw)
        self.V = self.M.V
        self.head = self.M.head
        pts = self.M.pts
        self.pc = self.M.pch
        self.sub = {}
        for s, (sh, ua, fa, hd, g) in ARM.items():
            k1 = np.arange(0, len(pts[ua]), 4)
            k2 = np.arange(0, len(pts[fa]), 12)
            self.sub[s] = (pts[ua][k1], self.pc[ua][k1], pts[fa][k2], self.pc[fa][k2])

    def glob(self, b, pose):
        e = pose["b"].get(b)
        if e is None:
            return np.eye(3), np.zeros(3)
        return TB.q2R(e[:4]), (C.T @ np.array(e[4:7])) / hm.PX

    def shoulder_point(self, s, pose):
        sh, ua, *_ = ARM[s]
        R, d = self.glob(sh, pose)
        return R @ (self.head[ua] - self.head[sh]) + self.head[sh] + d

    def body_mask(self, pose, ch, pad=2):
        """Dilated screen mask of all non-arm model points (body, legs, tubes)."""
        w, h = ch["w"], ch["h"]
        m = np.zeros((h, w), bool)
        for b in self.M.bones:
            if b in ARM_BONES or b not in self.M.pts:
                continue
            R, d = self.glob(b, pose)
            P = ((self.M.pts[b][::2] @ R.T + self.head[b] + d)) @ self.V.T
            px = np.floor(P[:, 0] - ch["x"]).astype(int)
            py = np.floor(-P[:, 2] - ch["y"]).astype(int)
            ok = (px >= 0) & (px < w) & (py >= 0) & (py < h)
            m[py[ok], px[ok]] = True
        return ndimage.binary_closing(ndimage.binary_dilation(m, iterations=1), iterations=1)


def project(V, P):
    return P @ V.T


def lookup(img, ch, P):
    w, h = img.shape[1], img.shape[0]
    px = np.floor(P[..., 0] - ch["x"]).astype(int)
    py = np.floor(-P[..., 2] - ch["y"]).astype(int)
    ok = (px >= 0) & (px < w) & (py >= 0) & (py < h)
    out = np.full(px.shape, -1, np.int8)
    out[ok] = img[py[ok], px[ok]]
    return out


def val(code, want):
    """per point score: exact channel 1, other arm colour .3, body T/flame .05 (occluded?), empty/outside -.8"""
    return np.where(code == want, 1.0, np.where((code == 1) | (code == 2), 0.3,
                                                np.where(code >= 3, 0.05, -0.8)))


def belly_targets(img, ch):
    """Idle arms (m11): the sprite arm is a thick S rod running down-and-out from the shoulder to the elbow, then the
    P gauntlet held horizontally across the belly. Returns {screen side: elbow screen point} read from the S pixels
    of rows above the belly bar (bottom 3 rows of each S component) and the horizontal gauntlet direction."""
    S = (img == 2)
    S[37:] = False
    lab, n = ndimage.label(S, structure=np.ones((3, 3)))
    out = {}
    for i in range(1, n + 1):
        ys, xs = np.nonzero(lab == i)
        if len(ys) < 15:
            continue
        low = ys >= ys.max() - 2
        cx, cy = xs[low].mean() + 0.5, ys[low].mean() + 0.5
        side = "L" if xs.mean() < img.shape[1] / 2 else "R"
        out[side] = (cx + ch["x"], -(cy + ch["y"]))
    return out


def solve_side(A, s, pose, ch, img, U, prior, w_lat=0.6, w_prior=0.12, w_cov=1.6, tgt=None, w_el=0.05, w_dir=0.8):
    sh, ua, fa, hd, g = ARM[s]
    J0 = A.shoulder_point(s, pose)
    pu, cu, pf, cf = A.sub[s]
    Lel = A.head[fa] - A.head[ua]
    Lf = A.head[hd] - A.head[fa]
    V = A.V
    Uxy = np.argwhere(U)
    if len(Uxy) > 120:
        Uxy = Uxy[:: len(Uxy) // 120 + 1]
    Uscr = np.stack([Uxy[:, 1] + ch["x"] + 0.5, -(Uxy[:, 0] + ch["y"] + 0.5)], 1) if len(Uxy) else np.zeros((0, 2))
    nU = max(1, int(U.sum()))
    side = np.array([0, g, 0.0])
    el_t = None
    if tgt:
        jx = (J0 @ V.T)[0]
        el_t = tgt.get("L" if jx < ch["x"] + ch["w"] / 2 else "R")

    def belly(R1, R2):
        """penalty: elbow off the sprite rod end, gauntlet not horizontal on screen"""
        if el_t is None:
            return 0.0
        E = J0 + R1 @ Lel
        e = E @ V.T
        pen = w_el * math.hypot(e[0] - el_t[0], e[2] - el_t[1])
        if R2 is not None:
            f = (R2 @ Lf) @ V.T
            n = math.hypot(f[0], f[2])
            pen += w_dir * (abs(f[2]) / n if n > 1e-6 else 1.0)
        return pen

    def cover(P2):  # P2 (n,2) screen points -> mean over U samples of exp(-d^2/2.2^2)
        if not len(Uscr):
            return 0.0
        d2 = ((Uscr[:, None, :] - P2[None, :, :]) ** 2).sum(-1).min(1)
        return float(np.exp(-d2 / 4.8).mean())

    # ---- stage 1: rod direction
    R1s = batch_R(DIRS6, g)
    sc1 = np.zeros(len(DIRS6))
    for i, R in enumerate(R1s):
        P = (pu @ R.T + J0) @ V.T
        m = val(lookup(img, ch, P), 2).mean()
        tip = ((R @ Lel + J0) @ V.T)
        c = cover(P[::6][:, [0, 2]]) if len(Uscr) else 0.0
        sc1[i] = m + w_cov * 0.5 * c - w_lat * max(0.0, -0.15 - float(DIRS6[i] @ side))
        if prior is not None:
            sc1[i] -= w_prior * (1 - float(DIRS6[i] @ prior[0]))
        sc1[i] -= belly(R, None)
    order = np.argsort(-sc1)
    top = []
    for i in order:
        if all(float(DIRS6[i] @ DIRS6[j]) < math.cos(math.radians(14)) for j in top):
            top.append(i)
        if len(top) >= 10:
            break
    # ---- stage 2: gauntlet direction per rod candidate
    best = None
    for i in top:
        R1 = R1s[i]
        E = J0 + R1 @ Lel
        Pu = (pu @ R1.T + J0) @ V.T
        mu = val(lookup(img, ch, Pu), 2).mean()
        cu_ = cover(Pu[::6][:, [0, 2]]) if len(Uscr) else 0.0
        for u2 in DIRS9:
            if float(u2 @ DIRS6[i]) < math.cos(math.radians(125)):
                continue
            R2 = frame_R(u2, g)
            Pf = (pf @ R2.T + E) @ V.T
            mf = val(lookup(img, ch, Pf), 1).mean()
            cc = cover(np.concatenate([Pu[::6][:, [0, 2]], Pf[::5][:, [0, 2]]])) if len(Uscr) else 0.0
            sc = 0.5 * (mu + mf) + w_cov * cc - w_lat * max(0.0, -0.15 - float(DIRS6[i] @ side)) \
                - 0.5 * w_lat * max(0.0, -0.3 - float(u2 @ side))
            if prior is not None:
                sc -= w_prior * (2 - float(DIRS6[i] @ prior[0]) - float(u2 @ prior[1]))
            sc -= belly(R1, R2)
            if best is None or sc > best[0]:
                best = (sc, DIRS6[i], u2)
    sc, u1, u2 = best

    def total(u1, u2):
        R1, R2 = frame_R(u1, g), frame_R(u2, g)
        E = J0 + R1 @ Lel
        Pu = (pu @ R1.T + J0) @ V.T
        Pf = (pf @ R2.T + E) @ V.T
        mu = val(lookup(img, ch, Pu), 2).mean()
        mf = val(lookup(img, ch, Pf), 1).mean()
        cc = cover(np.concatenate([Pu[::6][:, [0, 2]], Pf[::5][:, [0, 2]]])) if len(Uscr) else 0.0
        t = 0.5 * (mu + mf) + w_cov * cc - w_lat * max(0.0, -0.15 - float(u1 @ side)) \
            - 0.5 * w_lat * max(0.0, -0.3 - float(u2 @ side))
        if float(u1 @ u2) < math.cos(math.radians(125)):
            t -= 1.0
        if prior is not None:
            t -= w_prior * (2 - float(u1 @ prior[0]) - float(u2 @ prior[1]))
        return t - belly(R1, R2)

    # ---- stage 3: local refinement (random-free coordinate search, shrinking steps)
    cur = total(u1, u2)
    for step in (4.0, 2.0, 1.0):
        improved = True
        while improved:
            improved = False
            for which in (0, 1):
                u = (u1, u2)[which]
                a = np.cross(u, [0, 0, 1.0])
                a = a / np.linalg.norm(a) if np.linalg.norm(a) > 1e-6 else np.array([1.0, 0, 0])
                b = np.cross(u, a)
                for da, db in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    v = u + math.tan(math.radians(step)) * (da * a + db * b)
                    v /= np.linalg.norm(v)
                    t = total(v, u2) if which == 0 else total(u1, v)
                    if t > cur + 1e-6:
                        cur = t
                        if which == 0:
                            u1 = v
                        else:
                            u2 = v
                        improved = True
    return u1, u2, cur, J0


def write_arm(A, s, pose, u1, u2, J0):
    sh, ua, fa, hd, g = ARM[s]
    R1, R2 = frame_R(u1, g), frame_R(u2, g)
    E = J0 + R1 @ (A.head[fa] - A.head[ua])
    Hh = E + R2 @ (A.head[hd] - A.head[fa])
    for b, R, p in ((ua, R1, J0), (fa, R2, E), (hd, R2, Hh)):
        q = F.quat(C @ R @ C.T)
        d = C @ ((p - A.head[b]) * hm.PX)
        pose["b"][b] = [round(float(v), 4) for v in (*q, *d)]


def code_img(ch):
    return np.array([[CODE.get(c, 0) for c in r] for r in ch["rows"]], np.int8)


def init(proxy_path, yaw, belly=False):
    G["A"] = Arms(json.loads(Path(proxy_path).read_text()), yaw)
    G["belly"] = belly


def run_move(args):
    mv, poses = args
    A = G["A"]
    chdir = ROOT / "reference/local/hars/3/channels"
    prior = {"l": None, "r": None}
    out, stats = {}, {"fit": 0, "nochan": 0}
    for fr in sorted(poses, key=int):
        pose = json.loads(json.dumps(poses[fr]))
        f = chdir / f"m{int(mv):02d}_f{int(fr):02d}.json"
        if not f.exists():
            stats["nochan"] += 1
            out[fr] = pose
            continue
        ch = json.loads(f.read_text())
        img = code_img(ch)
        arm_col = (img == 1) | (img == 2)
        U = arm_col & ~A.body_mask(pose, ch)
        covered = np.zeros_like(U)
        res = {}
        for it in range(2):
            for s in ("r", "l") if it == 0 else ("l", "r"):
                Us = U & ~covered if it == 0 else U & ~res.get("cov_" + ("l" if s == "r" else "r"), covered)
                u1, u2, sc, J0 = solve_side(A, s, pose, ch, img, Us, prior[s],
                                            tgt=belly_targets(img, ch) if G.get("belly") and mv == "11" else None)
                res[s] = (u1, u2, sc, J0)
                # pixels this arm explains
                sh, ua, fa, hd, g = ARM[s]
                pu, cu, pf, cf = A.sub[s]
                R1, R2 = frame_R(u1, g), frame_R(u2, g)
                E = J0 + R1 @ (A.head[fa] - A.head[ua])
                P = np.concatenate([(pu @ R1.T + J0) @ A.V.T, (pf @ R2.T + E) @ A.V.T])
                m = np.zeros_like(U)
                px = np.floor(P[:, 0] - ch["x"]).astype(int)
                py = np.floor(-P[:, 2] - ch["y"]).astype(int)
                ok = (px >= 0) & (px < ch["w"]) & (py >= 0) & (py < ch["h"])
                m[py[ok], px[ok]] = True
                m = ndimage.binary_dilation(m, iterations=2)
                res["cov_" + s] = m
                if it == 0:
                    covered |= m
        for s in "lr":
            u1, u2, sc, J0 = res[s]
            write_arm(A, s, pose, u1, u2, J0)
            prior[s] = (u1, u2)
        stats["fit"] += 1
        out[fr] = pose
    return mv, out, stats


def main(argv):
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--moves")
    ap.add_argument("--proxy", default=str(ROOT / "build/pyros/proxy.json"))
    ap.add_argument("--dry", action="store_true")
    ap.add_argument("--out")
    ap.add_argument("--belly", action="store_true", help="m11: elbow/gauntlet targets read from the idle sprites")
    ap.add_argument("--jobs", type=int, default=3)
    a = ap.parse_args(argv)
    pf = ROOT / "data/hars/pyros/poses.json"
    lib = json.loads(pf.read_text())
    moves = a.moves.split(",") if a.moves else list(lib["poses"])
    jobs = [(mv, lib["poses"][mv]) for mv in moves]
    tot = {"fit": 0, "nochan": 0}
    with Pool(a.jobs, initializer=init, initargs=(a.proxy, lib["yaw_deg"], a.belly)) as pool:
        for mv, out, st in pool.imap_unordered(run_move, jobs):
            lib["poses"][mv] = out
            for k in tot:
                tot[k] += st[k]
            print("move", mv, st, flush=True)
    print(tot)
    if a.out:
        Path(a.out).write_text(json.dumps(lib, separators=(",", ":")))
        print("wrote", a.out)
    elif not a.dry:
        pf.write_text(json.dumps(lib, separators=(",", ":")))
        print("wrote", pf)


if __name__ == "__main__":
    main(sys.argv[1:])
