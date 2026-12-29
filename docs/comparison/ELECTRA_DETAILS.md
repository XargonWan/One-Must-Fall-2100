# Electra: rebuild to match the sprites

Method as in JAGUAR_DETAILS.md: `har_sheet.py electra build/electra/mech out.png 0,3,5,10` (sprite | HD | model |
50% blend | channel diff). HD art is local reference only. The original sprite is the authority. Bones are
unchanged. The old `electra_tune.json` group fit is dropped: it moved and scaled whole parts off the sprite, so
the measured numbers in `electra_parts.py` now rule.

| Sprite / HD feature | Model part | Match by eye |
|---|---|---|
| Crown: cream V horns, red V under them, gold face plate | `crown`, `face` | yes (front/back) |
| Cream torso, blue faceted chest triangle proud of it | `body`, `chest_t` | yes. Body made thinner (side x +5.5..-10) |
| Lower cream V in two halves with the 1-col slit, in front of the thighs | `pelvis_v` (mirrored halves) | yes (f00); edge pixels still magenta in the diff |
| Shoulder spikes, cream arms, red bolt forearms/spear hands | `fin`, `arm_rod`, `fore_rod`, `bolt` | yes |
| Red legs as the outer bands beside the V, then separate legs with a 1-col gap | `thigh`, `shin` (old `leg_fin` merged in) | yes (f00/f10) |
| Splayed claw feet: one point forward, one back, one straight down | `toe0-2` thin spikes from the ankle | yes (side) |
| Back: blue triangle with red neck patch | `chest_t` back face, crown | mostly: the red patch under the crown is small in the model |

Open: the 54 deg and side views still show ~13% sprite-only / ~24% model-only pixels on the side (body depth vs
the sprite's flat shading). The red neck patch at the back is undersized. Colour error comes mostly from the
pre-rendered shading against flat colours.

In game: the blank strips from the interrupted run (4-13 KB PNGs) were an environment problem, not the model.
The Wayland session was not rendering overnight, and a Katana strip taken at the same time was blank too. With
the display back, the same scripts produce normal screenshots.


## Visual audit, step 1 (poses.json e00cf19, model a946c4c; nothing changed in this step)

Evidence (local only, they contain original sprites): sprite | 3D | 50% blend sheets from `tools/comparison/audit_sheet.py`
(`render_pose3d_batch.py` renders, 180 frames of 29 moves incl. all frames of idle m11, walk m10, punch m42, kick m41),
in-game strips from `tools/dev/pose_strip.gd --colors=0,1,2` (m11, m10, m42, m41), a wide TRAINING screenshot
(`versus_proto.tscn -- --training --versus-hars=4,0 --versus-view=2`) and `har_sheet.py` MECHLAB views 0/3/5/10 at 8x
(`--px 2`). Every sheet was viewed. Per-frame IoU: idle 0.65-0.67, walk 0.66-0.77, punch m42 0.45-0.50, kick m41
0.53-0.63 (f3 0.53), m8 0.11-0.26, m32 f1 0.14, m38 f1 0.44 (effect/tiny sprites included, IoU is only a guide).
IoU 0.46 is mostly one wrong-ish idle body plus limbs that are the wrong length, see below.

### Problem table

| # | Class | Moves / frames | What is wrong (seen in the blend) | Probable cause |
|---|---|---|---|---|
| 1 | Limb-role swap / missing kick leg | m41 f1-f3 (kick), m31 f1, m34-m37, m40 f1 | Sprite kicks with a LEG: long red horizontal limb out of the lower body (f2/f3). In 3D both legs hang down and the ARM is stretched sideways (teal arm in the strip, in all 4 frames and the mirrored P2 row). Lint also flags m41 f2/f3 shin_l inside the torso and f3 foot_r roll 85 deg. | Silhouette fits an arm as well as a leg; legs too short to reach the target |
| 2 | Limb-role swap / wrong limb | m42 f0-f3 (punch) | Sprite: ONE arm punches straight forward at chest height. 3D: arm punches lower and short, and a LEG (shin_r/foot_r) crosses the front of the torso (lint 1.0 on all 4 frames). Whole body leans forward as a hunched shield, head hidden. IoU 0.45-0.50 | arm/leg ambiguity, no torso pitch limit |
| 3 | Limb clipping through torso/head | m11 f3-f9 (idle), m10 f3-f4 | forearm_r/forearm_l inside the chest shield (lint 0.8-1.0) and head (0.24-0.37): the raised right forearm is drawn as a red spear crossing the blue chest (f7) or poking up beside the crown (f8, f9). Sprite: forearm outside the chest, hand with the dark electric arc beside it | arm bones rotated across the chest plane because the model chest is much deeper than the sprite |
| 4 | Limbs through torso (whole moves) | see lint list below | m13 all 25 frames, m9 f1,f6-f23 (jump), m25, m34-m37, m40, m16-m19, m55, m57, m38/m39 are the worst | mixed: true clipping and lint false positives (m55/m57 are the round effect sprites, IoU 0.89) |
| 5 | Head position | m11 all, m10 f2-f4, m42, m41 | Sprite head = two cream V horns with a small red wedge, sitting ON TOP of the chest triangle at the shoulder line. The model crown is a tall flat grey fan that rises ~15-20% higher than the sprite horns, its red patch is smaller, and in punch/kick the head is lost behind the shield or tilts sideways (m42, m41 f2). In-game (training) the crown reads as an orange cone above a big blue plate | crown/face parts too tall; no head rotation limit |
| 6 | Hands crooked / wrong shape | m11 f3-f9, m42, m41 | Hand = tiny pointed spear (red) that in idle f3-f9 points up/forward off-axis and in f7 lies across the chest. Sprite hands are small red wedges at the end of a horizontal red forearm with a dark arc. Strips show a flat teal rod with no wrist | `hand` bone roll up to 85 deg vs forearm (lint roll), hand part is a rod |
| 7 | Joints disconnected / clipping | m10 f2-f4, m9 jump, m1 f4-f5 | Thigh is hidden in the pelvis V, the red shin starts at the pelvis tip: the leg reads as ONE short stub; sprite has a long cream thigh then red shin with a knee. In walk f3/f4 the lower leg is a separate dark block beside the body, in f2 a grey slab hangs under the chest (belt gap). Shoulder spike and arm start at different heights (spike on the shield, arm below it) | `thigh`/`shin` lengths ~55% of the sprite; parts overlap but no knee |
| 8 | Ground contact | idle m11 f0-f2 (-1.9/-1.8/-2.8 sprite px), m10 f0 (-2.4), m1 f4-f5 (-3.9), m4 f1-f4 (-2.6), m9 f16 (-4.0), m20 f5 (-3.6), m25 f0 (-4.2), m34/m40 f1 (-6.2), m16 f0-f2 (-2.5) | Lowest model pixel above the lowest sprite pixel (negative = floating). In game the feet are 1-3 px high and the claw toes spread thin, so Electra seems to hover a little in the TRAINING shot | pose root height not re-fitted to the sprite's lowest row |
| 9 | Chest/armour: geometry that should be smooth, details as plates | MECHLAB 0/3/5/10 and all frames | Sprite/HD chest = one smooth blue triangle shield (flat colour, dark dot). Model = faceted shield with a raised bevel/edge and a second blue slab behind it, in side view a full-height deep blue box (side blue 24% mismatch vs sprite blue strip). Cream body is a faceted wedge with seams (side view S 43% mismatch). HD ornaments (rivets, ridges, gold trims) are not wanted as geometry: the chest/body should be a clean smooth surface and the ornaments (V crest line, dot, rivets) appliqué plates | chest_t/body made from chamfered boxes |
| 10 | Proportions vs sprite (8x, MECHLAB) | v0 / v5 / v10 | Front width model 141 px vs sprite 142 (arm span OK). Height 83 vs 80 (+4%) at alpha 127 vs 40. Side depth 16 vs 18 px at the bbox, but the model is thicker at the chest (blue slab) and thinner at the legs. Torso/chest in front: model shield ~15% wider than the sprite's inverted triangle and 10% shorter; cream shoulder arms 20% thicker; legs: red shin band ~85% of sprite width, V gap 1 px vs sprite 1-2 px. Frame mismatch: spr-only 7-13%, model-only 13-24% | measured numbers in `electra_parts.py` fitted on the front only |
| 11 | Colour / materials | in game | Sprite channels: cream torso+arms (secondary), red legs/forearms (primary), blue chest. In the strips (`--colors=0,1,2`) the body shows red (primary), legs teal and chest blue, i.e. cream/red channels are swapped between torso and legs vs the sprite; in the training shot the legs are GREY steel. Model flat grey-beige in the Blender render vs the sprite's warm cream; HD gloss/gold (HD shows gold lower legs, an AI recolour of the red legs: ignore, sprite wins). Electric arcs are painted in the sprite (dark grey spiky star next to the hand): no particle/arc effect on the 3D hand | paint channels P/S assigned on the wrong parts; joint paint = steel |
| 12 | Mirroring / facing | m11-m42 strips, third row | Mirrored P2 row shows the body facing the camera but the arms/legs mirrored: crown tilts away and the punch arm points left correctly; no popping seen, but the shield is rotated ~15 deg between the right-facing and the mirrored rows | yaw 60 deg library vs mirror |
| 13 | Fallback frames / empty renders | m8 f0-f2 (IoU 0.11-0.26), m32 f1 (0.14), m38 f1 (0.44) | Tiny/strip sprites (arc effect, thin horizontal bar): 3D draws a body or a floor-lying slab that does not match; check `--log-3d-fallbacks` before the poses are traced | effect sprites in the pose library |

### Pose lint (`tools/blender/electra_pose_lint.py`, adapted from thorn_pose_lint.py; spine has no proxy points)

225 violating (move, frame) in the 340-pose library, worst: m38 f0-f2, m39 f0-f2, m32 f0, m9 f20. Violations per move (all frames
flagged): m1: f0,1,2,3,4,5,6,7; m2: f0,1,2; m4: f0,1,2,3,4; m6: f0; m7: f0,1,2,3,4; m8: f0,1,2,3; m9: f1,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23; m10: f1,2,3,4; m11: f3,4,5,6,7,8,9; m13: f0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24; m16: f0,1,2,3; m17: f0,1,2,3; m18: f0,1,2,3; m19: f0,1,2,3; m20: f0,1,2,3,4,5,6,7; m22: f0,1,2,3,4,5; m23: f1,2,3; m24: f1,2,3; m25: f0,1,2,3,4,5,6,7,8,9; m26: f0,3; m27: f4,5; m28: f4,5; m29: f0; m30: f4,5; m31: f0,1,2,3; m32: f0,1,2; m33: f0,1,2,3; m34: f0,1,2,3,4,5,6; m35: f0,1,2,3,4,5,6; m36: f0,1,2,3,4,5,6; m37: f0,1,2,3,4,5,6; m38: f0,1,2,3; m39: f0,1,2,3; m40: f0,1,2,3,4,5,6; m41: f1,2,3; m42: f0,1,2,3; m44: f0,1,2,3; m45: f0,1,2,3; m49: f0,1,2,3,4; m50: f1,2,3; m55: f0,1,2,3,4,5; m57: f0,1,2,3,4,5.
Core moves: m11 idle f3-f9 (forearm through chest+head), m10 walk f1-f4 (shin/forearm in torso), m42 punch f0-f3 (shin_r
through torso 1.0), m41 kick f1-f3 (shin_l/foot_l in torso, f3 foot_r roll 85). Run: `uv run -q --no-project --with numpy python
tools/blender/electra_pose_lint.py [--moves 11,41]` (exit code 1 while violations remain). The torso capsule is generous for this
wide shield, so treat a share of 1.0 on forearms as certain and below 0.3 as to-be-checked by eye.

### Order of fixing (next steps)

1. Re-measure leg/arm lengths and the crown height from the 8x sprite, lengthen thigh/shin (problems 1, 7, 8, 10).
2. Smooth chest/body plus appliqué plates, colour channels P/S (9, 11).
3. Hand-authored IK overrides for kick/punch limb roles, then lint to zero on idle/walk/punch/kick (1-6).

## Visual audit, step 2 (poses only, no model changes)

Tools: `tools/blender/electra_pose_overrides.py` + `electra_kick_targets.json` (2-bone IK to sprite pixels, adapted from
Thorn), `fit_electra_ground.py` (ground contact, MAXD 4.5 px). Commits: limb roles, ground contact. Tests: 180 tests, 0 failures.

| # | Result |
|---|---|
| 1 kick leg role | PARTLY fixed: m41 f2, f3 now use a leg towards the target (IoU 0.560->0.531, 0.526->0.515); the thigh/shin are only ~55% of the sprite's length, so the kicking leg reads as a short stub, not the long red leg. m41 f1 override rejected (IoU -0.09), m31 f1, m34-m37, m40 f1 NOT done (not read/overridden). Needs longer leg bones (model step). |
| 2 punch leg across torso | FIXED visually for m42 f0-f3 (one arm forward, legs apart in the strip); IoU 0.475/0.500/0.453/0.464 -> 0.474/0.490/0.429/0.436, torso hunch persists (no torso pitch). |
| 3 idle/walk arm clipping | NOT fixed. IK to the sprite hands (m11 f3-f9) was rejected: the shoulder bones sit inside the shield, so the arms become a grey bar across the chest and IoU drops 0.03. m10 f3-f4: the sprite itself draws the forearm across the chest, left as is. Lint: m11 f3-f9 forearm still flagged. Needs wider shoulders in the model. |
| 4 whole-move clipping | NOT touched. |
| 5 head, 6 hands, 7 joints, 9 chest, 10 proportions, 11 colours, 12 mirroring, 13 fallbacks | NOT fixed (model/paint work, outside this step). |
| 8 ground contact | FIXED for planted frames: re-measure leaves 1 frame (m1 f0, -1.0 px). Training screenshot: feet touch the floor. Frames whose lowest pixel is not a planted foot (kicks m34-m41 f1, m41 f2-f3, m18/19, m32, m38/39, m45 f3, m49, m55-57) were deliberately NOT shifted (a 8 px shift cut IoU 0.53->0.33). |

## Legs per sprite (model + pose rebase)

Measured on the MECHLAB turntable (f00 front, f05 side), idle m11 f0 and kick m41 f2-f3 (P channel rows).

| Measure (sprite px) | Sprite | Old model | New model |
|---|---|---|---|
| hip (leg start inside the V) to knee (widest row) | rows 47.5 to 62.5 = 15 | 52 to 63 = 11 | 47.5 to 62.5 = 15 |
| knee to ankle (toes start) | rows 62.5 to 74.5 = 12 | 63 to 74 = 11 | 62.5 to 74.5 = 12 |
| hip to ankle (total) | 27 (idle m11 f0 rows 47-74, same) | 22 | 27 |
| foot (claws) | rows 74-79/82 = 5-8 | 5 | unchanged |
| leg band width per leg: knee / thigh row 52 / ankle | 9 / 4.5 P (+V) / 5 | 8 / 9 / 4 (85%) | 9 / 9 / 5 (100%) |
| side depth (cols 4-13) | 9-10 | 5.5-6.5 | 8.5-9 |
| kick m41 f3 hip to toe tip (screen) | ~51 (hip col 53, tip col 104) | | reach clamped to 27 + foot |

The sprite's kicking leg is stretched to ~1.5x its idle length (hip to toe 51 vs 35), so the bone lengths follow the
idle measure; the kick cannot reach the sprite's full extension without a longer idle leg (open, animation stretch).
Changes: `thigh`/`shin` are separate lofts, new `knee` block (bone shin) overlaps the thigh tail by 3 px and the shin
head by 4 px; leg hip bone head moved up to row 47.5 (`Z_LHIP`; pelvis/spine pivot unchanged), knee row 62.5, ankle 74.5.
Poses: `tools/blender/electra_leg_rebase.py` (2-bone IK to the old ankles with the new lengths, adapted from
`thorn_leg_rebase.py`), then `electra_pose_overrides.py` (m41 f2-f3, m42), then `fit_electra_ground.py` (131 frames).

Silhouette IoU (render_pose3d_batch at 8x vs sprite, indicative only), before -> after:
m11 f0 0.634 -> 0.616, m10 f0 0.598 -> 0.577, m41 f2 0.531 -> 0.533, m41 f3 0.515 -> 0.525, m42 f0-f3
0.474/0.478/0.429/0.433 -> 0.478/0.480/0.428/0.434. Idle/walk drop ~0.02 (ground shift + longer legs vs the old fit);
the kick gains ~0.01. Mechlab f00 front mismatch spr-only 7% / model-only 14%, P channel 4%. Tests: 180 tests, 0 failures.
Strips (m11, m10, m42, m41 with colours) show attached thigh-knee-shin; the m41 kick leg is attached but still shorter
than the sprite's.

## Shoulders, arms, hands per sprite (model only; poses NOT rebased yet)

Measured on MECHLAB f00 (front, frame cols; `c00.png` 142x80) and the model build (`electra_parts.py`), same frame.

| Measure (sprite px) | Sprite | Old model | New model |
|---|---|---|---|
| shield edge at the shoulder row (rows 17-25) | cols ~55-56 / 86-87 = \|y\| ~15.5 (fin tip col 49 = 20.6) | shoulder bone Y_SHO=16 = AT the edge, arm rod started at y=-14.6 INSIDE the shield | shoulder pivot Y_SHO=20 (fin tip), cap from y=-13 (3 px inside the shield) to -23.5 |
| shoulder blob | cols 40-49, rows 17-24 (8 thick) | none (rod 8 thick from the shield) | `shoulder_cap` 7.2->6.8 rows, bone `shoulder_*` |
| upper arm (shoulder to elbow) | cols ~49-40 thick 7-8 -> 5 (elbow ~ col 40, y -30) | 16 -> 36 = 20 (thick 8 -> 5) | 20 -> 32 = 12 (6.4 -> 4.2 rows) |
| forearm (elbow to wrist) | cols 40-28 = 12, 5 rows, narrowest (3) at col 30 | 36 -> 46 = 10 | 32 -> 42 = 10 (4.0 -> 3.2 rows) |
| hand | red bolt cols 28-0 = 28 long, lobes cols 19-24 (7 rows) and 6-12, point col 0; wrist collar at col 28-30 | 46 -> 70 | 42 -> 70 = 28, new `wrist` collar band (4.4 rows, red, bone hand) |
| overlaps (elbow/wrist) | n/a | 0 | elbow block 1.8/1.7 px, wrist collar 2.0/2.0 px with both neighbours; cap overlaps the shield 3 px and the rod 1.5+ px |
| cream arm thickness | | 8 / 5 / 3.4 rows | 6.4 / 4.2 / 3.2 (about 20% thinner) |

Checks: MECHLAB render vs sprite (`parts_overlay.py ... --render`): IoU 0/3/5/10 = 0.824/0.740/0.726/0.837 (mean 0.782; turntable mean 0.770);
the arms are on the sprite's rows in the rest render.
Hangar overlay (`hangar_overlay.py electra`), before -> after: arms mismatch of total, view 0 26.1 -> 25.1%, view 3 6.7 -> 6.4%,
view 10 21.8 -> 20.6%; IoU view 0 0.605 -> 0.613, view 10 0.649 -> 0.659; REPAIR VS (arms lowered 48 deg) 0.649 -> 0.590 (poses/arm
bones changed length: expected until the pose rebase). Open: the hangar T-pose still draws the arm/hand band ~3 px lower than the
sprite (arms bbox top 22.25 vs 19, hands 31.75 vs 28 logical px) although the rest render matches; cause = hangar T-pose/camera, to check in the pose job.

### Pose rebase for arms (NEXT job, not started)
Bone lengths changed: shoulder joint 16 -> 20 (+4), upperarm 20 -> 12, forearm 10 -> 10 (elbow 36 -> 32, wrist 46 -> 42), hand unchanged (28).
`data/hars/electra/poses.json` was fitted to the old arms: rebase arms with a 2-bone IK to the old WRIST/hand targets
(as `electra_leg_rebase.py` for legs) with the new lengths, moving the shoulder pivot out by 4 px; re-check m11 f3-f9 (forearm
through chest/head, audit #3), m42 punch, then `fit_electra_ground.py`; hand-roll the new wrist collar against the forearm.

## Idle arms, kick/punch overrides and ground after the arm rebase (89768e2)
Re-ran `electra_pose_overrides.py` (m41 f2-f3, m42 f0-f3) and retried the rejected idle arm targets m11 f3-f9 (now applied, keys
renamed without `_rejected`), then `fit_electra_ground.py` (MAXD 4.5, 177 frames shifted). IoU old -> final (after ground):
m11 f0-9 .623/.626/.607/.556/.584/.590/.590/.592/.591/.611 -> .619/.616/.599/.573/.586/.595/.602/.598/.612/.595;
m10 f0-4 .608/.693/.689/.705/.603 -> .594/.691/.671/.680/.592; m41 f1-3 .519/.517/.522 -> .525/.531/.540;
m42 f0-3 .416/.436/.393/.399 -> .456/.464/.419/.420.
- #1 (m41 f2-f3) and #2 (m42): IoU +0.014..+0.04 each; m42 f0 .416 -> .456. Lint still flags shin/foot vs the torso capsule on these kicks: false positive (leg crosses the generous capsule in the sprite too).
- #3/#6 (m11 f3-f9 idle arms): IoU +0.00..+0.03 (before ground) so kept, BUT the strips show the arms spread out sideways with the left forearm
  crossing the shield (lint torso forearm_l 0.45): real, visual regression vs the tidy hanging arms; revisit (shoulder swing/targets) if it reads badly in game.
- #8 ground: m10 f1-f4 and m11 f0-f2/f9 lose 0.00-0.025 IoU from the foot-row shift (ground priority).
- Lint m10 f3-f4 forearm_l through torso (0.98/0.88) and wrist roll flags on m10/m11 hands remain: real, not touched here.

## Idle frames m11 f3-f9: tidy arms restored (visual over IoU)
The in-game strips (`pose_strip.gd --har=electra --moves=11`) showed the 1b8cbf6 idle arm overrides spread sideways with a bar across the shield,
while the 89768e2 arms hang tidy. The owner judges by eye, so VISUAL beats IoU: m11 f3, f4, f5, f6, f7, f8, f9 were all restored from 89768e2
(only these m11 entries; the ground shift of 1b8cbf6, -0.025 for f3 and -0.0375 for f4-f9 on every bone, applied again). The 11:3..11:9 targets stay
under `_11:N_rejected` keys in `electra_kick_targets.json`, so `electra_pose_overrides.py` does not reapply them. Known leftover: f7 shows a short thin
bar across the shield (smaller than the overridden version); the sprite raises the right claw there, not modelled.

## Head and paint channels per sprite (audit #5, #11)

Head (measured at 8x on MECHLAB 0/3/5/10, row widths sprite vs model, `crown` was a flat 3 px prism): the sprite head is two
cream V horns (tips cols 58-59 / 82-83 on row 0, ~1 px deep, widening to ~8 cols x 5 px deep at row 8), a cream head block
(rows 8-14) and a red wedge (apex row 9, base row 13, cols 65-77, side cols 5-8). Rebuilt: `crown` = two rounded tapered
horns (12-sided elliptic z-lofts, smooth shaded, slanting towards the centre), `skull` = chamfered cream head block,
`face` = red wedge (unchanged), `nape` = the red diamond seen from behind (view 10 rows 9-16). Head bone and limits unchanged.
Row-width error of the horns (rows 0-9, front view): model 7/9/11/13/16/18/20/21 px vs sprite 4/8/9/11/13/16/19/21
(was 7/7/8/12/16/20/22/22 and 1 px too far left); the model top row equals the sprite top row in the T-pose (the
"15-20% too high" of the audit is the old flat fan; the hangar's 4.2 px head shortfall is the whole-model hangar height,
all HARs have +3..+6 there, not the head).

Paint channels: the model already followed the sprite map (legs/forearms/wrist P = palette idx 0-15, body/arms S = 16-31,
chest/fins T = 32-47). The "swap" in the audit strips came from the `--colors=a,b,c` order: SpriteCache puts
cols[0] (primary) on indices 32-47 (sprite T, the chest shield), cols[1] on 16-31 (body), cols[2] (tertiary) on 0-15 (legs).
Electra's defaults are therefore chest = primary, body = secondary, legs/bolts = tertiary. Strips with
`--colors=0,13,1` (blue, cream, red): cream body, red legs, blue shield. No STEEL parts: the sprite has no joint metal
('#' is 1 px), so elbow/wrist/knee blocks stay in the limb channel.

Numbers, MECHLAB 0/3/5/10, before -> after: IoU .824/.740/.726/.837 -> .822/.736/.731/.832; channel mismatch P/S/T %
f00 4/9/6 -> 6/11/6, f03 11/28/24 -> 12/28/27, f05 15/45/24 -> 15/41/35, f10 10/19/4 -> 3/21/4 (side T and the back P improve
or stay within a few points; side T is the open chest-depth issue, audit #9, next job). Hangar overlay MECHLAB 0 IoU .61 -> .62, view 3 .50 -> .51, view 5 .77 -> .78.

## Smooth shield, flank body, applique dot (audit #9, #10)

Measured on MECHLAB c00/c05/c10 blue mask (8x contact sheet): ONE blue triangle, rows 14-45, 32 cols at rows 17-23 (cols 55-86),
apex row 45; side view = thin plate (cols 7-13, 6-7 px deep at rows 17-23, 2-4 px below, back face flush at col 13), blue also
visible from the back. Cream is only seen OUTSIDE the blue outline (3 px bands) but ~10 px deep in side view (cols 3-13).
Old model: bevelled `chest_t` slab 10 px deep over its full height on a chamfered cream `body` slab (deep blue box in side view,
cream seams). New: `chest_t` = one smooth superellipse-ring shell (16 verts, no chamfer, front surface sloped 3.6 -> -1.4, back -3.4);
`body` = two cream flank shells beside the shield (x 5.1..-3.4, inner edge tucked under the outline); `pelvis_v` rounded rings;
`shield_dot` = the sprite's single dark dot as a 12-gon plate on the shell (fixed channel, 0.4 px proud). Crest line and rivets are
HD-only (the sprite shows only the dot), so they are NOT modelled. Bones unchanged: poses.json valid, nothing rebased.
nova_chan_metric (mismatch / IoU) views 0/3/5/10, before -> after: 7.5/22.3/27.8/10.3% -> 8.8/22.4/17.7/9.6%; IoU .833/.739/.716/.832 -> .831/.734/.754/.838
(side blue/cream no longer a full-height box; front mismatch +1.3 pt). Mechlab render IoU .824/.740/.726/.837 -> .819/.731/.755/.838.
Hangar overlay IoU 0/3/5/10: .62/.51/.78/.64 -> .61/.51/.78/.64; chan 15/29/33/17% -> 16/37/25/17% (side -8, view 3 +8: flanks show at 54 deg).
Strips `--colors=0,13,1` (m11, m42): one smooth blue shield, cream V flanks, dot visible; training shot shows the same. Tests: 180 tests, 0 failures.
Not fixed: hangar shield width/height (hangar camera scale, not the model; MECHLAB shield outline matches within 1 px), side-view S still ~20%.

## Hips stay connected in kick poses (connectivity audit)

har_connectivity.py (electra): 6 posed joint-states over 0.5 px, all pelvis>thigh (m41 f2 thigh_l 6.0 px, m42 f0 thigh_r 2.39 px; rest gap 0).
Cause: electra_pose_overrides.py started each leg IK at the thigh position of the OLD fit (hip offset ~1 unit away from the pelvis) and
`slide` in electra_kick_targets.json let the hip travel up to 24 px more. Fix: IK hip starts where the pelvis carries it, `slide` = 1 px on every
kick leg target (41:2/3, 42:0-3 re-solved). Model/glb unchanged (turntable IoU identical). Result: 0 posed states over 0.5 px, worst gap 0.
The kicking leg reaches slightly shorter than the sprite target (hip no longer slides); strips m41/m42 viewed, legs leave the hips and extend.

## FX pass step 1 (owner bugs 2026-12-27)
- "jump animation wrong": the jump is AF move 1 (ANIM_JUMPING; AF move 9 is the damage anim). The original jump sprites carry a cyan star-burst on each hand in all 8 frames (~70 cyan px); the 3D jump had none. Fixed (FX): body preset `electra_hand_sparks` on anim 1. NOT fixed: the 3D tumble poses (m1 f4-f7 and the airborne m9 damage frames f9-f11/f15) deviate from the sprite orientation (body trace issue, needs a pose re-trace). Candidate readings of "wrong": missing sparks (fixed), tumble orientation (open).
- "victory pose lacks the electric discharge": victory = anim 48; original frames 3-6 grow branching lightning (200-440 cyan px) over the raised arm. Fixed: body preset `electra_discharge` (bone arcs hand/forearm/upperarm/head/chest + hand particles) on anim 48. Not a frame-exact reproduction of the growing branches.
- Found, not requested: the original also shows hand sparks in idle (m11), walk (m10) and more moves; not added.

## Tumble poses re-traced (m1 f4-f7, m9 f9-f11/f15)
Owner bug: "jump animation wrong". Strips (`pose_strip.gd --har=electra --moves=1,9`) vs the sprites showed the airborne tumble frames
rotated about the wrong axes (chest facing a different way than the sprite, body lying the wrong way up). Move numbers = AF anim ids (m1 jump, m9 damage).
Fix: `fit_pose_library_3d.py` gained `--tumble` (multi-start over pelvis in-plane roll x roll about the front axis 0/90/180/270 x root yaw 0/90/180/270,
best 5 starts refined) and `--frames m:f,...` (refit only those frames, keep the rest of the library). Run:
`fit_pose_library_3d.py electra --moves 1,9 --frames 1:4,1:5,1:6,1:7,9:9,9:10,9:11,9:15 --tumble --jobs 2`. Only those 8 frames changed.
Silhouette IoU before -> after: 1:4 .587->.665, 1:5 .556->.685, 1:6 .510->.689, 1:7 .608->.643, 9:9 .517->.584, 9:10 .477->.577, 9:11 .557->.699, 9:15 .581->.703.
Visually: m9 f10/f11 now lie like the sprite; m1 f4-f7 and m9 f9 are closer but still not exact (IoU is only a guide; limbs are not re-solved
beyond the fitter's chain search, no hand IK). Not fixed: pose_strip frames the jump low, so m1 tumble tiles are cropped at the top.
Connectivity (--all): floating 0, rest gaps 0; 14 posed states over 0.5 px remain in m12/m55 etc. (not touched here, worst pelvis>thigh_r 0.93 px m12 f21).

## Pose overlay tool

`tools/blender/pose_overlay.py` (Blender): loads `art_source/blender/<har>.blend`, builds the armature pose of one `poses.json` entry
(`--har electra --move 1 --frame 5`), shows the original sprite (local only) as a half-transparent camera background in the same
side-orthographic view / px scale as `fit_pose_library_3d.py`, and prints the silhouette IoU (+ colour-landmark score) of the point proxy
live. Panel "Pose overlay": *Save pose to poses.json* (Ctrl+Shift+S; replaces only that move/frame, `poses.json.bak` kept once),
*Reset to stored pose* (Ctrl+Shift+R), *Print IoU*. Headless: `blender -b --python tools/blender/pose_overlay.py -- --har electra --move 1
--frame 5 --set thigh_l=0,0,20,0,0,0 --render out.png [--save]` (`--set bone=rx,ry,rz,ox,oy,oz`: extra local rotation in deg and translation
in m, Godot axes). Not tested: the interactive GUI (hotkeys, panel, live handler) was only written, headless runs only; the
headless render matches the stored IoU exactly (m1 f5: 0.684).

Electra tumble (move 1 jump), hill-climb of pelvis/spine/chest/thighs/shins/arms (+ root offset) from the stored pose on
silhouette IoU + colour landmarks, joint angles limited to stored/limit +5 deg, accepted only when IoU rises; `har_connectivity --hars electra`
unchanged (0 bad posed states, worst 0.17 px):

| frame | IoU before | IoU after |
|---|---|---|
| m1 f4 | 0.665 | 0.706 |
| m1 f5 | 0.684 | 0.706 |
| m1 f6 | 0.689 | 0.715 |
| m1 f7 | 0.643 | 0.691 |

Still far below the 0.8 target: the sprite tumble has thin spikes/fins the proxy does not cover, and the local search stays near the
previous automatic fit; a manual session in the overlay (or a better start pose) is still needed.
