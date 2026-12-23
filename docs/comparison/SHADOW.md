# Shadow comparison log

Reference: FIGHTR1.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh shadow`. Overlays (build/shadow/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | shadow v1 (template + 4 claws, 7 components) | m11 f0 (idle) | 0.892 / 0.924 | Wide ninja stance; hood helmet, forward claw hand, long back leg. Primary (red) on legs/forearm stripes matches sprite; secondary belt band not resolved by face sampling. |
| 2026-12-22 | shadow v1 (template + 4 claws, 7 components) | m43 f2 (punch) | 0.785 / 0.797 | Auto-fitted; arm reach OK, torso turn not reproducible in screen-plane pose. |
| 2026-12-22 | shadow v1 (template + 4 claws, 7 components) | m42 f2 (kick) | 0.633 / 0.639 | Auto-fitted kick; leg chain approximate, needs hand keying for animation. |

## v2 smooth-armour pass (feat/har-models-v2)

Generator change (all HARs): 16-segment superellipse cross-sections instead of octagons, Catmull-Rom
densified sections (no overshoot of measured widths), domed caps, smooth shading with creases >58 deg,
paint mask cleaned (neighbour-majority filter + island removal), metallic 0.75 / roughness 0.33.
Bones unchanged, so data/hars/*/poses*.json stay valid.

IoU (Blender ortho render vs sprite): idle 0.890, kick 0.631, punch 0.784
(pre-pass Jaguar: 0.898 / 0.612 / 0.741 — silhouette essentially unchanged; the gain is surface quality).

Review: Generic pass only; side-by-side generated (build/<har>_sbs.png, local only) but no HAR-specific sculpting yet. Not claimed instantly recognisable.

## Sculpt pass 1 (feat/sculpt-a, MECHLAB turntable reference)

Reference: MECHLAB.BK anim 16 turntable (`tools/extraction/extract_turntable.py 1 shadow`), compared with
`tools/blender/tt.sh shadow`.

Changes (`hars/shadow.json` + `hars/shadow_sculpt.py`): small rounded ball head (12-14 px), very wide flat
shoulder yoke (chest 44-46 px at the shoulders, 30 px at its base), tapering 20-28 px waist, thin legs at
+-4.5 px, shoulders at +-18; '<' pairs of swept blades at both elbows (3D, sculpt hook); arms set to
true segment lengths (20/17/7 near, 17/15/6 far). Pose library refitted: 359 poses, mean IoU 0.738.

IoU: turntable mean 0.496 -> 0.535 (front 0.67, back 0.63, side 0.61). Fight frames: idle 0.890 -> 0.792,
punch 0.784 -> 0.760, kick 0.631 -> 0.634.

Review (vision): ball head + wide yoke + thin limbs now read as Shadow in the turntable; elbow blades
show in game. Still off: arm span ~80%, the elbow blades are edge-on in the front view, studs/rivets
on the chest are missing, and the spiked feet are not modelled. In-game: ~/.hermes/cache/scratch/sculpt_shadow.png.

## Refine pass (feat/refine-a)

Turntable numbers use the calibrated MECHLAB camera of `tt.sh` (18 deg down, perspective 3.5x height;
see JAGUAR.md). Main-branch Shadow under the same camera: 0.653.

Changes (`hars/shadow.json` + `hars/shadow_sculpt.py`, now with `sculpt_kit.install_3d_lofts`):
- arms reach the MECHLAB span through elbow/wrist/claw depth (2D unchanged where it fit);
- 2D idle refit of both arms: far forearm and claws raised and shortened onto the sprite's '<' arm,
  near forearm thinner and on the sprite's forearm line, near claws above/below the hand;
- hips pulled together in X (10.5 -> 5 px) and depth (+-3.5) so the side views show one leg column;
  near knee moved onto the sprite knee.
Pose library refit: 359 poses, mean IoU 0.738 (unchanged); pose_coverage 52/52, 0.744 / 0.728.

IoU (before -> after): turntable 0.653 -> 0.676; idle 2D fit 0.817 -> 0.847; Blender render vs sprite
idle 0.792 -> 0.802, punch 0.760 -> 0.744, kick 0.634 -> 0.670.

Still differs: the chest/shoulder depth comes from the 3/4 fight sprite, so the side and 3/4 views are
~30% too deep and the model is wider than the original at every angle (f13/f14 0.53-0.56); the MECHLAB
shoulder yoke is flatter and wider than the rounded pads; the head reads larger; paint stripes on the
shins/thighs are bands rather than the sprite's diagonal stripes. Not identical.
In-game: ~/.hermes/cache/scratch/refine_shadow.png (refine_shadow_200.png).
