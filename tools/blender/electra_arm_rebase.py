"""Electra arm rebase: thin wrapper of leg_rebase.py (limb='arm').

    uv run -q --no-project --with numpy python tools/blender/electra_arm_rebase.py OLD_PROXY.json [--out poses.json]
Run fit_electra_ground.py afterwards.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from leg_rebase import main  # noqa: E402

if __name__ == "__main__":
    out = sys.argv[sys.argv.index("--out") + 1] if "--out" in sys.argv else None
    main("electra", sys.argv[1], out, limb="arm")
