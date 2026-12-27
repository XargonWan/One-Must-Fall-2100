"""Hand-authored 2-bone IK for Electra's limb-role-swap frames, written into data/hars/electra/poses.json.

    uv run -q --no-project --with numpy python tools/blender/electra_pose_overrides.py [--out poses.json] [--only 41:2,42:0]

Targets (sprite px read by eye) live in tools/blender/electra_kick_targets.json (legs: hip/knee/ankle; arms:
elbow/hand). Adapted from thorn_kick_overrides.py (shared helpers imported): each limb is solved in the screen plane
with the model's real bone lengths, reach clamped, sides assigned by proximity. Frames get "pose_override": true.
"""
import json, sys
from pathlib import Path
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fit_pose_library_3d as fp  # noqa: E402
from thorn_kick_overrides import q2R, arc, LEGS, SLIDE  # noqa: E402

ROOT, PX, C = fp.ROOT, fp.hm.PX, fp.C


def main(out, only=None):
    proxy = json.loads((ROOT / "build/electra/proxy.json").read_text())
    lib = json.loads((ROOT / "data/hars/electra/poses.json").read_text())
    tg = json.loads((ROOT / "tools/blender/electra_kick_targets.json").read_text())
    M = fp.Model(proxy, lib["yaw_deg"])
    V = M.V
    H = {b: np.array(proxy["head"][b], float) for b in proxy["bones"]}
    par = proxy["parent"]
    order, seen = [], set()
    def visit(b):
        if b in seen: return
        if par[b]: visit(par[b])
        seen.add(b); order.append(b)
    for b in proxy["bones"]: visit(b)
    for key, spec in tg.items():
        if key.startswith("_") or (only and key not in only): continue
        m, f = key.split(":")
        ch = json.loads((ROOT / f"reference/local/hars/{lib['id']}/channels/m{int(m):02d}_f{int(f):02d}.json").read_text())
        ent = lib["poses"][m][f]["b"]
        R0, P0 = {}, {}
        for b in order:
            e = ent.get(b)
            if e: R0[b] = C.T @ q2R(e[:4]) @ C; P0[b] = H[b] + C.T @ np.array(e[4:])
            else: R0[b], P0[b] = np.eye(3), H[b].copy()
        scr = lambda p: V @ p
        spx = lambda c: np.array([ch["x"] + c[0] + 0.5, 0.0, -(ch["y"] + c[1] + 0.5)]) * PX
        R1, P1 = dict(R0), dict(P0)
        done = set()
        for grp, side_t in ((0, "legs"), (1, "arms")):
            b1, b2, b3 = LEGS[grp]
            targets = spec.get(side_t, [])
            end = "ankle" if grp == 0 else "hand"
            cost = lambda t, s: np.linalg.norm((scr(P0[f"{b3}_{s}"]) - spx(t[end]))[[0, 2]])
            if len(targets) == 2:
                a = cost(targets[0], "l") + cost(targets[1], "r")
                b = cost(targets[0], "r") + cost(targets[1], "l")
                assign = ["l", "r"] if a <= b else ["r", "l"]
            else:
                assign = [min("lr", key=lambda s: cost(t, s)) for t in targets]
            for t, s in zip(targets, assign):
                n1, n2, n3 = f"{b1}_{s}", f"{b2}_{s}", f"{b3}_{s}"
                # hip starts where the parent bone carries it (not where the old fit left it), so the thigh
                # stays joined to the pelvis; only the explicit `slide` may move it away
                pn = par[n1]
                S0 = scr(P0[pn] + R0[pn] @ (H[n1] - H[pn])) if grp == 0 and pn else scr(P0[n1])
                L1, L2 = np.linalg.norm(H[n2] - H[n1]), np.linalg.norm(H[n3] - H[n2])
                S = S0.copy()
                if "hip" in t:
                    mv = spx(t["hip"]) - S0; mv[1] = 0
                    lim = t.get("slide", SLIDE) * PX
                    S = S0 + mv * min(1.0, lim / max(np.linalg.norm(mv), 1e-9))
                A = spx(t[end]); A[1] = S[1]
                d = A - S; D = np.linalg.norm(d); u = d / D
                D = np.clip(D, abs(L1 - L2) + 1e-3, L1 + L2 - 1e-3)
                a_ = (L1 ** 2 - L2 ** 2 + D ** 2) / (2 * D)
                h = np.sqrt(max(L1 ** 2 - a_ ** 2, 0))
                n = np.array([-u[2], 0, u[0]])
                if n @ (spx(t["knee" if grp == 0 else "elbow"]) - S) < 0: n = -n
                K = S + u * a_ + n * h
                Aa = S + u * D
                R1[n1] = arc(H[n2] - H[n1], V.T @ (K - S)); P1[n1] = V.T @ S
                R1[n2] = arc(H[n3] - H[n2], V.T @ (Aa - K))
                P1[n2] = P1[n1] + R1[n1] @ (H[n2] - H[n1])
                # keep the foot/hand parallel to the shin/forearm (undo the old pose's roll)
                R1[n3] = R1[n2]; P1[n3] = P1[n2] + R1[n2] @ (H[n3] - H[n2])
                done |= {n1, n2, n3}
        changed = set(done)
        for b in order:
            p = par[b]
            if b in done or p not in changed: continue
            Dp = R1[p] @ R0[p].T
            R1[b] = Dp @ R0[b]; P1[b] = P1[p] + Dp @ (P0[b] - P0[p]); changed.add(b)
        new = {}
        for b in order:
            R, p = R1[b], P1[b]
            dd = p - H[b]
            if np.allclose(R, np.eye(3), atol=1e-4) and np.abs(dd).max() < 1e-6: continue
            new[b] = [round(float(v), 4) for v in (*fp.quat(C @ R @ C.T), *(C @ dd))]
        lib["poses"][m][f]["b"] = new
        lib["poses"][m][f]["pose_override"] = True
        print(key, "overridden", sorted(done))
    Path(out).write_text(json.dumps(lib, separators=(",", ":")))


if __name__ == "__main__":
    a = sys.argv
    out = a[a.index("--out") + 1] if "--out" in a else str(ROOT / "data/hars/electra/poses.json")
    only = a[a.index("--only") + 1].split(",") if "--only" in a else None
    main(out, only)
