# Nova comparison log

Reference: FIGHTR10.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh nova`. Overlays (build/nova/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | nova v1 (template, shoulder fins x_nova_fin_l/r, antennas, wide chest, big forearm cannon, flat boots) | m11 f0 (idle) | 0.907 / 0.932 | Heavy mech: wide winged shoulders (red fins), twin antennas, red chest core, big near forearm/fist, wide boots. Cream knee/hip pads partly reproduced; fin is a flat blade. |
| 2026-12-22 | nova v1 (template, shoulder fins x_nova_fin_l/r, antennas, wide chest, big forearm cannon, flat boots) | m43 f2 (punch) | 0.674 / 0.679 | Auto-fitted (move 43). |
| 2026-12-22 | nova v1 (template, shoulder fins x_nova_fin_l/r, antennas, wide chest, big forearm cannon, flat boots) | m42 f2 (kick) | 0.561 / 0.562 | Auto-fitted (move 42); kick leg approximate. |
