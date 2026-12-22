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

## v3 hand-authored faceted armour (feat/har-models-v3)

`tools/blender/hars/katana.py`: 44 named faceted pieces (tools/blender/armour.py), traced on the zoomed idle
sprite (m11 f0) and checked on punch, kick, walk, crouch and jump frames. Fixes the inverted torso
colours: chest centre, abdomen front, hip skirt and visor are primary (red in the default colours),
chest sides/arms/thighs/feet tertiary (blue), horned helmet, pad rims, near forearm, shins and the
blade secondary (cream). Pieces: helmet bowl with front V horns and back horn, red visor, cheek guard,
red chest plate on blue chest, cream chest band, ribbed far thigh (dark rib strips), cream knee caps
and shins, near shoulder pad with red stripe/blue insert, forearm fin, blade with dark tsuba on
`x_katana_blade_r`. Same skeleton/joints, pose library unchanged.

IoU (render vs sprite): idle 0.842, punch 0.679, kick 0.634, walk 0.696, walk2 0.771, crouch 0.698,
jump 0.670 (v2 idle ~0.88). Recognisable from colour layout, horns, pads, shins and blade; honest gaps:
the torso reads boxier than the sprite's tapered waist, the far arm's forearm blade is small, and
walk/punch sprites turn the torso to the camera, which screen-plane poses cannot do.
Review sheet (local only): `build/katana/sheet_v3.png`.
