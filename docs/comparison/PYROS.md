# Pyros comparison log

Reference: FIGHTR3.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh pyros`. Overlays (build/pyros/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | pyros v1 (four arms: base arms + equipment_lowerarm_l/r on x_pyros_lowerarm_* bones; jet skirt split into leg_l/leg_r halves) | m11 f0 (idle) | 0.929 / 0.946 | Hovering jet robot: broad shoulders, cannon forearms, lower arm pair, flared skirt. Skirt halves keep the common leg bones so leg swaps still work; flame skirt red at hem not fully reproduced; head horns simplified to a flat-top helmet. |
| 2026-12-22 | pyros v1 (four arms: base arms + equipment_lowerarm_l/r on x_pyros_lowerarm_* bones; jet skirt split into leg_l/leg_r halves) | m42 f2 (punch) | 0.747 / 0.751 | Auto-fitted; forearm cannon reach OK (flame projectile not modelled, it is an effect). |
| 2026-12-22 | pyros v1 (four arms: base arms + equipment_lowerarm_l/r on x_pyros_lowerarm_* bones; jet skirt split into leg_l/leg_r halves) | m41 f2 (kick) | 0.686 / 0.688 | Auto-fitted; skirt flare approximate. |

## v2 smooth-armour pass (feat/har-models-v2)

Generator change (all HARs): 16-segment superellipse cross-sections instead of octagons, Catmull-Rom
densified sections (no overshoot of measured widths), domed caps, smooth shading with creases >58 deg,
paint mask cleaned (neighbour-majority filter + island removal), metallic 0.75 / roughness 0.33.
Bones unchanged, so data/hars/*/poses*.json stay valid.

IoU (Blender ortho render vs sprite): idle 0.920, kick 0.687, punch 0.748
(pre-pass Jaguar: 0.898 / 0.612 / 0.741 — silhouette essentially unchanged; the gain is surface quality).

Review: Generic pass only; side-by-side generated (build/<har>_sbs.png, local only) but no HAR-specific sculpting yet. Not claimed instantly recognisable.
