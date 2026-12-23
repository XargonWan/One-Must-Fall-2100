# Thorn comparison log

Reference: FIGHTR2.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh thorn`. Overlays (build/thorn/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | thorn v1 (template + beak, back spike x_thorn_spike, forearm blade x_thorn_blade_r, talons) | m11 f0 (idle) | 0.826 / 0.862 | Hunched raptor stance, beak head, long back spike, near forearm blade and claw, talon feet. Paint now 5x5-majority sampled on subdivided plates (all HARs rebuilt); chest red triangle only partly reproduced. Thin ribs not modelled. |
| 2026-12-22 | thorn v1 (template + beak, back spike x_thorn_spike, forearm blade x_thorn_blade_r, talons) | m42 f2 (punch) | 0.625 / 0.631 | Auto-fitted; reach OK, blade/claw orientation approximate. |
| 2026-12-22 | thorn v1 (template + beak, back spike x_thorn_spike, forearm blade x_thorn_blade_r, talons) | m41 f2 (kick) | 0.524 / 0.528 | Auto-fitted; turned torso and leg tuck not reproducible with screen-plane pose. |

## v2 smooth-armour pass (feat/har-models-v2)

Generator change (all HARs): 16-segment superellipse cross-sections instead of octagons, Catmull-Rom
densified sections (no overshoot of measured widths), domed caps, smooth shading with creases >58 deg,
paint mask cleaned (neighbour-majority filter + island removal), metallic 0.75 / roughness 0.33.
Bones unchanged, so data/hars/*/poses*.json stay valid.

IoU (Blender ortho render vs sprite): idle 0.825, kick 0.519, punch 0.618
(pre-pass Jaguar: 0.898 / 0.612 / 0.741 — silhouette essentially unchanged; the gain is surface quality).

Review: Generic pass only; side-by-side generated (build/<har>_sbs.png, local only) but no HAR-specific sculpting yet. Not claimed instantly recognisable.

## Sculpt pass 1 (feat/sculpt-a, MECHLAB turntable reference)

Reference: MECHLAB.BK anim 17 (`tools/extraction/extract_turntable.py 2 thorn`), `tools/blender/tt.sh thorn`.
Thorn's MECHLAB pose differs from a T-pose: upper arms out, forearms hanging straight down; the json
now carries `turntable_aim` overrides read by `turntable_render.py`.

Changes (`hars/thorn.json` + `hars/thorn_sculpt.py`): two huge 3D spikes sweeping out (+-60 px) and back from
the shoulders (replacing the single planar back spike), wide talon feet (extra splayed toes), lateral widths
from the front view (18 px head, V chest 40 px at the shoulders to an 11 px waist, legs at +-12), far arm set
to the near arm's length. Pose library refitted: 299 poses, mean IoU 0.665.

IoU: turntable mean 0.219 -> 0.361 (front 0.48, back 0.45, side ~0.37). Fight frames: idle 0.825 -> 0.741,
punch 0.618 -> 0.623, kick 0.519 -> 0.530.

Review (vision): front/back now show the spike span, hanging claw arms and talons that make Thorn; the
chest wedge is still too heavy and swallows the head in the front view, side views stay weak (~0.25-0.35),
the rib lines are not modelled, and idle lost 0.08 IoU because the lateral spikes no longer draw the
sprite's up-back spike line. In-game: ~/.hermes/cache/scratch/sculpt_thorn.png.
