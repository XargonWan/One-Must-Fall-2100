"""Hand-authored wing poses for Gargoyle's key frames (m1 hit, m11 idle, m31 flight, m35, m48 victory), written into
data/hars/gargoyle/poses.json.

    uv run -q --no-project --with numpy python tools/blender/gargoyle_pose_overrides.py [--out poses.json] [--only 31:0,31:1]

Thin wrapper: the solver lives in thorn_kick_overrides.main (wing chain option: wing_root -> wing_mid -> wing_tip aimed at
the measured mid/tip positions). Targets (sprite px read off the red membrane mask of reference/local/hars/8/channels, see
the per-frame "wings" lists) are in tools/blender/gargoyle_wing_targets.json; per-frame optional keys: depth (+1/-1),
tip_scale, tip_bend. Frames get "pose_override": true. Run after the pose fit and after gargoyle_wing_migrate.py
(re-fitting resets poses.json).
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from thorn_kick_overrides import main, ROOT  # noqa: E402

if __name__ == "__main__":
    a = sys.argv
    out = a[a.index("--out") + 1] if "--out" in a else str(ROOT / "data/hars/gargoyle/poses.json")
    only = a[a.index("--only") + 1].split(",") if "--only" in a else None
    tg = a[a.index("--targets") + 1] if "--targets" in a else str(ROOT / "tools/blender/gargoyle_wing_targets.json")
    main(out, har="gargoyle", targets=tg, flag="pose_override", only=only,
         wing_chain=("wing_root", "wing_mid", "wing_tip"))
