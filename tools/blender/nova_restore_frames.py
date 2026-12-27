"""Restore frames from a reference poses.json (frame-level), e.g. ground-fit frames whose IoU dropped.
    python3 tools/blender/nova_restore_frames.py <reference_poses.json> m:f,m:f
"""
import json
import sys
from pathlib import Path

ref = json.loads(Path(sys.argv[1]).read_text())
pf = Path(__file__).resolve().parents[2] / "data/hars/nova/poses.json"
lib = json.loads(pf.read_text())
for k in sys.argv[2].split(","):
    m, f = k.split(":")
    lib["poses"][m][f] = ref["poses"][m][f]
    print("restored", k)
pf.write_text(json.dumps(lib, separators=(",", ":")))
