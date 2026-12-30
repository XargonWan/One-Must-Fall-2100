"""Hand-authored 2-bone IK for Shadow's idle/walk/kick frames (legs reach the hand-drawn sprite feet), into
data/hars/shadow/poses.json.

    uv run -q --no-project --with numpy python tools/blender/shadow_pose_overrides.py [--out poses.json] [--only 11:0,42:3]

Thin wrapper: the solver lives in thorn_kick_overrides.main. Targets (sprite px read by eye from
reference/local/hars/1/channels) are in tools/blender/shadow_kick_targets.json. Frames get "pose_override": true.
Run after the pose trace (re-tracing resets poses.json).
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from thorn_kick_overrides import main, ROOT  # noqa: E402

if __name__ == "__main__":
    a = sys.argv
    out = a[a.index("--out") + 1] if "--out" in a else str(ROOT / "data/hars/shadow/poses.json")
    only = a[a.index("--only") + 1].split(",") if "--only" in a else None
    main(out, har="shadow", flag="pose_override", only=only)
