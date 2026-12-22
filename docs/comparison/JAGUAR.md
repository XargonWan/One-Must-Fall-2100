# Jaguar comparison log

| Date | Asset | Reference | Silhouette IoU | Notes |
|---|---|---|---|---|
| 2026-12-22 | jaguar_blockout (primitive boxes, 23 meshes, 8 components) | FIGHTR0.AF move 11 frame 0 (idle) | 0.727 | Blockout only: proportions and joint pivots from the idle sprite. Not a faithful model yet. Reproduce: `blender -b -P tools/blender/build_jaguar_blockout.py -- build/jaguar` then `tools/comparison/silhouette_compare.py`. |
