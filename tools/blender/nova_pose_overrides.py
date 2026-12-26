"""Hand-authored 2-bone IK for Nova's limb-role-swap frames (m42 f0-2 leg kick), written into data/hars/nova/poses.json.

    uv run -q --no-project --with numpy python tools/blender/nova_pose_overrides.py [--out poses.json] [--only 42:0,42:1]

Thin wrapper: the solver lives in thorn_kick_overrides.main (HAR name/paths are parameters). Targets (sprite px read
by eye from reference/local/hars/10/channels) are in tools/blender/nova_kick_targets.json. Frames get "pose_override": true.
Run after the pose fit (re-fitting resets poses.json).
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from thorn_kick_overrides import main, ROOT  # noqa: E402

if __name__ == "__main__":
    a = sys.argv
    out = a[a.index("--out") + 1] if "--out" in a else str(ROOT / "data/hars/nova/poses.json")
    only = a[a.index("--only") + 1].split(",") if "--only" in a else None
    main(out, har="nova", flag="pose_override", only=only)
