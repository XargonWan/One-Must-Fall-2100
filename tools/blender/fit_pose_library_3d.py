"""3D pose library: one pose per original sprite frame, solved with the model YAWED like the in-game camera.

    uv run -q --no-project --with numpy python tools/blender/fit_pose_library_3d.py <har> [--moves 11,..]
        [--jobs N] [--yaw DEG] [--yaw-search] [--proxy build/<har>/proxy.json]

Needs the point proxy of the built model (tools/blender/export_pose_proxy.py) and the sprite channel maps
(reference/local, original data; sprite_ref.py is run first like fit_pose_library.py).

View: the model (facing +X, Blender coords X right / Y depth / Z up) is rotated about Z by -yaw (front
turned toward the camera at -Y), then projected orthographically on the X/Z screen plane: the same view as
HarView3D with data/hars/<har>/view.json yaw_deg. Every FIT bone gets a full 3D local rotation (3 axes:
view axis = the old screen-plane angle, plus two depth axes, lightly regularised) and the root a screen
offset; objective = silhouette IoU against the sprite mask.

Writes data/hars/<har>/poses.json (format 2):
 {"har", "id", "px", "format": 2, "yaw_deg", "elev_deg", "bones": [...],
  "poses": {"<move>": {"<sprite>": {"iou": f, "b": {bone: [qx, qy, qz, qw, dx, dy, dz]}}}}}
b[bone] is the bone's GLOBAL transform relative to rest in Godot/glTF model coords (X right, Y up, Z toward
the side camera): rest point p -> R(q) (p - pivot_rest) + pivot_rest + d. Missing bones = rest.
--yaw-search fits the idle frames for yaw = view.json +-15/30 deg, prints the IoU per yaw and keeps the best.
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
import har_model as hm  # noqa: E402

ROOT = hm.ROOT
FIT = ["pelvis", "spine", "chest", "neck", "head", "upperarm_r", "forearm_r", "hand_r", "upperarm_l", "forearm_l",
       "hand_l", "thigh_r", "shin_r", "foot_r", "thigh_l", "shin_l", "foot_l", "x_flail_stem"]
CHAINS = (("thigh_r", "shin_r"), ("thigh_l", "shin_l"), ("upperarm_r", "forearm_r"), ("upperarm_l", "forearm_l"))
DEPTH_PENALTY = 0.002  # IoU per rad of out-of-plane rotation (silhouettes barely constrain depth)
# legs kick in the screen plane in a 2D fighter: out-of-plane leg rotation is penalised harder, otherwise
# a kick leg reaching toward the camera scores as well as the sideways leg the sprite shows
# tracing terms: besides the silhouette, the sprite's painted landmarks must coincide with the model's: the red
# joint balls (P: shoulders, elbows, wrists, waist, hips, knees, ankles) pin every limb segment, and the cat
# emblem/eyes (S) tell which way the chest and head face. Score = sil IoU + W_P * IoU(P) + W_S * IoU(S)
# on the front-most (z-buffered) model points, masks dilated 1 px.
W_CH = {1: 0.35, 2: 0.2}
DEPTH_PENALTY_BONE = {"thigh_r": 0.012, "thigh_l": 0.012, "shin_r": 0.008, "shin_l": 0.008}
# --roll: body-roll search. The sprite body of some HARs (Flail) is rolled 15-35 deg while the legs stay level, and the
# stem (x_flail_stem, pivot at the axle) leans separately: grid over the chest/spine roll axes + a stem lean search,
# regularised (roll beyond ROLL_LIM deg, stem beyond STEM_LIM deg, stem depth axes) so the search cannot twist freely.
ROLL = False
ROLL_LIM, STEM_LIM = 40.0, 25.0
# --tumble: airborne tumble frames (jump/knockdown) face any way: multi-start over the pelvis in-plane roll, the roll about the
# model front axis (face-up/down, on the back) and the root yaw (0/90/180/270), then refine the best 5 starts
TUMBLE = False
G = None  # per-process state
GUARD = None  # optional callable(M, ang, off) -> penalty subtracted from every score (limb-assignment guard)


def rot(axis, a):
    x, y, z = axis
    c, s, t = math.cos(a), math.sin(a), 1 - math.cos(a)
    return np.array([[t * x * x + c, t * x * y - s * z, t * x * z + s * y],
                     [t * x * y + s * z, t * y * y + c, t * y * z - s * x],
                     [t * x * z - s * y, t * y * z + s * x, t * z * z + c]])


class Model:
    def __init__(self, proxy, yaw_deg):
        self.bones = proxy["bones"]
        self.parent = proxy["parent"]
        self.head = {b: np.array(proxy["head"][b]) / hm.PX for b in self.bones}  # px
        self.pts, self.pch = {}, {}
        pch = proxy.get("pch", {})
        for b, p in proxy["points"].items():
            a = np.array(p) / hm.PX
            k = np.sort(np.unique(np.round(a / 0.45).astype(np.int32), axis=0, return_index=True)[1])
            self.pts[b] = a[k] - self.head[b]
            self.pch[b] = np.array(pch[b])[k] if b in pch else np.full(len(k), 3)
        self.ch_all = np.concatenate([self.pch[b] for b in self.bones if b in self.pts])
        self.set_yaw(yaw_deg)
        self.fit = [b for b in FIT if b in self.head]

    def set_yaw(self, yaw_deg):
        self.yaw = yaw_deg
        self.V = rot((0, 0, 1), -math.radians(yaw_deg))
        # local rotation axes in model space: view axis (screen normal = in-plane angle), model front X, model up Z
        self.axes = [self.V.T @ np.array([0, 1.0, 0]), np.array([1.0, 0, 0]), np.array([0, 0, 1.0])]

    def world(self, ang, off):
        """ang: bone -> (a_view, a_x, a_z) local rotations; returns bone -> (R, head_posed) in model px."""
        out = {}
        offm = self.V.T @ np.array([off[0], 0.0, off[1]])
        for b in self.bones:
            a = ang.get(b)
            L = np.eye(3)
            if a is not None:
                for ax, v in zip(self.axes, a):
                    if v:
                        L = rot(ax, v) @ L
            p = self.parent[b]
            if p is None:
                out[b] = (L, self.head[b] + offm)
            else:
                Rp, hp = out[p]
                out[b] = (Rp @ L, hp + Rp @ (self.head[b] - self.head[p]))
        return out

    def project(self, ang, off):
        w = self.world(ang, off)
        P = np.concatenate([(self.pts[b] @ R.T) + h for b, (R, h) in w.items() if b in self.pts])
        return P @ self.V.T  # screen: x, depth, z

    def chmasks(self, ang, off, x0, z0, W, H, chans=(1, 2)):
        """Front-most channel per pixel (z-buffer on the points): {ch: bool mask}."""
        P = self.project(ang, off)
        px = np.floor(P[:, 0] - x0).astype(np.int32)
        py = np.floor(-P[:, 2] - z0).astype(np.int32)
        ok = (px >= 0) & (px < W) & (py >= 0) & (py < H)
        px, py, d, c = px[ok], py[ok], P[ok, 1], self.ch_all[ok]
        o = np.argsort(-d)  # far first; nearer points (smaller depth toward the -Y camera) overwrite
        img = np.zeros((H, W), np.int8)
        img[py[o], px[o]] = c[o]
        return {k: img == k for k in chans}

    def mask(self, ang, off, x0, z0, W, H):
        P = self.project(ang, off)
        px = np.floor(P[:, 0] - x0).astype(np.int32)
        py = np.floor(-P[:, 2] - z0).astype(np.int32)
        ok = (px >= 0) & (px < W) & (py >= 0) & (py < H)
        m = np.zeros((H + 2, W + 2), bool)
        m[py[ok] + 1, px[ok] + 1] = True
        # closing 3x3: fills splat gaps without growing the silhouette
        d = m.copy()
        d[1:, :] |= m[:-1, :]; d[:-1, :] |= m[1:, :]
        d2 = d.copy()
        d2[:, 1:] |= d[:, :-1]; d2[:, :-1] |= d[:, 1:]
        e = d2.copy()
        e[1:, :] &= d2[:-1, :]; e[:-1, :] &= d2[1:, :]
        e2 = e.copy()
        e2[:, 1:] &= e[:, :-1]; e2[:, :-1] &= e[:, 1:]
        return e2[1:-1, 1:-1]


def dil(m):
    d = m.copy()
    d[1:, :] |= m[:-1, :]; d[:-1, :] |= m[1:, :]
    e = d.copy()
    e[:, 1:] |= d[:, :-1]; e[:, :-1] |= d[:, 1:]
    return e


def target_of(ch):
    return np.array([[c != "." for c in r] for r in ch["rows"]], bool)


def fit_frame(M, ch, starts):
    T = target_of(ch)
    W, H = ch["w"], ch["h"]
    pad = 40
    Tp = np.zeros((H + 2 * pad, W + 2 * pad), bool)
    Tp[pad:pad + H, pad:pad + W] = T
    ty, tx = np.nonzero(T)
    tn = T.sum()
    code = {"P": 1, "S": 2}
    TC = {}
    for c, k in code.items():
        t = np.zeros_like(Tp)
        t[pad:pad + H, pad:pad + W] = np.array([[v == c for v in r] for r in ch["rows"]], bool)
        TC[k] = dil(t) if t.any() else None
    TP = np.argwhere(np.pad(np.array([[v == "P" for v in r] for r in ch["rows"]], bool), pad))

    def score(ang, off):
        m = M.mask(ang, off, ch["x"] - pad, ch["y"] - pad, W + 2 * pad, H + 2 * pad)
        inter = (m & Tp).sum()
        uni = (m | Tp).sum()
        pen = sum((abs(a[1]) + abs(a[2])) * DEPTH_PENALTY_BONE.get(b, DEPTH_PENALTY) for b, a in ang.items())
        sc = inter / max(uni, 1) - pen
        if ROLL:
            for b in ("pelvis", "spine", "chest"):
                if b in ang:
                    sc -= 0.01 * max(0.0, abs(math.degrees(ang[b][0])) - ROLL_LIM)
            if "x_flail_stem" in ang:
                a = ang["x_flail_stem"]
                sc -= 0.02 * max(0.0, abs(math.degrees(a[0])) - STEM_LIM) + 0.05 * (abs(a[1]) + abs(a[2]))
        if GUARD is not None:
            sc -= GUARD(M, ang, off)
        if True:
            cm = M.chmasks(ang, off, ch["x"] - pad, ch["y"] - pad, W + 2 * pad, H + 2 * pad)
            for k, t in TC.items():
                if t is None:
                    if k == 2:  # no emblem in the sprite (back turned): the model must not show its emblem
                        sc -= W_CH[2] * min(1.0, cm[2].sum() / 25)
                    continue
                if k == 1:  # joints: symmetric chamfer distance, gives a pull even before the balls overlap
                    a = np.argwhere(cm[1])
                    if len(a) and len(TP):
                        if len(a) > 300:
                            a = a[:: len(a) // 300 + 1]
                        d = np.sqrt(((a[:, None, :] - TP[None, :, :]) ** 2).sum(-1))
                        c = (np.minimum(d.min(1), 8).mean() + np.minimum(d.min(0), 8).mean()) / 16
                        sc += W_CH[1] * (1 - c)
                    continue
                mk = dil(cm[k])
                sc += W_CH[k] * (mk & t).sum() / max((mk | t).sum(), 1)
        return sc

    def align(ang, off):
        # projected points (not the windowed mask), so far-off starts (jumps, rolls) still align
        if not tn:
            return list(off)
        P = M.project(ang, off)
        return [off[0] + (ch["x"] + tx.mean() + 0.5 - P[:, 0].mean()),
                off[1] + (-(ch["y"] + ty.mean() + 0.5) - P[:, 2].mean())]

    cands = []
    for a, off in starts:
        off = align(a, [0.0, 0.0]) if isinstance(off, str) else list(off)
        cands.append((score(a, off), a, off))
    cands.sort(key=lambda c: -c[0])
    best_all = None
    for best, ang, off in cands[:(8 if TUMBLE else 3)]:
        ang = {b: list(v) for b, v in ang.items()}
        for b1, b2 in CHAINS:  # coarse in-plane chain search (kicks/punches)
            if b1 not in ang or b2 not in ang:
                continue
            base1, base2 = ang[b1][0], ang[b2][0]
            for k1 in range(-6, 7):
                for k2 in range(-4, 5):
                    o1, o2 = ang[b1][0], ang[b2][0]
                    ang[b1][0], ang[b2][0] = base1 + math.radians(30 * k1), base2 + math.radians(30 * k2)
                    sc = score(ang, off)
                    if sc > best + 1e-6:
                        best = sc
                    else:
                        ang[b1][0], ang[b2][0] = o1, o2
        # arm tracing: arms move in 3D (T-pose rest along depth), so search the upper arm over a 3-axis grid,
        # then the forearm, scored with the landmark terms (joint balls must land on the sprite's red joints)
        for b in ("pelvis", "chest"):  # body turn about the vertical (front vs back to the camera)
            if b in ang:
                base = list(ang[b])
                for g in range(-6, 7):
                    old = ang[b]
                    ang[b] = [base[0], base[1], base[2] + math.radians(30 * g)]
                    sc = score(ang, off)
                    if sc > best + 1e-6:
                        best = sc
                    else:
                        ang[b] = old
        if ROLL:
            for b, grid in (("chest", [(i, j, k) for i in range(-4, 5) for j in range(-2, 3) for k in range(-2, 3)]),
                            ("spine", [(i, j, 0) for i in range(-4, 5) for j in range(-2, 3)]),
                            ("pelvis", [(i, j, 0) for i in range(-4, 5) for j in range(-2, 3)]),
                            ("x_flail_stem", [(i, 0, 0) for i in range(-6, 7)])):
                if b not in ang:
                    continue
                base = list(ang[b])
                st = 5 if b == "x_flail_stem" else 10
                for g in grid:
                    old = ang[b]
                    ang[b] = [base[0] + math.radians(st * g[0]), base[1] + math.radians(st * g[1]),
                              base[2] + math.radians(st * g[2])]
                    sc = score(ang, off)
                    if sc > best + 1e-6:
                        best = sc
                    else:
                        ang[b] = old
        for s in ("r", "l"):
            for b, grid in ((f"upperarm_{s}", [(i, j, k) for i in range(-3, 4) for j in range(-3, 4)
                                                for k in range(-2, 3)]),
                            (f"forearm_{s}", [(i, 0, k) for i in range(-4, 5) for k in range(-3, 4)]),
                            (f"thigh_{s}", [(i, j, 0) for i in range(-5, 6) for j in range(-2, 3)]),
                            (f"shin_{s}", [(i, 0, 0) for i in range(-5, 6)])):
                if b not in ang:
                    continue
                base = list(ang[b])
                for g in grid:
                    old = ang[b]
                    ang[b] = [base[0] + math.radians(30 * g[0]), base[1] + math.radians(30 * g[1]),
                              base[2] + math.radians(30 * g[2])]
                    sc = score(ang, off)
                    if sc > best + 1e-6:
                        best = sc
                    else:
                        ang[b] = old
        for step in (20, 10, 5, 2.5):
            for _ in range(2):
                for i in range(2):
                    for sgn in (1, -1):
                        while True:
                            off[i] += sgn * step / 2
                            sc = score(ang, off)
                            if sc > best + 1e-6:
                                best = sc
                            else:
                                off[i] -= sgn * step / 2
                                break
                for b in ang:
                    for k in (0, 1, 2):
                        if k and step > 10:
                            continue
                        for sgn in (1, -1):
                            while True:
                                old = ang[b][k]
                                ang[b][k] = old + sgn * math.radians(step)
                                sc = score(ang, off)
                                if sc > best + 1e-6:
                                    best = sc
                                else:
                                    ang[b][k] = old
                                    break
        if best_all is None or best > best_all[2]:
            best_all = ({b: list(v) for b, v in ang.items()}, list(off), best)
    ang, off, _ = best_all
    m = M.mask(ang, off, ch["x"] - pad, ch["y"] - pad, W + 2 * pad, H + 2 * pad)
    return ang, off, float((m & Tp).sum() / max((m | Tp).sum(), 1))


def starts_for(M, warm, old2d):
    base = {b: [0.0, 0.0, 0.0] for b in M.fit}
    st = []
    if old2d:
        a = dict(base)
        for b in M.fit:
            if b in old2d:
                p = M.parent[b]
                a[b] = [old2d[b] - (old2d.get(p, 0.0) if p else 0.0), 0.0, 0.0]
        # 2D poses: CCW screen angle = rotation about -view axis
        a = {b: [-v[0], v[1], v[2]] for b, v in a.items()}
        st.append((a, "align"))
    for k in range(12):
        a = {b: list(v) for b, v in base.items()}
        a["pelvis"][0] = math.radians(30 * k)
        st.append((a, "align"))
    # T-pose rest (true-3D builds): arms hanging down / guard starts
    if "upperarm_l" in base:
        for fwd in (0, 45, 90):
            a = {b: list(v) for b, v in base.items()}
            a["upperarm_l"][1], a["upperarm_r"][1] = -math.pi / 2, math.pi / 2
            if fwd:
                a["forearm_l"][2] = a["forearm_r"][2] = 0.0
                a["forearm_l"][0] = a["forearm_r"][0] = math.radians(fwd)
            st.append((a, "align"))
    for depth in (30, 60, 90):
        a = {b: list(v) for b, v in base.items()}
        for b, f in (("thigh_r", -1.0), ("shin_r", 1.6), ("thigh_l", -0.6), ("shin_l", 1.4)):
            if b in a:
                a[b][0] = math.radians(depth * f)
        st.append((a, "align"))
    for kick in (60, 90, 120):  # sideways kicks: one thigh swung in the screen plane, both directions
        for leg in ("r", "l"):
            for sg in (1, -1):
                a = {b: list(v) for b, v in base.items()}
                if f"thigh_{leg}" in a:
                    a[f"thigh_{leg}"][0] = sg * math.radians(kick)
                    st.append((a, "align"))
    if TUMBLE:
        for yw in (0, 90, 180, 270):
            for rx in (0, 90, 180, 270):
                for k in range(12):
                    a = {b: list(v) for b, v in base.items()}
                    a["pelvis"] = [math.radians(30 * k), math.radians(rx), math.radians(yw)]
                    st.append((a, "align"))
    if warm:
        st.append(({b: list(v) for b, v in warm[0].items()}, list(warm[1])))
    return st


def _init(har, proxy, yaw, old):
    global G
    G = {"spec": hm.load(har), "M": Model(json.loads(Path(proxy).read_text()), yaw), "old": old}


def _cum2d(entry):
    return {b: v[0] for b, v in entry.get("b", {}).items()} if entry else None


def _fit(job):
    move, frames = job
    M, spec = G["M"], G["spec"]
    out, warm = [], None
    for f in frames:
        ch = hm.load_channels(spec, move, f)
        if ch["w"] > 320 or ch["h"] > 200 or not any(c != "." for r in ch["rows"] for c in r):
            continue
        old = _cum2d(G["old"].get(str(move), {}).get(str(f)))
        ang, off, s = fit_frame(M, ch, starts_for(M, warm, old))
        warm = (ang, off)
        out.append((f, pack(M, ang, off, s)))
    return move, out


C = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)  # Blender (x, y, z) -> Godot (x, z, -y)


def pack(M, ang, off, s):
    w = M.world(ang, off)
    b = {}
    for n, (R, h) in w.items():
        d = (h - M.head[n]) * hm.PX
        if np.allclose(R, np.eye(3), atol=1e-4) and np.abs(d).max() < 1e-4:
            continue
        Rg = C @ R @ C.T
        q = quat(Rg)
        dg = C @ d
        b[n] = [round(float(v), 4) for v in (*q, *dg)]
    return {"iou": round(s, 3), "b": b}


def quat(R):
    t = R[0, 0] + R[1, 1] + R[2, 2]
    if t > 0:
        s = math.sqrt(t + 1) * 2
        return ((R[2, 1] - R[1, 2]) / s, (R[0, 2] - R[2, 0]) / s, (R[1, 0] - R[0, 1]) / s, s / 4)
    i = int(np.argmax([R[0, 0], R[1, 1], R[2, 2]]))
    j, k = (i + 1) % 3, (i + 2) % 3
    s = math.sqrt(1 + R[i, i] - R[j, j] - R[k, k]) * 2
    q = [0.0, 0.0, 0.0, (R[k, j] - R[j, k]) / s]
    q[i] = s / 4
    q[j] = (R[j, i] + R[i, j]) / s
    q[k] = (R[k, i] + R[i, k]) / s
    return tuple(q)


def main(argv):
    har = argv[0]
    opt = {"--moves": None, "--frames": None, "--jobs": str(max(1, (os.cpu_count() or 2) - 2)), "--yaw": None,
           "--proxy": f"build/{har}/proxy.json"}
    for i, a in enumerate(argv):
        if a in opt and i + 1 < len(argv):
            opt[a] = argv[i + 1]
    view = json.loads((ROOT / f"data/hars/{har}/view.json").read_text())
    yaw = float(opt["--yaw"]) if opt["--yaw"] is not None else float(view["yaw_deg"])
    spec = hm.load(har)
    sys.path.insert(0, str(ROOT / "tools/extraction"))
    import sprite_ref
    from extract_local import RAW
    from omf_formats import read_af
    af = read_af((RAW / f"FIGHTR{spec['id']}.AF").read_bytes())
    moves = {int(x) for x in opt["--moves"].split(",")} if opt["--moves"] else None
    picks = [(mid, fi) for mid, m in sorted(af["moves"].items()) if moves is None or mid in moves
             for fi in range(len(m["animation"].sprites))]
    sprite_ref.main(spec["id"], picks, quiet=True)
    out_path = ROOT / f"data/hars/{har}/poses.json"
    lib = json.loads(out_path.read_text()) if out_path.exists() else {}
    old = lib.get("poses", {}) if lib.get("format", 1) == 1 else {}
    proxy = str(ROOT / opt["--proxy"])
    jobs = int(opt["--jobs"])
    global ROLL, TUMBLE
    ROLL = "--roll" in argv
    TUMBLE = "--tumble" in argv
    only = None
    if "--frames" in argv:  # "1:4,1:5,9:9": refit just these frames, keep the rest of the library
        only = {}
        for t in argv[argv.index("--frames") + 1].split(","):
            only.setdefault(int(t.split(":")[0]), set()).add(int(t.split(":")[1]))
        picks = [(m, f) for m, f in picks if m in only and f in only[m]]
    if "--yaw-search" in argv:
        res = {}
        idle = [(11, f) for f in range(len(af["moves"][11]["animation"].sprites))]
        for y in (yaw - 30, yaw - 15, yaw, yaw + 15, yaw + 30):
            if not 0 <= y <= 90:
                continue
            _init(har, proxy, y, old)
            _, r = _fit((11, [f for _, f in idle]))
            res[y] = sum(e["iou"] for _, e in r) / max(1, len(r))
            print(f"yaw {y:5.1f}: idle IoU {res[y]:.3f}", flush=True)
        yaw = max(res, key=res.get)
        view["yaw_deg"] = yaw
        view["yaw_search"] = {str(k): round(v, 3) for k, v in res.items()}
        (ROOT / f"data/hars/{har}/view.json").write_text(json.dumps(view, indent=1))
    by_move = {}
    for mid, fi in picks:
        by_move.setdefault(mid, []).append(fi)
    work = sorted(by_move.items(), key=lambda kv: -len(kv[1]))
    poses = {} if lib.get("format", 1) == 1 or lib.get("yaw_deg") != yaw else lib.get("poses", {})
    with Pool(jobs, initializer=_init, initargs=(har, proxy, yaw, old)) as pool:
        for move, res in pool.imap_unordered(_fit, work, chunksize=1):
            if only:
                poses.setdefault(str(move), {}).update({str(f): r for f, r in res})
            else:
                poses[str(move)] = {str(f): r for f, r in res}
    lib = {"har": har, "id": spec["id"], "px": hm.PX, "format": 2, "yaw_deg": yaw,
           "elev_deg": float(view.get("elev_deg", 0)), "bones": G["M"].bones if G else None,
           "poses": {k: dict(sorted(v.items(), key=lambda kv: int(kv[0])))
                     for k, v in sorted(poses.items(), key=lambda kv: int(kv[0]))}}
    lib["bones"] = json.loads(Path(proxy).read_text())["bones"]
    out_path.write_text(json.dumps(lib, separators=(",", ":")))
    vals = [f["iou"] for m in lib["poses"].values() for f in m.values()]
    print(f"{har}: yaw {yaw}, {len(vals)} poses, mean IoU {sum(vals) / max(1, len(vals)):.3f}")


if __name__ == "__main__":
    main(sys.argv[1:])
