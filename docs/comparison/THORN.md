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

## Refine pass (feat/refine-a)

Turntable numbers use the calibrated MECHLAB camera of `tt.sh` (18 deg down, perspective 3.5x height;
see JAGUAR.md). Main-branch Thorn under the same camera: 0.384.

Changes (`hars/thorn.json` + `hars/thorn_sculpt.py`, now with `sculpt_kit.install_3d_lofts`):
- far spike on its own new bone `x_thorn_spike_l` (joints `spk_l_a`/`spk_l_b`, parent chest): in the rest
  pose it lies exactly on the sprite's up-back spike line again (restores that idle feature), and the
  turntable T-pose (`turntable_aim`) swings it out sideways with a slight forward rake; the near spike
  (hidden in the sprite) is swept out laterally from the chest top, so the front view shows the
  shoulder-level spike bar below the head (the spikes used to start at head height);
- legs: hips pulled together (X 16 -> 7 px, depth +-3), knee/ankle depth so both legs have the same true
  length (the T-pose had one leg ~7 px shorter), thighs splayed out from the crotch and shins straight in
  the T-pose like the MECHLAB stance, thinner thighs/shins;
- far forearm/claws and near hand/blade refit to the idle sprite; wider helmet.
Pose library refit: 299 poses, mean IoU 0.674; pose_coverage 48/48, 0.649 / 0.626.

IoU (before -> after): turntable 0.384 -> 0.479; idle 2D fit 0.812 -> 0.815; Blender render vs sprite
idle 0.741 -> 0.745, punch 0.623 -> 0.578, kick 0.530 -> 0.507.

Still differs, a lot (far from identical): the idle sprite is a strong 3/4 view, so the chest wedge,
spikes and stance that read as width in the sprite are built as depth; the turntable shows a much more
compact, wider body with bent arms and a frog stance, while the model looks thin and leaning in the
3/4 views (f06/f07 0.38). Punch/kick IoU dropped. Thorn needs a true-3D rebuild with an in-game 3/4
camera yaw to get both views right. In-game: ~/.hermes/cache/scratch/refine_thorn.png.

## Clean authoring pass (feat/three-quarter, tools/blender/hars/thorn_parts.py)

Measured on the MECHLAB front (f00) and side (f05) views like blueprints, then a per-group translation/scale fit
(`parts_fit.py thorn` -> thorn_tune.json; decals follow their carrier via CARRIER). The MECHLAB pose is the rest
pose: upper arms horizontal, forearms hanging straight down. 61 parts, 600 faces, GLB 0.19 MB.
Parts: dome head with cream eyes and red mouth; deep blue shoulder yoke; red chest V between two blue struts;
four cream rib spikes per side (front and back); thin splayed thighs, red knee blocks, thin shins, red bird feet
with three cream claws and a back spur; red upper arms with a blue band, thin blue forearms with a red stripe,
red hands with cream claws; long cream elbow horns curving down to the tip.

Truthful same-scale overlay (Blender MECHLAB render, `parts_overlay.py --render`): 0/54/90/180/270 deg
0.77/0.70/0.73/0.75/0.75. Zoomed (Blender render): head 0.82, chest 0.79, horns 0.84; legs 0.65 before the
bird-foot rework (pure-python overlay after it 0.71).

Animation: `fit_pose_library_3d.py thorn --yaw 45` (299 poses, mean 0.46), then `TRACE_NO_BLOBS=1
trace_pose_3d.py` (Thorn's red paint is chest/arms/knees/feet, not joint balls). Fight overlay sheets
(~/.hermes/cache/scratch/har3q_thorn_m*.png): idle 0.66, walk 0.65, m1 0.64, punch 0.57, kick 0.60.
In game (after `godot --headless --import`): 0 sprite fallbacks in 2 CPU matches; pose strips show the crouched
stance, horns and arms on the sprite lines; models intact for both colour schemes.

Still differs: horns end short of the sprite's sweep in the 54-deg view; rib spikes only approximate the radiating
ring; legs/feet coincide only roughly per frame; punch/kick reach is short (no manual targets yet).
