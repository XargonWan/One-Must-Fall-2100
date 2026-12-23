# Gargoyle comparison log

Reference: FIGHTR8.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh gargoyle`. Overlays (build/gargoyle/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | gargoyle v1 (template, two wings x_gargoyle_wing_l/r as equipment_wing_* with wing claws, snout head) | m11 f0 (idle) | 0.862 / 0.891 | Crouched winged demon: membrane wings behind (red/blue panels from palette), snout head, reaching claws, digitigrade-ish legs. Wing ribs/scalloped edge not modelled; red panel pattern blocky; ribcage stripes simplified. |
| 2026-12-22 | gargoyle v1 (template, two wings x_gargoyle_wing_l/r as equipment_wing_* with wing claws, snout head) | m42 f2 (punch) | 0.626 / 0.632 | Auto-fitted; wings stay rigid (no flap bones yet). |
| 2026-12-22 | gargoyle v1 (template, two wings x_gargoyle_wing_l/r as equipment_wing_* with wing claws, snout head) | m41 f2 (kick) | 0.555 / 0.558 | Auto-fitted. |

## v2 smooth-armour pass (feat/har-models-v2)

Generator change (all HARs): 16-segment superellipse cross-sections instead of octagons, Catmull-Rom
densified sections (no overshoot of measured widths), domed caps, smooth shading with creases >58 deg,
paint mask cleaned (neighbour-majority filter + island removal), metallic 0.75 / roughness 0.33.
Bones unchanged, so data/hars/*/poses*.json stay valid.

IoU (Blender ortho render vs sprite): idle 0.860, kick 0.556, punch 0.622
(pre-pass Jaguar: 0.898 / 0.612 / 0.741 — silhouette essentially unchanged; the gain is surface quality).

Review: Generic pass only; side-by-side generated (build/<har>_sbs.png, local only) but no HAR-specific sculpting yet. Not claimed instantly recognisable.

## Sculpt pass 1 (feat/sculpt-a, MECHLAB turntable reference)

Reference: MECHLAB.BK anim 23 (`tools/extraction/extract_turntable.py 8 gargoyle`), `tools/blender/tt.sh gargoyle`.

Takes the interrupted feat/sculpt-c sculpt (`hars/gargoyle_sculpt.py`, `post_build` + `sculpt_kit_c.py`):
every generic part replaced by a skeletal winged demon (beaked blue skull with red crest and horn, beige
ribcage, dorsal spines, thin limbs with spiked elbows, pincer claws, digitigrade legs with three talons,
bat wings with blue finger bones, red scalloped membranes and wrist hooks). This pass: the MECHLAB front view
shows the wings fanning out sideways in a V above the shoulders; the wing points keep their fight-view
backward sweep but gain 2.2x lateral span and rise 4 px. No 2D joint changes, pose library unchanged.

IoU: turntable mean 0.363 (generic) / 0.306 (sculpt-c as interrupted) -> 0.368.
Fight frames: idle 0.860 (generic) -> 0.635, punch 0.622 -> 0.514, kick 0.556 -> 0.493
(sculpt-c as interrupted: 0.670 / 0.562 / 0.522).

Review (vision): reads as Gargoyle in game and on the turntable (wings in a V, skull, claws); this is the
first sculpt where the silhouette IoU against the fight sprite drops a lot: the generic blob covered the
sprite's area, the thin bony limbs and open wings do not (overlay: wing membranes too short in the fight
view, torso thinner than the sprite). Needs a follow-up on wing size in the fight view.
In-game: ~/.hermes/cache/scratch/sculpt_gargoyle.png.
