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

## Sculpt pass 1 (feat/sculpt-a, MECHLAB turntable reference)

Reference: MECHLAB.BK anim 19 (`tools/extraction/extract_turntable.py 4 electra`), `tools/blender/tt.sh electra`.

Built on the interrupted feat/sculpt-b hook (`hars/electra_sculpt.py`, sculpt_kit lofts: V crown of cream
horns with red forehead triangle and blue jaw band, blue inverted-triangle chest with shoulder spikes,
cream cone upper arms with red diamond spear forearms, cream thighs with red fins, flared red shins and
three-prong claw feet). This pass: chest lateral widths from the front view (30 -> 18 px down to the hips
instead of a point at the waist), legs closer (+-4), arms set to true lengths (far 19/17/8, near 21/14/8).
Pose library refitted: 340 poses, mean IoU 0.702.

IoU: turntable mean 0.423 (generic) -> 0.442. Fight frames: idle 0.832 -> 0.759, punch 0.600 -> 0.598,
kick 0.607 -> 0.607.

Review (vision): crown, spikes, spear arms and claw feet read as Electra in game and on the turntable.
Still off: the original body is one long spiky diamond down to the feet (legs closed, spikes along the
flanks), the model keeps two separate legs and a boxier chest; idle IoU dropped because the near spear
arm is now longer than its foreshortened idle sprite. In-game: ~/.hermes/cache/scratch/sculpt_electra.png.

## Refine pass B (feat/refine-b): closed lower body in the MECHLAB pose, chest paint, MECHLAB camera

Electra's fight sprites have two spread legs, so the legs stay legs; the MECHLAB pose closes them into one
tapering spike column. json `turntable_aim` (thighs straight down/slightly inward, feet pointing down) and the
new `turntable_shift` (thigh_l +7.25 / thigh_r -7.25 px along X, thigh_r -3.5 px down, upper arms -3 px down;
turntable_render.py applies it after aiming) put the legs side by side as in the turntable: the rest pose
spreads the hips 14.5 px along X because the fight sprite is a 3/4 drawing. Lateral widths widened from the
front view (thighs 20 -> 14, shins 17 -> 7, chest 25-40, shoulder spikes reaching +-28 px at y 9.5, V horns
reaching +-12.5 px at the same height). Paint: chest faces take the MECHLAB front channel map by lateral
position (cream V borders around the blue triangle; dense 1 px rings + lighter paint clean-up keep them),
thighs cream with red outer front faces. Arms: X/Z joints unchanged (a depth-only lengthening: wrist +-24,
hand_end +-30) because pushing the forearms into depth shortened the fitted punch (render IoU 0.60 -> 0.55);
pose library therefore unchanged (main's poses.json stays valid).

| Metric (render vs reference) | Before (main) | After |
|---|---|---|
| Turntable mean IoU, ortho level camera | 0.44 | n/a (camera changed) |
| Turntable mean IoU, MECHLAB camera (`TT_CAM="15 6"`) | 0.568 | 0.630 |
| Fight idle | 0.763 | 0.758 |
| Fight punch / kick | 0.600 / 0.611 | 0.598 / 0.608 |

The fight idle is capped by the electric arcs ('#' pixels) drawn into the sprite (not geometry).
Review (vision, progress sheets): legs now close into the lower spike column, horns and shoulder spikes read,
chest shows cream borders at the lower V. Still different: the chest is a rounded blob rather than the flat
inverted triangle (upper chest stays all blue), side views are ~2x too deep (X widths from the 3/4 fight
sprite; side frames 0.49-0.58), arms are shorter than the turntable's (longer ones cost punch reach),
the original's saw-tooth spikes along the body edges are missing, and the shading is smooth metal instead
of flat facets. In-game: ~/.hermes/cache/scratch/refine_electra.png.
