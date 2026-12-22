# Katana comparison log

Reference: FIGHTR5.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh katana`. Overlays (build/katana/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | katana v1 (template, horned helmet, forearm blade x_katana_blade_r) | m11 f0 (idle) | 0.896 / 0.923 | Samurai stance; horned helmet with red face, red chest/abdomen bands, big far shoulder pad, cream shin guards, long forearm blade. Blade lower half thin; chest band pattern approximated by face sampling. |
| 2026-12-22 | katana v1 (template, horned helmet, forearm blade x_katana_blade_r) | m42 f2 (punch) | 0.689 / 0.696 | Auto-fitted. |
| 2026-12-22 | katana v1 (template, horned helmet, forearm blade x_katana_blade_r) | m41 f2 (kick) | 0.659 / 0.663 | Auto-fitted. |

## v2 smooth-armour pass (feat/har-models-v2)

Generator change (all HARs): 16-segment superellipse cross-sections instead of octagons, Catmull-Rom
densified sections (no overshoot of measured widths), domed caps, smooth shading with creases >58 deg,
paint mask cleaned (neighbour-majority filter + island removal), metallic 0.75 / roughness 0.33.
Bones unchanged, so data/hars/*/poses*.json stay valid.

IoU (Blender ortho render vs sprite): idle 0.891, kick 0.663, punch 0.693
(pre-pass Jaguar: 0.898 / 0.612 / 0.741 — silhouette essentially unchanged; the gain is surface quality).

Review: Silhouette (horned head, blade forearms, broad shoulders) matches. Still off: the sprite torso is mostly red/tertiary centre with blue sides; the model torso is mostly blue with a red patch (paint sampling owner order), blades thinner than in sprite.
