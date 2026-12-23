# Chronos comparison log

Reference: FIGHTR9.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh chronos`. Overlays (build/chronos/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | chronos v1 (template, ball fists, ball knees) | m11 f0 (idle) | 0.899 / 0.933 | Classic humanoid boxer: red shoulder/fist/knee/belt accents, cream chest triangle, slim limbs. Knee balls sit inside the thigh plates (red accent comes from paint sampling). |
| 2026-12-22 | chronos v1 (template, ball fists, ball knees) | m42 f2 (punch) | 0.824 / 0.842 | Auto-fitted; good match. |
| 2026-12-22 | chronos v1 (template, ball fists, ball knees) | m41 f2 (kick) | 0.569 / 0.572 | Auto-fitted; extended kick leg approximate. |

## v2 smooth-armour pass (feat/har-models-v2)

Generator change (all HARs): 16-segment superellipse cross-sections instead of octagons, Catmull-Rom
densified sections (no overshoot of measured widths), domed caps, smooth shading with creases >58 deg,
paint mask cleaned (neighbour-majority filter + island removal), metallic 0.75 / roughness 0.33.
Bones unchanged, so data/hars/*/poses*.json stay valid.

IoU (Blender ortho render vs sprite): idle 0.892, kick 0.574, punch 0.822
(pre-pass Jaguar: 0.898 / 0.612 / 0.741 — silhouette essentially unchanged; the gain is surface quality).

Review: Generic pass only; side-by-side generated (build/<har>_sbs.png, local only) but no HAR-specific sculpting yet. Not claimed instantly recognisable.

## Sculpt pass 1 (feat/sculpt-a, MECHLAB turntable reference)

Reference: MECHLAB.BK anim 24 (`tools/extraction/extract_turntable.py 9 chronos`), `tools/blender/tt.sh chronos`.

Changes (`hars/chronos.json` only): lateral widths from a front-view width table (16 px box head, V chest
30 -> 15 px, 20-23 px pelvis block, close 8 px legs at +-4.5), thin 7 px arm tubes at +-12, arms ~1.4x the
foreshortened idle length (16/14/7; the turntable arm bar spans +-58 px). Pose library refitted:
313 poses, mean IoU 0.739.

IoU: turntable mean 0.483 -> 0.531. Fight frames: idle 0.892 -> 0.816, punch 0.822 -> 0.796,
kick 0.574 -> 0.637.

Review (vision): V chest, box pelvis and narrow legs match; arm span still ~75% of the long segmented
arm bar of the original, and the side view leans with the idle stance. No HAR-specific 3D parts yet.
In-game: ~/.hermes/cache/scratch/sculpt_chronos.png.

## Visual-hull experiment (feat/refine-c, not adopted)

`sculpt_hull.py` on the Chronos turntable (axis 155, elevation 15, tol 2): every variant traded the fight
view against the turntable, none beat the current model on both, so the model is unchanged.
| Variant | Turntable IoU | Idle IoU (render) |
|---|---|---|
| current model (sculpt-a, elevation 0) | 0.531 | 0.816 |
| pure hull, no limb fitting | 0.692 | 0.537 |
| + torso_yaw -60, limbs fitted, whole body carved by the idle silhouette | 0.571 | 0.793 (a leg is carved away on the turntable) |
| + torso_yaw -60, legs fitted, torso-only carve | 0.630 | 0.682 |
Findings: the fight sprites see Chronos almost from the front (best `torso_yaw` -60..-90), and the MECHLAB
legs/arms are ~10 % longer than the fight skeleton, so squashing the hull limbs onto the skeleton costs the
turntable and not squashing costs the fight view. Next step would be re-measuring the 2D joints from a
yawed 3D skeleton and refitting the pose library. Experiment hook kept out of the repo.
