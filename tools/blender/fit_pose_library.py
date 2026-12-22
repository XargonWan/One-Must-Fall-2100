"""Per-HAR pose library: one fitted pose per original sprite frame (stdlib only, local data).
Fitter: fit_full below (whole-body starts + warm start from the previous frame of the move).

    python3 tools/blender/fit_pose_library.py <har> [--moves 11,10,...] [--jobs N]

For every AF move and every sprite index of its animation the rig is fitted against the
sprite silhouette (har_model.fit_pose: screen-plane bone angles + root offset, IoU objective).
Writes data/hars/<har>/poses.json (own work: numbers only, no sprite data):

{"har", "id", "px": 0.05, "bones": [names in FK order],
 "poses": {"<move>": {"<sprite>": {"iou": f, "b": {bone: [cum_angle_rad, dx_m, dz_m]}}}}}

b[bone] is the bone's 2D world transform in the screen plane relative to its rest pose:
a rest point p (metres, X right / Z up) of the bone maps to R(cum) (p - pivot_rest) + pivot_rest + (dx, dz).
The game only reads these transforms; gameplay never depends on them.
"""
from __future__ import annotations

import json
import math
import os
import sys
from multiprocessing import Pool
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import har_model as hm  # noqa: E402
import sprite_ref  # noqa: E402

sys.path.insert(0, str(hm.ROOT / "tools/extraction"))
from extract_local import RAW  # noqa: E402
from omf_formats import read_af  # noqa: E402

_SPEC = None
CHAINS = (("thigh_r", "shin_r"), ("thigh_l", "shin_l"), ("upperarm_r", "forearm_r"), ("upperarm_l", "forearm_l"))


def _centroid(rows):
    n = sx = sy = 0
    for y, r in enumerate(rows):
        for x, v in enumerate(r):
            if v:
                n += 1
                sx += x
                sy += y
    return (sx / n, sy / n, n) if n else (0.0, 0.0, 0)


def fit_full(spec, ch, warm=None):
    """har_model.fit_pose extended for whole-body poses (jumps, rolls, crouches, knockdowns):
    centroid-aligned root offset, 360 deg pelvis search, crouch-depth search, optional warm start
    (previous frame of the same move), then har_model-style chain search and coordinate descent."""
    target = hm.sprite_mask(ch)
    tc = _centroid(target)
    W, H = ch["w"], ch["h"]

    def score(ang, off):
        return hm.iou(hm.raster(hm.posed_polys(spec, ang, off), ch["x"], ch["y"], W, H), target)

    def align(ang, off):
        # move the model centroid onto the sprite centroid (model rasterised in a padded window)
        pad = 60
        m = hm.raster(hm.posed_polys(spec, ang, off), ch["x"] - pad, ch["y"] - pad, W + 2 * pad, H + 2 * pad)
        mx, my, n = _centroid(m)
        if not n or not tc[2]:
            return off
        return [off[0] + (tc[0] + pad - mx), off[1] - (tc[1] + pad - my)]

    bones = [b for b in hm.FIT_BONES if b in spec["bones"]]
    starts = []
    base = {b: 0.0 for b in bones}
    for k in range(12):
        a = dict(base)
        a["pelvis"] = math.radians(30 * k)
        starts.append(a)
    for depth in (30, 60, 90):  # crouch: thighs forward/back, shins folded
        a = dict(base)
        a.update({"thigh_r": math.radians(depth), "shin_r": math.radians(-depth * 1.6),
                  "thigh_l": math.radians(depth * 0.6), "shin_l": math.radians(-depth * 1.4)})
        starts.append(a)
    if warm:
        starts.append({b: warm[0].get(b, 0.0) for b in bones})
    cands = []
    for a in starts:
        off = align(a, [0.0, 0.0])
        cands.append((score(a, off), a, off))
    if warm:
        cands.append((score(dict(warm[0]), list(warm[1])), dict(warm[0]), list(warm[1])))
    cands.sort(key=lambda c: -c[0])
    best_all = None
    for best, ang, off in cands[:3]:
        for _ in range(2):
            for b1, b2 in CHAINS:
                if b1 in ang and b2 in ang:
                    base1, base2 = ang[b1], ang[b2]
                    for k1 in range(-6, 7):
                        for k2 in range(-4, 5):
                            o1, o2 = ang[b1], ang[b2]
                            ang[b1], ang[b2] = base1 + math.radians(30 * k1), base2 + math.radians(30 * k2)
                            sc = score(ang, off)
                            if sc > best + 1e-6:
                                best = sc
                            else:
                                ang[b1], ang[b2] = o1, o2
        for step in (20, 10, 5, 2.5, 1.25):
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
                    for sgn in (1, -1):
                        while True:
                            old = ang[b]
                            ang[b] = old + sgn * math.radians(step)
                            sc = score(ang, off)
                            if sc > best + 1e-6:
                                best = sc
                            else:
                                ang[b] = old
                                break
        if best_all is None or best > best_all[2]:
            best_all = (dict(ang), tuple(off), best)
    return best_all


def _init(har):
    global _SPEC
    _SPEC = hm.load(har)


def _fit(job):
    """Fits all sprite frames of one move in order, each warm-started from the previous one."""
    move, frames = job
    out, warm = [], None
    for frame in frames:
        ch = hm.load_channels(_SPEC, move, frame)
        if ch["w"] > 320 or ch["h"] > 200:  # corrupt/placeholder sprite headers (e.g. 60537x60537)
            continue
        if not any("." != c for r in ch["rows"] for c in r):
            continue
        ang, off, score = fit_full(_SPEC, ch, warm)
        warm = (ang, off)
        out.append((frame, _pack(ang, off, score)))
    return move, out


def _pack(ang, off, score):
    bw = hm.bone_world(_SPEC, ang, off)
    b = {}
    for n, (hx, hz, cum, tx, tz) in bw.items():
        if abs(cum) < 1e-4 and abs(tx - hx) < 1e-3 and abs(tz - hz) < 1e-3:
            continue
        b[n] = [round(math.remainder(cum, math.tau), 4), round((tx - hx) * hm.PX, 4), round((tz - hz) * hm.PX, 4)]
    return {"iou": round(score, 3), "b": b}


def main(argv):
    har = argv[0]
    moves = None
    jobs = max(1, (os.cpu_count() or 2) - 2)
    i = 1
    while i < len(argv):
        if argv[i] == "--moves":
            moves = {int(x) for x in argv[i + 1].split(",")}
            i += 1
        elif argv[i] == "--jobs":
            jobs = int(argv[i + 1])
            i += 1
        i += 1
    spec = hm.load(har)
    af = read_af((RAW / f"FIGHTR{spec['id']}.AF").read_bytes())
    picks = [(mid, fi) for mid, m in sorted(af["moves"].items()) if moves is None or mid in moves
             for fi in range(len(m["animation"].sprites))]
    sprite_ref.main(spec["id"], picks, quiet=True)
    out_path = hm.ROOT / f"data/hars/{har}/poses.json"
    lib = json.loads(out_path.read_text()) if out_path.exists() else {}
    lib.update({"har": har, "id": spec["id"], "px": hm.PX, "bones": hm.bone_order(spec)})
    poses = lib.setdefault("poses", {})
    by_move = {}
    for mid, fi in picks:
        by_move.setdefault(mid, []).append(fi)
    # longest moves first so the pool stays busy
    work = sorted(by_move.items(), key=lambda kv: -len(kv[1]))
    with Pool(jobs, initializer=_init, initargs=(har,)) as pool:
        for move, res in pool.imap_unordered(_fit, work, chunksize=1):
            poses[str(move)] = {str(f): r for f, r in res}
    lib["poses"] = {k: dict(sorted(v.items(), key=lambda kv: int(kv[0])))
                    for k, v in sorted(poses.items(), key=lambda kv: int(kv[0]))}
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(lib, separators=(",", ":")))
    vals = [f["iou"] for m in lib["poses"].values() for f in m.values()]
    print(f"{har}: {len(vals)} poses, mean IoU {sum(vals) / max(1, len(vals)):.3f}")


if __name__ == "__main__":
    main(sys.argv[1:])
