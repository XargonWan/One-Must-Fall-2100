#!/usr/bin/env bash
# Render the Nova fight frames used for the IoU tables into <out_dir> (nice 19) and print per-frame IoU per move.
#   tools/blender/nova_render_set.sh <out_dir>
set -euo pipefail
cd "$(dirname "$0")/../.."
OUT=$1
mkdir -p "$OUT"
PICKS=11:0,11:1,11:2,11:3,11:4,10:0,10:1,10:2,10:3,10:4,41:0,41:1,41:2,42:0,42:1,42:2,48:0,48:1,48:2,48:3
nice -n 19 blender -b art_source/blender/nova.blend -P tools/blender/render_pose3d_batch.py -- data/hars/nova/poses.json "$OUT" "$PICKS" > "$OUT/render.log" 2>&1 || { tail -20 "$OUT/render.log"; exit 1; }
for m in 11 10 41 42 48; do
  env -u PYTHONPATH -u VIRTUAL_ENV nice -n 19 uv run -q --no-project --with numpy --with pillow python tools/comparison/anim_sheet.py nova 10 $m "$OUT" "$OUT/sheet_m$m.png"
done
