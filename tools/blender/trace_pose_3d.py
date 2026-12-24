"""Per-frame pose TRACING over the fight sprites (owner procedure, step 2 of the standard HAR procedure).

    uv run -q --no-project --with numpy python tools/blender/trace_pose_3d.py <har> [--moves 11,10] [--jobs N]
        [--from data/hars/<har>/poses.json] [--targets out.json]

Starts from the existing format-2 library (fit_pose_library_3d.py = starting guess) and re-solves every frame
so each bone's projected joints coincide with the joints TRACED on the sprite, not only the silhouette:

1. 2D targets from the sprite channel map: the red joint balls (P) are split into blobs (8-connected; big
   merged blobs are split by k-means into ~16 px pieces); every model joint (neck, shoulders, elbows, wrists,
   knees, ankles = bone heads, plus the hand/claw tip) is assigned one-to-one to the nearest blob within
   MAX_D px of its current projection (re-assigned each round). Hand tips snap to the sprite's outermost
   armour pixels around the wrist. Manual 2D targets from the override file win over the automatic ones.
2. Constrained solve: bones are rigid (limb lengths kept), every FIT bone gets a 3-axis local rotation; the
   objective is sil IoU + emblem/eye overlap - joint distance error - depth regularisation (out-of-plane
   rotation away from the start pose is penalised, so depth picks the solution nearest the plausible 3/4 start).
3. data/hars/<har>/pose_overrides.json (manual, per move/frame or "*" for all frames of a move):
     {"<move>": {"<frame>|*": {"targets": {bone: [col, row]}, "drop": [bone], "rot": {bone: [view, x, z] deg},
                              "off": [dx, dy], "copy": "<frame>", "prerot": {bone: [view, x, z]}, "lock": [bone]}}}
   targets/drop steer the solver; rot/off are applied AFTER the solve (local rotation tweaks about the view
   axis, model front X and model up Z, the same axes as the fitter); copy reuses another frame's result.
Writes the same poses.json (format 2) in place. Sprite pixels: col right, row down, in the channel map.
"""
from __future__ import annotations

import json
import math
import os
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fit_pose_library_3d as fp  # noqa: E402
import har_model as hm  # noqa: E402

ROOT = hm.ROOT
JOINTS = ["neck", "upperarm_r", "upperarm_l", "forearm_r", "forearm_l", "hand_r", "hand_l", "shin_r", "shin_l",
          "foot_r", "foot_l"]
TIPS = {"tip_r": ("hand_r", -1), "tip_l": ("hand_l", 1)}  # claw tip = hand head + TIP_LEN along rest +-Y
TIP_LEN = 7.0
MAX_D = 9.0
W_J = 0.5  # weight of the joint term (mean clipped distance / CLIP)
CLIP = 10.0
W_MAN = 2.0  # manual targets weigh more
DEPTH_REG = 0.02  # per rad of depth-axis deviation from the start pose
# limb stretch allowed toward manual targets beyond reach (fraction of the parent bone): the fight sprites draw
# knee->ankle and elbow->wrist up to ~20% longer than the MECHLAB-fitted model in kicks/punches. Kept small:
# the joint ball separates from the armour by stretch * bone length.
STRETCH = {"foot_r": 0.15, "foot_l": 0.15, "hand_r": 0.12, "hand_l": 0.12, "shin_r": 0.08, "shin_l": 0.08,
           "forearm_r": 0.08, "forearm_l": 0.08}
# joint limits (owner: no neck clipping, no limb flips). Max local rotation (deg) vs the parent: a 180-deg neck
# fold sank the head into the chest in ~40% of the jaguar frames; chest/spine flips turned the torso backwards.
LIMIT = {"neck": 15.0, "head": 20.0, "spine": 30.0, "chest": 35.0, "hand_r": 40.0, "hand_l": 40.0}
# max twist (deg) about the bone's own axis: silhouettes cannot see twist, so the solver left arms/legs turned
# up to 180 deg, which pops between frames and through the pose blending.
TWIST = {"upperarm_r": 45.0, "upperarm_l": 45.0, "forearm_r": 35.0, "forearm_l": 35.0, "thigh_r": 30.0,
         "thigh_l": 30.0, "shin_r": 20.0, "shin_l": 20.0}
W_CONT = 0.01  # per rad of limb rotation away from the previous frame's traced pose (frame-to-frame continuity)
G = None


def rotvec(R):
    """Rotation matrix -> rotation vector (axis * angle, rad), robust near 180 deg."""
    c = max(-1.0, min(1.0, (np.trace(R) - 1) / 2))
    a = math.acos(c)
    if a < 1e-6:
        return np.zeros(3)
    if a > math.pi - 1e-3:
        ax = np.sqrt(np.maximum(np.diag(R) + 1, 0) / 2)
        i = int(np.argmax(ax))
        ax = R[:, i] + np.eye(3)[:, i]
        return ax / np.linalg.norm(ax) * a
    return np.array([R[2, 1] - R[1, 2], R[0, 2] - R[2, 0], R[1, 0] - R[0, 1]]) / (2 * math.sin(a)) * a


def from_rotvec(v):
    a = float(np.linalg.norm(v))
    return np.eye(3) if a < 1e-9 else fp.rot(v / a, a)


def limit_bone(M, b, R):
    """Clamp one local rotation to LIMIT (total angle) and TWIST (about the bone's rest axis)."""
    if b in LIMIT:
        v = rotvec(R)
        a = float(np.linalg.norm(v))
        lim = math.radians(LIMIT[b])
        if a > lim:
            R = from_rotvec(v * (lim / a))
    if b in TWIST and b in M.axis:
        d = M.axis[b]
        q = fp.quat(R)  # x, y, z, w
        p = float(np.dot(q[:3], d))
        tw = 2 * math.atan2(p, q[3])  # signed twist about d
        tw = (tw + math.pi) % (2 * math.pi) - math.pi
        lim = math.radians(TWIST[b])
        if abs(tw) > lim:
            R = R @ fp.rot(d, math.copysign(lim, tw) - tw)  # remove the excess twist (twist is applied first)
    return R


W_FLIP = 0.06  # IoU per rad of body/limb rotation away from the previous frame (basin choice, see _job)
FLIP_BONES = ("pelvis", "chest")  # whole-body basin only; limbs move fast in real moves


def centre_on(tr, ch, L, off):
    """Root offset moved so the model's projected centroid sits on the sprite's (for warm starts taken from
    another frame, whose root offset belongs to that frame's sprite)."""
    T = fp.target_of(ch)
    ys, xs = np.nonzero(T)
    if not len(xs):
        return off
    P = tr.points(tr.world(L, off))
    dx = (ch["x"] + xs.mean() + 0.5) - P[:, 0].mean()
    dz = -(ch["y"] + ys.mean() + 0.5) - P[:, 2].mean()
    return off + tr.M.V.T @ np.array([dx, 0.0, dz])


def flip_dist(L, prev):
    return sum(float(np.linalg.norm(rotvec(prev[b].T @ L[b]))) for b in FLIP_BONES if b in L and b in prev)


def limit_pose(M, L):
    return {b: limit_bone(M, b, R) for b, R in L.items()}


def mat_quat(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


class Tracer:
    def __init__(self, M: fp.Model):
        self.M = M
        self.order = list(M.bones)  # proxy order is parents-first
        self.ext = {}  # bone -> extra fraction of its offset from the parent head (limb stretch, see STRETCH)
        M.axis = {}  # bone -> unit rest direction (head -> first child head), the twist axis
        for b in self.order:
            p = M.parent[b]
            if p is not None and p not in M.axis:
                d = M.head[b] - M.head[p]
                if np.linalg.norm(d) > 1e-6:
                    M.axis[p] = d / np.linalg.norm(d)

    def from_entry(self, e):
        """poses.json entry -> (local rotation per bone, root offset in model px)."""
        C = fp.C
        Rg = {}
        off = np.zeros(3)
        for b in self.order:
            t = e["b"].get(b)
            if t is None:
                Rg[b] = np.eye(3)
            else:
                Rg[b] = C.T @ mat_quat(t[:4]) @ C
                if self.M.parent[b] is None:
                    off = C.T @ np.array(t[4:7]) / hm.PX
        L = {}
        for b in self.order:
            p = self.M.parent[b]
            L[b] = Rg[b] if p is None else Rg[p].T @ Rg[b]
        return L, off

    def world(self, L, off):
        out = {}
        M = self.M
        for b in self.order:
            p = M.parent[b]
            if p is None:
                out[b] = (L[b], M.head[b] + off)
            else:
                Rp, hp = out[p]
                out[b] = (Rp @ L[b], hp + Rp @ (M.head[b] - M.head[p]) * (1.0 + self.ext.get(b, 0.0)))
        return out

    def points(self, w):
        P = np.concatenate([(self.M.pts[b] @ R.T) + h for b, (R, h) in w.items() if b in self.M.pts])
        return P @ self.M.V.T

    def joints2d(self, w):
        """bone -> screen (x, y_down) of its head; tips too."""
        V = self.M.V
        out = {}
        for b in JOINTS:
            if b in w:
                s = V @ w[b][1]
                out[b] = np.array([s[0], -s[2]])
        for t, (b, sg) in TIPS.items():
            if b in w:
                R, h = w[b]
                s = V @ (h + R @ np.array([0.0, sg * TIP_LEN, 0.0]))
                out[t] = np.array([s[0], -s[2]])
        return out

    def pack(self, L, off, s):
        w = self.world(L, off)
        b = {}
        for n, (R, h) in w.items():
            d = (h - self.M.head[n]) * hm.PX
            if np.allclose(R, np.eye(3), atol=1e-4) and np.abs(d).max() < 1e-4:
                continue
            q = fp.quat(fp.C @ R @ fp.C.T)
            b[n] = [round(float(v), 4) for v in (*q, *(fp.C @ d))]
        return {"iou": round(s, 3), "b": b}


def ik_chain(tr: "Tracer", L, off, tg):
    """Analytic init for manual targets: for each limb chain, place every targeted joint on the sphere of its
    bone length around the (already placed) parent joint, depth sign kept from the current pose, and rotate
    the bone onto it with the minimal rotation (keeps the bone's twist)."""
    M = tr.M
    chains = []
    for s in ("r", "l"):
        chains.append([(f"upperarm_{s}", f"forearm_{s}"), (f"forearm_{s}", f"hand_{s}"), (f"hand_{s}", f"tip_{s}")])
        chains.append([(f"thigh_{s}", f"shin_{s}"), (f"shin_{s}", f"foot_{s}")])
    for ch in chains:
        for bone, joint in ch:
            if joint not in tg or bone not in L:
                continue
            w = tr.world(L, off)
            R, h = w[bone]
            if joint.startswith("tip_"):
                rest = np.array([0.0, TIPS[joint][1] * TIP_LEN, 0.0])
            else:
                rest = M.head[joint] - M.head[bone]
            u = R @ rest
            ln = float(np.linalg.norm(u))
            hs = M.V @ h
            t = np.array([tg[joint][0], 0.0, -tg[joint][1]])
            dx, dz = t[0] - hs[0], t[2] - hs[2]
            d2 = dx * dx + dz * dz
            if joint in STRETCH and d2 > ln * ln:  # sprite limb longer than the model's: stretch a little
                k = min(math.sqrt(d2) / ln - 1.0, STRETCH[joint])
                tr.ext[joint] = k
                u, ln = u * (1 + k), ln * (1 + k)
            us = M.V @ u
            if d2 >= ln * ln:
                k = ln / math.sqrt(d2)
                vs = np.array([dx * k, 0.0, dz * k])
            else:
                dep = math.sqrt(ln * ln - d2)
                vs = np.array([dx, dep if us[1] >= 0 else -dep, dz])
            v = M.V.T @ vs
            a, b = u / ln, v / ln
            c = float(np.clip(a @ b, -1, 1))
            ax = np.cross(a, b)
            n = float(np.linalg.norm(ax))
            if n < 1e-6:
                continue
            Rn = fp.rot(ax / n, math.atan2(n, c)) @ R
            p = M.parent[bone]
            L[bone] = Rn if p is None else w[p][0].T @ Rn
    return L


def blobs(ch):
    """P blobs in screen coords (x, y_down): list of (centre, area).
    HARs whose joints are not painted P (Shadow: P = arm bands/shins/chest) set TRACE_NO_BLOBS=1: no automatic
    joint targets, silhouette + manual targets only."""
    if os.environ.get("TRACE_NO_BLOBS"):
        return []
    rows = ch["rows"]
    H, W = len(rows), len(rows[0]) if rows else 0
    seen = np.zeros((H, W), bool)
    out = []
    for y in range(H):
        for x in range(W):
            if rows[y][x] != "P" or seen[y, x]:
                continue
            st, comp = [(y, x)], []
            seen[y, x] = True
            while st:
                cy, cx = st.pop()
                comp.append((cy, cx))
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < H and 0 <= nx < W and not seen[ny, nx] and rows[ny][nx] == "P":
                            seen[ny, nx] = True
                            st.append((ny, nx))
            a = np.array(comp, float)
            k = max(1, int(round(len(comp) / 16.0)))
            if k == 1:
                parts = [a]
            else:  # split merged balls (waist band + hips) by k-means
                c = a[np.linspace(0, len(a) - 1, k).astype(int)]
                for _ in range(8):
                    lab = ((a[:, None, :] - c[None]) ** 2).sum(-1).argmin(1)
                    c = np.array([a[lab == i].mean(0) if (lab == i).any() else c[i] for i in range(k)])
                parts = [a[lab == i] for i in range(k) if (lab == i).any()]
            for pa in parts:
                cy, cx = pa.mean(0)
                out.append((np.array([ch["x"] + cx + 0.5, ch["y"] + cy + 0.5]), len(pa)))
    return out


def assign(j2d, bl, skip):
    """Greedy one-to-one nearest assignment of model joints to sprite blobs within MAX_D."""
    pairs = sorted((float(np.linalg.norm(p - c)), j, i) for j, p in j2d.items() if j in JOINTS and j not in skip
                   for i, (c, _a) in enumerate(bl))
    used_j, used_b, tg = set(), set(), {}
    for d, j, i in pairs:
        if d > MAX_D or j in used_j or i in used_b:
            continue
        used_j.add(j); used_b.add(i)
        tg[j] = bl[i][0]
    return tg


def tip_targets(j2d, T, ch, skip):
    """Claw tip: farthest sprite pixel from the wrist within TIP_LEN+3 px, in the forearm's direction."""
    tg = {}
    ys, xs = np.nonzero(T)
    if not len(xs):
        return tg
    pts = np.stack([ch["x"] + xs + 0.5, ch["y"] + ys + 0.5], 1)
    for t, (hb, _sg) in TIPS.items():
        fb = "forearm_" + hb[-1]
        if t in skip or hb not in j2d or fb not in j2d:
            continue
        wr, el = j2d[hb], j2d[fb]
        u = wr - el
        n = np.linalg.norm(u)
        if n < 2:
            continue
        u /= n
        rel = pts - wr
        along = rel @ u
        perp = np.abs(rel @ np.array([-u[1], u[0]]))
        ok = (along > 1) & (along < TIP_LEN + 4) & (perp < 3.5)
        if ok.sum() < 3:
            continue
        k = np.argmax(np.where(ok, along, -1))
        tg[t] = pts[k]
    return tg


def solve(tr: Tracer, ch, L0, off0, ov, prev=None):
    M = tr.M
    tr.ext = {}
    T = fp.target_of(ch)
    W, H = ch["w"], ch["h"]
    pad = 40
    Tp = np.zeros((H + 2 * pad, W + 2 * pad), bool)
    Tp[pad:pad + H, pad:pad + W] = T
    S = np.zeros_like(Tp)
    S[pad:pad + H, pad:pad + W] = np.array([[v == "S" for v in r] for r in ch["rows"]], bool)
    S = fp.dil(S) if S.any() else None
    x0, z0 = ch["x"] - pad, ch["y"] - pad
    bl = blobs(ch)
    man = {k: np.array([ch["x"] + v[0] + 0.5, ch["y"] + v[1] + 0.5]) for k, v in ov.get("targets", {}).items()}
    skip = set(ov.get("drop", [])) | set(man)
    # "lock": bones kept as given (start pose + prerot) while the limbs are re-traced; hand-posed body turns
    # (profile torso frames) that the silhouette solver would otherwise rotate back
    fit = [b for b in fp.FIT if b in L0 and b not in ov.get("lock", [])]
    L = {b: v.copy() for b, v in L0.items()}
    for b, v in ov.get("prerot", {}).items():  # pre-solve body turn: the solver then re-traces the limbs
        for k in (0, 1, 2):
            if v[k]:
                L[b] = fp.rot(M.axes[k], math.radians(v[k])) @ L[b]
    L = limit_pose(M, L)
    L0 = {b: v.copy() for b, v in L.items()}
    off = off0.copy()
    base = {b: L0[b].copy() for b in fit}

    def sil(w):
        P = tr.points(w)
        px = np.floor(P[:, 0] - x0).astype(np.int32)
        py = np.floor(-P[:, 2] - z0).astype(np.int32)
        ok = (px >= 0) & (px < W + 2 * pad) & (py >= 0) & (py < H + 2 * pad)
        m = np.zeros((H + 2 * pad, W + 2 * pad), bool)
        m[py[ok], px[ok]] = True
        m = fp.dil(m)
        e = m.copy()
        e[1:, :] &= m[:-1, :]; e[:-1, :] &= m[1:, :]
        e[:, 1:] &= e[:, :-1].copy(); e[:, :-1] &= e[:, 1:].copy()
        iou = (e & Tp).sum() / max((e | Tp).sum(), 1)
        sc = iou
        if S is not None:  # emblem/eyes must face where the sprite shows them
            o = np.argsort(-P[ok, 1])
            img = np.zeros_like(m, np.int8)
            img[py[ok][o], px[ok][o]] = M.ch_all[ok][o]
            mk = fp.dil(img == 2)
            sc += 0.15 * (mk & S).sum() / max((mk | S).sum(), 1)
        return sc, iou

    tg = {}

    def score(L, off):
        w = tr.world(L, off)
        sc, iou = sil(w)
        j = tr.joints2d(w)
        err, n = 0.0, 0.0
        for k, p in tg.items():
            if k in j:
                wt = W_MAN if k in man else 1.0
                err += wt * min(float(np.linalg.norm(j[k] - p)), CLIP) / CLIP
                n += wt
        if n:
            sc -= W_J * err / max(n, 4.0) * min(n, 8.0) / 4.0
        for b in fit:  # depth regularisation: deviation from the start pose about the two depth axes
            D = base[b].T @ L[b]
            # rotation vector of D projected on the depth axes (x, z model axes in the bone's parent frame)
            ang = math.acos(max(-1.0, min(1.0, (np.trace(D) - 1) / 2)))
            if ang > 1e-6:
                ax = np.array([D[2, 1] - D[1, 2], D[0, 2] - D[2, 0], D[1, 0] - D[0, 1]]) / (2 * math.sin(ang))
                dv = abs(float(ax @ M.axes[0]))
                sc -= DEPTH_REG * ang * math.sqrt(max(0.0, 1 - dv * dv))
        if prev is not None:  # continuity: stay near the previous frame's limb rotations
            for b in TWIST:
                if b in L and b in prev:
                    sc -= W_CONT * float(np.linalg.norm(rotvec(prev[b].T @ L[b])))
        return sc, iou

    if man:
        L = limit_pose(M, ik_chain(tr, L, off, man))
        base = {b: L[b].copy() for b in fit}
    iou0 = sil(tr.world(L0, off0))[1]
    for rnd in range(3):
        w = tr.world(L, off)
        j = tr.joints2d(w)
        tg = dict(assign(j, bl, skip))
        tg.update(man)
        best, _ = score(L, off)
        steps = (16, 8, 4, 2) if rnd == 0 else (6, 3, 1.5)
        for st in steps:
            r = math.radians(st)
            improved = True
            it = 0
            while improved and it < 3:
                improved, it = False, it + 1
                for e in (M.V.T @ np.array([1.0, 0, 0]), M.V.T @ np.array([0, 0, 1.0])):
                    for sg in (1, -1):
                        off += sg * st / 4 * e
                        sc, _ = score(L, off)
                        if sc > best + 1e-6:
                            best, improved = sc, True
                        else:
                            off -= sg * st / 4 * e
                for b in fit:
                    for k in (0, 1, 2):
                        for sg in (1, -1):
                            old = L[b]
                            L[b] = limit_bone(M, b, fp.rot(M.axes[k], sg * r) @ old)
                            sc, _ = score(L, off)
                            if sc > best + 1e-6:
                                best, improved = sc, True
                            else:
                                L[b] = old
    # guard: automatic-only frames (no manual targets/tweaks) keep the starting guess when the joint trace costs
    # silhouette (a wrong blob assignment in tumbling frames); traced manual frames always win
    if not ov and sil(tr.world(L, off))[1] < iou0 - 0.02:
        L, off = {b: v.copy() for b, v in L0.items()}, off0.copy()
    # post-solve manual rotation / offset tweaks
    for b, v in ov.get("rot", {}).items():
        for k in (0, 1, 2):
            if v[k]:
                L[b] = fp.rot(M.axes[k], math.radians(v[k])) @ L[b]
    L = limit_pose(M, L)
    if "off" in ov:
        off = off + M.V.T @ np.array([ov["off"][0], 0.0, -ov["off"][1]])
    w = tr.world(L, off)
    _, iou = sil(w)
    j = tr.joints2d(w)
    rep = {k: [round(float(p[0] - ch["x"] - 0.5), 1), round(float(p[1] - ch["y"] - 0.5), 1),
               round(float(np.linalg.norm(j[k] - p)), 1)] for k, p in tg.items() if k in j}
    return L, off, float(iou), rep


def _init(har, proxy, yaw, lib, ovr):
    global G
    M = fp.Model(json.loads(Path(proxy).read_text()), yaw)
    G = {"spec": hm.load(har), "tr": Tracer(M), "lib": lib, "ovr": ovr}


def _job(job):
    move, frames = job
    tr, spec = G["tr"], G["spec"]
    mo = G["ovr"].get(str(move), {})
    out, reps = [], {}
    res = {}
    prev, prev_off = None, None
    keep = []  # per output frame: (channels, overrides, L, off, iou)
    for f in frames:
        e = G["lib"]["poses"].get(str(move), {}).get(str(f))
        if e is None:
            continue
        ov = dict(mo.get("*", {}))
        for k, v in mo.get(str(f), {}).items():
            ov[k] = {**ov.get(k, {}), **v} if isinstance(v, dict) and isinstance(ov.get(k), dict) else v
        ch = hm.load_channels(spec, move, f)
        L0, off0 = tr.from_entry(e)
        if "start" in ov and ov["start"] in res:  # start from another frame's traced pose
            L0, off0 = res[ov["start"]][:2]
        L, off, iou, rep = solve(tr, ch, L0, off0, ov, prev)
        if prev is not None and "start" not in ov and "copy" not in ov:
            # continuity: side-view silhouettes cannot tell lying face-up from face-down or a body turned
            # +-180 deg, so the solve from the fitter guess may land in the mirror basin and the pose blending
            # then swings the whole HAR through upright. Also solve from the previous traced frame and keep it
            # unless the fitter-guess solution fits clearly better.
            L2, off2, iou2, rep2 = solve(tr, ch, prev, centre_on(tr, ch, prev, prev_off), ov, prev)
            d1, d2 = flip_dist(L, prev), flip_dist(L2, prev)
            if iou2 - W_FLIP * d2 >= iou - W_FLIP * d1:
                L, off, iou, rep = L2, off2, iou2, rep2
        prev, prev_off = L, off
        res[str(f)] = (L, off, dict(tr.ext))
        out.append((f, tr.pack(L, off, iou), e.get("iou", 0)))
        reps[f] = rep
        keep.append((ch, ov, L, off, iou))
    # backward pass: a frame (typically the first) still in the other basin than its successor is re-solved
    # from the successor's traced pose
    for i in range(len(keep) - 2, -1, -1):
        ch, ov, L, off, iou = keep[i]
        nL, noff = keep[i + 1][2], keep[i + 1][3]
        if "start" in ov or "copy" in ov or flip_dist(L, nL) < 1.5:
            continue
        tr.ext = {}
        L2, off2, iou2, rep2 = solve(tr, ch, nL, centre_on(tr, ch, nL, noff), ov, nL)
        if iou2 - W_FLIP * flip_dist(L2, nL) >= iou - W_FLIP * flip_dist(L, nL):
            f = out[i][0]
            keep[i] = (ch, ov, L2, off2, iou2)
            res[str(f)] = (L2, off2, dict(tr.ext))
            out[i] = (f, tr.pack(L2, off2, iou2), out[i][2])
            reps[f] = rep2
    for i, (f, p, o) in enumerate(out):
        src = mo.get(str(f), {}).get("copy")
        if src is not None and src in res:
            tr.ext = res[src][2]
            out[i] = (f, tr.pack(res[src][0], res[src][1], p["iou"]), o)
    return move, out, reps


def main(argv):
    har = argv[0]
    opt = {"--moves": None, "--jobs": str(max(1, (os.cpu_count() or 2) - 2)), "--from": None,
           "--proxy": f"build/{har}/proxy.json", "--targets": None}
    for i, a in enumerate(argv):
        if a in opt and i + 1 < len(argv):
            opt[a] = argv[i + 1]
    out_path = ROOT / f"data/hars/{har}/poses.json"
    lib = json.loads(out_path.read_text())
    start = json.loads(Path(opt["--from"]).read_text()) if opt["--from"] else lib
    assert lib.get("format") == 2 and start.get("format") == 2, "needs format-2 libraries (fit_pose_library_3d.py)"
    ovp = ROOT / f"data/hars/{har}/pose_overrides.json"
    ovr = json.loads(ovp.read_text()) if ovp.exists() else {}
    ovr = {k: v for k, v in ovr.items() if not k.startswith("_")}
    moves = [m for m in sorted(start["poses"], key=int) if opt["--moves"] is None or m in opt["--moves"].split(",")]
    work = sorted(((int(m), sorted(int(f) for f in start["poses"][m])) for m in moves), key=lambda kv: -len(kv[1]))
    allrep = {}
    with Pool(int(opt["--jobs"]), initializer=_init,
              initargs=(har, str(ROOT / opt["--proxy"]), float(lib["yaw_deg"]), start, ovr)) as pool:
        for move, res, reps in pool.imap_unordered(_job, work, chunksize=1):
            before = [o for _f, _p, o in res]
            for f, p, _o in res:
                lib["poses"][str(move)][str(f)] = p
            after = [p["iou"] for _f, p, _o in res]
            allrep[str(move)] = {str(f): r for f, r in reps.items()}
            print(f"m{move}: {len(res)} frames splat IoU {np.mean(before):.3f} -> {np.mean(after):.3f}", flush=True)
    out_path.write_text(json.dumps(lib, separators=(",", ":")))
    if opt["--targets"]:
        Path(opt["--targets"]).write_text(json.dumps(allrep, indent=0))


if __name__ == "__main__":
    main(sys.argv[1:])
