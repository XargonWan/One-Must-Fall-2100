# Flail comparison log

Reference: FIGHTR7.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh flail`. Overlays (build/flail/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | flail v1 blockout (horizontal body, raised strut x_flail_strut_l with ball, chain flails x_flail_chain_l/r as equipment_flail_*, spring column leg_r + spiked wheel leg_l, gearbox) | m11 f0 (idle) | 0.819 / 0.84 | Non-humanoid: horizontal hull, raised struts, two chain weights, single wheel. Wheel spikes and spring stripes not modelled (plain wheel/column); far lower strut arm too thin. Leg slots reused: leg_r = column on thigh_r/shin_r, leg_l = wheel on foot_l, so swaps keep the common sockets. |
| 2026-12-22 | flail v1 blockout (horizontal body, raised strut x_flail_strut_l with ball, chain flails x_flail_chain_l/r as equipment_flail_*, spring column leg_r + spiked wheel leg_l, gearbox) | m42 f2 (punch) | 0.542 / 0.545 | Auto-fitted; chain/flail swing not reproducible with rigid chain (needs x_flail_chain_* sub-bones). |
| 2026-12-22 | flail v1 blockout (horizontal body, raised strut x_flail_strut_l with ball, chain flails x_flail_chain_l/r as equipment_flail_*, spring column leg_r + spiked wheel leg_l, gearbox) | m41 f2 (kick) | 0.513 / 0.518 | Auto-fitted; low IoU, kick is a wheel/strut move. |

## v2 smooth-armour pass (feat/har-models-v2)

Generator change (all HARs): 16-segment superellipse cross-sections instead of octagons, Catmull-Rom
densified sections (no overshoot of measured widths), domed caps, smooth shading with creases >58 deg,
paint mask cleaned (neighbour-majority filter + island removal), metallic 0.75 / roughness 0.33.
Bones unchanged, so data/hars/*/poses*.json stay valid.

IoU (Blender ortho render vs sprite): idle 0.816, kick 0.527, punch 0.546
(pre-pass Jaguar: 0.898 / 0.612 / 0.741 — silhouette essentially unchanged; the gain is surface quality).

Review: Generic pass only; side-by-side generated (build/<har>_sbs.png, local only) but no HAR-specific sculpting yet. Not claimed instantly recognisable.
