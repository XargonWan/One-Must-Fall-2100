"""Sequence (Viterbi + continuous refinement) pose fit of selected moves of one HAR (pilot: jaguar 9, 1, 10, 41).

    run.sh tools/blender/fit_pose_sequence.py jaguar --moves 9,1,10,41 --lams 3e-4,1e-3,3e-3,1e-2 [--apply 1e-3] [--jobs 6]
                                                [--out table.json] [--iou-drop 0.02]

Why: tools/blender/fit_pose_library_3d.py fits every (anim, sprite) alone on the silhouette; many skeleton poses give the same
silhouette (hidden limbs, 45 deg yaw), so neighbouring frames get unrelated solutions (rotation snaps up to 170 deg).
Here a move is solved as a whole, in PLAYED order (cyclic wrap for walk, move 10):

1. Candidates per frame (silhouette score = the fitter's IoU - depth penalty, same Model/projection/mask): the stored pose, every
   other frame's stored pose, that pose with ONE limb chain (arm/leg, head+neck) taken from any other frame's pose, near/far
   limb swaps (angles copied across sides, plain and mirrored), each with the offset re-aligned and refined by a coarse offset
   descent. Best K by score are kept (stored pose always kept).
2. Viterbi over the played order minimising  W*sum(1-score) + lam*sum(transition),  transition = sum over bones of the
   parent-relative rotation angle (deg) between consecutive frames; per bone, beyond RATE deg per tick of the sprite's duration
   an extra cost (RATE_W per deg) is added, waived when the sprite lasts 1 tick and the consecutive sprite silhouettes differ
   abruptly (IoU < 0.6).
3. Local refinement (Gauss-Seidel, ROUNDS passes, ~300 evaluations per frame): hill climb on every bone angle (same parametrisation as
   the fitter: view/x/z local angles, no extra limits besides the fitter's depth penalty) with objective score - lam*(neighbour
   distances); plus 'limb copy' moves that copy a limb chain from the previous/next frame, which is how hidden limbs (silhouette
   gain ~ 0) end up following their neighbours instead of the optimiser's arbitrary result.
The silhouette is only a fraction of the evidence, so the result is accepted only when mean IoU drops <= --iou-drop and the max
jump per move falls (see docs/comparison/JAGUAR_DETAILS.md). --apply LAM writes poses.json (poses.json.bak once).
"""
from __future__ import annotations

import json
import math
import shutil
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import har_model as hm  # noqa: E402
import fit_pose_library_3d as fp  # noqa: E402
import pose_continuity as pc  # noqa: E402
import pose_continuity_refit as pr  # noqa: E402

ROOT = fp.ROOT
K = 40            # candidates kept per frame
W = 1.0           # weight of (1 - score)
RATE = 60.0       # deg per bone per tick before the extra cost
RATE_W = 0.01     # extra cost per deg beyond the rate limit
ROUNDS = 2
QUAD = 90.0       # deg: transition cost d + d^2/QUAD per bone (times lam)
LIMBS = {"arm_r": ("upperarm_r", "forearm_r", "hand_r"), "arm_l": ("upperarm_l", "forearm_l", "hand_l"),
         "leg_r": ("thigh_r", "shin_r", "foot_r"), "leg_l": ("thigh_l", "shin_l", "foot_l"),
         "head": ("neck", "head")}
MIRROR = {"arm_r": "arm_l", "arm_l": "arm_r", "leg_r": "leg_l", "leg_l": "leg_r"}
S = {}
KNEE = False      # --knee: knee hyperextension + forward foot-tip penalties (kick moves)
FOLD = 150.0      # deg: maximal knee flexion
HYPER = 3.0       # deg of backward knee bend tolerated
KNEE_W = 0.5      # score per rad of hyperextension beyond HYPER
TIP_PX = 2.0      # px: the forward-most silhouette point may differ from the sprite's by this much for free
TIP_W = 0.03      # score per px beyond


def init(har, proxy, yaw):
    fp._init(har, proxy, yaw, {})
    fp.TUMBLE = False
    fp.ROLL = False
    S["L"] = pc.Lib(har)
    S["pl"] = pc.played(har)
    S["spec"] = hm.load(har)


# ---------- scoring (same mask / IoU as fit_frame) ----------
class Frame:
    def __init__(self, M, ch):
        self.M, self.ch = M, ch
        pad = 40
        self.pad = pad
        Wd, H = ch["w"], ch["h"]
        T = fp.target_of(ch)
        self.Tp = np.zeros((H + 2 * pad, Wd + 2 * pad), bool)
        self.Tp[pad:pad + H, pad:pad + Wd] = T
        self.T = T
        ty, tx = np.nonzero(T)
        self.c = (tx.mean() + 0.5, ty.mean() + 0.5) if len(tx) else (0, 0)

    def iou(self, ang, off):
        ch, pad = self.ch, self.pad
        m = self.M.mask(ang, off, ch["x"] - pad, ch["y"] - pad, ch["w"] + 2 * pad, ch["h"] + 2 * pad)
        return float((m & self.Tp).sum() / max((m | self.Tp).sum(), 1))

    def score(self, ang, off):
        pen = sum((abs(a[1]) + abs(a[2])) * fp.DEPTH_PENALTY_BONE.get(b, fp.DEPTH_PENALTY) for b, a in ang.items())
        if KNEE:
            pen += self.knee_pen(ang, off)
        return self.iou(ang, off) - pen

    def knee_flex(self, ang, off):
        """signed knee flexion per leg in deg (model sagittal plane, +X front, Z up): > 0 = shin folds back behind the thigh (natural),
        < 0 = hyperextension / knee bending backward."""
        w = self.M.world(ang, off)
        out = []
        for th, sh, ft in (("thigh_r", "shin_r", "foot_r"), ("thigh_l", "shin_l", "foot_l")):
            if th not in w or sh not in w or ft not in w:
                continue
            t = w[sh][1] - w[th][1]
            u = w[ft][1] - w[sh][1]
            cy = t[2] * u[0] - t[0] * u[2]  # (t x u).y
            out.append(math.degrees(math.atan2(cy, float(t @ u))))
        return out

    def knee_pen(self, ang, off):
        """--knee: knees never hyperextend (> HYPER deg backwards costs KNEE_W per rad) and the silhouette's most forward point
        (the kicking foot tip) stays within TIP_PX px of the sprite's."""
        pen = sum(max(0.0, -f - HYPER, f - FOLD) for f in self.knee_flex(ang, off)) * math.radians(1) * KNEE_W
        P = self.M.project(ang, off)
        ty, tx = np.nonzero(self.T)
        if len(tx):
            dx = abs(float(P[:, 0].max()) - (self.ch["x"] + tx.max() + 1))
            pen += max(0.0, dx - TIP_PX) * TIP_W
        return pen

    def align(self, ang, off0):
        P = self.M.project(ang, off0)
        ch = self.ch
        return [off0[0] + (ch["x"] + self.c[0] - P[:, 0].mean()), off0[1] + (-(ch["y"] + self.c[1]) - P[:, 2].mean())]

    def tune_off(self, ang, off):
        off = list(off)
        best = self.score(ang, off)
        for step in (4.0, 2.0, 1.0, 0.5):
            for _ in range(3):
                moved = False
                for i in (0, 1):
                    for sg in (1, -1):
                        o = list(off)
                        o[i] += sg * step
                        s = self.score(ang, o)
                        if s > best + 1e-6:
                            best, off, moved = s, o, True
                if not moved:
                    break
        return off, best


def copy_ang(a):
    return {b: list(v) for b, v in a.items()}


def locals_of(M, ang):
    out = np.zeros((len(M.fit), 3, 3))
    for i, b in enumerate(M.fit):
        L = np.eye(3)
        for ax, v in zip(M.axes, ang[b]):
            if v:
                L = fp.rot(ax, v) @ L
        out[i] = L
    return out


def dist_bones(La, Lb):
    """deg per bone between two stacks of local rotations."""
    t = np.einsum("bij,bij->b", La, Lb)  # trace(La^T Lb)
    return np.degrees(np.arccos(np.clip((t - 1) / 2, -1, 1)))


class Move:
    def __init__(self, move, lam):
        L, pl, spec = S["L"], S["pl"], S["spec"]
        self.move, self.lam = move, lam
        self.M = fp.G["M"]
        M = self.M
        lib = L.lib["poses"][str(move)]
        runs = []
        for s, t in pl[move]:
            if str(s) not in lib:
                continue
            if runs and runs[-1][0] == s:
                runs[-1][1] += t
            else:
                runs.append([s, t])
        if len(runs) > 1 and runs[0][0] == runs[-1][0] and move in pc.CYCLIC:
            runs[0][1] += runs.pop()[1]
        self.runs = runs  # played order [sprite, ticks]
        self.cyc = move in pc.CYCLIC and len(runs) > 1
        self.sprites = sorted({s for s, _ in runs})
        # silhouette weight per sprite ~ time on screen (a 240-tick hold must not be sacrificed for a 10-tick frame)
        tk = {s: sum(t for q, t in runs if q == s) for s in self.sprites}
        mean = sum(tk.values()) / len(tk)
        self.wt = {s: min(4.0, max(0.5, tk[s] / mean)) for s in self.sprites}
        self.fr = {s: Frame(M, hm.load_channels(spec, move, s)) for s in self.sprites}
        self.start = {s: pr.start_from(M, L, lib[str(s)]) for s in self.sprites}
        self.old = {s: lib[str(s)] for s in self.sprites}
        # abrupt sprite changes
        self.abrupt = {}
        n = len(runs)
        for i in range(n if self.cyc else n - 1):
            a, b = runs[i][0], runs[(i + 1) % n][0]
            self.abrupt[i] = self.sprite_iou(a, b) < 0.6

    def sprite_iou(self, a, b):
        ca, cb = self.fr[a].ch, self.fr[b].ch
        x0 = min(ca["x"], cb["x"]); y0 = min(ca["y"], cb["y"])
        x1 = max(ca["x"] + ca["w"], cb["x"] + cb["w"]); y1 = max(ca["y"] + ca["h"], cb["y"] + cb["h"])
        ma = np.zeros((y1 - y0, x1 - x0), bool); mb = ma.copy()
        ma[ca["y"] - y0:ca["y"] - y0 + ca["h"], ca["x"] - x0:ca["x"] - x0 + ca["w"]] = self.fr[a].T
        mb[cb["y"] - y0:cb["y"] - y0 + cb["h"], cb["x"] - x0:cb["x"] - x0 + cb["w"]] = self.fr[b].T
        return float((ma & mb).sum() / max((ma | mb).sum(), 1))

    # ----- transition cost between consecutive played entries i -> i+1
    def trans(self, i, La, Lb):
        d = dist_bones(La, Lb)
        c = self.lam * (d + d * d / QUAD).sum()  # convex: a snap is cheaper spread over several ticks than at once
        if not self.abrupt.get(i, False) or self.runs[i][1] > 1:
            lim = RATE * self.runs[i][1]
            c += RATE_W * np.maximum(d - lim, 0).sum()
        return c

    # ----- candidates
    def candidates(self, s):
        M, fr = self.M, self.fr[s]
        own = self.start[s]
        raw = [("own", own)]
        for g in self.sprites:
            if g != s:
                raw.append(("pose", self.start[g]))
        for g in self.sprites:
            src = self.start[g]
            for ln, bones in LIMBS.items():
                for base in ([own] if g != s else [own]):
                    a = copy_ang(base)
                    if g == s:
                        # near/far swap: copy the other side's angles (plain / mirrored)
                        if ln not in MIRROR:
                            continue
                        for flip in (False, True):
                            a2 = copy_ang(base)
                            for b, b2 in zip(bones, LIMBS[MIRROR[ln]]):
                                v = base[b2]
                                a2[b] = [v[0], -v[1], -v[2]] if flip else list(v)
                            raw.append(("swap", a2))
                    else:
                        for b in bones:
                            if b in src:
                                a[b] = list(src[b])
                        raw.append(("limb", a))
        if KNEE:  # kick legs: grid over the in-plane thigh / shin angles (no stored frame has an extended leg)
            own_off = fr.align(own, [0.0, 0.0])
            for th, sh in (("thigh_r", "shin_r"), ("thigh_l", "shin_l")):
                grid = []
                for v1 in range(-120, 121, 10):
                    for v2 in range(-150, 41, 10):
                        a = copy_ang(own)
                        a[th] = [float(v1), 0.0, 0.0]
                        a[sh] = [float(v2), 0.0, 0.0]
                        grid.append((fr.score(a, own_off), a))
                grid.sort(key=lambda g: -g[0])
                raw.extend(("grid", a) for _, a in grid[:6])
        out, seen = [], set()
        for kind, a in raw:
            key = tuple(round(x, 2) for b in M.fit for x in a[b])
            if key in seen:
                continue
            seen.add(key)
            off = fr.align(a, [0.0, 0.0])
            sc = fr.score(a, off)
            out.append([sc, kind, a, off])
        out.sort(key=lambda c: -c[0])
        top = out[:K]
        if not any(c[1] == "own" for c in top):
            top.append(next(c for c in out if c[1] == "own"))
        res = []
        for sc, kind, a, off in top:
            off, sc = fr.tune_off(a, off)
            res.append((sc, a, off, locals_of(M, a)))
        return res

    # ----- Viterbi
    def viterbi(self, cands):
        n = len(self.runs)
        cs = [cands[s] for s, _ in self.runs]
        unary = [np.array([W * self.wt[s] * (1 - c[0]) for c in cl]) for cl, (s, _) in zip(cs, self.runs)]

        def pair(i, j):  # transition matrix i -> j
            A, B = cs[i], cs[j]
            return np.array([[self.trans(i, a[3], b[3]) for b in B] for a in A])
        tm = [pair(i, i + 1) for i in range(n - 1)]
        if not self.cyc:
            cost = unary[0].copy()
            bp = []
            for i in range(1, n):
                tot = cost[:, None] + tm[i - 1]
                bp.append(tot.argmin(0))
                cost = tot.min(0) + unary[i]
            k = int(cost.argmin())
            path = [k]
            for b in reversed(bp):
                k = int(b[k]); path.append(k)
            return path[::-1]
        wrap = pair(n - 1, 0)
        best, bpath = 1e18, None
        for k0 in range(len(cs[0])):  # fix the start candidate, close the loop
            cost = np.full(len(cs[0]), 1e9); cost[k0] = unary[0][k0]
            bp = []
            for i in range(1, n):
                tot = cost[:, None] + tm[i - 1]
                bp.append(tot.argmin(0))
                cost = tot.min(0) + unary[i]
            tot = cost + wrap[:, k0]
            k = int(tot.argmin())
            if tot[k] < best:
                path = [k]
                for b in reversed(bp):
                    k = int(b[k]); path.append(k)
                best, bpath = tot[k], path[::-1]
        return bpath

    # ----- refinement (per SPRITE: a sprite played twice has one pose, its objective sums every occurrence)
    def objective(self, s, ang, off):
        n = len(self.runs)
        sc = self.fr[s].score(ang, off)
        Lc = locals_of(self.M, ang)
        pen = 0.0
        for i, (t, _) in enumerate(self.runs):
            if t != s:
                continue
            if i > 0 or self.cyc:
                p = (i - 1) % n
                pen += self.trans(p, self.cur_L[self.runs[p][0]], Lc)
            if i < n - 1 or self.cyc:
                q = (i + 1) % n
                pen += self.trans(i, Lc, self.cur_L[self.runs[q][0]])
        return W * self.wt[s] * (1 - sc) + pen, sc

    def nbs_of(self, s):
        n = len(self.runs)
        out = set()
        for i, (t, _) in enumerate(self.runs):
            if t == s:
                if i > 0 or self.cyc:
                    out.add(self.runs[(i - 1) % n][0])
                if i < n - 1 or self.cyc:
                    out.add(self.runs[(i + 1) % n][0])
        out.discard(s)
        return sorted(out)

    def refine(self, sol, rounds=ROUNDS):
        M = self.M
        self.cur = {s: (copy_ang(a), list(o)) for s, (a, o) in sol.items()}
        self.cur_L = {s: locals_of(M, a) for s, (a, _) in self.cur.items()}
        for rnd in range(rounds):
            for s in self.sprites:
                ang, off = self.cur[s]
                best, _ = self.objective(s, ang, off)
                nbs = self.nbs_of(s)
                for j in nbs:  # limb copies from the played neighbours (hidden limbs follow them)
                    for ln, bones in LIMBS.items():
                        a2 = copy_ang(ang)
                        for b in bones:
                            a2[b] = list(self.cur[j][0][b])
                        o, _ = self.objective(s, a2, off)
                        if o < best - 1e-6:
                            best, ang = o, a2
                if len(nbs) >= 2:  # midpoint of two neighbours, per limb
                    for ln, bones in LIMBS.items():
                        a2 = copy_ang(ang)
                        for b in bones:
                            a2[b] = [(x + y) / 2 for x, y in zip(self.cur[nbs[0]][0][b], self.cur[nbs[-1]][0][b])]
                        o, _ = self.objective(s, a2, off)
                        if o < best - 1e-6:
                            best, ang = o, a2
                for b in M.fit:  # per-bone copy / midpoint of the neighbours (bone-level hidden-limb choice)
                    opts = [list(self.cur[j][0][b]) for j in nbs]
                    if len(nbs) >= 2:
                        opts.append([(x + y) / 2 for x, y in zip(self.cur[nbs[0]][0][b], self.cur[nbs[-1]][0][b])])
                    for v in opts:
                        old = ang[b]
                        ang[b] = list(v)
                        o, _ = self.objective(s, ang, off)
                        if o < best - 1e-6:
                            best = o
                        else:
                            ang[b] = old
                for step in (10.0, 5.0, 2.5):
                    for b in M.fit:
                        for k in range(3):
                            for sg in (1, -1):
                                for _ in range(24):  # keep walking while it improves
                                    old = ang[b][k]
                                    ang[b][k] = old + sg * math.radians(step)
                                    o, _ = self.objective(s, ang, off)
                                    if o < best - 1e-6:
                                        best = o
                                        continue
                                    ang[b][k] = old
                                    break
                    for k in (0, 1):
                        for sg in (1, -1):
                            off2 = list(off); off2[k] += sg * step / 4
                            o, _ = self.objective(s, ang, off2)
                            if o < best - 1e-6:
                                best, off = o, off2
                self.cur[s] = (ang, off)
                self.cur_L[s] = locals_of(M, ang)
        return self.cur

    def run(self):
        cands = {s: self.candidates(s) for s in self.sprites}
        path = self.viterbi(cands)
        chosen = {}
        for i, (s, _) in enumerate(self.runs):
            if s not in chosen:
                c = cands[s][path[i]]
                chosen[s] = (c[1], c[2])
        sol = self.refine(chosen)
        # second pass: candidates seeded with the refined neighbours, DP again, refine again
        self.start = {s: {b: list(v) for b, v in sol[s][0].items()} for s in self.sprites}
        cands2 = {s: self.candidates(s) for s in self.sprites}
        for s in self.sprites:  # keep the refined pose itself as candidate
            sc = self.fr[s].score(*sol[s])
            cands2[s].append((sc, sol[s][0], sol[s][1], locals_of(self.M, sol[s][0])))
        path = self.viterbi(cands2)
        chosen = {}
        for i, (s, _) in enumerate(self.runs):
            if s not in chosen:
                c = cands2[s][path[i]]
                chosen[s] = (c[1], c[2])
        return self.refine(chosen)


def pack_all(move, sol):
    M = fp.G["M"]
    res = {}
    for s, (a, o) in sol.items():
        m = fp.G.get("_frames", {})
        res[s] = a, o
    return res


def metrics(L, mv, runs, poses, cyc):
    """mean IoU and max jump over the played transitions for a {sprite: entry} dict."""
    seq = [s for s, _ in runs]
    n = len(seq)
    pairs = [(seq[i], seq[i + 1]) for i in range(n - 1)] + ([(seq[-1], seq[0])] if cyc else [])
    Rs = {s: L.R(poses[s]) for s in poses}
    mx = 0.0
    for a, b in pairs:
        for bone in L.bones:
            mx = max(mx, pc.rot_angle(L.local(Rs[a], bone).T @ L.local(Rs[b], bone)))
    iou = float(np.mean([poses[s]["iou"] for s in poses]))
    return iou, mx


def job(a):
    move, lam = a
    mv = Move(move, lam)
    sol = mv.run()
    M = fp.G["M"]
    poses = {}
    for s, (ang, off) in sol.items():
        poses[s] = fp.pack(M, ang, off, mv.fr[s].iou(ang, off))
    L = S["L"]
    old = {s: mv.old[s] for s in mv.sprites}
    i0, j0 = metrics(L, move, mv.runs, old, mv.cyc)
    i1, j1 = metrics(L, move, mv.runs, poses, mv.cyc)
    diag = {}
    for s_ in mv.sprites:
        fr = mv.fr[s_]
        ang, off = sol[s_]
        ty, tx = np.nonzero(fr.T)
        P = M.project(ang, off)
        diag[s_] = {"iou": round(fr.iou(ang, off), 3), "knee": [round(f) for f in fr.knee_flex(ang, off)],
                    "tip_dx": round(float(P[:, 0].max() - (fr.ch["x"] + tx.max() + 1)), 1) if len(tx) else 0}
    return move, lam, poses, {"iou_before": i0, "jump_before": j0, "iou_after": i1, "jump_after": j1, "diag": diag}


def main(argv):
    har = argv[0]
    opt = {"--moves": "9,1,10,41", "--lams": "3e-4,1e-3,3e-3,1e-2", "--apply": "", "--jobs": "6", "--out": "",
           "--iou-drop": "0.02", "--knee": "0"}
    for i, a in enumerate(argv):
        if a in opt and i + 1 < len(argv):
            opt[a] = argv[i + 1]
    global KNEE
    KNEE = opt["--knee"] == "1"
    view = json.loads((ROOT / f"data/hars/{har}/view.json").read_text())
    yaw = float(view["yaw_deg"])
    proxy = str(ROOT / f"build/{har}/proxy.json")
    spec = hm.load(har)
    sys.path.insert(0, str(ROOT / "tools/extraction"))
    import sprite_ref
    moves = [int(x) for x in opt["--moves"].split(",")]
    # --apply "9:2e-4,1:4e-4": one lambda per move (the trade-off differs per move)
    per = {int(t.split(":")[0]): float(t.split(":")[1]) for t in opt["--apply"].split(",") if ":" in t}
    lams = [float(x) for x in opt["--lams"].split(",")]
    Lb = pc.Lib(har)
    pl = pc.played(har)
    sprite_ref.main(spec["id"], [(m, s) for m in moves for s, _ in pl[m]], quiet=True)
    jobs = [(m, per[m]) for m in moves if m in per] if per else [(m, l) for m in moves for l in lams]
    table = {}
    with Pool(int(opt["--jobs"]), initializer=init, initargs=(har, proxy, yaw)) as pool:
        for move, lam, poses, met in pool.imap_unordered(job, jobs, chunksize=1):
            print(f"m{move} lam {lam:g}: IoU {met['iou_before']:.3f}->{met['iou_after']:.3f}  "
                  f"max jump {met['jump_before']:.0f}->{met['jump_after']:.0f}  {met['diag']}", flush=True)
            table[f"{move}:{lam:g}"] = {**met, "poses": {str(s): p for s, p in poses.items()}}
    if opt["--out"]:
        Path(opt["--out"]).write_text(json.dumps({k: {x: y for x, y in v.items() if x != "poses"} for k, v in table.items()}, indent=1))
    if opt["--apply"]:
        for k, v in table.items():
            Lb.lib["poses"][k.split(":")[0]].update(v["poses"])
        bak = Lb.path.with_suffix(".json.bak")
        if not bak.exists():
            shutil.copy(Lb.path, bak)
        Lb.path.write_text(json.dumps(Lb.lib, separators=(",", ":")))
        print("applied lam", opt["--apply"])


if __name__ == "__main__":
    main(sys.argv[1:])
