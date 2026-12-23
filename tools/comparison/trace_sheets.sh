#!/usr/bin/env bash
# Per-move overlay sheets of the current pose library (trace loop): render every frame of the given moves in the
# yawed game camera at sprite scale, then sprite | model | blend | diff sheets (red sprite only, green model only,
# yellow both) with per-frame IoU.
#   tools/comparison/trace_sheets.sh <har> <har_id> <out_prefix> <move> [move...]
# -> <out_prefix><move>.png, IoU lines on stdout. Contains original sprites: keep outside the repo.
set -euo pipefail
har=$1; hid=$2; pre=$3; shift 3
lib=${LIB:-data/hars/$har/poses.json}
dir=${DIR:-build/$har/anim2}
mkdir -p "$dir"
picks=$(python3 - "$lib" "$@" <<'E'
import json, sys
lib = json.load(open(sys.argv[1]))["poses"]
print(",".join(f"{m}:{f}" for m in sys.argv[2:] for f in sorted(lib.get(m, {}), key=int)))
E
)
blender -b "build/$har/$har.blend" -P tools/blender/render_pose3d_batch.py -- "$lib" "$dir" "$picks" >/dev/null 2>&1
for m in "$@"; do
  uv run -q --no-project --with numpy --with pillow python tools/comparison/anim_sheet.py "$har" "$hid" "$m" "$dir" "$pre$m.png"
done
