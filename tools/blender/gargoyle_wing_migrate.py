"""Add the independent wing bones to data/hars/gargoyle/poses.json: each new bone gets the old x_gargoyle_wing rigid
motion (same rotation, offset corrected for its own head), so every existing pose looks identical.
    uv run -q --no-project --with numpy python tools/blender/gargoyle_wing_migrate.py [--src poses.json] [--out poses.json]
"""
import json, sys
from pathlib import Path
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from thorn_kick_overrides import q2R, ROOT, C  # noqa: E402

NEW = ("wing_root", "wing_mid", "wing_tip")


def migrate(lib, proxy):
    H = {b: np.array(v, float) for b, v in proxy["head"].items()}
    for m in lib["poses"].values():
        for fr in m.values():
            b = fr["b"]
            for s in "lr":
                src = f"x_gargoyle_wing_{s}"
                e = b.get(src)
                if e is None:
                    continue
                R = C.T @ q2R(e[:4]) @ C
                dB = C.T @ np.array(e[4:])
                for n in NEW:
                    nb = f"{n}_{s}"
                    dn = dB + (R - np.eye(3)) @ (H[nb] - H[src])
                    b[nb] = [*e[:4], *[round(float(v), 4) for v in C @ dn]]
    lib["bones"] = proxy["bones"]
    return lib


if __name__ == "__main__":
    a = sys.argv
    src = a[a.index("--src") + 1] if "--src" in a else str(ROOT / "data/hars/gargoyle/poses.json")
    out = a[a.index("--out") + 1] if "--out" in a else src
    lib = json.loads(Path(src).read_text())
    proxy = json.loads((ROOT / "build/gargoyle/proxy.json").read_text())
    Path(out).write_text(json.dumps(migrate(lib, proxy), separators=(",", ":")))
    print("migrated", out)
