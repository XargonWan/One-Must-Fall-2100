# Electra comparison log

Reference: FIGHTR4.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh electra`. Overlays (build/electra/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | electra v1 (template, crown spikes, cone limbs) | m11 f0 (idle) | 0.836 / 0.863 | Spiky crown head, blue diamond torso, cream cone upper limbs, red forearms/shins, claw feet. Electric arcs (fixed palette, effect) are not modelled and get low weight in paint sampling. Preview colours changed to distinct red/cream/blue for review. |
| 2026-12-22 | electra v1 (template, crown spikes, cone limbs) | m43 f2 (punch) | 0.599 / 0.604 | Auto-fitted (move 43 is a leg move in the AF despite move string P). |
| 2026-12-22 | electra v1 (template, crown spikes, cone limbs) | m41 f2 (kick) | 0.602 / 0.604 | Auto-fitted; arm/leg cones roughly placed. |

## v2 smooth-armour pass (feat/har-models-v2)

Generator change (all HARs): 16-segment superellipse cross-sections instead of octagons, Catmull-Rom
densified sections (no overshoot of measured widths), domed caps, smooth shading with creases >58 deg,
paint mask cleaned (neighbour-majority filter + island removal), metallic 0.75 / roughness 0.33.
Bones unchanged, so data/hars/*/poses*.json stay valid.

IoU (Blender ortho render vs sprite): idle 0.832, kick 0.607, punch 0.600
(pre-pass Jaguar: 0.898 / 0.612 / 0.741 — silhouette essentially unchanged; the gain is surface quality).

Review: Generic pass only; side-by-side generated (build/<har>_sbs.png, local only) but no HAR-specific sculpting yet. Not claimed instantly recognisable.
