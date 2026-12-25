"""Chronos leg pose pass: re-solve thigh / shin / foot of every frame from the sprites (derived from fit_chronos_arms.py).

    uv run -q --no-project --with numpy --with scipy --with pillow python tools/blender/fit_chronos_legs.py \
        [--moves 41,..] [--proxy build/chronos/proxy.json] [--dry] [--out file] [--jobs 3]

The leg is a 3-segment chain from the (posed) hip ball: thigh -> shin -> foot. For each frame and leg the solver picks the 3D
direction of the thigh (6 deg sphere grid), then of the shin (9 deg grid, knee flexion limit, knee bends backward), then of
the foot (ankle limit), and refines all three, so that

  * every posed leg point lands on a sprite pixel of its own channel (T = tube/foot, P = gold rings; empty = penalty),
  * the sprite's T/P pixels not explained by the rest of the body (non-leg bones, arms as already posed) are covered
    by the legs (reverse chamfer; the other leg's pixels are shared out by solving r then l, twice),
  * the leg does not cross to the other side of the body (weak lateral prior, resolves the depth sign),
  * the direction follows the previous frame of the move (continuity).
Writes only thigh/shin/foot l+r; all other bones of data/hars/chronos/poses.json are kept. Frames without a channel file
get their legs reset to the rest hang (the old values belonged to the old, shorter skeleton).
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
LEG = {"l": ("pelvis", "thigh_l", "shin_l", "foot_l", 1.0),
       "r": ("pelvis", "thigh_r", "shin_r", "foot_r", -1.0)}
LEG_BONES = ["thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r"]
DIRS6 = TB.sphere_dirs(6.0)
DIRS9 = TB.sphere_dirs(9.0)
CODE = {".": 0, "P": 1, "S": 2, "T": 3, "#": 4}
FOOT_AXIS = np.array([4.0, 0.0, -1.82])  # foot bone head->tail in chronos_parts.py BONES (toe forward, slightly down)
G = {}


def rodrigues(a, u):
    a = a / np.linalg.norm(a)
    u = u / np.linalg.norm(u)
    v = np.cross(a, u)
    c = float(a @ u)
    if c < -0.9999:
        p = np.cross(a, [1.0, 0, 0])
        p = p / np.linalg.norm(p) if np.linalg.norm(p) > 1e-6 else np.array([0, 1.0, 0])
        return 2 * np.outer(p, p) - np.eye(3)
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + K + K @ K / (1 + c)


def axis_rot(u, ang):
    u = u / np.linalg.norm(u)
    K = np.array([[0, -u[2], u[1]], [u[2], 0, -u[0]], [-u[1], u[0], 0]])
    return np.eye(3) + math.sin(ang) * K + (1 - math.cos(ang)) * K @ K


def seg_R(a, u, rest_vec, pref):
    """Rotation taking axis a to u; roll about u so the rotated rest_vec is closest to pref (model front / up)."""
    R0 = rodrigues(a, u)
    w = R0 @ rest_vec
    uu = u / np.linalg.norm(u)
    w = w - (w @ uu) * uu
    p = pref - (pref @ uu) * uu
    if np.linalg.norm(w) < 1e-6 or np.linalg.norm(p) < 1e-6:
        return R0
    w, p = w / np.linalg.norm(w), p / np.linalg.norm(p)
    ang = math.atan2(float(uu @ np.cross(w, p)), float(w @ p))
    return axis_rot(uu, ang) @ R0


class Legs:
    def __init__(self, proxy, yaw):
        self.M = F.Model(proxy, yaw)
        self.V = self.M.V
        self.head = self.M.head
        pts = self.M.pts
        self.pc = self.M.pch
        self.sub = {}
        self.ax = {}
        for s, (pl, th, sh, ft, g) in LEG.items():
            k1 = np.arange(0, len(pts[th]), 4)
            k2 = np.arange(0, len(pts[sh]), 4)
            k3 = np.arange(0, len(pts[ft]), 3)
            self.sub[s] = (pts[th][k1], self.pc[th][k1], pts[sh][k2], self.pc[sh][k2], pts[ft][k3], self.pc[ft][k3])
            a1 = self.head[sh] - self.head[th]
            a2 = self.head[ft] - self.head[sh]
            self.ax[s] = (a1 / np.linalg.norm(a1), a2 / np.linalg.norm(a2), FOOT_AXIS / np.linalg.norm(FOOT_AXIS),
                          float(np.linalg.norm(a1)), float(np.linalg.norm(a2)))

    def glob(self, b, pose):
        e = pose["b"].get(b)
        if e is None:
            return np.eye(3), np.zeros(3)
        return TB.q2R(e[:4]), (C.T @ np.array(e[4:7])) / hm.PX

    def hip_point(self, s, pose):
        pl, th, *_ = LEG[s]
        R, d = self.glob(pl, pose)
        return R @ (self.head[th] - self.head[pl]) + self.head[pl] + d

    def body_mask(self, pose, ch, pad=2):
        w, h = ch["w"], ch["h"]
        m = np.zeros((h, w), bool)
        for b in self.M.bones:
            if b in LEG_BONES or b not in self.M.pts:
                continue
            R, d = self.glob(b, pose)
            P = ((self.M.pts[b][::2] @ R.T + self.head[b] + d)) @ self.V.T
            px = np.floor(P[:, 0] - ch["x"]).astype(int)
            py = np.floor(-P[:, 2] - ch["y"]).astype(int)
            ok = (px >= 0) & (px < w) & (py >= 0) & (py < h)
            m[py[ok], px[ok]] = True
        return ndimage.binary_closing(ndimage.binary_dilation(m, iterations=1), iterations=1)


def lookup(img, ch, P):
    w, h = img.shape[1], img.shape[0]
    px = np.floor(P[..., 0] - ch["x"]).astype(int)
    py = np.floor(-P[..., 2] - ch["y"]).astype(int)
    ok = (px >= 0) & (px < w) & (py >= 0) & (py < h)
    out = np.full(px.shape, -1, np.int8)
    out[ok] = img[py[ok], px[ok]]
    return out


def val(code, want):
    arm = (code == 1) | (code == 3)
    wantarm = (want == 1) | (want == 3)
    return np.where(code == want, 1.0, np.where(arm & wantarm, 0.4, np.where((code == 2) | (code == 4), 0.05, -0.8)))


UP = np.array([0, 0, 1.0])
FWD = np.array([1.0, 0, 0])


def chain(A, s, J0, u1, u2, u3):
    a1, a2, a3, L1, L2 = A.ax[s]
    R1 = seg_R(a1, u1, FWD, FWD)
    K = J0 + R1 @ (a1 * L1)
    R2 = seg_R(a2, u2, FWD, FWD)
    N = K + R2 @ (a2 * L2)
    R3 = seg_R(a3, u3, UP, UP)
    return R1, R2, R3, K, N


def solve_side(A, s, pose, ch, img, U, prior, w_lat=0.3, w_prior=0.12, w_cov=1.6, w_knee=0.5):
    pl, th, sh, ft, g = LEG[s]
    J0 = A.hip_point(s, pose)
    pt, ct, ps, cs, pf, cf = A.sub[s]
    a1, a2, a3, L1, L2 = A.ax[s]
    V = A.V
    Uxy = np.argwhere(U)
    if len(Uxy) > 160:
        Uxy = Uxy[:: len(Uxy) // 160 + 1]
    Uscr = np.stack([Uxy[:, 1] + ch["x"] + 0.5, -(Uxy[:, 0] + ch["y"] + 0.5)], 1) if len(Uxy) else np.zeros((0, 2))
    side = np.array([0, g, 0.0])

    def cover(P2):
        if not len(Uscr):
            return 0.0
        d2 = ((Uscr[:, None, :] - P2[None, :, :]) ** 2).sum(-1).min(1)
        return float(np.exp(-d2 / 4.8).mean())

    def knee_pen(u1, u2):
        cy = float(np.cross(u1, u2)[1])  # >0: shin swings backward (-x) from the thigh
        return w_knee * max(0.0, -cy - 0.02) * 2.0

    def lat(u):
        return w_lat * max(0.0, -0.15 - float(u @ side))

    def scr(P):
        return P[::5][:, [0, 2]]

    def total(u1, u2, u3):
        R1, R2, R3, K, N = chain(A, s, J0, u1, u2, u3)
        P1 = (pt @ R1.T + J0) @ V.T
        P2 = (ps @ R2.T + K) @ V.T
        P3 = (pf @ R3.T + N) @ V.T
        m = (val(lookup(img, ch, P1), ct).mean() * 0.35 + val(lookup(img, ch, P2), cs).mean() * 0.4
             + val(lookup(img, ch, P3), cf).mean() * 0.25)
        cc = cover(np.concatenate([scr(P1), scr(P2), scr(P3)])) if len(Uscr) else 0.0
        t = m + w_cov * cc - lat(u1) - 0.7 * lat(u2) - knee_pen(u1, u2)
        if float(u1 @ u2) < math.cos(math.radians(150)):
            t -= 1.0
        if float(u3 @ (seg_R(a2, u2, FWD, FWD) @ a3)) < math.cos(math.radians(80)):
            t -= 0.6
        if prior is not None:
            t -= w_prior * (3 - float(u1 @ prior[0]) - float(u2 @ prior[1]) - float(u3 @ prior[2]))
        return t

    # stage 1: thigh direction
    sc1 = np.zeros(len(DIRS6))
    for i, u in enumerate(DIRS6):
        R1 = seg_R(a1, u, FWD, FWD)
        K = J0 + R1 @ (a1 * L1)
        P = (pt @ R1.T + J0) @ A.V.T
        sc1[i] = val(lookup(img, ch, P), ct).mean() + w_cov * 0.5 * (cover(scr(P)) if len(Uscr) else 0.0) - lat(u)
        if prior is not None:
            sc1[i] -= w_prior * (1 - float(u @ prior[0]))
    top = []
    for i in np.argsort(-sc1):
        if all(float(DIRS6[i] @ DIRS6[j]) < math.cos(math.radians(14)) for j in top):
            top.append(i)
        if len(top) >= 8:
            break
    # stage 2: shin direction per thigh candidate (foot kept at its rest continuation of the shin)
    best = None
    for i in top:
        u1 = DIRS6[i]
        R1 = seg_R(a1, u1, FWD, FWD)
        K = J0 + R1 @ (a1 * L1)
        P1 = (pt @ R1.T + J0) @ V.T
        m1 = val(lookup(img, ch, P1), ct).mean()
        for u2 in DIRS9:
            if float(u2 @ u1) < math.cos(math.radians(150)):
                continue
            R2 = seg_R(a2, u2, FWD, FWD)
            P2 = (ps @ R2.T + K) @ V.T
            m2 = val(lookup(img, ch, P2), cs).mean()
            cc = cover(np.concatenate([scr(P1), scr(P2)])) if len(Uscr) else 0.0
            sc = 0.5 * (m1 + m2) + w_cov * cc - lat(u1) - 0.7 * lat(u2) - knee_pen(u1, u2)
            if prior is not None:
                sc -= w_prior * (2 - float(u1 @ prior[0]) - float(u2 @ prior[1]))
            if best is None or sc > best[0]:
                best = (sc, u1, u2)
    _, u1, u2 = best
    # stage 3: foot direction
    best3 = None
    R1, R2, _, K, N = chain(A, s, J0, u1, u2, a3)
    for u3 in DIRS9:
        t = total(u1, u2, u3)
        if best3 is None or t > best3[0]:
            best3 = (t, u3)
    cur, u3 = best3
    # stage 4: local refinement of all three directions
    us = [u1, u2, u3]
    for step in (4.0, 2.0, 1.0):
        improved = True
        while improved:
            improved = False
            for which in (0, 1, 2):
                u = us[which]
                a = np.cross(u, [0, 0, 1.0])
                a = a / np.linalg.norm(a) if np.linalg.norm(a) > 1e-6 else np.array([1.0, 0, 0])
                b = np.cross(u, a)
                for da, db in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    v = u + math.tan(math.radians(step)) * (da * a + db * b)
                    v = v / np.linalg.norm(v)
                    trial = list(us)
                    trial[which] = v
                    t = total(*trial)
                    if t > cur + 1e-6:
                        cur, us, improved = t, trial, True
                        u = v
    return us[0], us[1], us[2], cur, J0


def write_leg(A, s, pose, u1, u2, u3, J0):
    pl, th, sh, ft, g = LEG[s]
    R1, R2, R3, K, N = chain(A, s, J0, u1, u2, u3)
    for b, R, p in ((th, R1, J0), (sh, R2, K), (ft, R3, N)):
        q = F.quat(C @ R @ C.T)
        d = C @ ((p - A.head[b]) * hm.PX)
        pose["b"][b] = [round(float(v), 4) for v in (*q, *d)]


def code_img(ch):
    return np.array([[CODE.get(c, 0) for c in r] for r in ch["rows"]], np.int8)


def init(proxy_path, yaw):
    G["A"] = Legs(json.loads(Path(proxy_path).read_text()), yaw)


def run_move(args):
    mv, poses = args
    A = G["A"]
    chdir = ROOT / "reference/local/hars/9/channels"
    prior = {"l": None, "r": None}
    out, stats = {}, {"fit": 0, "nochan": 0}
    for fr in sorted(poses, key=int):
        pose = json.loads(json.dumps(poses[fr]))
        f = chdir / f"m{int(mv):02d}_f{int(fr):02d}.json"
        if not f.exists():
            stats["nochan"] += 1
            for b in LEG_BONES:
                pose["b"].pop(b, None)
            out[fr] = pose
            continue
        ch = json.loads(f.read_text())
        img = code_img(ch)
        leg_col = (img == 1) | (img == 3)
        U = leg_col & ~A.body_mask(pose, ch)
        covered = np.zeros_like(U)
        res = {}
        for it in range(2):
            for s in ("r", "l") if it == 0 else ("l", "r"):
                Us = U & ~covered if it == 0 else U & ~res.get("cov_" + ("l" if s == "r" else "r"), covered)
                u1, u2, u3, sc, J0 = solve_side(A, s, pose, ch, img, Us, prior[s])
                res[s] = (u1, u2, u3, sc, J0)
                pl, th, sh, ft, g = LEG[s]
                pt, ct, ps, cs, pf, cf = A.sub[s]
                R1, R2, R3, K, N = chain(A, s, J0, u1, u2, u3)
                P = np.concatenate([(pt @ R1.T + J0) @ A.V.T, (ps @ R2.T + K) @ A.V.T, (pf @ R3.T + N) @ A.V.T])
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
            u1, u2, u3, sc, J0 = res[s]
            write_leg(A, s, pose, u1, u2, u3, J0)
            prior[s] = (u1, u2, u3)
        stats["fit"] += 1
        out[fr] = pose
    return mv, out, stats


def main(argv):
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--moves")
    ap.add_argument("--proxy", default=str(ROOT / "build/chronos/proxy.json"))
    ap.add_argument("--dry", action="store_true")
    ap.add_argument("--out")
    ap.add_argument("--jobs", type=int, default=3)
    a = ap.parse_args(argv)
    pf = ROOT / "data/hars/chronos/poses.json"
    lib = json.loads(pf.read_text())
    moves = a.moves.split(",") if a.moves else list(lib["poses"])
    jobs = [(mv, lib["poses"][mv]) for mv in moves]
    tot = {"fit": 0, "nochan": 0}
    with Pool(a.jobs, initializer=init, initargs=(a.proxy, lib["yaw_deg"])) as pool:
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
