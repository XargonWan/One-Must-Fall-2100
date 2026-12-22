# Chronos comparison log

Reference: FIGHTR9.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh chronos`. Overlays (build/chronos/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | chronos v1 (template, ball fists, ball knees) | m11 f0 (idle) | 0.899 / 0.933 | Classic humanoid boxer: red shoulder/fist/knee/belt accents, cream chest triangle, slim limbs. Knee balls sit inside the thigh plates (red accent comes from paint sampling). |
| 2026-12-22 | chronos v1 (template, ball fists, ball knees) | m42 f2 (punch) | 0.824 / 0.842 | Auto-fitted; good match. |
| 2026-12-22 | chronos v1 (template, ball fists, ball knees) | m41 f2 (kick) | 0.569 / 0.572 | Auto-fitted; extended kick leg approximate. |

## v2 smooth-armour pass (feat/har-models-v2)

Generator change (all HARs): 16-segment superellipse cross-sections instead of octagons, Catmull-Rom
densified sections (no overshoot of measured widths), domed caps, smooth shading with creases >58 deg,
paint mask cleaned (neighbour-majority filter + island removal), metallic 0.75 / roughness 0.33.
Bones unchanged, so data/hars/*/poses*.json stay valid.

IoU (Blender ortho render vs sprite): idle 0.892, kick 0.574, punch 0.822
(pre-pass Jaguar: 0.898 / 0.612 / 0.741 — silhouette essentially unchanged; the gain is surface quality).

Review: Generic pass only; side-by-side generated (build/<har>_sbs.png, local only) but no HAR-specific sculpting yet. Not claimed instantly recognisable.
