"""Pyros flame-tube pose pass: aim the two lower tubes (x_pyros_lowerarm/lowerhand_l/r) at the original sprites.

    uv run -q --no-project --with numpy --with scipy --with pillow python tools/blender/fit_pyros_tubes.py \
        [--moves 11,1,..] [--sheet out.png --sheet-moves 11,1,2] [--proxy build/pyros/proxy.json]

The general pose fit leaves the tube bones at identity (they just ride the spine, i.e. stay rigid and 'upright').
In every original frame the tubes are visible through their flame jets (palette index >= 0x30, '#' in the channel
maps). For each frame this pass reads the flame blobs, takes the near end of each blob as the nozzle, pivots the
tube about its root on the belt (spine-carried), and solves the 3D direction whose screen projection (the in-game
yawed camera) ends on the nozzle (depth sign: outward like the idle hang pose). Frames without a visible flame
use the idle hang direction carried by the spine. Rewrites only the 4 tube bones of data/hars/pyros/poses.json.
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fit_pose_library_3d as F  # noqa: E402
import har_model as hm  # noqa: E402

ROOT = hm.ROOT
HAR, HID = "pyros", 3
C = F.C
TUBES = {"l": ("x_pyros_lowerarm_l", "x_pyros_lowerhand_l", 1.0), "r": ("x_pyros_lowerarm_r", "x_pyros_lowerhand_r", -1.0)}


def q2R(q):  # glTF quaternion (x,y,z,w) -> Blender rotation matrix
    x, y, z, w = q
    Rg = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                   [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                   [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    return C.T @ Rg @ C


def arc(a, b):
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v = np.cross(a, b)
    s, c = np.linalg.norm(v), float(a @ b)
    if s < 1e-9:
        if c > 0:
            return np.eye(3)
        p = np.cross(a, [0, 0, 1.0])
        p = p / np.linalg.norm(p) if np.linalg.norm(p) > 1e-6 else np.array([1.0, 0, 0])
        return F.rot(p, math.pi)
    return F.rot(v / s, math.atan2(s, c))


def code_image(ch):
    m = {".": 0, "P": 1, "S": 2, "T": 3, "#": 4}
    return np.array([[m.get(c, 0) for c in r] for r in ch["rows"]], np.int8)


def sphere_dirs(step_deg):
    out = []
    for el in np.arange(-90, 90.1, step_deg):
        n = max(1, int(round(360 * math.cos(math.radians(el)) / step_deg)))
        for az in np.arange(0, 360, 360.0 / n):
            e, a = math.radians(el), math.radians(az)
            out.append((math.cos(e) * math.cos(a), math.cos(e) * math.sin(a), math.sin(e)))
    return np.array(out)


DIRS = sphere_dirs(6.0)


class Solver:
    def __init__(self, proxy, yaw):
        self.M = F.Model(proxy, yaw)
        self.V = self.M.V
        self.head = self.M.head  # px, Blender
        self.par = self.M.parent
        self.tp, self.tc = {}, {}
        for s, (la, lh, g) in TUBES.items():
            pts = np.concatenate([self.M.pts[la] + self.head[la], self.M.pts[lh] + self.head[lh]]) - self.head[la]
            ch = np.concatenate([self.M.pch[la], self.M.pch[lh]])
            k = np.arange(0, len(pts), 3)
            self.tp[s], self.tc[s] = pts[k], ch[k]

    def glob(self, b, pose):
        e = pose["b"].get(b)
        if e is None:
            return np.eye(3), np.zeros(3)
        return q2R(e[:4]), (C.T @ np.array(e[4:7])) / hm.PX

    def pivot(self, s, pose):
        Rs, ds = self.glob("spine", pose)
        hs = self.head["spine"]
        la = TUBES[s][0]
        return Rs @ (self.head[la] - hs) + hs + ds

    def score_dirs(self, s, piv, dirs, img, ch, prior, w_prior):
        g = TUBES[s][2]
        rest = np.array([0, g, 0.0])
        out = np.zeros(len(dirs))
        tips = np.zeros((len(dirs), 2))
        pts, pc = self.tp[s], self.tc[s]
        h, w = img.shape
        fl = np.argwhere(img == 4)
        pv = (piv @ self.V.T)[[0, 2]]
        fl_xy = np.stack([fl[:, 1] + ch["x"] + 0.5, -(fl[:, 0] + ch["y"] + 0.5)], 1) if len(fl) else None
        if fl_xy is not None:  # only flame blobs within the tube's reach count
            fl_xy = fl_xy[np.linalg.norm(fl_xy - pv, axis=1) < 62.0]
            fl_xy = fl_xy if len(fl_xy) >= 4 else None
        tip_rest = pts[np.argmax(np.linalg.norm(pts, axis=1))]
        for i, u in enumerate(dirs):
            R = arc(rest, u)
            P = (pts @ R.T + piv) @ self.V.T
            px = np.floor(P[:, 0] - ch["x"]).astype(int)
            py = np.floor(-P[:, 2] - ch["y"]).astype(int)
            ok = (px >= 0) & (px < w) & (py >= 0) & (py < h)
            cv = np.zeros(len(px), int)
            cv[ok] = img[py[ok], px[ok]]
            sc = np.where(cv == pc, 1.0, np.where(cv > 0, 0.2, -0.6)).mean()
            tp = (R @ tip_rest + piv) @ self.V.T
            tips[i] = (tp[0], tp[2])
            if fl_xy is not None:
                d = np.linalg.norm(fl_xy - np.array([tp[0], tp[2]]), axis=1).min()
                sc -= 0.12 * min(d, 30.0)
            if prior is not None:
                sc -= w_prior * (1 - float(u @ prior / np.linalg.norm(prior)))
            out[i] = sc
        return out, tips

    def solve(self, pose, ch, prior_world, w_prior=0.25, sep=12.0, K=14):
        """Jointly pick one direction per tube (the two nozzles must be >= `sep` px apart on screen)."""
        img = code_image(ch)
        cand = {}
        for s in "lr":
            piv = self.pivot(s, pose)
            pr = prior_world[s] if prior_world else None
            sc, _ = self.score_dirs(s, piv, DIRS, img, ch, pr, w_prior)
            order = np.argsort(-sc)
            picked = []
            for i in order:
                if all(float(DIRS[i] @ DIRS[j]) < math.cos(math.radians(12)) for j in picked):
                    picked.append(i)
                if len(picked) >= K:
                    break
            loc, grp = [], []
            for gi, i in enumerate(picked):
                u0 = DIRS[i]
                a = np.cross(u0, [0, 0, 1.0])
                a = a / np.linalg.norm(a) if np.linalg.norm(a) > 1e-6 else np.array([1.0, 0, 0])
                b = np.cross(u0, a)
                for da in np.arange(-4, 4.1, 2):
                    for db in np.arange(-4, 4.1, 2):
                        v = u0 + math.tan(math.radians(da)) * a + math.tan(math.radians(db)) * b
                        loc.append(v / np.linalg.norm(v))
                        grp.append(gi)
            loc, grp = np.array(loc), np.array(grp)
            sc2, tips = self.score_dirs(s, piv, loc, img, ch, pr, w_prior)
            keep = np.concatenate([np.nonzero(grp == g)[0][np.argsort(-sc2[grp == g])[:3]]
                                   for g in range(len(picked))])
            cand[s] = (loc[keep], sc2[keep], tips[keep])
        best = None
        for i in range(len(cand["l"][1])):
            for j in range(len(cand["r"][1])):
                if np.linalg.norm(cand["l"][2][i] - cand["r"][2][j]) < sep:
                    continue
                t = cand["l"][1][i] + cand["r"][1][j]
                if best is None or t > best[0]:
                    best = (t, i, j)
        if best is None:
            return {}
        t, i, j = best
        return {"l": (cand["l"][0][i], cand["l"][1][i]), "r": (cand["r"][0][j], cand["r"][1][j])}


def build(argv):
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--moves")
    ap.add_argument("--proxy", default=str(ROOT / "build/pyros/proxy.json"))
    ap.add_argument("--sheet")
    ap.add_argument("--sheet-moves", default="11,1,2,20,22,23")
    ap.add_argument("--dry", action="store_true")
    a = ap.parse_args(argv)
    proxy = json.loads(Path(a.proxy).read_text())
    pf = ROOT / "data/hars/pyros/poses.json"
    lib = json.loads(pf.read_text())
    S = Solver(proxy, lib["yaw_deg"])
    chdir = ROOT / "reference/local/hars/3/channels"
    # idle hang direction (spine frame) from the idle frames, no prior
    acc = {"l": np.zeros(3), "r": np.zeros(3)}
    for fr, pose in lib["poses"]["11"].items():
        f = chdir / f"m11_f{int(fr):02d}.json"
        if not f.exists():
            continue
        Rs, _ = S.glob("spine", pose)
        for sd, (u, sc) in S.solve(pose, json.loads(f.read_text()), None, 0.0).items():
            acc[sd] += Rs.T @ u
    hang = {s: v / np.linalg.norm(v) for s, v in acc.items()}
    print("idle hang (spine frame):", {s: np.round(v, 2).tolist() for s, v in hang.items()})
    stats = {"fit": 0, "fallback": 0}
    moves = a.moves.split(",") if a.moves else list(lib["poses"])
    for mv in moves:
        for fr, pose in lib["poses"][mv].items():
            f = chdir / f"m{int(mv):02d}_f{int(fr):02d}.json"
            Rs, ds = S.glob("spine", pose)
            hang_world = {s: Rs @ hang[s] for s in "lr"}
            sol = S.solve(pose, json.loads(f.read_text()), hang_world) if f.exists() else {}
            hs = S.head["spine"]
            for s, (la, lh, g) in TUBES.items():
                if s in sol and sol[s][1] > -3.0:
                    u = sol[s][0]
                    stats["fit"] += 1
                else:
                    u = hang_world[s]
                    stats["fallback"] += 1
                R = arc(np.array([0, g, 0.0]), u)
                Hl, Hh = S.head[la], S.head[lh]
                pl = Rs @ (Hl - hs) + hs + ds
                ph = R @ (Hh - Hl) + pl
                for b, Hb, p in ((la, Hl, pl), (lh, Hh, ph)):
                    q = F.quat(C @ R @ C.T)
                    d = C @ ((p - Hb) * hm.PX)
                    pose["b"][b] = [round(float(v), 4) for v in (*q, *d)]
    print(stats)
    if not a.dry:
        pf.write_text(json.dumps(lib, separators=(",", ":")))
        print("wrote", pf)
    if a.sheet:
        sheet(S, lib, a.sheet, a.sheet_moves.split(","))


def posed_points(S, pose, bones):
    out = []
    for b in bones:
        R, d = S.glob(b, pose)
        out.append(S.M.pts[b] @ R.T + S.head[b] + d)
    return np.concatenate(out)


def sheet(S, lib, out, moves, cell=(150, 120), sc=2):
    from PIL import Image, ImageDraw
    chdir = ROOT / "reference/local/hars/3/channels"
    tiles = []
    for mv in moves:
        for fr in sorted(lib["poses"][mv], key=int)[:6]:
            f = chdir / f"m{int(mv):02d}_f{int(fr):02d}.json"
            if not f.exists():
                continue
            ch = json.loads(f.read_text())
            w, h = ch["w"], ch["h"]
            img = Image.new("RGB", (w, h), (40, 40, 50))
            px = img.load()
            col = {"P": (200, 70, 70), "S": (70, 200, 70), "T": (90, 110, 200), "#": (255, 200, 40)}
            for y, r in enumerate(ch["rows"]):
                for x, c in enumerate(r):
                    if c in col:
                        px[x, y] = col[c]
            img = img.resize((w * sc, h * sc), Image.NEAREST)
            d = ImageDraw.Draw(img)
            pose = lib["poses"][mv][fr]
            for bones, colr in ((["x_pyros_lowerarm_l", "x_pyros_lowerhand_l"], (0, 255, 255)),
                                (["x_pyros_lowerarm_r", "x_pyros_lowerhand_r"], (255, 0, 255))):
                P = posed_points(S, pose, bones) @ S.V.T
                for x, z in P[::2][:, [0, 2]]:
                    cx, cy = (x - ch["x"]) * sc, (-z - ch["y"]) * sc
                    d.point((cx, cy), fill=colr)
            d.text((2, 2), f"m{mv}f{fr}", fill=(255, 255, 255))
            tiles.append(img)
    if not tiles:
        return
    cw = max(t.width for t in tiles)
    chh = max(t.height for t in tiles)
    cols = 6
    rows = (len(tiles) + cols - 1) // cols
    sheet_im = Image.new("RGB", (cols * cw, rows * chh), (20, 20, 25))
    for i, t in enumerate(tiles):
        sheet_im.paste(t, ((i % cols) * cw, (i // cols) * chh))
    sheet_im.save(out)
    print("sheet", out, sheet_im.size)


if __name__ == "__main__":
    build(sys.argv[1:])
