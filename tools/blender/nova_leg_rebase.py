"""Nova leg rebase: thin wrapper of leg_rebase.py.

    uv run -q --no-project --with numpy python tools/blender/nova_leg_rebase.py OLD_PROXY.json [--out poses.json]
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from leg_rebase import main  # noqa: E402

if __name__ == "__main__":
    out = sys.argv[sys.argv.index("--out") + 1] if "--out" in sys.argv else None
    main("nova", sys.argv[1], out, knee_dir=(1.0, 0.0, 0.0))
