"""Electra leg rebase: thin wrapper of leg_rebase.py.

    uv run -q --no-project --with numpy python tools/blender/electra_leg_rebase.py OLD_PROXY.json [--out poses.json]
Run electra_pose_overrides.py afterwards (hand IK for m41 f2-f3 and m42), then fit_electra_ground.py.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from leg_rebase import main  # noqa: E402

if __name__ == "__main__":
    out = sys.argv[sys.argv.index("--out") + 1] if "--out" in sys.argv else None
    main("electra", sys.argv[1], out)
