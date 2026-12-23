# Shredder comparison log

Reference: FIGHTR6.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh shredder`. Overlays (build/shredder/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | shredder v1 (template, head crests, claw hands) | m11 f0 (idle) | 0.895 / 0.932 | Slim boxer stance, crested head, red-striped torso and limbs, cream claw hands/feet. Red stripe pattern simplified to patches; claw fingers modelled as solid hand plates. |
| 2026-12-22 | shredder v1 (template, head crests, claw hands) | m42 f2 (punch) | 0.803 / 0.825 | Auto-fitted; extended claw matches. |
| 2026-12-22 | shredder v1 (template, head crests, claw hands) | m41 f2 (kick) | 0.675 / 0.679 | Auto-fitted. |

## v2 smooth-armour pass (feat/har-models-v2)

Generator change (all HARs): 16-segment superellipse cross-sections instead of octagons, Catmull-Rom
densified sections (no overshoot of measured widths), domed caps, smooth shading with creases >58 deg,
paint mask cleaned (neighbour-majority filter + island removal), metallic 0.75 / roughness 0.33.
Bones unchanged, so data/hars/*/poses*.json stay valid.

IoU (Blender ortho render vs sprite): idle 0.881, kick 0.671, punch 0.801
(pre-pass Jaguar: 0.898 / 0.612 / 0.741 — silhouette essentially unchanged; the gain is surface quality).

Review: Generic pass only; side-by-side generated (build/<har>_sbs.png, local only) but no HAR-specific sculpting yet. Not claimed instantly recognisable.

## Sculpt pass 1 (feat/sculpt-a, MECHLAB turntable reference)

Reference: MECHLAB.BK anim 21 (`tools/extraction/extract_turntable.py 6 shredder`), `tools/blender/tt.sh shredder`.

Changes (`hars/shredder.json` + `hars/shredder_sculpt.py`): lateral widths from a front-view width table
(17 px crested head, 40 px shoulder bar, 22-26 px chest, 15-16 px pelvis, narrow legs at +-3.5 kept close
together), slimmer 7 px arms at +-20, arms ~1.7x the foreshortened idle length (14/13/6), V horn plates
rising out of the shoulders (sculpt hook). Pose library refitted: 302 poses, mean IoU 0.760.

IoU: turntable mean 0.472 -> 0.554. Fight frames: idle 0.881 -> 0.830, punch 0.801 -> 0.789,
kick 0.671 -> 0.678.

Review (vision): proportions (narrow legs, wide shoulders, long arms) now match the turntable; the big V
chest plate of the original is only suggested by the horn plates, the head crest is small and the
claw hands are generic. In-game: ~/.hermes/cache/scratch/sculpt_shredder.png.
