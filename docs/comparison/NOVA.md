# Nova comparison log

Reference: FIGHTR10.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh nova`. Overlays (build/nova/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | nova v1 (template, shoulder fins x_nova_fin_l/r, antennas, wide chest, big forearm cannon, flat boots) | m11 f0 (idle) | 0.907 / 0.932 | Heavy mech: wide winged shoulders (red fins), twin antennas, red chest core, big near forearm/fist, wide boots. Cream knee/hip pads partly reproduced; fin is a flat blade. |
| 2026-12-22 | nova v1 (template, shoulder fins x_nova_fin_l/r, antennas, wide chest, big forearm cannon, flat boots) | m43 f2 (punch) | 0.674 / 0.679 | Auto-fitted (move 43). |
| 2026-12-22 | nova v1 (template, shoulder fins x_nova_fin_l/r, antennas, wide chest, big forearm cannon, flat boots) | m42 f2 (kick) | 0.561 / 0.562 | Auto-fitted (move 42); kick leg approximate. |

## v2 smooth-armour pass (feat/har-models-v2)

Generator change (all HARs): 16-segment superellipse cross-sections instead of octagons, Catmull-Rom
densified sections (no overshoot of measured widths), domed caps, smooth shading with creases >58 deg,
paint mask cleaned (neighbour-majority filter + island removal), metallic 0.75 / roughness 0.33.
Bones unchanged, so data/hars/*/poses*.json stay valid.

IoU (Blender ortho render vs sprite): idle 0.900, kick 0.565, punch 0.669
(pre-pass Jaguar: 0.898 / 0.612 / 0.741 — silhouette essentially unchanged; the gain is surface quality).

Review: Generic pass only; side-by-side generated (build/<har>_sbs.png, local only) but no HAR-specific sculpting yet. Not claimed instantly recognisable.

## Sculpt pass 1 (feat/sculpt-a, MECHLAB turntable reference)

Reference: MECHLAB.BK anim 25 (`tools/extraction/extract_turntable.py 10 nova`), `tools/blender/tt.sh nova`.

Changes (`hars/nova.json` + `hars/nova_sculpt.py`): two long 3D blade fins rising up and out of the
shoulders (+-12 -> +-45 px, partly swept back for the fight view) replacing the planar fins; lateral
widths from a front-view width table (20 px antenna head, 40 px arm-bar chest, small 21-27 px chest,
flared 40 px hip guard, close legs at +-6.5); arms at +-14, far arm to near-arm length (18/20/9).
Pose library refitted: 315 poses, mean IoU 0.740.

IoU: turntable mean 0.432 -> 0.494. Fight frames: idle 0.900 -> 0.845, punch 0.669 -> 0.692,
kick 0.565 -> 0.546.

Review (vision): fins, wide shoulders and flared hips read as Nova on the turntable and in game. Still off:
the shoulder cannons and the antenna pair are small, the arm bar of the original is thicker, side views lean
with the idle stance. In-game: ~/.hermes/cache/scratch/sculpt_nova.png.
