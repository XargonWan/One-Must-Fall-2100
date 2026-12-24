# Jaguar comparison log

| Date | Asset | Reference | Silhouette IoU | Notes |
|---|---|---|---|---|
| 2026-12-22 | jaguar_blockout (primitive boxes, 23 meshes, 8 components) | FIGHTR0.AF move 11 frame 0 (idle) | 0.727 | Blockout only: proportions and joint pivots from the idle sprite. Not a faithful model yet. Reproduce: `blender -b -P tools/blender/build_jaguar_blockout.py -- build/jaguar` then `tools/comparison/silhouette_compare.py`. |
| 2026-12-22 | jaguar (generator v1: `tools/blender/build_har.py` + `hars/jaguar.json`, 29 lofted chamfered plates/hinges, 7 components, base skeleton + `x_jaguar_fin`) | FIGHTR0.AF m11 f0 (idle) | 0.895 (Blender render 8x; 2D fit 0.938) | Rest pose = idle. Helmet with forward visor, rear crest, back fin, big far shoulder pad, near pad, hinge joints at hips/knees/elbows. Paint mask from palette indices: body almost entirely tertiary (0x20-0x2F), primary at belt/knee/foot details, secondary stripe on near pad/chest. Silhouette misses: chest detail notches, thin claw tips. |
| 2026-12-22 | jaguar (same) | FIGHTR0.AF m42 f2 (punch) | 0.741 | Pose fitted automatically (screen-plane bone angles, `har_model.fit_pose`). Near arm extended matches; the sprite turns the torso towards the camera, which a screen-plane rig pose cannot reproduce (far shoulder pad stays visible). |
| 2026-12-22 | jaguar (same) | FIGHTR0.AF m41 f2 (kick) | 0.612 | Far (back) leg front-kick found by the fitter; extended shin is right, foot tip and torso turn differ. Fitter also lifts the far pad to cover the turned torso: animation will need hand keys, the model is fine. Not yet "faithful": needs human review of the overlays (build/jaguar/compare_*.png, local only because they contain original sprites). |
| 2026-12-22 | jaguar (detail pass 1: near-hand claw tips `claw_r1/claw_r2` on `hand_r`, helmet crest tip) | FIGHTR0.AF m11 f0 / m42 f2 / m41 f2 | idle 0.898 (was 0.895; 2D fit 0.940, was 0.938), punch 0.741, kick 0.612 (unchanged) | Closes the claw-tip and crest-tip misses of the idle overlay. Remaining misses: chest notch, the torso turn of punch/kick frames (pose library, see README). |

## v2 smooth-armour pass (feat/har-models-v2)

Generator change (all HARs): 16-segment superellipse cross-sections instead of octagons, Catmull-Rom
densified sections (no overshoot of measured widths), domed caps, smooth shading with creases >58 deg,
paint mask cleaned (neighbour-majority filter + island removal), metallic 0.75 / roughness 0.33.
Bones unchanged, so data/hars/*/poses*.json stay valid.

IoU (Blender ortho render vs sprite): idle 0.887, kick 0.603, punch 0.738
(pre-pass Jaguar: 0.898 / 0.612 / 0.741 — silhouette essentially unchanged; the gain is surface quality).

Review: Vision review of side-by-side (idle/punch/kick): silhouette and proportions match (big near shoulder pad, ear fin, visor head); armour is now smooth rounded plates instead of chamfered boxes. Still off: kick pose puts the raised leg behind the body (pose-fit depth), the sprite reads more flat-paneled/angular than the model, no panel-line detail.

## Sculpt pass 1 (feat/sculpt-a, MECHLAB turntable reference)

Reference: MECHLAB.BK anim 15 (20-frame 360-degree turntable, T-pose) extracted with
`tools/extraction/extract_turntable.py 0 jaguar`; render with `tools/blender/tt.sh jaguar`
(T-pose, 20 views x 18 deg, rotation sign -1 matches MECHLAB) and `tools/comparison/turntable_compare.py`.

Changes (`hars/jaguar.json` + `hars/jaguar_sculpt.py`):
- faceted chamfered-box sections (8 segs, crisp creases) like the flat-shaded 1994 model; the 35-deg
  "yaw toward camera" hack of the interrupted pass was dropped (it distorted every non-side view);
- lateral widths from the turntable front view: inverted-trapezoid helmet (9 px chin -> 20 px brow,
  12 px tall), chest 30 px at the shoulders tapering to an 18 px waist, 17 px abdomen, thin legs
  (hips at +-3.2 px, 5-6 px thighs/shins), hip band instead of a long skirt;
- shoulder fins are now true 3D blades rising up and out of the shoulder tops (generic lofts are planar);
- arms lengthened to ~1.4x the idle-sprite length (turntable shows ~19 px upper arm / 17 px forearm;
  the idle sprite foreshortens them). Pose library refitted: 305 poses, mean IoU 0.728
  (pose_coverage: 52/53 moves, 0.757 / 0.699, previously 0.756 / 0.690).

IoU: turntable mean 0.368 -> 0.521 (front 0.39 -> 0.64, side 0.51 -> 0.70, back 0.36 -> 0.57).
Fight frames (Blender render vs sprite): idle 0.874 -> 0.796, punch 0.720 -> 0.763, kick 0.599 -> 0.643
(longer arms cost idle, where the guard arms point at the camera, and help punch/kick).

Review (vision, contact sheets in build/jaguar/, local only): reads as Jaguar from the front and back
(cat-ear helmet, fins, wide shoulders on a slim body, T-channel blue body with red joint bands).
Still off: arm span ~75% of the original (arms stay shorter so idle frames are not overshot), the
3/4 views (36-72 deg) stay at 0.35-0.45 because the original uses a perspective camera, the chest has
no panel detail, and the head is a little short. In-game: ~/.hermes/cache/scratch/sculpt_jaguar.png.

## Refine pass (feat/refine-a)

Turntable camera calibrated: the MECHLAB frames are not a level orthographic view. Frame widths follow
cos(angle) (uniform 18-degree steps), but the far arm rises and the near arm drops and grows in the 3/4
views, so the original camera looks down ~18 deg through a perspective lens at ~3.5x model height
(grid search on Jaguar). `tt.sh` now defaults to `TT_ELEV=18 TT_PERSP=3.5`; `TT_ELEV=0 TT_PERSP=0`
reproduces the old camera (turntable_render.py takes them as optional 3rd/4th args).

Changes (`hars/jaguar.json` + `hars/jaguar_sculpt.py`):
- lofts follow the full 3D joint axis (they were planar in X/Z), so a joint can move in depth without
  changing the fight-sprite projection;
- arms: true MECHLAB length (~48 px shoulder to claw tip, span 121 px like the front view) via elbow /
  wrist / hand depth (guard arm reaches toward the camera, far arm away), while the 2D joints were refit
  to the idle sprite (near fist up at the chin line, far arm a short diagonal, wider far shoulder pad);
- fins moved to the sprite's fin line, longer/narrower chin of the helmet, visor brow forward;
- legs closer together (hips at +-2.6, hip x pulled together so the side view shows one leg column),
  thicker shins/thighs to fill the idle sprite, a longer hip band (crotch lower in the front view),
  turntable feet flat (`turntable_aim`);
- red waist belt (P channel) like the sprite.
Pose library refit: 305 poses, mean IoU 0.721 (was 0.728); pose_coverage 52/53 moves, 0.756 / 0.686.

IoU (before -> after):
- turntable mean, calibrated camera: 0.695 (old level ortho camera: 0.521 -> 0.528, so most of the
  apparent turntable gain is the camera calibration, not the mesh);
- idle 2D fit (har_model raster): 0.820 -> 0.879; Blender render vs sprite: idle 0.796 -> 0.855,
  punch 0.763 -> 0.763, kick 0.643 -> 0.623.

Still differs: the model is built so that its side view equals the 3/4 fight sprite, so the body and
legs are ~40% too thick in the 90/270-degree turntable views (f06/f07/f14 at 0.51-0.57); fixing that needs
the in-game camera to look at a truly 3D model from the sprite's 3/4 yaw (runtime change, not done).
Punches cannot extend the arm to its true length in the fight frames (runtime poses are 2D rotations),
the hand "+" claw cross and the segmented abdomen ribs of the MECHLAB model are not modelled.
Not identical yet. In-game: ~/.hermes/cache/scratch/refine_jaguar.png.

## Traced faceted build (feat/three-quarter, sculpt_trace)

Owner style: parts traced over the MECHLAB turntable frames like blueprints (outline + internal
edges), extruded along each calibrated view ray and intersected (cardinal views hard, obliques soft
chamfers), paint from the traced colour regions, flat low-poly facets with hard edges (no smoothing).
Build: `TT_ELEV=15 tools/blender/tt.sh jaguar` -> turntable IoU ~0.80, ~7.1k faces, GLB 0.65 MB.
3D pose library refit at yaw 45: 305 poses, mean IoU 0.487 (all frames incl. effects; likeness judged
visually). Known gaps: kick leg reaches toward the camera instead of sideways; idle arms slightly
low; spine/pelvis blockier than the sprite. Menus (3D main menu, melee HarStage3D) now show
format-2 libraries at their fitted yaw.

## Clean hand-authored build (current, feat/three-quarter)

The traced/hull meshes looked shredded in game (spikes and slivers on every edge, per-pixel paint
blotches). Replaced by a 1994-style model: 40 explicit watertight low-poly parts (chamfered boxes,
tapered lofts, prisms for spikes/claws/emblem, hexagonal joint balls) in `tools/blender/hars/jaguar_parts.py`,
vertex coordinates measured on the MECHLAB front (frame 0) and side (frame 5) channel rows via `FC/FR/SC`
(blueprint coordinates, camera 15 deg down). Paint per part: armour T (blue), joints P (red), cat emblem/eyes
S; no sampling. Skeleton re-placed on the authored joints (`BONES`). Builder: `tools/blender/sculpt_clean.py`
(hook in `jaguar_sculpt.py`; hull only gives the hull->model scale/offset).

| | traced (old) | clean |
|---|---|---|
| faces | ~7,100 tris | 709 quads/ngons (~1,400 tris) |
| GLB | 0.65 MB | 0.22 MB |
| turntable mean IoU | ~0.80 | 0.737 (silhouette slightly simpler; clean edges) |
| pose library body frames (h>=40) mean IoU, yaw 45 | 0.71 | 0.694 |

Kick: the 3D fitter now penalises out-of-plane leg rotation harder (`DEPTH_PENALTY_BONE`) and adds
sideways-kick starts (thigh swung +-60/90/120 deg in the screen plane), so kick legs extend sideways in the
picture plane. Checked in game for both colour schemes (`--versus-view=1`): no shards, gaps, floating parts
or blotches. Known gaps: kick frames show the chest emblem while the sprite turns its back slightly; idle arms
a bit low; no rib detail on the abdomen. Sheets: `tools/comparison/clean_sheet.py` (turntable) and
`tools/comparison/pose_sheet.py` (fight frames).

## Truthful MECHLAB overlay + blueprint fit (owner review: "not ready")

The earlier turntable sheets rescaled the render to the sprite height with a bbox-fitted perspective camera,
which made the model look ~30% too thin. Now: `tools/comparison/parts_overlay.py` projects the parts with the
calibrated MECHLAB camera (ortho, 15 deg down, axis col 155.21) straight into the 320x200 frame, and
`tools/blender/mechlab_render.py` renders the built .blend with the same camera at the same pixel scale
(rig stores hull_s/hull_off); both agree within 0.01 IoU. Per-part translation/scale fitted on all 20 views by
`tools/comparison/parts_fit.py` -> `hars/jaguar_tune.json` (shapes stay hand-authored): parts were too DEEP,
not too thin (chest/helmet/thigh depth x0.76-0.84), legs spread +1.2 px, spikes moved back.

| turntable IoU (Blender, exact camera) | before | after |
|---|---|---|
| mean of 20 views | 0.791 | 0.852 |
| front 0 / side 90 / back 180 / 270 | 0.858 / 0.868 / 0.788 / 0.818 | 0.855 / 0.892 / 0.838 / 0.870 |
| worst (288/306 deg) | 0.732 | 0.818 |

Target 0.88 per view NOT reached: remaining error = 1-px edges on thin limbs and an arm length/height pattern
(near arm longer, far arm shorter in obliques) that suggests mild perspective in the 1994 render.

Pose library: the 3D fitter now traces landmarks too (red joint balls chamfer-matched to the sprite's P pixels,
emblem/eye S overlap, body-turn grid, 3-axis arm/leg grids); per-move overlay sheets via
`render_pose3d_batch.py` + `tools/comparison/anim_sheet.py`. Body-frame IoU per move ~0.61-0.77; arms in idle
and kick extensions still do not coincide: the per-frame manual tracing pass the owner asked for is NOT done.

## Per-frame tracing pass, all moves (trace_pose_3d.py)

Every move of the library now goes through the joint tracer (`trace_pose_3d.py jaguar --from
build/jaguar/poses_before.json`, ~5 min). Manual targets exist for idle (11), walk (10) and m5 only.
Body-move sheet IoU (anim_sheet, yaw 45): 15-17 0.64, 18/19 0.72, 20 0.63, 21 0.68, 22/39 0.67, 24 0.66,
25/26/28 0.73, 27 0.70, 30 0.61, 32 0.69, 33 0.71, 41 0.69, 42 0.77, 43 0.65, 44 0.69, 48 0.75, 49 0.70,
55/57 0.72 (f5 0.41). Not done: frames where the sprite turns the torso into profile (crouch punch m30 f2-3,
m20 f3, m55 f5) stay frontal: the solver rotates a pre-turned pelvis back (new `prerot` override exists but
did not hold; manual joint targets lowered IoU). These need hand posing in Blender, not the solver.

## Owner fix pass (neck clipping, animation glitches, model details)

What was wrong (measured with `pose_audit` on data/hars/jaguar/poses.json, local rotation vs parent):
- neck/head: median 72 deg, p95 175 deg; in ~40% of frames the neck was folded up to 180 deg, which sank the
  helmet into the chest. The silhouette barely constrains the small head, so the solver left it anywhere.
- limb twist about the bone axis: upper arms median ~75 deg, p95 ~165 deg; forearms ~45/145. Invisible in a
  silhouette, visible in game as twisted claws and as limbs spinning through the 50 ms pose blending.
- body basin flips: lying face-up vs face-down (or a body turned 180 deg) have the same side silhouette; the
  defeat (m49 f0) and hard punch (m32 f1) flipped against their neighbours, so the blending swung the HAR
  through upright.
- model: decal emblem/eyes were fitted separately from their carrier (chest/helmet), so they floated or sank
  0.5-1.5 px; flat-topped helmet (MECHLAB side view shows a rounded crest); a separate crotch wedge read as
  extra pieces between the thighs; feet tapered to the toe (the side view is a flat 5-6 px block).

Fixes:
- `trace_pose_3d.py`: joint limits (`LIMIT` total angle: neck 15, head 20, spine 30, chest 35, hands 40;
  `TWIST` about the bone axis: upper arm 45, forearm 35, thigh 30, shin 20), applied to the start pose, every
  solver step and the manual tweaks; continuity: every frame is also solved from the previous traced frame
  (root re-centred on the sprite) and the solution in the same basin wins unless the other fits clearly better
  (`W_FLIP`), plus a backward pass for first frames; m49 f0 copies f1 (override).
- `jaguar_parts.py`: arched helmet (loft across the width of the MECHLAB side profile), 1-px angry-V eye slits
  flush on the visor, emblem as a 0.4 px decal; decals take their carrier's depth fit (`CARRIER`); solid pelvis
  block down to the thigh split; flat block feet.
- In game: thrown/held frames (`f` tag = vertical flip) and `y`-squashed frames used to fall back to sprites;
  HarView3D now mirrors the model vertically about the HAR position / squashes it about the sprite top, and the
  `r` tag flips facing. `--log-3d-fallbacks` counts frames still drawn as sprites: Jaguar vs Jaguar CPU matches
  0 fallbacks (211-228 flipped/squashed frames per match drawn in 3D).
- Dev tool `tools/dev/pose_strip.gd`: in-game renderer strips per move (pose, 50% blend to the next frame,
  mirrored P2).

Cost: body-move splat IoU drops ~0.01-0.05 (the limits forbid the contortions that used to buy silhouette).
Still open: spin kick m24 f3/f6 and crouch punch m30 do not coincide (profile/back frames), emblem is a solid
shield without the cat-face cutouts.

## Owner region pass (emblem, eyes, legs, head, victory blend)

Zoomed same-scale MECHLAB overlays (parts_overlay.py `--zoom`, `--render` from mechlab_render.py; local only):
`~/.hermes/cache/scratch/jag_zoom_{head,chest,legs}.png` (BEFORE = d0d58ee projection, AFTER = Blender render).
- Legs: separated with the sprite's 1-px gap (front col 60), thighs 6 px / shins 5 px traced per leg, flat red
  knee pads and ankle bands as their own blocks; leg tune entries dropped (authored numbers are the fit).
  Leg crop IoU 0/54/90/180: 0.77/0.88/0.91/0.80 -> 0.89/0.91/0.89/0.84.
- Emblem: cat face traced pixel-edge by pixel-edge (ears, forehead tip, cheeks to the chin point) with the two
  slanted eye cutouts; chest crop 0.95/0.92/0.93/0.90 (render).
- Eyes: slits are slabs following the slanted visor prow (were flat and half buried); visible at 0-54 deg.
- Head: helmet shape unchanged from d0d58ee (a back jaw/top-dip tweak lowered 54/180 and was reverted); head crop
  0.95/0.82/0.88/0.82, full turntable mean 0.848 (render).
- Pose blending now interpolates in parent space (HarView3D.blend_globals with skeleton): the per-bone global
  slerp folded the raised arm across the head between victory frames.
- Re-traced all moves on the refit model; spin kick m24 f3 (lean back) / f6 (body turned) via `prerot`, now
  coincide (sheet IoU f3 0.52->0.60, f6 0.64->0.63 but limbs on the sprite); hard punch m32 f0/f1 had knee and
  ankle swapped by the automatic blob assignment: manual targets added.
- Still open: crouch punch m30 and hard punch m32 f1 draw the torso in profile; the model torso stays 3/4
  (prerot/rot on pelvis/spine/chest tried both signs, all worse). Needs hand posing in Blender.
- 3D fallbacks in 2 CPU matches: 0 (54/82 flipped/squashed frames drawn in 3D).
