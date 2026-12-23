#!/usr/bin/env bash
# Build a HAR into build/<har> (no install) and compare its T-pose turntable with the MECHLAB frames.
#   [TT_CAM="elev dist"] tools/blender/tt.sh <har> [sign=-1|+1]
# Needs reference/local/turntable/<har>/ (python3 tools/extraction/extract_turntable.py <id> <har>).
# Outputs build/<har>/tt/t<NN>.png and build/<har>/tt_sheet.png (contains originals: never commit).
set -euo pipefail
HAR=$1; SIGN=${2:--1}; CAM=${TT_CAM:-}  # TT_CAM="<elev_deg> <dist>" emulates the MECHLAB camera; sign -1 matches the MECHLAB rotation direction (side views IoU 0.70 vs 0.49)
cd "$(dirname "$0")/../.."
blender -b -P tools/blender/build_har.py -- "$HAR" "build/$HAR" --nofit > "build/$HAR.log" 2>&1 || { tail -30 "build/$HAR.log"; exit 1; }
grep HAR_BUILD_OK "build/$HAR.log"
blender -b "build/$HAR/$HAR.blend" -P tools/blender/turntable_render.py -- "build/$HAR/tt" "$SIGN" $CAM > "build/$HAR.tt.log" 2>&1 || { tail -30 "build/$HAR.tt.log"; exit 1; }
PYTHONWARNINGS=ignore uv run -q --no-project --with pillow python tools/comparison/turntable_compare.py "$HAR" "build/$HAR/tt" "build/$HAR/tt_sheet.png"
