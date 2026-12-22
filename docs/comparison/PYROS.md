# Pyros comparison log

Reference: FIGHTR3.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh pyros`. Overlays (build/pyros/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | pyros v1 (four arms: base arms + equipment_lowerarm_l/r on x_pyros_lowerarm_* bones; jet skirt split into leg_l/leg_r halves) | m11 f0 (idle) | 0.929 / 0.946 | Hovering jet robot: broad shoulders, cannon forearms, lower arm pair, flared skirt. Skirt halves keep the common leg bones so leg swaps still work; flame skirt red at hem not fully reproduced; head horns simplified to a flat-top helmet. |
| 2026-12-22 | pyros v1 (four arms: base arms + equipment_lowerarm_l/r on x_pyros_lowerarm_* bones; jet skirt split into leg_l/leg_r halves) | m42 f2 (punch) | 0.747 / 0.751 | Auto-fitted; forearm cannon reach OK (flame projectile not modelled, it is an effect). |
| 2026-12-22 | pyros v1 (four arms: base arms + equipment_lowerarm_l/r on x_pyros_lowerarm_* bones; jet skirt split into leg_l/leg_r halves) | m41 f2 (kick) | 0.686 / 0.688 | Auto-fitted; skirt flare approximate. |
