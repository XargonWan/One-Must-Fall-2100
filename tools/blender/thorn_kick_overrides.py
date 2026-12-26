"""Hand-authored 2-bone IK for Thorn's kick frames (m41 f2,f3; m42 f0,f2), written into data/hars/thorn/poses.json.

    uv run -q --no-project --with numpy python tools/blender/thorn_kick_overrides.py [--out poses.json]

Targets (sprite px read by eye) live in tools/blender/thorn_kick_targets.json. Each leg/arm is solved in the screen
plane (ankle/hand depth = hip/shoulder depth) with the model's real bone lengths, reach clamped; the projection
frame (screen x = ch.x+col, z = -(ch.y+row), yaw view matrix) is fit_pose_library_3d.Model. All other bones kept;
children of an edited bone follow rigidly.
"""
import json, sys
from pathlib import Path
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fit_pose_library_3d as fp  # noqa: E402

ROOT, PX, C = fp.ROOT, fp.hm.PX, fp.C
LEGS = (("thigh", "shin", "foot"), ("upperarm", "forearm", "hand"))
SLIDE = 12  # max px the hip may slide toward the sprite hip


def q2R(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def arc(a, b):
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), float(a @ b)
    if c < -0.999999:
        ax = np.cross(a, [0, 0, 1.0]); ax /= np.linalg.norm(ax)
        return fp.rot(ax, np.pi)
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + K + K @ K / (1 + c)


def main(out, har="thorn", targets=None, flag="kick_override", only=None):
    """HAR name and paths are parameters (nova_pose_overrides.py is a thin wrapper)."""
    proxy = json.loads((ROOT / f"build/{har}/proxy.json").read_text())
    lib = json.loads((ROOT / f"data/hars/{har}/poses.json").read_text())
    tg = json.loads(Path(targets or ROOT / f"tools/blender/{har}_kick_targets.json").read_text())
    M = fp.Model(proxy, lib["yaw_deg"])
    V = M.V
    H = {b: np.array(proxy["head"][b], float) for b in proxy["bones"]}  # metres, model frame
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
        def scr(p): return V @ p  # model metres -> screen (x, depth, z up)
        def spx(c): return np.array([ch["x"] + c[0] + 0.5, 0.0, -(ch["y"] + c[1] + 0.5)]) * PX
        R1, P1 = dict(R0), dict(P0)
        done = set()
        for grp, side_t in ((0, "legs"), (1, "arms")):
            b1, b2, b3 = LEGS[grp]
            targets = spec.get(side_t, [])
            sides = ["l", "r"]
            # assign sides by proximity of the current end bone to the target end
            end = "ankle" if grp == 0 else "hand"
            cost = lambda t, s: np.linalg.norm((scr(P0[f"{b3}_{s}"]) - spx(t[end]))[[0, 2]])
            if len(targets) == 2 and "side" not in targets[0]:
                a = cost(targets[0], "l") + cost(targets[1], "r")
                b = cost(targets[0], "r") + cost(targets[1], "l")
                assign = ["l", "r"] if a <= b else ["r", "l"]
            else:
                assign = [t.get("side", sides[i]) for i, t in enumerate(targets)]
            for t, s in zip(targets, assign):
                n1, n2, n3 = f"{b1}_{s}", f"{b2}_{s}", f"{b3}_{s}"
                S0 = scr(P0[n1])
                L1, L2 = np.linalg.norm(H[n2] - H[n1]), np.linalg.norm(H[n3] - H[n2])
                # the sprite's limb is longer than the model's: slide the chain root (hip/shoulder) toward the
                # sprite hip by at most `slide` px, then solve to the sprite end target, reach clamped
                S = S0.copy()
                if "hip" in t:
                    mv = spx(t["hip"]) - S0
                    mv[1] = 0
                    lim = t.get("slide", SLIDE) * PX
                    S = S0 + mv * min(1.0, lim / max(np.linalg.norm(mv), 1e-9))
                A = spx(t[end]); A[1] = S[1]
                d = A - S; D = np.linalg.norm(d)
                u = d / D
                D = np.clip(D, abs(L1 - L2) + 1e-3, L1 + L2 - 1e-3)
                a_ = (L1 ** 2 - L2 ** 2 + D ** 2) / (2 * D)
                h = np.sqrt(max(L1 ** 2 - a_ ** 2, 0))
                n = np.array([-u[2], 0, u[0]])
                hint = spx(t["knee" if grp == 0 else "elbow"]) - S
                if n @ hint < 0: n = -n
                K = S + u * a_ + n * h
                Aa = S + u * D
                if t.get("depth"):
                    # foreshortened limb (wide squat / guard arm seen 3/4): the 2D readings of knee/elbow and ankle/hand are
                    # exact, the bones keep their real length by moving the joint in depth (screen-plane IK would bulge it).
                    sg = float(t["depth"])
                    Ks = spx(t["knee" if grp == 0 else "elbow"]); Ks[1] = S[1]
                    dh = np.hypot(*(Ks - S)[[0, 2]])
                    Ks[1] = S[1] + sg * np.sqrt(max(L1 ** 2 - dh ** 2, 0.0))
                    As = spx(t[end]); dl = np.hypot(*(As - Ks)[[0, 2]])
                    As[1] = Ks[1] - sg * np.sqrt(max(L2 ** 2 - dl ** 2, 0.0))
                    K, Aa = Ks, As
                R1[n1] = arc(H[n2] - H[n1], V.T @ (K - S))
                P1[n1] = V.T @ S
                R1[n2] = arc(H[n3] - H[n2], V.T @ (Aa - K))
                P1[n2] = P1[n1] + R1[n1] @ (H[n2] - H[n1])
                done |= {n1, n2}
                if grp == 0 and t.get("level_foot", False):
                    # plant the foot: undo the old pose's roll/tilt by levelling the foot's forward axis in the screen plane
                    e = np.array([1.0, 0, 0])
                    cur = V @ (R1[n2] @ e)
                    tgt = cur * np.array([1, 1, 0]); tgt /= max(np.linalg.norm(tgt), 1e-9)
                    R1[n3] = V.T @ arc(cur, tgt) @ V @ R1[n2]
                    P1[n3] = P1[n2] + R1[n2] @ (H[n3] - H[n2])
                    done.add(n3)
        changed = set(done)
        for b in order:  # rigid follow of everything below an edited bone
            p = par[b]
            if b in done or p not in changed:
                continue
            Dp = R1[p] @ R0[p].T
            R1[b] = Dp @ R0[b]
            P1[b] = P1[p] + Dp @ (P0[b] - P0[p])
            changed.add(b)
        new = {}
        for b in order:
            R, p = R1[b], P1[b]
            dd = p - H[b]
            if np.allclose(R, np.eye(3), atol=1e-4) and np.abs(dd).max() < 1e-6: continue
            new[b] = [round(float(v), 4) for v in (*fp.quat(C @ R @ C.T), *(C @ dd))]
        lib["poses"][m][f]["b"] = new
        lib["poses"][m][f][flag] = True
        print(key, "overridden", sorted(set(done)))
    Path(out).write_text(json.dumps(lib, separators=(",", ":")))


if __name__ == "__main__":
    out = sys.argv[sys.argv.index("--out") + 1] if "--out" in sys.argv else str(ROOT / "data/hars/thorn/poses.json")
    main(out)
