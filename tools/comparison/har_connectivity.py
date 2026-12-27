#!/usr/bin/env python3
"""Connectivity audit of the HAR models: floating parts, weak joints, posed gaps.

Parts = watertight islands (position-welded triangle components) of every mesh in assets/hars/<har>/models/<har>.glb,
each owned by the bone with the largest skin weight. Distances use dense triangle samples (0.1 px at rest,
0.4 px posed); 1 px = 0.05 m (components.json px_to_m).

  A. REST (turntable T-pose): island adjacency (min distance <= 0.3 px or penetration), connected components,
     floating islands, and for every bone parent->child pair the gap / penetration between the part sets.
  B. POSED: bone transforms dumped by tools/dev/har_connectivity.gd (HarView3D.pose_globals incl. `scale` stretch,
     HarStage3D repair pose incl. REPAIR_PART_ADJ). Every bone pair gap and every rest-adjacent island pair is
     re-measured; gaps > 0.5 px are reported.

  env -u PYTHONPATH -u VIRTUAL_ENV uv run -q --no-project --with numpy --with scipy --with pillow \
      python tools/comparison/har_connectivity.py [--hars a,b] [--all] [--skip-godot] [--no-images]

Outputs docs/comparison/CONNECTIVITY.md, build/connectivity/connectivity.csv, review images in
~/.hermes/cache/scratch/review/connectivity_<n>.png (painter renders: own orthographic flat-shaded projection, not Blender).
"""
from __future__ import annotations

import argparse
import csv
import json
import math
import os
import struct
import subprocess
import sys
from pathlib import Path

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parents[2]
HARS = ["jaguar", "shadow", "thorn", "pyros", "electra", "katana", "shredder", "chronos", "gargoyle", "flail", "nova"]
CORE_MOVES = ["11", "10", "41", "42", "48"]
PX = 0.05
GAP_REST = 0.3     # px: adjacency / weak-joint gap
OVERLAP_MIN = 1.0  # px: required overlap of a joint pair
GAP_POSED = 0.5    # px
# intended detachable parts (hands are thrown as projectiles)
EXCEPTIONS = {"shredder": ("hand_l", "hand_r")}


# ---------------------------------------------------------------- GLB
def load_glb(path: Path) -> dict:
    d = path.read_bytes()
    jl = struct.unpack("<I", d[12:16])[0]
    j = json.loads(d[20:20 + jl])
    off = 20 + jl
    bl = struct.unpack("<I", d[off:off + 4])[0]
    binb = d[off + 8:off + 8 + bl]
    ctype = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
    ncomp = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}

    def acc(i: int) -> np.ndarray:
        a = j["accessors"][i]
        bv = j["bufferViews"][a["bufferView"]]
        dt = np.dtype(ctype[a["componentType"]])
        n = ncomp[a["type"]]
        start = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = bv.get("byteStride", 0)
        if stride and stride != dt.itemsize * n:
            raw = np.frombuffer(binb, np.uint8, count=stride * a["count"], offset=start).reshape(a["count"], stride)
            return np.frombuffer(np.ascontiguousarray(raw[:, :dt.itemsize * n]).tobytes(), dt).reshape(a["count"], n)
        return np.frombuffer(binb, dt, count=a["count"] * n, offset=start).reshape(a["count"], n)

    skin = j["skins"][0]
    joint_names = [j["nodes"][n]["name"] for n in skin["joints"]]
    meshes = []
    for n in j["nodes"]:
        if "mesh" not in n:
            continue
        pr = j["meshes"][n["mesh"]]["primitives"][0]
        at = pr["attributes"]
        meshes.append({
            "name": n.get("name", "mesh"),
            "pos": acc(at["POSITION"]).astype(np.float64),
            "idx": acc(pr["indices"]).astype(np.int64).reshape(-1, 3),
            "joints": acc(at["JOINTS_0"]).astype(np.int64),
            "weights": acc(at["WEIGHTS_0"]).astype(np.float64),
        })
    return {"joint_names": joint_names, "meshes": meshes}


# ---------------------------------------------------------------- islands
class Island:
    def __init__(self, name: str, mesh: int, verts: np.ndarray, tris: np.ndarray, bone: str):
        self.name, self.mesh, self.verts, self.tris, self.bone = name, mesh, verts, tris, bone  # verts = global vertex ids
        self.hidden = False


def build_islands(glb: dict) -> tuple[list[Island], np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    """Returns islands plus concatenated rest positions, tris (global ids), skin joints (global bone idx later) and weights."""
    pos, tri, jn, wt, mesh_of = [], [], [], [], []
    base = 0
    for mi, m in enumerate(glb["meshes"]):
        pos.append(m["pos"]); tri.append(m["idx"] + base); jn.append(m["joints"]); wt.append(m["weights"])
        mesh_of.append(np.full(len(m["pos"]), mi)); base += len(m["pos"])
    pos, tri, jn, wt, mesh_of = (np.concatenate(a) for a in (pos, tri, jn, wt, mesh_of))
    key = np.round(pos / 1e-4).astype(np.int64)
    _, weld = np.unique(key, axis=0, return_inverse=True)
    weld = weld.ravel()
    nw = weld.max() + 1
    a, b, c = (weld[tri[:, k]] for k in range(3))
    g = coo_matrix((np.ones(len(a) * 3), (np.r_[a, b, c], np.r_[b, c, a])), shape=(nw, nw))
    _, lab = connected_components(g, directed=False)
    tri_lab = lab[a]
    out: list[Island] = []
    counts: dict[str, int] = {}
    for L in np.unique(tri_lab):
        t = tri[tri_lab == L]
        v = np.unique(t)
        acc: dict[int, float] = {}
        for k in range(4):
            for bi in np.unique(jn[v, k]):
                acc[int(bi)] = acc.get(int(bi), 0.0) + float(wt[v, k][jn[v, k] == bi].sum())
        bone = glb["joint_names"][max(acc, key=acc.get)]
        mname = glb["meshes"][int(mesh_of[v[0]])]["name"]
        counts[mname + bone] = counts.get(mname + bone, 0) + 1
        out.append(Island(f"{mname}:{bone}#{counts[mname + bone]}", int(mesh_of[v[0]]), v, t, bone))
    return out, pos, tri, jn, wt


def skin_matrices(rest: np.ndarray, glob: np.ndarray) -> np.ndarray:
    """rest/glob: (B,12) [basis cols x,y,z, origin]. Returns (B,3,4) matrices M = G * R^-1 (rest world -> posed world)."""
    def mat(a: np.ndarray) -> np.ndarray:
        m = np.zeros((len(a), 4, 4)); m[:, :3, 0] = a[:, 0:3]; m[:, :3, 1] = a[:, 3:6]; m[:, :3, 2] = a[:, 6:9]
        m[:, :3, 3] = a[:, 9:12]; m[:, 3, 3] = 1
        return m
    G = mat(glob)
    R = mat(rest)
    # repair-hidden bones collapse (HIDDEN_SCALE 1e-4 -> det ~1e-12): not alive
    alive = np.abs(np.linalg.det(G[:, :3, :3])) > 1e-6 * np.maximum(1e-12, np.abs(np.linalg.det(R[:, :3, :3])))
    return (G @ np.linalg.inv(R))[:, :3, :], alive


def skinned(pos: np.ndarray, jn: np.ndarray, wt: np.ndarray, M: np.ndarray) -> np.ndarray:
    out = np.zeros_like(pos)
    ph = np.c_[pos, np.ones(len(pos))]
    for k in range(4):
        Mk = M[jn[:, k]]
        out += wt[:, k:k + 1] * np.einsum("nij,nj->ni", Mk, ph)
    return out


# ---------------------------------------------------------------- sampling / distances
def sample_plan(pos: np.ndarray, isl: Island, h: float) -> tuple[np.ndarray, np.ndarray]:
    """Barycentric sample plan for one island: (tri index into isl.tris, bary (n,3)) with spacing ~h (world metres)."""
    ti, bs = [], []
    P = pos[isl.tris]
    for i, t in enumerate(P):
        e = max(np.linalg.norm(t[0] - t[1]), np.linalg.norm(t[1] - t[2]), np.linalg.norm(t[2] - t[0]))
        n = int(min(24, max(1, math.ceil(e / h))))
        for u in range(n + 1):
            for v in range(n + 1 - u):
                ti.append(i); bs.append((u / n, v / n, 1 - u / n - v / n))
    return np.array(ti), np.array(bs)


def points(posed: np.ndarray, isl: Island, plan: tuple[np.ndarray, np.ndarray]) -> np.ndarray:
    ti, bs = plan
    T = posed[isl.tris[ti]]  # (n,3,3)
    return np.einsum("nk,nkj->nj", bs, T)


CUT = 6.0 * PX  # distances beyond this are reported as CUT (px 6): only the near field matters


def crop(p: np.ndarray, lo: np.ndarray, hi: np.ndarray, pad: float) -> np.ndarray:
    k = ((p >= lo - pad) & (p <= hi + pad)).all(axis=1)
    return p[k]


def min_dist(pa: np.ndarray, pb: np.ndarray) -> float:
    """Min point distance (metres), capped at CUT; points far from the other set's box are dropped first."""
    ca = crop(pa, pb.min(0), pb.max(0), CUT)
    if not len(ca):
        return CUT
    cb = crop(pb, ca.min(0), ca.max(0), CUT)
    if not len(cb):
        return CUT
    if len(ca) > len(cb):
        ca, cb = cb, ca
    return min(CUT, float(cKDTree(cb).query(ca, workers=1)[0].min()))


def aabb_gap(a: tuple[np.ndarray, np.ndarray], b: tuple[np.ndarray, np.ndarray]) -> float:
    d = np.maximum(0, np.maximum(a[0] - b[1], b[0] - a[1]))
    return float(np.linalg.norm(d))


def inside(pts: np.ndarray, tri_pts: np.ndarray) -> np.ndarray:
    """Ray-parity point-in-mesh test (ray along an irrational direction; Moller-Trumbore)."""
    d = np.array([0.5773, 0.3711, 0.7253]); d /= np.linalg.norm(d)
    v0, v1, v2 = tri_pts[:, 0], tri_pts[:, 1], tri_pts[:, 2]
    e1, e2 = v1 - v0, v2 - v0
    h = np.cross(d, e2)
    a = np.einsum("ij,ij->i", e1, h)
    good = np.abs(a) > 1e-12
    res = np.zeros(len(pts), bool)
    for s in range(0, len(pts), 256):
        p = pts[s:s + 256]
        with np.errstate(all="ignore"):
            f = 1.0 / a
            sv = p[:, None, :] - v0[None]
            u = f[None] * np.einsum("pij,ij->pi", sv, h)
            q = np.cross(sv, e1[None])
            v = f[None] * np.einsum("j,pij->pi", d, q)
            t = f[None] * np.einsum("ij,pij->pi", e2, q)
        hit = good[None] & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-9)
        res[s:s + 256] = (hit.sum(axis=1) % 2) == 1
    return res


def penetration(pa: np.ndarray, pb: np.ndarray, tri_b: np.ndarray) -> float:
    """Deepest point of A inside closed mesh B, measured to B's surface samples (px-scale proxy of overlap)."""
    pa = crop(pa, tri_b.reshape(-1, 3).min(0), tri_b.reshape(-1, 3).max(0), 0.0)
    if not len(pa):
        return 0.0
    ins = inside(pa, tri_b)
    if not ins.any():
        return 0.0
    return float(cKDTree(pb).query(pa[ins])[0].max())


# ---------------------------------------------------------------- analysis
class Model:
    def __init__(self, har: str, dump: dict):
        self.har = har
        glb = load_glb(ROOT / f"assets/hars/{har}/models/{har}.glb")
        self.islands, self.pos, self.tri, self.jn, self.wt = build_islands(glb)
        self.bones: list[str] = dump["bones"]
        bi = {n: i for i, n in enumerate(self.bones)}
        self.parent: list[int] = dump["parent"]
        # skin joint index -> skeleton bone index
        self.jn = np.vectorize(lambda j: bi[glb["joint_names"][j]])(self.jn)
        self.rest = np.array(dump["rest"], float)
        self.dump = dump
        self.plans_rest = {}
        for isl in self.islands:
            isl.bone_i = bi[isl.bone]

    def posed_vertices(self, glob: list | np.ndarray | None) -> tuple[np.ndarray, np.ndarray]:
        if glob is None:
            return self.pos, np.ones(len(self.bones), bool)
        M, alive = skin_matrices(self.rest, np.array(glob, float))
        return skinned(self.pos, self.jn, self.wt, M), alive

    def bone_sets(self, alive: np.ndarray) -> dict[int, list[Island]]:
        s: dict[int, list[Island]] = {}
        for isl in self.islands:
            if alive[isl.bone_i]:
                s.setdefault(isl.bone_i, []).append(isl)
        return s

    def pair_list(self, sets: dict[int, list[Island]]) -> list[tuple[int, int]]:
        """(ancestor-with-geometry, bone) for every bone that owns islands."""
        out = []
        for b in sets:
            p = self.parent[b]
            while p >= 0 and p not in sets:
                p = self.parent[p]
            if p >= 0:
                out.append((p, b))
        return out


def island_aabbs(posed: np.ndarray, islands: list[Island]) -> list[tuple[np.ndarray, np.ndarray]]:
    return [(posed[i.verts].min(0), posed[i.verts].max(0)) for i in islands]


def analyse_rest(m: Model) -> dict:
    posed, alive = m.posed_vertices(m.dump["tpose"])
    for i in m.islands:  # repair-only bones (`_rp_`) are collapsed outside the repair pose: not part of the rest model
        i.hidden = not alive[i.bone_i]
    plans = [sample_plan(posed, i, 0.15 * PX) for i in m.islands]
    pts = [points(posed, i, p) for i, p in zip(m.islands, plans)]
    bb = island_aabbs(posed, m.islands)
    n = len(m.islands)
    adj = {}
    for a in range(n):
        for b in range(a + 1, n):
            if m.islands[a].hidden or m.islands[b].hidden:
                continue
            if aabb_gap(bb[a], bb[b]) > GAP_REST * PX * 1.5:
                continue
            d = min_dist(pts[a], pts[b]) / PX
            pen = 0.0
            if d <= 1.0 and (bb[a][0] <= bb[b][1]).all() and (bb[b][0] <= bb[a][1]).all():
                pen = max(penetration(pts[a], pts[b], posed[m.islands[b].tris]),
                          penetration(pts[b], pts[a], posed[m.islands[a].tris])) / PX
            adj[(a, b)] = (d, pen)
    rows = [(a, b) for (a, b), (d, p) in adj.items() if d <= GAP_REST or p > 0]
    g = coo_matrix((np.ones(len(rows)), ([r[0] for r in rows], [r[1] for r in rows])), shape=(n, n))
    nc, lab = connected_components(g, directed=False)
    size = np.bincount(lab, weights=[0 if i.hidden else len(i.tris) for i in m.islands], minlength=nc)
    main = int(size.argmax())
    floating = []
    for c in range(nc):
        if c == main:
            continue
        mem = [k for k in range(n) if lab[k] == c and not m.islands[k].hidden]
        if not mem:
            continue
        oth = [o for o in range(n) if lab[o] != c and not m.islands[o].hidden]
        best = (1e9, -1, -1)
        for k in mem:
            for o in oth:
                if aabb_gap(bb[k], bb[o]) / PX >= best[0]:
                    continue
                dd = min_dist(pts[k], pts[o]) / PX
                if dd < best[0]:
                    best = (dd, k, o)
        lo = np.min([bb[k][0] for k in mem], axis=0); hi = np.max([bb[k][1] for k in mem], axis=0)
        bones = sorted({m.islands[k].bone for k in mem})
        floating.append({"component": int(c), "parts": [m.islands[k].name for k in mem], "bones": bones, "tris": int(sum(len(m.islands[k].tris) for k in mem)),
                         "centre_px": [round(float(x), 1) for x in (lo + hi) / 2 / PX], "size_px": [round(float(x), 1) for x in (hi - lo) / PX],
                         "bridge_gap_px": round(best[0], 2), "bridge": [m.islands[best[1]].name if best[1] >= 0 else "-", m.islands[best[2]].name if best[2] >= 0 else "-"],
                         "exception": all(b_ in EXCEPTIONS.get(m.har, ()) for b_ in bones)})
    # bone pairs
    sets = m.bone_sets(alive)
    idx = {id(i): k for k, i in enumerate(m.islands)}
    joints = []
    for p, c in m.pair_list(sets):
        best_gap, best_pen, names = 1e9, 0.0, ("", "")
        for ia in sets[p]:
            for ib in sets[c]:
                a, b = sorted((idx[id(ia)], idx[id(ib)]))
                if (a, b) in adj:
                    d, pen = adj[(a, b)]
                else:
                    d = min_dist(pts[a], pts[b]) / PX if aabb_gap(bb[a], bb[b]) < 8 * PX else aabb_gap(bb[a], bb[b]) / PX
                    pen = 0.0
                if d < best_gap or (d == best_gap and pen > best_pen):
                    best_gap, names = d, (ia.name, ib.name)
                best_pen = max(best_pen, pen)
        joints.append({"parent": m.bones[p], "child": m.bones[c], "gap_px": round(best_gap, 2), "overlap_px": round(best_pen, 2),
                       "parts": list(names), "weak": best_gap > GAP_REST or best_pen < OVERLAP_MIN})
    return {"islands": n, "components": int(nc), "floating": floating, "joints": joints,
            "adj": {f"{a}-{b}": v for (a, b), v in adj.items() if v[0] <= GAP_REST or v[1] > 0}}


def analyse_posed(m: Model, rest: dict, states: dict[str, list]) -> dict:
    """For each pose: bone-pair gaps + rest-adjacent cross-bone island gaps."""
    plans = None
    adj_pairs = [tuple(int(x) for x in k.split("-")) for k in rest["adj"]]
    def related(x: int, y: int) -> bool:  # x is an ancestor of y (bone chain)
        while y >= 0:
            if y == x:
                return True
            y = m.parent[y]
        return False

    cross = [(a, b) for a, b in adj_pairs if m.islands[a].bone_i != m.islands[b].bone_i
             and (related(m.islands[a].bone_i, m.islands[b].bone_i) or related(m.islands[b].bone_i, m.islands[a].bone_i))]
    out = {}
    for sname, glob in states.items():
        posed, alive = m.posed_vertices(glob)
        sets = m.bone_sets(alive)
        if plans is None:
            plans = [sample_plan(m.pos, i, 0.5 * PX) for i in m.islands]
        pts = {k: points(posed, i, plans[k]) for k, i in enumerate(m.islands) if alive[i.bone_i]}
        bb = {k: (pts[k].min(0), pts[k].max(0)) for k in pts}
        idx = {id(i): k for k, i in enumerate(m.islands)}
        pairs = []
        for p, c in m.pair_list(sets):
            best, names = 1e9, ("", "")
            for ia in sets[p]:
                for ib in sets[c]:
                    a, b = idx[id(ia)], idx[id(ib)]
                    ag = aabb_gap(bb[a], bb[b]) / PX
                    if ag >= best:
                        continue
                    d = min_dist(pts[a], pts[b]) / PX
                    if d < best:
                        best, names = d, (ia.name, ib.name)
            pairs.append((m.bones[p], m.bones[c], round(best, 2), names))
        sep = []
        for a, b in cross:
            if a in pts and b in pts:
                d = min_dist(pts[a], pts[b]) / PX
                if d > GAP_POSED:
                    sep.append((round(d, 2), m.islands[a].name, m.islands[b].name))
        out[sname] = {"pairs": pairs, "sep": sorted(sep, reverse=True)}
    return out


# ---------------------------------------------------------------- report
def ensure_dump(har: str, all_moves: bool, skip: bool) -> dict:
    out = ROOT / "build/connectivity" / f"{har}.json"
    if not skip or not out.exists():
        out.parent.mkdir(parents=True, exist_ok=True)
        cmd = ["nice", "-n", "19", "godot", "--headless", "--path", str(ROOT), "-s", "tools/dev/har_connectivity.gd", "--",
               f"--har={har}", f"--out={out}"] + (["--all"] if all_moves else [])
        subprocess.run(cmd, check=True, cwd=ROOT, capture_output=True)
    return json.loads(out.read_text())


def audit(har: str, all_moves: bool, skip: bool, from_cache: bool = False) -> dict:
    dump = ensure_dump(har, all_moves, skip)
    m = Model(har, dump)
    cache = ROOT / "build/connectivity" / f"{har}.result{'.all' if all_moves else ''}.json"
    if from_cache and cache.exists():
        c = json.loads(cache.read_text())
        return {"har": har, "model": m, "dump": dump, "rest": c["rest"], "posed": c["posed"]}
    rest = analyse_rest(m)
    states = {"tpose": dump["tpose"], "repair": dump["repair"]}
    for k, g in dump["frames"].items():
        states["m" + k.replace(":", "/f")] = g
    posed = analyse_posed(m, rest, states)
    cache.write_text(json.dumps({"rest": rest, "posed": posed}, default=lambda o: o.tolist() if hasattr(o, "tolist") else str(o)))
    return {"har": har, "model": m, "dump": dump, "rest": rest, "posed": posed}


def rest_gap_lookup(rest: dict) -> dict:
    return {(j["parent"], j["child"]): j["gap_px"] for j in rest["joints"]}


def worst_posed(res: dict, limit: int = 8) -> list[tuple]:
    rg = rest_gap_lookup(res["rest"])
    rows = []
    for s, d in res["posed"].items():
        for p, c, g, names in d["pairs"]:
            rows.append((g, s, f"{p}>{c}", names, rg.get((p, c), 0.0)))
    rows.sort(key=lambda r: -r[0])
    return rows


def write_csv(results: list[dict], path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["har", "state", "pair", "gap_px", "rest_gap_px", "rest_overlap_px", "parts"])
        for r in results:
            rg = {(j["parent"], j["child"]): j for j in r["rest"]["joints"]}
            for s, d in r["posed"].items():
                for p, c, g, names in d["pairs"]:
                    j = rg.get((p, c), {})
                    w.writerow([r["har"], s, f"{p}>{c}", g, j.get("gap_px", ""), j.get("overlap_px", ""), "|".join(names)])


def score(res: dict) -> tuple:
    rest_bad = sum(1 for j in res["rest"]["joints"] if j["gap_px"] > GAP_REST)
    fl = sum(1 for f in res["rest"]["floating"] if not f["exception"])
    wp = worst_posed(res)
    frames_bad = len({r[1] for r in wp if r[0] > GAP_POSED})
    return fl, rest_bad, frames_bad, (wp[0][0] if wp else 0.0)


def fix_hint(j: dict) -> str:
    if j["gap_px"] > GAP_REST:
        return f"extend/enlarge `{j['parts'][1]}` or `{j['parts'][0]}` by {j['gap_px'] + 1.0:.1f} px toward each other (gap {j['gap_px']:.2f})"
    return f"overlap only {j['overlap_px']:.2f} px: push `{j['parts'][1]}` {OVERLAP_MIN - j['overlap_px']:.1f} px into `{j['parts'][0]}`"


def write_md(results: list[dict], path: Path, all_moves: bool) -> None:
    L = ["# Connectivity audit", "",
         "Generated by `tools/comparison/har_connectivity.py` (+ `tools/dev/har_connectivity.gd` for the exact in-game bone transforms). "
         "Parts are watertight mesh islands owned by their dominant bone (names `<mesh>:<bone>#k`). 1 px = 0.05 m. "
         f"Rest: adjacent if min surface distance <= {GAP_REST} px or penetrating; weak joint = gap > {GAP_REST} px or penetration < {OVERLAP_MIN} px "
         f"(penetration = deepest sample of one part inside the other). Posed: bone-pair gap > {GAP_POSED} px. "
         f"Poses audited: {'every move/frame of poses.json' if all_moves else 'core moves 11 idle, 10 walk, 41/42 attacks, 48 victory'}, "
         "plus the turntable T-pose and the repair-bay pose (REPAIR_PART_ADJ via HarStage3D). Hidden repair-only bones are skipped. "
         "Stretch (`scale`) is included. Gaps are capped at 6.0 px (a value of 6.0 means 6 px or more). A part belongs to its dominant skin bone, so a gap between e.g. `pelvis` and `thigh_r` is between the parts weighted to those bones. CSV: `build/connectivity/connectivity.csv`.", "",
         "**Exceptions (intended):** Shredder `hand_l` / `hand_r` are detachable (thrown as projectiles); their rest/posed gaps are listed but not counted.", "",
         "## Ranking (floating parts, weak rest joints, posed frames over 0.5 px, worst posed gap)", "",
         "| # | HAR | floating | rest gap>0.3 | weak (gap/thin overlap) | bad posed states | worst posed gap px |", "|---|---|---|---|---|---|---|"]
    ranked = sorted(results, key=lambda r: (-score(r)[0], -score(r)[2], -score(r)[1], -score(r)[3]))
    for i, r in enumerate(ranked, 1):
        fl, rb, fb, wg = score(r)
        weak = sum(1 for j in r["rest"]["joints"] if j["weak"])
        L.append(f"| {i} | {r['har']} | {fl} | {rb} | {weak} | {fb} | {wg:.2f} |")
    for r in ranked:
        rest, har = r["rest"], r["har"]
        L += ["", f"## {har}", "", f"{rest['islands']} parts, {rest['components']} connected component(s) at rest.", ""]
        fl = rest["floating"]
        if fl:
            L += ["**Floating part groups at rest** (not connected to the main component; connected parts of one group stay together):", "",
                  "| bones | #parts | size px | centre px | bridge (nearest main part -> this group) | gap px | note |", "|---|---|---|---|---|---|---|"]
            for f in fl:
                L.append(f"| {', '.join(f['bones'])} | {len(f['parts'])} | {f['size_px']} | {f['centre_px']} | {f['bridge'][1]} -> {f['bridge'][0]} | {f['bridge_gap_px']} | "
                         f"{'INTENDED (detachable hand)' if f['exception'] else 'FIX'} |")
        else:
            L.append("No floating parts at rest.")
        weak = sorted([j for j in rest["joints"] if j["weak"]], key=lambda j: (-j["gap_px"], j["overlap_px"]))
        L += ["", "**Weak joints at rest** (worst first):", "", "| joint (parent>child) | gap px | overlap px | parts | fix |", "|---|---|---|---|---|"]
        for j in weak[:12]:
            L.append(f"| {j['parent']}>{j['child']} | {j['gap_px']} | {j['overlap_px']} | {j['parts'][0]} / {j['parts'][1]} | {fix_hint(j)} |")
        if not weak:
            L.append("| (none) | | | | |")
        wp = [w for w in worst_posed(r, 400) if w[0] > GAP_POSED]
        L += ["", f"**Worst posed joint gaps** (worst frame per joint; {len(wp)} joint-states over {GAP_POSED} px in total; state `tpose` = turntable, `repair` = repair bay):", "",
              "| state (move/frame) | joint | gap px | rest gap px | parts |", "|---|---|---|---|---|"]
        seen: set = set()
        shown = 0
        for g, s, jt, names, rg in wp:
            if jt in seen or shown >= 10:
                continue
            seen.add(jt); shown += 1
            L.append(f"| {s} | {jt} | {g} | {rg} | {names[0]} / {names[1]} |")
        if not wp:
            L.append("| (none) | | | | |")
        # separated rest-adjacent part pairs
        sep = [(d["sep"][0], s) for s, d in r["posed"].items() if d["sep"]]
        sep.sort(key=lambda x: -x[0][0])
        if sep:
            L += ["", f"Rest-attached part pairs that separate when posed: {len(sep)} states; worst:", ""]
            for (d, a, b), s in sep[:4]:
                L.append(f"- {s}: `{a}` / `{b}` {d} px")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(L) + "\n")


# ---------------------------------------------------------------- crops
def render_crop(res: dict, state: str, pair: tuple[str, str], names: tuple[str, str], scale: int = 4, win: int = 64):
    from PIL import Image, ImageDraw
    m: Model = res["model"]
    dump = res["dump"]
    glob = dump["tpose"] if state == "tpose" else dump["repair"] if state == "repair" else dump["frames"][state[1:].replace("/f", ":")]
    posed, alive = m.posed_vertices(glob)
    yaw = 45.0
    lib = ROOT / f"data/hars/{res['har']}/poses.json"
    if lib.exists():
        yaw = float(json.loads(lib.read_text()).get("yaw_deg", 0.0))
    if state in ("tpose", "repair"):
        yaw = 90.0  # front view like the mechlab / repair bay
    t = math.radians(-yaw)
    Rm = np.array([[math.cos(t), 0, math.sin(t)], [0, 1, 0], [-math.sin(t), 0, math.cos(t)]])
    V = posed @ Rm.T / PX
    nm = {i.name: i for i in m.islands}
    A, B = nm[names[0]], nm[names[1]]
    cen = (V[A.verts].mean(0) + V[B.verts].mean(0)) / 2
    # centre on the closest pair of samples
    pa = points(posed, A, sample_plan(posed, A, 0.5 * PX)) @ Rm.T / PX
    pb = points(posed, B, sample_plan(posed, B, 0.5 * PX)) @ Rm.T / PX
    dd, ii = cKDTree(pb).query(pa)
    k = int(dd.argmin())
    cen = (pa[k] + pb[ii[k]]) / 2
    img = Image.new("RGB", (win * scale, win * scale), (24, 26, 30))
    dr = ImageDraw.Draw(img)
    tris, owner = [], []
    for isl in m.islands:
        if alive[isl.bone_i]:
            tris.append(isl.tris); owner.append(np.full(len(isl.tris), 2 if isl is B else 1 if isl is A else 0))
    tris = np.concatenate(tris); owner = np.concatenate(owner)
    Pt = V[tris]  # (T,3,3)
    sx = (Pt[:, :, 0] - cen[0]) * scale + win * scale / 2
    sy = -(Pt[:, :, 1] - cen[1]) * scale + win * scale / 2
    W = win * scale
    keep = (sx.max(1) >= 0) & (sx.min(1) <= W) & (sy.max(1) >= 0) & (sy.min(1) <= W)
    nrm = np.cross(Pt[:, 1] - Pt[:, 0], Pt[:, 2] - Pt[:, 0])
    nrm = nrm / (np.linalg.norm(nrm, axis=1, keepdims=True) + 1e-9)
    shade = 0.55 + 0.45 * np.abs(nrm[:, 2])
    zs = Pt[:, :, 2].mean(1)
    bases = [(150, 150, 150), (60, 140, 230), (230, 120, 50)]
    for t in np.argsort(zs):
        if not keep[t]:
            continue
        col = tuple(int(c * shade[t]) for c in bases[owner[t]])
        dr.polygon([(sx[t, k], sy[t, k]) for k in range(3)], fill=col, outline=tuple(int(c * 0.6) for c in col))
    cx = cy = win * scale / 2
    dr.line([(cx - 6, cy), (cx + 6, cy)], fill=(255, 255, 0)); dr.line([(cx, cy - 6), (cx, cy + 6)], fill=(255, 255, 0))
    return img


def review_images(results: list[dict], outdir: Path) -> list[str]:
    from PIL import Image, ImageDraw
    outdir.mkdir(parents=True, exist_ok=True)
    groups = [results[i:i + 4] for i in range(0, len(results), 4)]
    paths = []
    tile = 256
    for gi, grp in enumerate(groups, 1):
        sheet = Image.new("RGB", (tile * 6 + 140, (tile + 14) * len(grp)), (10, 10, 12))
        dr = ImageDraw.Draw(sheet)
        for row, r in enumerate(grp):
            y = row * (tile + 14)
            dr.text((4, y + 4), r["har"].upper(), fill=(255, 255, 255))
            dr.text((4, y + 20), "rest x3\nposed x3\n4x crops\nblue=parent\norange=child\n(painter)", fill=(180, 180, 180))
            restj = sorted(r["rest"]["joints"], key=lambda j: (-j["gap_px"], j["overlap_px"]))[:3]
            posedw = []
            seen = set()
            for g, s, jt, names, rg in worst_posed(r, 2000):
                if jt not in seen and names[0]:
                    seen.add(jt); posedw.append((g, s, jt, names))
                if len(posedw) == 3:
                    break
            for k, j in enumerate(restj):
                try:
                    im = render_crop(r, "tpose", (j["parent"], j["child"]), tuple(j["parts"]))
                    sheet.paste(im, (140 + k * tile, y + 14))
                    dr.text((144 + k * tile, y), f"REST {j['parent']}>{j['child']} gap {j['gap_px']} ov {j['overlap_px']}", fill=(255, 255, 0))
                except Exception as e:  # noqa: BLE001
                    dr.text((144 + k * tile, y), f"err {e}", fill=(255, 0, 0))
            for k, (g, s, jt, names) in enumerate(posedw):
                try:
                    im = render_crop(r, s, tuple(jt.split(">")), names)
                    sheet.paste(im, (140 + (3 + k) * tile, y + 14))
                    dr.text((144 + (3 + k) * tile, y), f"{s} {jt} gap {g}", fill=(255, 255, 0))
                except Exception as e:  # noqa: BLE001
                    dr.text((144 + (3 + k) * tile, y), f"err {e}", fill=(255, 0, 0))
        p = outdir / f"connectivity_{gi}.png"
        sheet.save(p, optimize=True)
        paths.append(str(p))
    return paths


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--hars", default=",".join(HARS))
    ap.add_argument("--all", action="store_true", help="every move/frame of poses.json")
    ap.add_argument("--skip-godot", action="store_true", help="reuse build/connectivity/<har>.json")
    ap.add_argument("--no-images", action="store_true")
    ap.add_argument("--from-cache", action="store_true", help="reuse build/connectivity/<har>.result.json (skip the analysis)")
    ap.add_argument("--analyse-only", action="store_true", help="only write the per-HAR result caches")
    ap.add_argument("--md", default=str(ROOT / "docs/comparison/CONNECTIVITY.md"))
    a = ap.parse_args()
    results = []
    for har in a.hars.split(","):
        print("auditing", har, flush=True)
        results.append(audit(har, a.all, a.skip_godot, a.from_cache))
    if a.analyse_only:
        return
    write_csv(results, ROOT / "build/connectivity/connectivity.csv")
    write_md(results, Path(a.md), a.all)
    if not a.no_images:
        paths = review_images(results, Path.home() / ".hermes/cache/scratch/review")
        print("REVIEW_IMAGES:", " ".join(paths))
    for r in results:
        print(r["har"], "floating/restgap/badstates/worst:", score(r))


if __name__ == "__main__":
    sys.exit(main())
