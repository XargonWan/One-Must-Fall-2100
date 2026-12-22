# Shadow comparison log

Reference: FIGHTR1.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh shadow`. Overlays (build/shadow/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | shadow v1 (template + 4 claws, 7 components) | m11 f0 (idle) | 0.892 / 0.924 | Wide ninja stance; hood helmet, forward claw hand, long back leg. Primary (red) on legs/forearm stripes matches sprite; secondary belt band not resolved by face sampling. |
| 2026-12-22 | shadow v1 (template + 4 claws, 7 components) | m43 f2 (punch) | 0.785 / 0.797 | Auto-fitted; arm reach OK, torso turn not reproducible in screen-plane pose. |
| 2026-12-22 | shadow v1 (template + 4 claws, 7 components) | m42 f2 (kick) | 0.633 / 0.639 | Auto-fitted kick; leg chain approximate, needs hand keying for animation. |

## v2 smooth-armour pass (feat/har-models-v2)

Generator change (all HARs): 16-segment superellipse cross-sections instead of octagons, Catmull-Rom
densified sections (no overshoot of measured widths), domed caps, smooth shading with creases >58 deg,
paint mask cleaned (neighbour-majority filter + island removal), metallic 0.75 / roughness 0.33.
Bones unchanged, so data/hars/*/poses*.json stay valid.

IoU (Blender ortho render vs sprite): idle 0.890, kick 0.631, punch 0.784
(pre-pass Jaguar: 0.898 / 0.612 / 0.741 — silhouette essentially unchanged; the gain is surface quality).

Review: Generic pass only; side-by-side generated (build/<har>_sbs.png, local only) but no HAR-specific sculpting yet. Not claimed instantly recognisable.
