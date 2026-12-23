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
