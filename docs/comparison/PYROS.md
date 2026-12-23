# Pyros comparison log

Reference: FIGHTR3.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh pyros`. Overlays (build/pyros/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | pyros v1 (four arms: base arms + equipment_lowerarm_l/r on x_pyros_lowerarm_* bones; jet skirt split into leg_l/leg_r halves) | m11 f0 (idle) | 0.929 / 0.946 | Hovering jet robot: broad shoulders, cannon forearms, lower arm pair, flared skirt. Skirt halves keep the common leg bones so leg swaps still work; flame skirt red at hem not fully reproduced; head horns simplified to a flat-top helmet. |
| 2026-12-22 | pyros v1 (four arms: base arms + equipment_lowerarm_l/r on x_pyros_lowerarm_* bones; jet skirt split into leg_l/leg_r halves) | m42 f2 (punch) | 0.747 / 0.751 | Auto-fitted; forearm cannon reach OK (flame projectile not modelled, it is an effect). |
| 2026-12-22 | pyros v1 (four arms: base arms + equipment_lowerarm_l/r on x_pyros_lowerarm_* bones; jet skirt split into leg_l/leg_r halves) | m41 f2 (kick) | 0.686 / 0.688 | Auto-fitted; skirt flare approximate. |

## v2 smooth-armour pass (feat/har-models-v2)

Generator change (all HARs): 16-segment superellipse cross-sections instead of octagons, Catmull-Rom
densified sections (no overshoot of measured widths), domed caps, smooth shading with creases >58 deg,
paint mask cleaned (neighbour-majority filter + island removal), metallic 0.75 / roughness 0.33.
Bones unchanged, so data/hars/*/poses*.json stay valid.

IoU (Blender ortho render vs sprite): idle 0.920, kick 0.687, punch 0.748
(pre-pass Jaguar: 0.898 / 0.612 / 0.741 — silhouette essentially unchanged; the gain is surface quality).

Review: Generic pass only; side-by-side generated (build/<har>_sbs.png, local only) but no HAR-specific sculpting yet. Not claimed instantly recognisable.

## Sculpt pass 1 (feat/sculpt-a, MECHLAB turntable reference)

Reference: MECHLAB.BK anim 18 (`tools/extraction/extract_turntable.py 3 pyros`), `tools/blender/tt.sh pyros`
(json `turntable_aim`: lower arms straight out at the waist, legs a closed column, as in the MECHLAB pose).

Changes (`hars/pyros.json` only, no sculpt hook): lateral widths from a front-view width table
(18 px eared head, 46 px shoulder bar, chest tapering 36 -> 20 px, legs at +-5 merging into a 23-34 px
column that flares at the feet), thin 4 px upper arms with 9 px thruster forearm/fist blocks, near arm
to true length (22/17/8). Pose library refitted: 257 poses, mean IoU 0.743.

IoU: turntable mean 0.427 -> 0.491 (front 0.60, side 0.67, back 0.62). Fight frames: idle 0.920 -> 0.842,
punch 0.748 -> 0.765, kick 0.687 -> 0.680.

Review (vision): shoulder bar, thin arms with fist blocks and lower arms read in front/back views.
Still off: the legs stay two rounded limbs with bulbous feet instead of the original's single flame-like
flared column, the head is a round dome (original has two small ear fins), and lengthening the lower
arms to the turntable length cost too much idle IoU (0.92 -> 0.80) so they stay short.
In-game: ~/.hermes/cache/scratch/sculpt_pyros.png.

## Refine pass B (feat/refine-b): single jet column, flame hands, MECHLAB camera

Geometry now comes from `hars/pyros_sculpt.py` (all generic lofts skipped): stacked rings with X width from
the fight idle and lateral width from the MECHLAB front view; ONE flared robe/jet column (14 fold flutes
towards the hem) bound rigidly to the pelvis and split at the mid plane into the leg_r / leg_l components
(leg bones keep no geometry; json `jet_r/jet_l` parts on the pelvis bone keep the pose fitter consistent);
two ear points on the head; blue shoulder caps; cream upper-arm rods ending in red flame bundles (7 streamers
flaring past the hand end); lower cream rods with red end caps. Arms/lower arms reach their MECHLAB length
through joint depth (wrist/hand_end/la_el/la_hd pushed outwards: X/Z projection, i.e. the fight view, is
unchanged), elbow_r/wrist_r/hand_end_r moved up to the sprite's far flame hand (rows 31-40). Paint: front/back
faces sample the MECHLAB channel maps (f00/f10), flanks the fight idle channel map; lighter paint clean-up
(1 iteration, islands < 3) keeps the flame tongues. Pose library refitted: 257 poses, mean IoU 0.718.

Turntable camera: `turntable_render.py` takes optional `elev dist` (tt.sh: `TT_CAM="15 6"`): the MECHLAB frames
are a perspective render from ~15 deg above, so the ortho level camera mis-scored every oblique view (Pyros model
unchanged: 0.513 ortho -> 0.685 with 15 deg / 6 heights). Numbers below use `TT_CAM="15 6"`.

| Metric | Before (sculpt-a) | After |
|---|---|---|
| Turntable mean IoU (ortho, level) | 0.491 | 0.51 |
| Turntable mean IoU (MECHLAB camera 15 deg / 6) | 0.609 | 0.707 |
| Fight idle (Blender render vs sprite, silhouette_compare) | 0.842 | 0.895 |
| Fight punch / kick (refitted pose) | 0.765 / 0.680 | 0.765 / 0.678 |

Review (vision, side-by-side MECHLAB colour frames + idle): reads as Pyros now: single robe column, flame hands,
lower rod pair with red caps, eared head, blue body with red hem flames. Still different: (1) side views are too
wide (fight idle is a 3/4 drawing, so X widths come from it and the MECHLAB side view is ~25% narrower);
(2) the robe is a smooth fluted bell, the original is ragged vertical streamers with red flames rising higher;
(3) the flame hands are shorter/fewer streamers than the original's long fingers; (4) shoulders form a flatter
yoke than the original's rounded block. Turntable >= 0.85 not reached; thin arms make IoU very sensitive.
In-game: ~/.hermes/cache/scratch/refine_pyros.png (+ refine_pyros_b.png standing).
