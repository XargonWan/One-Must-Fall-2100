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

## Refine pass (feat/refine-c): visual hull from the MECHLAB turntable

New shared tool `tools/blender/sculpt_hull.py`: the 20 MECHLAB silhouettes are carved into a voxel hull
(ortho camera looking down 15 deg, axis column 156, found by maximising hull/silhouette consistency;
in-carve reprojection IoU 0.83), committed as derived data `hars/gargoyle_hull.npz` with paint channels voted
from the views where each voxel is frontmost. `gargoyle_sculpt.py` then: T-poses the rig like
turntable_render, fits the hull (torso crotch->shoulder sets the scale, 1.34 fight px per MECHLAB px),
classifies the wings (lateral voxels above the arm line + everything behind the back) and thins them to a
2 px sheet (a hull of a curved membrane seen only from around Z is a fat wedge), recentres leg/arm slices on
the skeleton's T-pose limb lines, assigns the rest by nearest bone segment, moves every voxel back to the rest
(idle) pose, carves torso/head/arms with the idle sprite silhouette (+2 px), adds knee/ankle/elbow balls,
and meshes each bone separately (points -> volume -> mesh, smooth, decimate, paint majority clean-up).
Joint changes: arm joints get depth (MECHLAB arms are ~1.95x the foreshortened fight-sprite arms; 2D
positions unchanged, so data/hars/gargoyle/poses.json is unchanged by the refit); `turntable_aim` for the
wing bones. turntable_render/tt.sh take an optional elevation (`TT_ELEV=15`); turntable_compare an optional
`--best-shift N`.

| Metric | before (sculpt-a) | after |
|---|---|---|
| Turntable mean IoU (tt.sh, elevation 0 before / 15 after) | 0.368 | 0.647 (0.704 with best shift +-6 px) |
| Idle m11 f0 (Blender render vs sprite) | 0.635 | 0.688 |
| Punch m42 f2 / kick m41 f2 | 0.514 / 0.493 | 0.546 / 0.472 |

GLB 0.95 MB. Review (vision, contact sheets + progress sheets): turntable silhouettes now match at every
angle (wing V, T-pose arms with pincers, digitigrade legs, crest); front/back frames 0.69-0.74.
Still differs: surface is lumpy (voxel hull, no ribs/scallops on the wings, no crisp bone detail), paint
regions are patchy (membranes red, bones blue/beige, but not the clean rib pattern of the sprite), the
fight idle is a 3/4 view so the body/wing mass reads as one blob there (IoU 0.68, far from 0.92), and the
oblique turntable frames (7-9, 15-19) sit at ~0.6. Not identical; recognisable as Gargoyle on the turntable,
weaker in the fight view.

Tooling follow-ups: per-bone collapse decimation could wipe small bone meshes (seen on Chronos); `hull_build`
now takes `min_faces`, `mesh_vox`/`adapt` (coarser volume meshing instead of decimation) and the json
`torso_yaw` (rest-pose body turn toward the fight camera, undone in the T-pose by turntable_render); Gargoyle
keeps decimate 0.02 (thin wing sheets need the fine volume).
