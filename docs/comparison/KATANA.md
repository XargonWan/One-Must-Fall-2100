# Katana comparison log

Reference: FIGHTR5.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh katana`. Overlays (build/katana/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | katana v1 (template, horned helmet, forearm blade x_katana_blade_r) | m11 f0 (idle) | 0.896 / 0.923 | Samurai stance; horned helmet with red face, red chest/abdomen bands, big far shoulder pad, cream shin guards, long forearm blade. Blade lower half thin; chest band pattern approximated by face sampling. |
| 2026-12-22 | katana v1 (template, horned helmet, forearm blade x_katana_blade_r) | m42 f2 (punch) | 0.689 / 0.696 | Auto-fitted. |
| 2026-12-22 | katana v1 (template, horned helmet, forearm blade x_katana_blade_r) | m41 f2 (kick) | 0.659 / 0.663 | Auto-fitted. |
