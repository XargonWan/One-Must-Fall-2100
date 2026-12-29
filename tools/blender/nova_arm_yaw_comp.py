"""Keep every Nova pose identical after the arm chain's rest line was yawed about the shoulder joint (nova_parts.py ARM_YAW).

    uv run -q --no-project --with numpy --with scipy python tools/blender/nova_arm_yaw_comp.py OLD_PROXY.json [--out poses.json]
OLD_PROXY.json = build/nova/proxy.json saved before re-exporting it from the rebuilt model.

poses.json (format 2) stores, per bone, an ABSOLUTE world rotation R about the bone's rest head plus the head's world offset
t from its rest position. A posed vertex is P + R (v_rest - H_rest). The arm bones' rest vertices/heads all rotate by Rr about the
shoulder joint (v' - H' = Rr (v - H)), so P' = P (world head kept) and R' = R Rr^T gives the identical posed surface; only the
translation is re-expressed against the new rest head (t' = P - H').
"""
import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fit_pose_library_3d as fp  # noqa: E402
from leg_rebase import fk  # noqa: E402

ROOT, C = fp.ROOT, fp.C
ARM = ("upperarm", "forearm", "hand")


def rz(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1.0]])


def main(old_path, out=None):
    out = out or str(ROOT / "data/hars/nova/poses.json")
    old = json.loads(Path(old_path).read_text())
    new = json.loads((ROOT / "build/nova/proxy.json").read_text())
    lib = json.loads((ROOT / "data/hars/nova/poses.json").read_text())
    Hn = {b: np.array(new["head"][b], float) for b in new["bones"]}
    Rr = {}
    for s in ("l", "r"):
        ho, hn = (np.array(p["head"][f"hand_{s}"]) - np.array(p["head"][f"upperarm_{s}"]) for p in (old, new))
        a = np.arctan2(hn[1], hn[0]) - np.arctan2(ho[1], ho[0])
        Rr[s] = rz(a)
        assert abs(ho[2] - hn[2]) < 1e-6 and np.allclose(Rr[s] @ ho, hn, atol=2e-3), (s, ho, hn)
        print(s, "yaw", round(float(np.degrees(a)), 3))
    n = 0
    for fr in (f for fs in lib["poses"].values() for f in fs.values()):
        ent = fr["b"]
        Ho, R0, P0 = fk(old, ent)
        R1 = dict(R0)
        for s in ("l", "r"):
            for b in ARM:
                R1[f"{b}_{s}"] = R0[f"{b}_{s}"] @ Rr[s].T
        out_b = {}
        for b in new["bones"]:
            if not b.startswith(ARM):  # untouched bones keep their stored values bit for bit
                if b in ent:
                    out_b[b] = ent[b]
                continue
            dd = P0[b] - Hn[b]
            if np.allclose(R1[b], np.eye(3), atol=1e-4) and np.abs(dd).max() < 1e-6:
                continue
            out_b[b] = [round(float(v), 4) for v in (*fp.quat(C @ R1[b] @ C.T), *(C @ dd))]
        fr["b"] = out_b
        n += 1
    Path(out).write_text(json.dumps(lib, separators=(",", ":")))
    print("compensated", n, "frames")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[sys.argv.index("--out") + 1] if "--out" in sys.argv else None)
