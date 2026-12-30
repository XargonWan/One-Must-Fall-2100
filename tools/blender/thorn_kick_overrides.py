"""Hand-authored 2-bone IK for Thorn's kick frames (m41 f2,f3; m42 f0,f2), written into data/hars/thorn/poses.json.

    uv run -q --no-project --with numpy python tools/blender/thorn_kick_overrides.py [--out poses.json]

Targets (sprite px read by eye) live in tools/blender/thorn_kick_targets.json. Each leg/arm is solved in the screen
plane (ankle/hand depth = hip/shoulder depth) with the model's real bone lengths, reach clamped; the projection
frame (screen x = ch.x+col, z = -(ch.y+row), yaw view matrix) is fit_pose_library_3d.Model. All other bones kept;
children of an edited bone follow rigidly.

Optional per target `"stretch": true`: when the hip->ankle (shoulder->hand) distance exceeds the chain length L1+L2
the chain is not clamped; s = dist/(L1+L2) (cap 1.8) is written as the frame's `"scale": {thigh_x: s, shin_x: s}`
(HarView3D.apply_stretch, tools/blender/pose_scale.py) and the IK is solved with the stretched lengths. The stored
bone positions stay unstretched (the pose appliers add the extension), frames without a needed stretch carry no scale.
"""
import json, sys
from pathlib import Path
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fit_pose_library_3d as fp  # noqa: E402

ROOT, PX, C = fp.ROOT, fp.hm.PX, fp.C
LEGS = (("thigh", "shin", "foot"), ("upperarm", "forearm", "hand"))
SLIDE = 12  # max px the hip may slide toward the sprite hip
STRETCH_CAP = 1.8  # max limb stretch factor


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


def _face(R, d0, nrest, V, extra=0.0):
    """Roll R about its own bone axis (rest direction d0) so the rest plane normal `nrest` points along the view axis
    (membrane seen face-on), plus `extra` rad."""
    a = R @ d0; a = a / np.linalg.norm(a)
    n = R @ nrest; n = n - (n @ a) * a
    w = V.T @ np.array([0.0, 1.0, 0.0]); w = w - (w @ a) * a
    if np.linalg.norm(n) < 1e-9 or np.linalg.norm(w) < 1e-9:
        return R
    n, w = n / np.linalg.norm(n), w / np.linalg.norm(w)
    if n @ w < 0:
        w = -w
    ang = float(np.arctan2(a @ np.cross(n, w), n @ w))
    return fp.rot(a, ang + extra) @ R


def solve_wings(spec, chain, H, V, scr, spx, P0, R0, R1, P1):
    """Wing chain option (Gargoyle): bones chain = (root, mid, tip) base names, suffixed _l/_r. Per frame spec["wings"] =
    [{"root","mid","tip"} sprite px]: two entries = left/right on screen (front views), one = both wings share it
    (profile; each wing keeps its own root offset). root aims at the measured mid (elbow) and mid at the measured
    tip (x spec "tip_scale", default 0.88: the membrane reaches past the mid bone's end), both in the screen plane with the
    real bone lengths (depth made up, sign spec "depth", default +1; reach clamped); the tip bone follows mid, bent by
    spec "tip_bend" deg about the view axis. Fills R1/P1 for the chain, returns the bone names set."""
    b1, b2, b3 = chain
    sides = ["l", "r"]
    S = {s: scr(P0[f"{b1}_{s}"]) for s in sides}
    wl = spec["wings"]
    if len(wl) == 2:
        order = sorted(sides, key=lambda s: S[s][0])  # screen-left wing first, like the measured list
        assign = dict(zip(order, wl))
        off = {s: np.zeros(3) for s in sides}
    else:
        c = (S["l"] + S["r"]) / 2
        assign = {s: wl[0] for s in sides}
        off = {s: np.array([(S[s] - c)[0], 0.0, (S[s] - c)[2]]) for s in sides}
    sg = float(spec.get("depth", 1))
    ts = float(spec.get("tip_scale", 0.88))
    done = set()
    for s in sides:
        n1, n2, n3 = f"{b1}_{s}", f"{b2}_{s}", f"{b3}_{s}"
        L1, L2 = np.linalg.norm(H[n2] - H[n1]), np.linalg.norm(H[n3] - H[n2])
        t = assign[s]
        nrest = np.cross(H[n2] - H[n1], H[n3] - H[n2])  # rest plane of the spar chain (membrane faces the camera)
        St = S[s]
        Ks = spx(t["mid"]) + off[s]; Ks[1] = St[1]
        As = spx(t["tip"]) + off[s]; As[1] = St[1]
        As = St + (As - St) * ts
        v = Ks - St; ln = np.linalg.norm(v)
        if ln > 0.98 * L1:
            Ks = St + v * (0.98 * L1 / ln); ln = 0.98 * L1
        Ks[1] = St[1] + sg * np.sqrt(max(L1 ** 2 - ln ** 2, 0.0))
        v = As - Ks; v[1] = 0.0; ln = np.linalg.norm(v)
        if ln > 0.98 * L2:
            As = Ks + v * (0.98 * L2 / ln); ln = 0.98 * L2
        else:
            As = Ks + v
        As[1] = Ks[1] + sg * np.sqrt(max(L2 ** 2 - ln ** 2, 0.0))
        R1[n1] = _face(arc(H[n2] - H[n1], V.T @ (Ks - St)), H[n2] - H[n1], nrest, V, np.radians(float(spec.get("roll", 0.0))))
        P1[n1] = V.T @ St
        R1[n2] = _face(arc(H[n3] - H[n2], V.T @ (As - Ks)), H[n3] - H[n2], nrest, V, np.radians(float(spec.get("roll", 0.0))))
        P1[n2] = P1[n1] + R1[n1] @ (H[n2] - H[n1])
        R1[n3] = R1[n2]
        tb = float(spec.get("tip_bend", 0.0))
        if tb:
            R1[n3] = fp.rot(V.T @ np.array([0.0, 1.0, 0.0]), np.radians(tb)) @ R1[n2]
        P1[n3] = P1[n2] + R1[n2] @ (H[n3] - H[n2])
        done |= {n1, n2, n3}
    return done


def main(out, har="thorn", targets=None, flag="kick_override", only=None, wing_chain=None):
    """HAR name and paths are parameters (nova_pose_overrides.py is a thin wrapper). wing_chain=(root, mid, tip) enables
    the optional wing solver (gargoyle_pose_overrides.py)."""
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
        scale_out = {}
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
                Lu1, Lu2 = L1, L2  # unstretched lengths (stored positions)
                need = D / (L1 + L2)
                if t.get("fit_knee"):  # opt-in: also stretch so the bent knee/elbow reaches its sprite point
                    Kt = spx(t["knee" if grp == 0 else "elbow"]); Kt[1] = S[1]
                    need = max(need, (np.linalg.norm(Kt - S) + np.linalg.norm(A - Kt)) / (L1 + L2))
                if t.get("stretch") and need > 1.0:
                    sc = min(need, STRETCH_CAP)
                    L1, L2 = L1 * sc, L2 * sc
                    scale_out[n1] = scale_out[n2] = round(float(sc), 3)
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
                    # "depth": s (joint at +s, end back at -s) or [s_joint, s_end] (screen depth sign of each bone,
                    # + = away from the camera: [-1, -1] brings both elbow and hand toward the camera)
                    dsg = t["depth"] if isinstance(t["depth"], list) else [t["depth"], -t["depth"]]
                    sg, sg2 = float(dsg[0]), float(dsg[1])
                    Ks = spx(t["knee" if grp == 0 else "elbow"]); Ks[1] = S[1]
                    dh = np.hypot(*(Ks - S)[[0, 2]])
                    Ks[1] = S[1] + sg * np.sqrt(max(L1 ** 2 - dh ** 2, 0.0))
                    As = spx(t[end]); dl = np.hypot(*(As - Ks)[[0, 2]])
                    As[1] = Ks[1] + sg2 * np.sqrt(max(L2 ** 2 - dl ** 2, 0.0))
                    K, Aa = Ks, As
                R1[n1] = arc(H[n2] - H[n1], V.T @ (K - S))
                P1[n1] = V.T @ S
                R1[n2] = arc(H[n3] - H[n2], V.T @ (Aa - K))
                P1[n2] = P1[n1] + R1[n1] @ (H[n2] - H[n1])
                done |= {n1, n2}
                L1, L2 = Lu1, Lu2
                if grp == 0 and t.get("level_foot", False):
                    # plant the foot: undo the old pose's roll/tilt by levelling the foot's forward axis in the screen plane
                    e = np.array([1.0, 0, 0])
                    cur = V @ (R1[n2] @ e)
                    tgt = cur * np.array([1, 1, 0]); tgt /= max(np.linalg.norm(tgt), 1e-9)
                    R1[n3] = V.T @ arc(cur, tgt) @ V @ R1[n2]
                    P1[n3] = P1[n2] + R1[n2] @ (H[n3] - H[n2])
                    done.add(n3)
        if wing_chain and spec.get("wings"):
            done |= solve_wings(spec, wing_chain, H, V, scr, spx, P0, R0, R1, P1)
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
        if scale_out:
            lib["poses"][m][f]["scale"] = scale_out
        else:
            lib["poses"][m][f].pop("scale", None)
        lib["poses"][m][f][flag] = True
        print(key, "overridden", sorted(set(done)), "scale", scale_out or "-")
    Path(out).write_text(json.dumps(lib, separators=(",", ":")))


if __name__ == "__main__":
    out = sys.argv[sys.argv.index("--out") + 1] if "--out" in sys.argv else str(ROOT / "data/hars/thorn/poses.json")
    only = sys.argv[sys.argv.index("--only") + 1].split(",") if "--only" in sys.argv else None
    main(out, only=only)
