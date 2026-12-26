"""Re-express a HAR's leg poses after its thigh/shin/foot bones changed length or the hip moved (Thorn, Nova).

    uv run -q --no-project --with numpy python tools/blender/leg_rebase.py <har> OLD_PROXY.json [--out poses.json]
    limb="arm" does the same for upperarm/forearm/hand (elbow = knee, wrist = ankle, root = shoulder_<side>; --arm on CLI).
    (thorn_leg_rebase.py / nova_leg_rebase.py are one-line wrappers fixing <har>; knee_dir forces the bend side)

For every frame of data/hars/<har>/poses.json and each leg: the old pose gives the world knee and ankle; the new hip
(rigidly following the posed pelvis) is joined to the old ankle by a 2-bone IK with the NEW bone lengths (reach
clamped, knee bends to the side of the old knee), and the foot keeps its old rotation. Non-leg bones are untouched.
Run the HAR's kick overrides afterwards (thorn_kick_overrides.py / nova_pose_overrides.py).
"""
import json, sys
from pathlib import Path
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fit_pose_library_3d as fp  # noqa: E402
from thorn_kick_overrides import q2R, arc  # noqa: E402

ROOT, C = fp.ROOT, fp.C
LEG = ("thigh", "shin", "foot")
ARM = ("upperarm", "forearm", "hand")  # root = shoulder_<side> (arm pivot moves with it)


def fk(proxy, ent):
    H = {b: np.array(proxy["head"][b], float) for b in proxy["bones"]}
    R, P = {}, {}
    for b in proxy["bones"]:
        e = ent.get(b)
        if e:
            R[b] = C.T @ q2R(e[:4]) @ C
            P[b] = H[b] + C.T @ np.array(e[4:])
        else:
            R[b], P[b] = np.eye(3), H[b].copy()
    return H, R, P


def main(har, old_path, out=None, knee_dir=None, limb="leg"):
    out = out or str(ROOT / f"data/hars/{har}/poses.json")
    old = json.loads(Path(old_path).read_text())
    new = json.loads((ROOT / f"build/{har}/proxy.json").read_text())
    lib = json.loads((ROOT / f"data/hars/{har}/poses.json").read_text())
    Hn = {b: np.array(new["head"][b], float) for b in new["bones"]}
    n = 0
    for m, frames in lib["poses"].items():
        for f, fr in frames.items():
            ent = fr["b"]
            Ho, R0, P0 = fk(old, ent)
            R1, P1 = dict(R0), dict(P0)
            changed = set()
            for s in ("l", "r"):
                t, sh, ft = (f"{b}_{s}" for b in (ARM if limb == "arm" else LEG))
                p = f"shoulder_{s}" if limb == "arm" else "pelvis"
                S = P0[p] + R0[p] @ (Hn[t] - Ho[p])
                K0, A0 = P0[sh], P0[ft]
                L1 = np.linalg.norm(Hn[sh] - Hn[t]); L2 = np.linalg.norm(Hn[ft] - Hn[sh])
                d = A0 - S; D = np.linalg.norm(d); u = d / D
                Dc = np.clip(D, abs(L1 - L2) + 1e-4, L1 + L2 - 1e-4)
                a_ = (L1 ** 2 - L2 ** 2 + Dc ** 2) / (2 * Dc)
                h = np.sqrt(max(L1 ** 2 - a_ ** 2, 0))
                hint = (K0 - S) - u * ((K0 - S) @ u)
                if knee_dir is not None:  # knees always bend toward this model direction (Nova: forward)
                    kd = np.asarray(knee_dir, float)
                    hint = kd - u * (kd @ u)
                if np.linalg.norm(hint) < 1e-6:
                    hint = np.array([0, 0, 0.0]) - np.array([u[2], 0, -u[0]])
                nrm = hint / np.linalg.norm(hint)
                K = S + u * a_ + nrm * h
                Aa = S + u * Dc
                R1[t] = arc(Hn[sh] - Hn[t], K - S)
                P1[t] = S
                R1[sh] = arc(Hn[ft] - Hn[sh], Aa - K)
                P1[sh] = K
                # foot keeps its old absolute rotation, hangs from the new ankle
                P1[ft] = Aa
                changed |= {t, sh, ft}
            out_b = {}
            for b in new["bones"]:
                R, p = R1[b], P1[b]
                dd = p - Hn[b]
                if np.allclose(R, np.eye(3), atol=1e-4) and np.abs(dd).max() < 1e-6:
                    continue
                out_b[b] = [round(float(v), 4) for v in (*fp.quat(C @ R @ C.T), *(C @ dd))]
            fr["b"] = out_b
            n += 1
    Path(out).write_text(json.dumps(lib, separators=(",", ":")))
    print("rebased", n, "frames")


if __name__ == "__main__":
    out = sys.argv[sys.argv.index("--out") + 1] if "--out" in sys.argv else None
    main(sys.argv[1], sys.argv[2], out, limb="arm" if "--arm" in sys.argv else "leg")
