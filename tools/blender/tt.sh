#!/usr/bin/env bash
# Build a HAR into build/<har> (no install) and compare its T-pose turntable with the MECHLAB frames.
#   tools/blender/tt.sh <har> [sign=-1|+1]
# Needs reference/local/turntable/<har>/ (python3 tools/extraction/extract_turntable.py <id> <har>).
# Outputs build/<har>/tt/t<NN>.png and build/<har>/tt_sheet.png (contains originals: never commit).
set -euo pipefail
HAR=$1; SIGN=${2:--1}  # -1 matches the MECHLAB rotation direction (side views IoU 0.70 vs 0.49)
# MECHLAB camera calibration (jaguar grid search): looks down ~18 deg, perspective at ~3.5x model height;
# TT_ELEV=0 TT_PERSP=0 reproduces the old level orthographic camera.
cd "$(dirname "$0")/../.."
blender -b -P tools/blender/build_har.py -- "$HAR" "build/$HAR" --nofit > "build/$HAR.log" 2>&1 || { tail -30 "build/$HAR.log"; exit 1; }
grep HAR_BUILD_OK "build/$HAR.log"
blender -b "build/$HAR/$HAR.blend" -P tools/blender/turntable_render.py -- "build/$HAR/tt" "$SIGN" "${TT_ELEV:-18}" "${TT_PERSP:-3.5}" > "build/$HAR.tt.log" 2>&1 || { tail -30 "build/$HAR.tt.log"; exit 1; }
PYTHONWARNINGS=ignore uv run -q --no-project --with pillow python tools/comparison/turntable_compare.py "$HAR" "build/$HAR/tt" "build/$HAR/tt_sheet.png"
