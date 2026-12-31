"""Pose continuity for a HAR's poses.json: per-bone parent-relative rotation jumps between consecutive PLAYED frames.

    uv run -q --no-project --with numpy python tools/blender/pose_continuity.py <har> [--apply] [--table]

poses.json (format 2) stores absolute world rotations per bone (quaternion q and -q are the same rotation, the jump metric
already uses |w|). The only free choice that keeps the world surface is the TWIST about a bone's own axis (the proxy surface of
near-axis-symmetric tubes barely changes): for every bone and frame (in played order, cyclic moves wrap) try R' = R Rot(axis, th)
and keep the twist that minimises the parent-relative distance to the previous played frame while no proxy point of that bone
moves by more than TOL px. Writes poses.json (backup poses.json.bak once) only with --apply.
"""
from __future__ import annotations

import json
import math
import re
import shutil
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import har_model as hm  # noqa: E402
from leg_rebase import fk  # noqa: E402
from thorn_kick_overrides import q2R  # noqa: E402
import fit_pose_library_3d as fp  # noqa: E402

ROOT, C = hm.ROOT, fp.C
TOL = 0.05
CYCLIC = {10, 11}


def played(har):
    """{move: [(sprite, ticks), ...]} in script order from the AF animation strings."""
    sys.path.insert(0, str(ROOT / "tools/extraction"))
    from extract_local import RAW
    from omf_formats import read_af
    spec = hm.load(har)
    af = read_af((RAW / f"FIGHTR{spec['id']}.AF").read_bytes())
    out = {}
    for mid, m in af["moves"].items():
        s = m["animation"].anim_string
        out[mid] = [(ord(c) - 65, int(n)) for c, n in re.findall(r"([A-Z])(\d+)", s)]
    return out


def rot_angle(R):
    return math.degrees(math.acos(max(-1.0, min(1.0, (np.trace(R) - 1) / 2))))


def axis_rot(ax, a):
    return fp.rot(ax, a)


class Lib:
    def __init__(self, har, path=None):
        self.har = har
        self.path = Path(path) if path else ROOT / f"data/hars/{har}/poses.json"
        self.lib = json.loads(self.path.read_text())
        self.proxy = json.loads((ROOT / f"build/{har}/proxy.json").read_text())
        self.bones = self.proxy["bones"]
        self.parent = self.proxy["parent"]
        self.head = {b: np.array(self.proxy["head"][b]) for b in self.bones}
        self.pts = {b: np.array(p) for b, p in self.proxy["points"].items()}
        self.child = {}
        for b in self.bones:
            p = self.parent[b]
            if p:
                self.child.setdefault(p, []).append(b)

    def R(self, fr):
        out = {}
        for b in self.bones:
            e = fr["b"].get(b)
            out[b] = C.T @ q2R(e[:4]) @ C if e else np.eye(3)
        return out

    def local(self, Rw, b):
        p = self.parent[b]
        return Rw[b] if not p else Rw[p].T @ Rw[b]

    def jump(self, fa, fb, b):
        Ra, Rb = self.R(fa), self.R(fb)
        return rot_angle(self.local(Ra, b).T @ self.local(Rb, b))

    def axis(self, b):
        ch = [c for c in self.child.get(b, []) if c in self.head]
        if ch:
            a = self.head[ch[0]] - self.head[b]
        else:
            a = np.array([0, 0, 1.0])
        n = np.linalg.norm(a)
        return a / n if n > 1e-9 else np.array([0, 0, 1.0])


def sequence(lib, pl, mv):
    seq = [s for s, _ in pl.get(mv, []) if str(s) in lib.lib["poses"].get(str(mv), {})]
    out = [s for i, s in enumerate(seq) if i == 0 or s != seq[i - 1]]
    return out


def table(L, pl):
    """{move: {bone: max jump}} and the worst transition per move."""
    res = {}
    for mv in sorted(pl):
        fr = L.lib["poses"].get(str(mv))
        if not fr:
            continue
        seq = sequence(L, pl, mv)
        pairs = list(zip(seq, seq[1:])) + ([(seq[-1], seq[0])] if mv in CYCLIC and len(seq) > 1 else [])
        d = {}
        for a, b in pairs:
            Ra, Rb = L.R(fr[str(a)]), L.R(fr[str(b)])
            for bone in L.bones:
                j = rot_angle(L.local(Ra, bone).T @ L.local(Rb, bone))
                if j > d.get(bone, (0,))[0]:
                    d[bone] = (j, a, b)
        res[mv] = d
    return res


def twist_fix(L, pl, mv, sweeps=3):
    """In-place twist re-choice for one move; returns the number of changed bone frames."""
    fr = L.lib["poses"][str(mv)]
    seq = sequence(L, pl, mv)
    n = 0
    for _ in range(sweeps):
        for i, f in enumerate(seq):
            prev = seq[i - 1] if i else (seq[-1] if mv in CYCLIC else None)
            nxt = seq[(i + 1) % len(seq)] if (i + 1 < len(seq) or mv in CYCLIC) else None
            nb = [x for x in (prev, nxt) if x is not None and x != f]
            if not nb:
                continue
            cur = L.R(fr[str(f)])
            nbR = [L.R(fr[str(x)]) for x in nb]
            for b in L.bones:
                if b not in L.pts or b == "root":
                    continue
                pts = L.pts[b] - L.head[b]
                pts = pts / hm.PX
                ax = L.axis(b)
                p = L.parent[b]

                def cost(Rb):
                    tot = 0.0
                    for Rn in nbR:
                        lp = Rb if not p else cur[p].T @ Rb
                        ln = Rn[b] if not p else Rn[p].T @ Rn[b]
                        tot += rot_angle(lp.T @ ln)
                    return tot
                base = cost(cur[b])
                best, bR = base, None
                for th in range(-175, 180, 5):
                    if th == 0:
                        continue
                    Rt = cur[b] @ axis_rot(ax, math.radians(th))
                    dev = np.abs(pts @ Rt.T - pts @ cur[b].T).max()
                    if dev > TOL:
                        continue
                    c = cost(Rt)
                    if c < best - 1e-6:
                        best, bR = c, Rt
                if bR is not None:
                    e = fr[str(f)]["b"].get(b)
                    t = e[4:] if e else [0, 0, 0]
                    fr[str(f)]["b"][b] = [round(float(v), 4) for v in (*fp.quat(C @ bR @ C.T), *t)]
                    cur[b] = bR
                    n += 1
    return n


def main(argv):
    har = argv[0]
    L = Lib(har)
    pl = played(har)
    before = after = table(L, pl)
    if "--vs-bak" in argv:  # before = poses.json.bak, after = poses.json
        after = table(L, pl)
        before = table(Lib(har, L.path.with_suffix(".json.bak")), pl)
    ch = 0
    if "--apply" in argv or "--dry" in argv:
        for mv in sorted(pl):
            if str(mv) in L.lib["poses"]:
                ch += twist_fix(L, pl, mv)
        after = table(L, pl)
    else:
        after = after if "--vs-bak" in argv else before
    print("twist changes:", ch)
    print("| move | bone | before | after | frames |\n|---|---|---|---|---|")
    for mv in sorted(before):
        top = sorted(before[mv].items(), key=lambda kv: -kv[1][0])[:3]
        for b, (j, a, c) in top:
            print(f"| {mv} | {b} | {j:.0f} | {after[mv][b][0]:.0f} | {a}->{c} |")
        print(f"| {mv} | WORST | {max((v[0] for v in before[mv].values()), default=0):.0f} | {max((v[0] for v in after[mv].values()), default=0):.0f} | |")
    if "--apply" in argv:
        bak = L.path.with_suffix(".json.bak")
        if not bak.exists():
            shutil.copy(L.path, bak)
        L.path.write_text(json.dumps(L.lib, separators=(",", ":")))
        print("written", L.path)


if __name__ == "__main__":
    main(sys.argv[1:])
