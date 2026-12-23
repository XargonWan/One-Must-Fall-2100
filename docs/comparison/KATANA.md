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

## Sculpt pass 1 (feat/sculpt-a, MECHLAB turntable reference)

Reference: MECHLAB.BK anim 20 turntable (`tools/extraction/extract_turntable.py 5 katana`), compared
with `tools/blender/tt.sh katana` (T-pose, 20 views, sign -1).

Changes (`hars/katana.json` + `hars/katana_sculpt.py`): faceted 8-segment armour; lateral widths from the
turntable front view (chest 36 px at its base narrowing to the neck, 10-32 px waist taper, 20-24 px hip
skirt, 12 px thighs, shoulders at +-19, legs at +-6.5); 3D V crescent crown and shoulder spikes; a second
sword blade on the far forearm (new bone `x_katana_blade_l`, MECHLAB shows a blade at each wrist; the
turntable T-pose stands blades upright); arms 1.35x the idle-sprite length. Pose library refitted:
346 poses, mean IoU 0.720.

IoU: turntable mean 0.400 -> 0.435. Fight frames: idle 0.891 -> 0.812, punch 0.693 -> 0.713,
kick 0.663 -> 0.615.

Review (vision): crown, two upright blades, broad pads and hip skirt now read as Katana from front/back.
Still off and honest: arm span ~80% of the original, the hips stay 13 px apart in X (the idle stance is
baked into the rest pose, so side views show the legs split front/back), the side view is too deep at
the chest (fight-sprite widths kept for the in-game side view), and 126-144 deg views stay ~0.3.
This is a recognisable pass, not a finished sculpt. In-game: ~/.hermes/cache/scratch/sculpt_katana.png
(and sculpt_katana_b.png).
