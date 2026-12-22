#!/usr/bin/env bash
# Build one HAR and compare every reference pose against the original sprite frame.
#   tools/blender/build_and_compare.sh <har>     (needs local original data under reference/)
set -euo pipefail
HAR=$1
cd "$(dirname "$0")/../.."
ID=$(python3 -c "import json;print(json.load(open('tools/blender/hars/$HAR.json'))['id'])")
python3 - <<EOF
import json, sys
sys.path.insert(0, 'tools/blender')
import sprite_ref
s = json.load(open('tools/blender/hars/$HAR.json'))
sprite_ref.main(s['id'], [tuple(s['idle'])] + [tuple(v) for v in s.get('poses', {}).values()], quiet=True)
EOF
blender -b -P tools/blender/build_har.py -- "$HAR" "build/$HAR" > "build/$HAR.log" 2>&1 || { tail -30 "build/$HAR.log"; exit 1; }
grep HAR_BUILD_OK "build/$HAR.log"
rm -f "build/$HAR/compare.txt"
for r in build/$HAR/${HAR}_*_m*_f*.png; do
  b=$(basename "$r" .png); mf=${b#*_*_}; tag=${b#${HAR}_}; tag=${tag%%_m*}
  echo -n "$tag $mf "
  PYTHONWARNINGS=ignore uv run -q --no-project --with pillow python tools/comparison/silhouette_compare.py \
    "reference/local/hars/$ID/channels/$mf.png" "$r" "build/$HAR/compare_${tag}.png" | tee -a "build/$HAR/compare.txt"
  sed -i "$ s/^/$tag $mf /" "build/$HAR/compare.txt"
done
# install generated own-work assets (no original data in them)
mkdir -p "assets/hars/$HAR/models" "art_source/blender" "data/hars/$HAR"
cp "build/$HAR/$HAR.glb" "assets/hars/$HAR/models/$HAR.glb"
cp "build/$HAR/$HAR.blend" "art_source/blender/$HAR.blend"
cp "build/$HAR/components.json" "data/hars/$HAR/components.json"
