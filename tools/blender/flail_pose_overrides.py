"""Hand-authored 2-bone IK for Flail's worst fight frames (arm rods + fists), written into data/hars/flail/poses.json.

    uv run -q --no-project --with numpy python tools/blender/flail_pose_overrides.py [--out poses.json] [--only 42:0,42:1]

Thin wrapper: the solver lives in thorn_kick_overrides.main (HAR name/paths are parameters). Targets (sprite px read
by eye from reference/local/hars/7/channels) are in tools/blender/flail_kick_targets.json. Frames get "pose_override": true.
Run after the pose fit (re-fitting resets poses.json).
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from thorn_kick_overrides import main, ROOT  # noqa: E402

if __name__ == "__main__":
    a = sys.argv
    out = a[a.index("--out") + 1] if "--out" in a else str(ROOT / "data/hars/flail/poses.json")
    only = a[a.index("--only") + 1].split(",") if "--only" in a else None
    main(out, har="flail", flag="pose_override", only=only)
