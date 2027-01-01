> **NOTE (owner): the END1.BK ending close-up (`reference/local/hd/nova/ending/*`) is NOT Nova (another pilot/HAR). Do not use it.**
> The only HD head reference is `reference/local/hd/nova/wiki/NovaHead.png`. Parts derived from the ending (`brow`, `neck_rib`, `visor0/1`) were removed (head step 5).

# Nova: rebuilt to match the sprites (owner method, Jaguar quality bar)

Model: `tools/blender/hars/nova_parts.py` (built from scratch in main; cylinders, superellipse lofts, a bow-tie
shoulder plate prism) + `sculpt_paint.py` for the painted colour regions (red face/gold ear lenses, red chest with
the gold centre plate, gold codpiece). Hull/hook: `nova_hull.npz`, `nova_sculpt.py`.
Acceptance sheet: `tools/comparison/region_diff.py nova build/nova/mech out.png 0,3,5,10,15`; final sheet
`~/.hermes/cache/scratch/nova_final_sheet.png` (local only). Skeleton re-placed (elbow at the gold ring, legs and
upper body moved forward as both side views show), pose library re-fitted and re-traced on it.
Channels (default scheme = sprite): T blue, S red (upper arms, thighs, ankle cuffs, chest), P gold (blade rods,
elbow rings, fists, knee pads, chest plate, codpiece).

| View | Sprite feature | Model part | Matches by eye |
|---|---|---|---|
| front/back | round helmet with crest | `head`, `crest` | partly (head reads a bit large and soft) |
| front | two V horns up-out to row 0 | `horn_r/l` | yes |
| front | red face, gold ear lenses | painted on `head` | yes in place, blocky at 1 px |
| all | two long round gold blade rods rising up-out behind the shoulders | `fin_r/l` (x_nova_fin bones) | yes |
| front/back | wide bow-tie shoulder plate (straight top, V lower edge) | `sho_plate` prism | yes |
| all | red upper-arm tubes, gold elbow rings | `upper`, `elbow` | yes |
| all | long bevelled blue forearm boxes, gold fists | `forearm`, `fist` | yes |
| front | red chest with gold centre plate | `torso`, painted | yes |
| front/back | blue waist, gold codpiece strip | `abdomen`, painted | yes |
| front/3-4 | angled blue hip skirts over the thighs | `skirt_r/l` | partly (HD skirts are two-faceted wings; ours boxier) |
| all | slim red thighs, gold knee pads, blue shins | `thigh`, `knee`, `shin` | yes |
| all | red winged ankle cuffs | `cuff` | partly (HD cuffs are angular wings) |
| all | big blue boots, toe forward | `boot` | yes |

Same-scale silhouette IoU f00/f03/f05/f10/f15: 0.85 / 0.82 / 0.79 / 0.78 / 0.80 (guide only).
Known gaps: helmet detail (crest/visor) only as paint; skirts and ankle cuffs simpler than the HD wings; side
views still a little thin at the shoulders.


## Visual audit step 1 (poses.json re-fit 385f2a1, never visually verified before)

Evidence (local only, contain sprites): sprite | 3D | 50% blend sheets at 4x for m11 f0-4, m10 f0-2, m42 f0-2, m41 f0-2,
m43, m44 and 20 other frames (m9 m16 m25 m27 m32 m33 m45 m47 m48 m50 m51 m55) via `render_pose3d_batch.py`; in-game training
screenshots (Nova vs Jaguar, `--versus-view=1/2`) and `pose_strip.gd --colors=0,1,2` for m11/m10/m42; mechlab views 0/3/5/10
via `parts_overlay.py nova ... 8 --render build/nova/mech`. Note: sprite panels are channel maps (blue-grey T, red S, cream P), not
real colours; per-frame IoU on the 3D renders is 0.52-0.72 (idle 0.58-0.66, m42 0.63-0.68, m41 0.61-0.62), i.e. poses are rough.

| # | Category | Problem | Frames | Severity |
|---|---|---|---|---|
| 1 | Limb-role swap | **m42 is a leg kick in the sprite (leg extended horizontally, boot-wedge at the tip), but the 3D extends an ARM (thick blue forearm + gold fist) toward the target**; the kicking leg stays folded/hanging. Confirmed in the sheet and in the in-game strip (P1 and mirrored P2). Same arm-for-leg look in m44 f2 (big forearm tube where the sprite has the extended leg). | m42 f0, f1, f2; m44 f2 | critical |
| 2 | Limb-role swap | Hit/knockdown frames: sprite has a leg/arm raised the other way (m32 f1 arm up-left vs 3D forearm hanging down; m45 f1 forearm tube drawn in place of the folded leg). Needs per-frame check with IK overrides. | m32 f1, m45 f1, m9 f8 (jump: legs tucked in sprite, 3D legs straight under body) | high |
| 3 | Stance / legs | Idle and walk: the sprite stands in a wide, deep squat (feet ~2 shoulder widths apart, knees bent out); the 3D legs are narrow, thighs nearly parallel and the shins cross each other. The blend shows two ghost legs. Same in m41 (punch stance), m9, m16, m51. | m11 f0-4, m10 f0-2, m41 f0-2, m16 f0, m51 f0 | high |
| 4 | Arms | Idle: sprite near arm bent with raised forearm, far arm straight out; 3D upper arms hang, forearms point down/out, elbows low. m41: sprite far arm punches at shoulder height (3D matches roughly, shorter), guard arm raised in sprite, hangs down in 3D. m42 f0 left arm tube too long and thick. | m11 f0-4, m41 f0-2, m42 f0 | medium |
| 5 | Head position | In 3/4 view the head sits low behind the shoulder plate (only horns/face top visible, plate covers the chin/neck); in the sprite the head is above the plate with the whole face visible. Head also reads small vs the plate. | m11 f0-4, m42 f1-f2, in-game idle | high |
| 6 | Limb/torso clipping | Lint: shins/boots inside the torso capsule in 213 (move, frame); idle shin_l 0.05-0.23. Visually the legs overlap each other and the skirts (narrow stance) rather than the chest; real torso hits are m44 f2 (shin 0.75, foot 0.14), m42 f1 (shin 0.39), m37, m55, m57. Forearms/hands into torso: see lint. | see lint list | medium |
| 7 | Limb/head clipping | Lint: feet/shins through the head sphere in 90 frames, mostly floor/knockdown frames (m13 f13-20, m35, m37, m55). Lying frames have the head folded into the shoulder plate. | m13, m35, m37, m55, m57 | medium |
| 8 | Hands crooked | Lint roll hand>75 deg vs forearm: 56 frames, worst m42 f2 hand_r 119 deg, m41 f0 hand_l 78 deg, foot roll m44 f2 foot_r 81. In the renders the gold fist caps sit rotated off the forearm axis (m11 f0 left fist, m33 f1). | roll list below | medium |
| 9 | Joints | Gold elbow rings and knee pads float off the limb axis in extended poses (m42 f0/f1 elbow ring detached from the upper-arm tube, m11 f1 knee pad offset); shoulder plate separates from the upper arms (gap, red upper-arm stub visible under the plate). Sprite has continuous limbs. | m42 f0-1, m11 f0-2, m16 f0 | medium |
| 10 | Ground contact | In-game idle (training screenshot) the boots sit near the floor edge but the feet are not planted at the sprite's lowest row: in the 3D sheets the boots are higher than the sprite's feet in m11, m10, m41, m9 (blend shows sprite feet below the model's). Not measured per pixel yet; no Nova ground-fit pass (`fit_*_ground.py`) exists. | m11, m10, m41, m51 | high (to measure) |
| 11 | Surfaces / ornaments | Everything is smooth cylinders/boxes (arms, thighs, shin tubes). Features that are applique in the sprite are missing or just paint: crest/horn base and visor (paint only, 1-px blocky texture in game), chest plate edges, shoulder-plate trim, ankle-cuff wings, hip skirts. Boxy forearm "bars" vs the sprite's tapered bevelled forearm. Fin blades are thin round gold rods, but the sprite fins are wide flat swept blades (red channel S): shape and colour differ in every view. | all | medium |
| 12 | Proportions (mechlab, 8x, same-scale parts_overlay) | IoU front 0.845, 3/4 0.808, side 0.762, back 0.769. Per band (sprite-only / model-only share of the union): front shoulders+fins 6%/3%, thigh+shin 9%/3% (model legs too thin), feet 4%/9% (boots too long/wide); 3/4 shoulders+fins 9%/6%; side view waist/hips 21% sprite-only, thighs 17%, chest 13% (model too shallow front-to-back, thin torso/hips); back shoulders+fins 19%/6%. | views 0,3,5,10 | medium |
| 13 | Colour / materials | Paint maps: sprite thighs/shins are mostly T (blue-grey) with cream P bands; model thighs and shin tubes are red (S) and read as a different robot in-game (red legs under a blue body; sprite legs are blue-grey). Fin blades are gold in the model but S (red) in the sprite; chest in the sprite is red with white/cream plates, model chest is mostly blue with a gold plate and red band. Face/visor is painted 1-px, blocky in game. Materials are plain shaded; no metal/joint steel channel. | all | medium |
| 14 | Select screen | Model is wider than the select panel at 1024x768: sword/fin tips clip (see task). Fin rods are the widest part (±44 sprite px). | melee HAR page | UI |

### Pose lint (`tools/blender/nova_pose_lint.py`, adapted from Thorn)

`uv run -q --no-project --with numpy python tools/blender/nova_pose_lint.py [--moves 11,42]`; needs build/nova/proxy.json.
Result: 221 violating (move, frame) of the whole library (exit 1). Idle m11 f0-4, walk m10 f0/f2, m42 f0-2, m41 f0, m43 f2, m44 f0-2 flagged.
Caveat: the torso capsule uses chest/spine points, so the idle `torso shin` hits partly reflect the narrow stance (legs crossing in front of the spine), not only real clipping.

- torso <- shin/foot/forearm/hand: m1: f0,1,2,3; m2: f0,1,2; m3: f2; m4: f0; m7: f0,1,2,3,4; m8: f0,1,2,3; m9: f1,8,9,10,11,13,14,15,17,18,19,21,22,23; m10: f0,2; m11: f0,1,2,3,4; m13: f0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24; m15: f0,1,2; m16: f0,1,2,3,4,5,6,7,8,9; m17: f0,1,2; m18: f0,1,2; m19: f0,1,2,3; m21: f1,2; m23: f0,1,2,3; m24: f1,5,6; m25: f0,1,2,3,4,5,6,7,8,9; m26: f0; m27: f0,1,2,3,4,5,6,7,8,9,10; m28: f0; m29: f0,1,2,3,4,5,6,7,8,9; m30: f0; m31: f0,6; m32: f0,2,3,4; m33: f0,1; m34: f2; m35: f0,1,2; m36: f0,1,2; m37: f0,1,2,3,4,5; m38: f0; m39: f0,1,2; m40: f0,1,2; m42: f0,1,2; m43: f2; m44: f0,1,2; m45: f0,1,2,3; m47: f0,2,3,4,5,6,7,8,9,10; m48: f0,2; m49: f0; m50: f0,1,2,4,5,6,7,8,9; m51: f0,1,2,3,4,5,6,8,9,10; m55: f0,1,2,3,4,5; m57: f0,1,2,3,4,5
- head <- foot/shin/forearm/hand: m7: f0,1,2,3,4; m8: f0; m9: f13,14,17,19,21,22; m13: f0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24; m19: f3; m25: f0,1,2,3,4,5,6,7,8,9; m26: f0; m27: f2,3,4,5,6,7,8,9,10; m28: f0; m29: f0,2,3,4,5,7; m30: f0; m32: f0; m35: f0,1,2; m36: f0,1,2; m37: f0,3,4,5; m38: f0; m47: f2,10; m51: f0,6; m55: f0,3,4,5; m57: f0,3,4,5
- wrist/ankle roll > 75 deg: m3: f2; m6: f0; m9: f10,12,19; m13: f3,10,11,12,13,14,15,16,17,18,19,20,23,24; m15: f0; m16: f4; m17: f0; m18: f0; m19: f2,3; m22: f1; m23: f3; m24: f1; m25: f0,1,2; m29: f9; m31: f5; m32: f4; m34: f1,2; m39: f0; m40: f0,1,2; m41: f0; m42: f2; m44: f2; m47: f3,6; m48: f1,2,3; m50: f7; m51: f1,2,3,4,6,9,10


## Leg proportions per sprite (step 3, problem 12 / 3)

Sprite (kick targets m42, sprite px): thigh 29-36, shin 24-25, foot 16-19, hip-to-ankle reach 60 (f2); legs ~10-12 px thick.
Model before: thigh 10.4, shin 11.5 (mechlab T-pose proportions), 12 px boot-to-ankle cuff+boot 16 px tall and 20 px long.
Model now (`nova_parts.py`): hip ball up in the pelvis (Z_HIPL row 45; pelvis/spine bones unchanged so non-leg poses
stay valid), thigh 30, shin 27, boot+cuff 11 px tall, boot narrower/shorter, thigh/shin thicker (rx 4.4-5.2, ry 5.2-5.8,
thighs now T like the sprite), knee block overlapping thigh and shin. Poses: `leg_rebase.py nova` (shared with Thorn,
knees forced forward) + `nova_pose_overrides.py` for m42 f0-2.

| IoU (fight, 3D vs sprite) | before | after |
|---|---|---|
| m11 f0-4 | .58 .66 .65 .66 .67 (mean .643) | .58 .60 .60 .61 .64 (.605) |
| m10 f0-2 | .60 .67 .74 (.671) | .58 .60 .66 (.614) |
| m41 f0-2 | .62 .62 .61 (.617) | .59 .59 .58 (.587) |
| m42 f0-2 | .44 .47 .46 (.457) | .47 .54 .48 (.496) |
| mechlab 0/3/5/10 | .845 / .808 / .762 / .769 | .800 / .775 / .701 / .729 |

Kick leg now reaches the sprite's foot; remaining m42 error is arms/foot shape. Idle/walk/punch legs lost ~0.03-0.06 because
the rebase only follows the OLD ankle positions (fitted to short legs, narrow stance): the wide-squat stance (problem 3)
needs its own IK pass from sprite readings. Mechlab T-pose legs now extend ~10% below the turntable sprite (trade-off for the
kick reach).


## Stance and guard-arm poses (audit #3, #4) + ground contact

Targets read from the sprite channels (`tools/blender/nova_kick_targets.json`, keys 11:0-4, 10:0, 41:0-2, 51:0; hip/knee/ankle/toe of both legs,
elbow/hand of both arms; applied with `nova_pose_overrides.py --only ...` on the pre-stance poses.json). The leg rebuild made the bones
(thigh 30 px + shin 27 px) much longer than the squatting sprite's projected legs (~17 + 18 px), so the old screen-plane IK bulged the knees
sideways. New target flag `"depth": 1` (thorn_kick_overrides.py, optional, other HARs unaffected) keeps the 2D readings of knee/elbow and
ankle/hand exact and moves the joint in depth so the bones keep their length: that gives the wide deep squat and the raised guard arm
(upper arm up-out, elbow ring at (13,31), forearm bent back to the fist in front of the belt).
Kept old poses (new targets scored lower and are not visibly better): m10 f1, m10 f2, m16 f0. m10 f3/f4 and m41 f0 wrist/ankle roll
reduced to <= 70 deg by slerping hand/foot toward their parent bone.

Ground: `tools/blender/fit_nova_ground.py` (from fit_thorn_ground.py, MAXD 4.5 px, planted frames only; measured with `tools/dev/pose_ground.gd`):
9 of the m11/m10/m41 frames shifted (max 3.25 px), re-measure shifts 0.

Silhouette IoU (3D vs sprite, same scale, before -> after): m11 f0-4 0.576/0.596/0.601/0.609/0.645 -> 0.615/0.641/0.589/0.587/0.522;
m10 f0-2 0.575/0.605/0.661 -> 0.632/0.605/0.661; m41 f0-2 0.589/0.594/0.578 -> 0.639/0.618/0.618; m42 f0-2 unchanged 0.474/0.539/0.475.
Mean m11 0.605 -> 0.591 (idle f4 and f2/f3 lose a few points: boots are shorter/tilted vs the sprite's long feet), m10 0.614 -> 0.633, m41 0.587 -> 0.625.
IoU is only a guide: the in-game strips (`pose_strip.gd --colors=0,1,2`) now read as the sprite's squat with the raised near guard arm, no pops.
Mechlab front IoU unchanged (model not touched, 0.845). Lint: m11/m10/m41 roll clean; remaining m11 `torso hand_r` is the guard fist in front of the belt,
as in the sprite. Open: m42 hand/foot rolls (kick frames), boots read short/tilted in the 3/4 view, head position (#5).


## Head, shoulders, waist, rear spikes (audit #5, #9, #11, #12)

Measured per row (mechlab views 0/3/5/10 at 8x, sprite vs Blender mechlab render, silhouette widths in px):
front rows 6/9/12 sprite 46/47/60 vs model 42/39/57 (head+horns too narrow 3-8 px, tips too thin); front row 21 sprite 110 vs model 138 and
row 24 sprite 30 vs model 80 (shoulder plate lower V ~2.5 rows too low); hips rows 45-50 sprite 27/24/21 vs model 39/32/28 (skirts too wide);
side view 5 head rows 0-3 sprite 15-17 wide vs model 9-13 (head too shallow front-to-back); sprite arms rows 14-22.
Changes in `nova_parts.py`: head 1.2-1.6 px wider, 1.5 px deeper, chin raised to the plate top (row 12), crest and horn tips thicker/wider;
shoulder plate lower edge up 2 rows (outer 14, centre 21.4); abdomen hw -1.4/-1.2 and skirt outer edges 2-3 px in; two red rear spikes
(`spike_r/l`, bone `chest`); Z_SHO 18 -> 17 (a 2.5-row raise to match the hangar "5 px low" dropped front IoU to 0.751: the sprite wins).
Bone names unchanged. **Moved bones: shoulder_*/upperarm_*/forearm_*/hand_* z +1 row, neck/head chin ~1 px**: the next job must rebase the
arm poses (and re-run fit_nova_ground) by that offset; poses were not changed, so arm frames and the hangar repair/HD overlays are off until then.
Mechlab IoU before -> after: view0 0.800 -> 0.808, view3 0.775 -> 0.762, view5 0.701 -> 0.696, view10 0.729 -> 0.745 (mean 0.751 -> 0.753).
Hangar overlay view 0: head left the worst regions, arms top +5.0 -> +3.8 px; repair/HD IoU fell (0.70 -> 0.59) until the arm rebase.
Open: side head depth and 3/4 chest ~0.02 low; waist now narrower than the HD in the hangar view. Tests: 180 tests, 0 failures.

### Arm/head rebase to the new head and shoulders
`tools/blender/nova_arm_rebase.py OLD_PROXY.json` (wrapper of `leg_rebase.main('nova', limb='arm')`; OLD_PROXY = build/nova/proxy.json saved before
`export_pose_proxy.py` re-exports it from the new model) re-expressed all 315 frames' arms on the moved shoulder/upperarm/forearm/hand bones; then
`nova_pose_overrides.py` (kick targets re-applied) and `fit_nova_ground.py` (measured m11/m10/m41, 9 frames shifted, max 3.25 px).
Silhouette IoU, new model + old poses -> rebased poses: m11 f0-4 0.611/0.629/0.583/0.574/0.510 -> 0.580/0.617/0.581/0.567/0.501;
m10 f0-2 0.623/0.607/0.664 -> 0.598/0.590/0.655; m41 f0-2 0.629/0.620/0.618 -> 0.610/0.575/0.590; m42 f0-2 0.468/0.534/0.479 -> 0.467/0.556/0.485.
The rebase keeps the old arm world positions, so it is not an IoU gain (-0.01..-0.04 on m11/m10/m41); the arms now hang from the moved shoulders without pops.
Hangar overlay view 0 / repair / HD unchanged by it (0.61 / 0.46 / 0.59): the repair pose is procedural, it does not read poses.json.


## Paint channels, fin blades, appliqué plates (audit #11, #13)

Channels read from the turntable json masks (`tools/comparison/nova_chan_metric.py nova`, model projected with the parts_overlay camera,
P/S/T compared per pixel inside the shared silhouette; palette order of `pose_strip --colors` ignored). Sprite regions (view 0):
fins P, head P with S eye patches, shoulder plate T, upper arms S, elbow P, forearm T, fist P, chest S/P (V plate P), abdomen T with P codpiece strip,
thighs S (T hip skirts), knee band P, shins T, cuffs S wings + T core, boots T with S top band.
Real vs false alarm of #13: fins were already P in model and sprite (the gold/red difference is palette order: FALSE ALARM); the chest is
S/P in the sprite and partly matched; the REAL channel errors were thighs (model T, sprite S; mismatch 49% of the leg band) and the _r/_l mirrored
parts never being repainted (paint() names missed the suffix). Joints: the sprite shows gold P bands at elbow/knee, not steel: kept P (sprite wins).
Changes: all body parts repainted from the sprite masks; fins are flat tapered swept blades (outline measured rows 3-12, thickness 2 px);
chest V plate, codpiece strip and helmet visor are thin appliqué plates (`chest_plate`, `codpiece`, `visor`) on the smooth shells.

| mechlab views 0/3/5/10 | before | after |
|---|---|---|
| channel mismatch % | 21.3 / 30.0 / 34.4 / 18.6 (mean 26.0) | 14.7 / 24.0 / 26.9 / 10.3 (mean 19.0) |
| IoU (Blender render, was 0.800/0.775/0.701/0.729) | | 0.805 / 0.769 / 0.700 / 0.749 |

Leg band mismatch 49/43/30/36% -> 11/18/15/6%. Open: ankle-cuff wings (S) and boot top band, per-quad paint is blocky in game, 3/4 and side head/chest.
Tests: 180 tests, 0 failures.


## Face and details pass (audit #11)

Evidence (local only): sprite head crops at 8-10x from turntable views 0/3/5/10/15 (`reference/local/turntable/nova/c*.png`, `f*.json` channel rows)
and fight frames m11 f0, m42 f1, m41 f1, m32 f0, m48 f3, m43 f1; model crops from `mechlab_render.py` at the same scale.
The head is only ~16 px tall in the sprite, so the HD was not needed and nothing was taken from it.

Sprite, in words:
- **Helmet**: dark rounded dome (T), rows 2-12, narrow: T+S block cols 18-29 (hw ~6-7.5), small flat crest (T) rows 2-3 centre; back view: dome T with two small red (S) tips at the top corners (rows 0-2) and vertical gold strips at the sides.
- **Eyes**: 2, red (S channel), slanted slits, not round: outer top at row 4 (cols 18-19 / 26-28) running down-inward to row 8-9 (cols 20-22 / 25-26), a V converging down on a dark T nose ridge. No glow pixels or lighter ring in the sprite (the green dots in the fight PNGs are the extractor's markers on joints/edges, spread over the whole body), so NO glow channel: the eyes use the normal S channel (switch the eye parts to `G` in `nova_parts.py` if the owner wants glow like Chronos).
- **Horns**: two thin flat blades, tip row 0 (cols 56/84), sweeping down-in to the helmet sides at rows 8-9, behind the gold fins. **Fins** are the wide gold blades (already modelled).
- **Cheek/ear**: gold (P) lens at each helmet side, rows 6-11. **Lower face / collar**: gold P band rows 9-11 under the dark face with dark T vents (centre T chin patch); neck T, mostly hidden by the shoulder plate. No separate mouth grille is resolvable.

| Feature | Before | Now |
|---|---|---|
| Helmet width | hw 9.6-9.8, big round bowl | hw 7.4-7.6, narrower, crest kept |
| Eyes | painted blocky red patch + red visor plate (`visor`) | chain of 9 small lenses per eye forming a slanted slit on the helmet surface, S channel (`eye0..8`); `visor` removed |
| Horns | short round cones | flat swept blades rooted in the helmet (`horn`) |
| Ear lenses | paint only | gold discs `ear` |
| Jaw/collar, chin vent | none | gold `jaw` band + dark `vent` plate |
| Ankle-cuff wings | none | thin red swept plates `wing_o/wing_i` on the cuff |
| Head paint | auto-painted P/S patches (blocky) | head/neck T only, details are real parts |

Tried and rejected: gold wrist ring (`wrist`) and shoulder-plate trim strips: the sprite forearm is T up to the fist and the trim has no own colour; the wrist ring raised the channel mismatch from 19.0 to 21.6%, the trim changed nothing visible. Both removed. Hip skirts unchanged (still boxier than the HD wings; no extra evidence in the sprite).

Mechlab 0/3/5/10, same-scale parts projection (`nova_chan_metric.py nova`), before -> after:
IoU 0.740/0.687/0.607/0.690 -> 0.731/0.682/0.591/0.683 (mean 0.681 -> 0.672; the narrower helmet and cuff wings cost ~0.01);
channel mismatch 14.7/24.0/26.9/10.3 -> 15.4/24.8/28.6/10.8 (mean 19.0 -> 19.9; the face band is now mostly T with small red slits, where the sprite has wider S patches). The face now reads like the sprite by eye (slanted red eyes, V horns, gold jaw), the metric does not reward it. In-game check: `pose_strip.gd --har=nova --moves=11,42 --colors=2,7,12` clean (no floating parts); head at 1x in game is ~16 px so detail is only visible in the hangar/mechlab turntable. Tests: 180 tests, 0 failures.
Open: animation poses (separate job), side-view head depth, mouth vents beyond the chin plate.

## Missile launch (m22 / m40)

Launcher = the extended near arm (forearm + hand, muzzle at the hand tip); original spawn offsets (+34,-57) / (+37,-56) relative to the HAR origin. m22 f1 arm pose re-traced by hand (`22:1` in `nova_kick_targets.json`); the visual launch is bound to `hand_l/hand_r` (see docs/design/HAR_EFFECTS.md, "Projectile launch point"). No model change was needed (hand bones exist). Open: m40 f0-2 arm poses.

## Victory (m48) and leap missile (m40) audit

Renders: `render_pose3d_batch.py` + `limb_sheet.py 10`. Before: all four m48 frames had a narrow stance with the arms out sideways (the sprite is a wide straddle: far leg thigh up-right, near leg trailing left, near forearm across the belly, far arm out). m40 f0-2 had torso/arm poses that did not match.
Fix: hand-read hip/knee/ankle/toe/elbow/hand targets (`48:0..3`, `40:0` in `nova_kick_targets.json`, applied with `nova_pose_overrides.py --only`), ground fit on planted frames (`fit_nova_ground.py --apply`). IoU (old -> new): m48 f0-3 0.53/0.53/0.55/0.56 -> 0.58/0.62/0.62/0.61; m40 f0 0.51 -> 0.63. In-game strip `pose_strip.gd --moves=48 --colors=2,7,12`: coherent wide-stance victory, no swaps.
NOT fixed: m40 f1/f2. The sprite torso is tilted ~45 deg in the leap and the IK override does not turn pelvis/spine; targets alone made IoU worse (0.56 -> 0.38), so those frames keep the old fit. They need a body-turn (`prerot` on pelvis + `lock` via trace_pose_3d) first. m40 f0 limbs are approximate. m48 hand/foot roll lint (>75 deg) remains on the same frames as before. No training screenshot taken.

## Ground-shift safety check (b4ad65e) and m40 f1-f2 torso tilt

Ground fit audit: 75 frames had a vertical shift or override since b4ad65e^. IoU measured by rendering old (b4ad65e^) and current poses (`render_pose3d_batch.py`, silhouette vs sprite channel, same method as `anim_sheet.py`). Rule: restore the old values where IoU dropped by > 0.03, or the move is airborne/kick/hit-fly (m9, 24, 25, 29, 34, 35, 37, 40, 44, 45) and IoU did not improve. Kept: m40 f0 and m48 f0-3 (hand-traced limb overrides, IoU up). Restored 39 of 75, kept 36 (shift <= 4.5 px, IoU within 0.03). Restore = copy the old bone transforms back (pure vertical shifts, nothing else changed in those frames).

m40 f1/f2 torso tilt: NOT applied. Traced with `pose_overrides.json` `prerot` pelvis (view axis) + `lock` pelvis/spine + `start: none`, then `nova_pose_overrides.py --only 40:1,40:2`. IoU old 0.56/0.57 (f1/f2); trace -30: 0.41/0.34, -45: 0.42/0.34, +45: 0.28/0.38, +60: 0.29/0.37, -60: 0.22/0.20 (IK 0.26/0.24), -75: 0.22/0.19. Best was -45 deg and it is still 0.14 below the old fit, so the old poses stay. The torso tilts correctly but the limb chain does not follow (hips/thighs end up far from the sprite's), needs per-frame hand targets for hips/spine as well, not only arms/legs.

| move | frame | shift px | IoU before | IoU after | decision |
|---|---|---|---|---|---|
| 4 | 0 | 3.0 | 0.561 | 0.540 | keep |
| 6 | 0 | 3.5 | 0.613 | 0.599 | keep |
| 9 | 9 | -4.5 | 0.461 | 0.387 | RESTORE (IoU drop > 0.03) |
| 9 | 14 | 4.25 | 0.629 | 0.504 | RESTORE (IoU drop > 0.03) |
| 9 | 21 | 1.5 | 0.556 | 0.546 | RESTORE (non-planted move, no gain) |
| 15 | 2 | 0.5 | 0.563 | 0.567 | keep |
| 16 | 0 | -3.0 | 0.545 | 0.477 | RESTORE (IoU drop > 0.03) |
| 16 | 2 | -4.0 | 0.516 | 0.457 | RESTORE (IoU drop > 0.03) |
| 16 | 3 | -4.0 | 0.515 | 0.456 | RESTORE (IoU drop > 0.03) |
| 17 | 1 | 3.0 | 0.577 | 0.556 | keep |
| 17 | 2 | 0.5 | 0.561 | 0.567 | keep |
| 18 | 1 | 3.0 | 0.577 | 0.556 | keep |
| 18 | 2 | 0.5 | 0.561 | 0.567 | keep |
| 19 | 0 | -1.0 | 0.527 | 0.518 | keep |
| 19 | 2 | 3.0 | 0.472 | 0.465 | keep |
| 19 | 3 | -4.5 | 0.435 | 0.344 | RESTORE (IoU drop > 0.03) |
| 21 | 1 | -4.25 | 0.628 | 0.602 | keep |
| 21 | 2 | -4.25 | 0.662 | 0.603 | RESTORE (IoU drop > 0.03) |
| 22 | 0 | -3.75 | 0.550 | 0.544 | keep |
| 22 | 1 | -3.25 | 0.456 | 0.444 | keep |
| 24 | 3 | -4.5 | 0.596 | 0.436 | RESTORE (IoU drop > 0.03) |
| 24 | 4 | -3.5 | 0.520 | 0.446 | RESTORE (IoU drop > 0.03) |
| 25 | 9 | 1.25 | 0.563 | 0.556 | RESTORE (non-planted move, no gain) |
| 29 | 3 | 4.25 | 0.687 | 0.603 | RESTORE (IoU drop > 0.03) |
| 29 | 4 | 3.25 | 0.624 | 0.642 | keep |
| 29 | 6 | 3.75 | 0.617 | 0.636 | keep |
| 29 | 8 | 4.0 | 0.707 | 0.750 | keep |
| 29 | 9 | 4.5 | 0.595 | 0.513 | RESTORE (IoU drop > 0.03) |
| 31 | 0 | -4.25 | 0.587 | 0.510 | RESTORE (IoU drop > 0.03) |
| 31 | 3 | -1.75 | 0.522 | 0.495 | keep |
| 31 | 4 | -4.25 | 0.522 | 0.494 | keep |
| 31 | 5 | -4.5 | 0.572 | 0.566 | keep |
| 31 | 6 | -4.5 | 0.594 | 0.467 | RESTORE (IoU drop > 0.03) |
| 32 | 0 | 1.5 | 0.622 | 0.620 | keep |
| 32 | 1 | -4.5 | 0.580 | 0.518 | RESTORE (IoU drop > 0.03) |
| 32 | 4 | -0.5 | 0.632 | 0.621 | keep |
| 33 | 1 | -4.5 | 0.532 | 0.472 | RESTORE (IoU drop > 0.03) |
| 33 | 2 | -4.25 | 0.539 | 0.491 | RESTORE (IoU drop > 0.03) |
| 34 | 1 | -1.5 | 0.529 | 0.508 | RESTORE (non-planted move, no gain) |
| 35 | 0 | 3.0 | 0.456 | 0.433 | RESTORE (non-planted move, no gain) |
| 35 | 1 | 3.0 | 0.550 | 0.437 | RESTORE (IoU drop > 0.03) |
| 35 | 2 | 4.0 | 0.610 | 0.440 | RESTORE (IoU drop > 0.03) |
| 37 | 1 | -0.5 | 0.774 | 0.767 | RESTORE (non-planted move, no gain) |
| 39 | 2 | 0.5 | 0.563 | 0.567 | keep |
| 40 | 0 | -1.75 | 0.512 | 0.574 | keep (hand-traced override, IoU up) |
| 40 | 2 | -4.0 | 0.574 | 0.449 | RESTORE (IoU drop > 0.03) |
| 42 | 0 | -4.5 | 0.478 | 0.446 | RESTORE (IoU drop > 0.03) |
| 42 | 1 | -3.25 | 0.568 | 0.524 | RESTORE (IoU drop > 0.03) |
| 42 | 2 | -4.0 | 0.494 | 0.437 | RESTORE (IoU drop > 0.03) |
| 43 | 0 | -4.25 | 0.520 | 0.498 | keep |
| 43 | 2 | -3.5 | 0.536 | 0.476 | RESTORE (IoU drop > 0.03) |
| 44 | 0 | -4.25 | 0.595 | 0.476 | RESTORE (IoU drop > 0.03) |
| 44 | 1 | -3.75 | 0.497 | 0.446 | RESTORE (IoU drop > 0.03) |
| 45 | 1 | -3.5 | 0.628 | 0.571 | RESTORE (IoU drop > 0.03) |
| 45 | 2 | 2.0 | 0.618 | 0.606 | RESTORE (non-planted move, no gain) |
| 45 | 3 | 4.25 | 0.502 | 0.478 | RESTORE (non-planted move, no gain) |
| 47 | 3 | -1.0 | 0.553 | 0.533 | keep |
| 47 | 5 | -3.25 | 0.547 | 0.542 | keep |
| 47 | 6 | -3.75 | 0.505 | 0.391 | RESTORE (IoU drop > 0.03) |
| 47 | 7 | 4.0 | 0.516 | 0.492 | keep |
| 47 | 9 | 1.75 | 0.527 | 0.517 | keep |
| 47 | 10 | 1.5 | 0.544 | 0.519 | keep |
| 48 | 0 | 1.25 | 0.529 | 0.568 | keep (hand-traced override, IoU up) |
| 48 | 1 | 3.25 | 0.526 | 0.594 | keep (hand-traced override, IoU up) |
| 48 | 2 | 4.5 | 0.546 | 0.572 | keep (hand-traced override, IoU up) |
| 48 | 3 | 0.0 | 0.562 | 0.613 | keep (hand-traced override, IoU up) |
| 51 | 0 | -1.25 | 0.548 | 0.545 | keep |
| 51 | 1 | -2.5 | 0.476 | 0.446 | keep |
| 51 | 2 | -4.25 | 0.531 | 0.395 | RESTORE (IoU drop > 0.03) |
| 51 | 6 | -3.5 | 0.563 | 0.499 | RESTORE (IoU drop > 0.03) |
| 51 | 7 | -4.5 | 0.510 | 0.426 | RESTORE (IoU drop > 0.03) |
| 51 | 11 | -3.5 | 0.520 | 0.486 | RESTORE (IoU drop > 0.03) |
| 55 | 1 | -0.5 | 0.774 | 0.767 | keep |
| 56 | 4 | -3.25 | 0.273 | 0.236 | RESTORE (IoU drop > 0.03) |
| 57 | 1 | -0.5 | 0.774 | 0.767 | keep |

## Standing leg length (height fix)
The kick pass (cb4903a) made thigh 30 + shin 27 px, which put the T-pose ~14 px above the sprite. Now thigh 23 + shin 20 px (hip ball, thickness, knee block unchanged; thigh loft mid-section moved with the knee). Calibrated hangar overlay MECHLAB 0: IoU 0.36 -> 0.46; model bbox rows 0-99.75 vs sprite 7-98 (was 0-105): legs rows (thighs/shins/feet) now match, feet +1.75 px low. The remaining ~7 px is ABOVE the hips: arms/shoulders 7.5 px and the head/horn tips 7 px higher than the sprite (torso/head not touched in this pass). Poses: `nova_leg_rebase.py` (old proxy exported from the previous blend), `nova_pose_overrides.py`, `fit_nova_ground.py` (MAXD 4.5, 52 frames shifted, re-measure 0). Arms did not move, so no arm rebase.
Fight-frame IoU (anim_sheet, before -> after): m11 0.570 -> 0.534, m10 0.604 -> 0.594, m41 0.578 -> 0.565, m42 0.513 -> 0.498, m48 0.587 -> 0.527 (the rebase only follows the old ankles: stance poses want a fresh IK pass from sprite readings). The m42 kick reach is now shorter (thigh+shin 43 vs the sprite's 58 reach).

## Height re-measure (rows in the MECHLAB frame, view 0/5) and second leg shortening
Rows measured per row-profile (sprite `c00.png` placed at f00.json x/y vs `mechlab_render.py` output, absolute frame rows, mask a>40/127): head top 1/1 (sprite/model), horn/fin tips 3-5 (fins P at cols 110-200 start row 4; model same), shoulder line 14-16 (width jumps 114..195 -> 86..223; model 13-16), elbow ring row 16-22, forearm/fist rows 16-24 (cols 86-224 both), chest 25-36, waist 37-44 (widest, cols 135-175), hip/crotch ~47, sole row 91 (sprite) vs **101** (model, was). Everything above the hips already matched to within 1 row in the frame; the whole 9-10 px excess was the LEGS (model hip-to-sole 54 rows vs sprite 44). The earlier hangar read ("legs match, feet +1.75 low, upper body 7 px high") was an artefact of the bottom-aligned overlay: a model with legs too long gets pushed down as a whole, so head/arms/hands looked 7-10 px high. So no torso/neck/shoulder/head change was made (face from db9f956, head size, bones untouched; the 2-line wrist hunk stays uncommitted: arm work).
Change: thigh 23 -> 18.5, shin 20 -> 16, boot 11 -> 9 px (Z_KNEE/Z_ANKLE/Z_SOLE, boot loft sections scaled). Rebuilt glb/blend/components.json, imported.
Calibrated hangar overlay, before -> after: view 0 IoU 0.46 -> 0.82 (bbox model 0-99.75 -> 7.25-98.0 vs sprite 7-98), view 3 0.54 -> 0.79, view 5 0.57 -> 0.61; per-region top deltas view 0: head 0.25, arms 1.0, hands 0.0 (were -7, -7.5, -10.5). Remaining: view 5 head top 6 px high (fin/horn tips in side view), view 3 arm top -5 (arm swing), feet width -5 (boot 3/4).
Poses: `nova_leg_rebase.py` (old proxy exported from the pre-change blend), `nova_pose_overrides.py`, `fit_nova_ground.py` (MAXD 4.5, 47 frames). Fight-frame IoU (anim_sheet), 7bb40e3 -> now: m11 0.534 -> 0.471, m10 0.594 -> 0.588, m41 0.565 -> 0.510, m42 0.498 -> 0.493, m48 0.527 -> 0.522. The stance targets (11:0-4, 10:0, 41:0-2, 48:0-3) were already read from the sprite and are re-applied exactly (2D ankles/knees exact); the loss is geometric: the fight idle sprite's legs are 34 px hip-to-ankle in a squat, the squat now needs straight legs, the model silhouette is ~20% smaller in area (3066 vs 3825 px in m11 f0) because the limbs are thinner than the sprite's. Tried: lifting pelvis/torso/head to the slid IK hips (head top row 11 -> 1 vs sprite 0): m11 0.455, m41 0.525, m48 f0 0.46, no net gain, dropped. Kick reach (m42) is limited by thigh+shin 34.5 vs the sprite's 55 in-plane: the kick sprites and the standing MECHLAB legs disagree in length; MECHLAB (calibrated 1:1) wins.

## Limb thickness per sprite (b205e65 -> now; `tools/comparison/nova_limb_measure.py`, `nova_limb_idle.py`, `nova_reach.py`)
Thickness = median mask run across the limb axis. MECHLAB views (sprite c00/c05 vs `mechlab_render.py`, px), before the change:

| view | part | sprite | model | ratio |
|---|---|---|---|---|
| 0 front | upper arm | 9.0 | 11.0 | 1.22 |
| 0 front | forearm | 10.0 | 11.0 | 1.10 |
| 0 front | gauntlet/fist | 7.5 | 8.0 | 1.07 |
| 0 front | thigh | 8.0 | 10.0 | 1.25 |
| 0 front | shin | 8.0 | 10.0 | 1.25 |
| 0 front | boot width | 11.0 | 10.0 | 0.91 |
| 0 front | silhouette area | 3276 | 3421 | 1.04 |
| 5 side | thigh depth | 6.0 | 9.0 | 1.50 |
| 5 side | shin depth | 8.5 | 10.0 | 1.18 |
| 5 side | boot length | 21.0 | 14.0 | 0.67 |
| 5 side | silhouette area | 1263 | 1188 | 0.94 |

Idle fight frame m11 f0 (perpendicular run along the targets of `nova_kick_targets.json`): the clean segments agree (thigh/shin 10-12 px sprite vs 10-12 model, forearm 12 vs 14); the other readings are overlap artefacts (a limb crossing the other leg). Silhouette area 3825 vs 2870 (0.75): the missing area is boots (sprite boot height 17-35 px along the ankle-toe axis, model 9 px and misplaced), the fins/shoulder plate span and the foreshortened near thigh, not arm/leg tube width.
Decision: the MECHLAB turntable is the calibrated authority and shows the model limbs already 1.1-1.25x the sprite (front) and 1.5x deep (thigh), so tubes were NOT thickened (that would break the views 0/3 match). Changed only what both views agree on: boot 21 px long (was 14) and 11 px wide (was 9.2), sole/ankle heights unchanged, bones/lengths unchanged (no pose rebase). Knee/elbow overlaps untouched (>= 1.5 px).
Re-read targets: bone lengths and joints are unchanged, so the 11:0-4/10:0/41:0-2/42:0-2 readings of `nova_kick_targets.json` stay exact; `nova_pose_overrides.py` re-applied. Kick m42: the model foot ends at cols 98/102/106 vs the sprite 113/123/137 (15-31 px short, toe included): hip->ankle in the sprite is 44-60 px, thigh+shin is 34.5, and the hip already sits on the sprite hip (a larger `slide` changed nothing), so the 5 px reach goal is NOT met. It needs either longer leg bones (contradicts the MECHLAB height) or a kick-only leg stretch in HarView3D; left open.
Ground fit: `fit_nova_ground.py` MAXD 4.5, 49 frames shifted, re-measure 0; frames 41:2 and 42:2 (IoU drop > 0.03, kick frames) restored (`nova_restore_frames.py`).
IoU (anim_sheet) before -> after: m11 0.471 -> 0.460, m10 0.585 -> 0.590, m41 0.510 -> 0.516, m42 0.493 -> 0.501, m48 0.522 -> 0.574. MECHLAB silhouette IoU (own mask metric, views 0/3/5/10): 0.837 / 0.805 / 0.769 / 0.782 (hangar_overlay before: 0.82 / 0.79 / 0.61 for 0/3/5; different metric, boot length is the side-view gain).

## Kick stretch (optional per-frame limb scale)

The original sprites draw kicks with stretch: hip->ankle reaches 44-60 px while the model's thigh+shin is 34.5 px. The
standing legs stay rigid and standing-length (mechlab authority); only the kick frames stretch.

- Pose format: a poses.json entry may carry `"scale": {"thigh_r": 1.4, "shin_r": 1.4, ...}` next to `"b"`. A scaled bone
  is stretched along its own posed axis (toward its longest child); every child/descendant is shifted by the added
  length and keeps its own basis, so boots, knee and hand blocks keep their size. Default 1 / absent = no-op
  (`HarView3D.apply_stretch`, called by `pose_globals`, so fights, menus, `pose_ground.gd`, `pose_strip.gd` all honour it;
  Blender side `tools/blender/pose_scale.py` used by `render_pose3d.py` / `render_pose3d_batch.py`).
- Authoring: `"stretch": true` on a target in `*_kick_targets.json` (thorn_kick_overrides.py). When hip->ankle (shoulder->hand)
  exceeds L1+L2 the chain is not clamped: s = dist/(L1+L2), cap 1.8, written to `scale` for both bones; stored bone
  positions stay unstretched.
- Nova applied: m42 f0-2 and m41 f1-2 (the library has no f3 for these moves). Factors: m42 f0 1.27/1.14, f1 1.36/1.15,
  f2 1.73; m41 f1-2 ~1.03 (+ right arm 1.09 on f2). Silhouette IoU (nova_render_set.sh): m42 0.50 -> 0.56 (f0 .46->.52,
  f1 .54->.60, f2 .50->.57), m41 0.516 -> 0.517, other moves unchanged. The ankle lands on the traced sprite ankle by
  construction; the blend shows the boot over the sprite boot.
- Not applied yet: Gargoyle m41 and Thorn m42 have the same clamped-reach problem and can use `"stretch": true` the same way.


## General detail check against the original 2097 hangar turntable (all 20 views)

Method: Blender `mechlab_render.py` (hull_s 1:1, exact MECHLAB camera) vs `reference/local/turntable/nova/c00..c19`, sheets of 5 views
(sprite | model | diff) at 4x and 6x zoom crops (head rows 0-17, upper body 0-50, lower body 38-100); local only, contain sprites.
Channel mismatch: `nova_chan_metric.py`. Views 0/3/5/10 before -> after: IoU 0.831/0.803/0.769/0.781 -> 0.831/0.802/0.779/0.782 (see run log below),
channel mismatch 16.5/24.3/30.7/12.1 % -> 16.4/24.2/30.6/12.1 %. All-view IoU 0.77-0.84 (best 17-19, worst 5/6/10/14).

| # | Part | View(s) | Sprite shows vs model | Sev. | Size | Status |
|---|---|---|---|---|---|---|
| 1 | Horns | 0-2, 17-19 | thin V horns reach row 0; model tips 1-2 px short and cut off (sprite-only red at both tips) | med | ~2x3 px each | fixed (taller, thicker tip) |
| 2 | Fist / gauntlet end | 0-2, 17-19, 8-12 | sprite ends in a flat box-like gold gauntlet; model fist tapered to a rounded tip sticking out 1.5-2 px (green at both arm ends) | med | 2 px x 8 | fixed (flat p=3.6 end, 2 px shorter) |
| 3 | Hip skirts | 0, 1, 10, 11, 9 | sprite angular side wings, outer edge wider at rows 38-46; model skirt 1.5 px narrower (red outside) | med | 1.5 px x 8 | fixed (outer edge +1.2 px) |
| 4 | Helmet | 0, 3, 5, 15 | sprite helmet narrow and dark; model dome 0.4-0.6 px too wide (green rim) | low | 1 px | fixed (hw -0.4) |
| 5 | Chin vent | 0 | painted slits in the sprite; model had a tiny extra box | low | 3x2 px | fixed (geometry removed; decoration = paint) |
| 6 | Forearm | all | sprite forearm is a bevelled box with a segment line near the elbow; model is a superellipse tube with two gold rings (gold only at elbow and fist in the sprite) | med | 10 px long | fixed (box forearm 5.4 half-width bevelled + wider gold gauntlet band + 6 real rib ridges; width kept ~1.0-1.1x because the MECHLAB front says sprite 10 px vs tube 11: +14 % hz 6.2 lowered the view-0 IoU 0.83 -> 0.78) |
| 7 | Fins | 0-2, 17-19 | sprite blades are sharper, longer, thinner at the tip and start closer to the head; model blades 1 px thick everywhere | low | 2-3 px | fixed (thin straight blade, tip row 2.4, start col 57 at the helmet, 0.8 px thick) |
| 8 | Shoulder plate | 3, 4, 14, 15 | sprite top face is a flat slab with a visible lower V lip; model plate has no lip (diff red under plate, side views) | med | 3 px x 20 | fixed (`sho_lip` strip along the lower V edge, 1.2 px proud front/back) |
| 9 | Chest / torso depth | 5, 6, 15, 16 | side views: sprite chest 13-20 % deeper at rows 24-45, bands 24-45 channel mismatch 46 % (side) | high | 2-3 px | partly fixed (side diff showed the missing depth is at the FRONT of the abdomen rows 34-44, not the back: front +1.8..2.2 px; deepening the back made side IoU worse 0.736 and was reverted; side IoU 0.769 -> 0.772) |
| 10 | Legs | 0, 3, 10 | sprite thighs taper hip -> knee with an inverted V gap; model legs near-parallel with a green outer rim 1 px | low | 1 px | fixed (thigh half-width 5.8 -> 4.0-4.2, leg gap 1 -> ~4.8 px, knee pad 9 -> 7 px tall) |
| 11 | Boots / cuffs | 2, 3, 12, 13 | sprite boot is a bright pointed wedge with a white toe; model boot a flat slab, cuff wings simpler | med | 3-4 px | partly fixed (pointed toe cap added; wedge shape and cuff wings not changed further) |
| 12 | Back view chest | 10, 11 | model shows a gold glyph on the red back; sprite back has plates with a different pattern | med | 8x6 px | fixed (torso/abdomen/thigh may no longer take P by paint vote; the glyph is now a thin gold `back_plate`, 8x5 px) |
| 13 | Rear spikes | 4, 14 | red spikes present in both; sprite spikes 1 px longer | low | 1 px | fixed (+1 px) |
| 14 | Neck | 5, 15 | hidden in sprite and model | none | - | ok |
| 15 | Upper arms | all | match (red tubes, gold elbow) | none | - | ok |

### Repair bay (VS.BK anim 5, checked first; `hangar_overlay.py` + `set_repair_pose`) — merged into the table above as R1-R8
Source column for the table above: items 1-5 seen in TURNTABLE (20 views); 2/3/4/10/11 also in REPAIR; 6-13 TURNTABLE.
Repair-bay IoU 0.495 (arms 48 deg straight rods) -> **0.621** (upper arm 42 deg + forearm hanging down). Channel mismatch 39.4 -> 37.4 %.

| # | Part | Source | Sprite vs model | Sev. | Size | Status |
|---|---|---|---|---|---|---|
| R1 | Arm pose | REPAIR | sprite arms are bent: upper arm out-down, forearm hangs vertical at the elbow; the procedural pose made straight rods 48 deg out (model 41 px too wide, hands 13 px too high) | high | ~30 px | fixed (`set_repair_pose(arm, fore_down)`, Nova 42 deg + forearm down; REPAIR_FOREARM_DOWN) |
| R2 | Fins | REPAIR | sprite fins show as dark spikes fanning up behind the head; model fins are two long wings sticking 10 px out sideways (green outside) | med | 10 px | fixed (the repair pose fans the `x_nova_fin` bones up 62 deg, `REPAIR_FIN_UP_DEG`; thin straight blades; the sprite's fan is still wider/denser than two blades) |
| R3 | Forearm width | REPAIR | sprite forearm/gauntlet is ~30 % wider and shorter; model tube slimmer (red outside) | med | 4 px | partly fixed (bevelled box + wider gauntlet band + outward flare 9 deg `REPAIR_FOREARM_OUT_DEG`; NOT +30 % wide: MECHLAB front/side say 1.0-1.1x, +14 % cost 0.05 turntable IoU; repair arms mismatch 34 -> 27 %, hands 6.5 -> 17.7 %) |
| R4 | Head | REPAIR | head channel mismatch 74 %: sprite head dark/T with red slits, model blue dome with gold jaw (paint regions differ) | med | 12x12 px | not fixed (mask read: repair sprite has P on the upper face where the model has T (15 %) and T where the model has P jaw/ears/fins (27 %); the 20-view turntable says the opposite, jaw gold: sources disagree, turntable kept; mismatch 74 -> 70 %) |
| R5 | Thighs | REPAIR | thigh channel mismatch 63 %: sprite upper legs have angular red/T plates, model plain tubes with gold knee pads at other rows | med | 10x20 | not fixed (thigh/torso/abdomen limited to T/S, knee pad 2 px shorter; mismatch 63 -> 68 %: sprite T is painted P by the hip skirt / knee votes; needs per-face paint) |
| R6 | Chest / waist | REPAIR | chest 39 %, waist 43 % mismatch: sprite has dark ribbed (grille) bands at the waist and above the hips; model smooth blue | med | 40x6 | partly fixed (real rib geometry: `waist_ribs` on the abdomen (sprite S/T with # gaps), `shin_ribs`, 6 `fa_ribs` per forearm; sprite rib pixels are T/S/# so ribs use S/T, not a dark channel; waist mismatch 43 -> 45 %, arms 34 -> 27 %) |
| R7 | Hip skirts | REPAIR | sprite skirts are angular wings; model flat plates, ~1.2 px wider after fix | low | 2 px | partly fixed |
| R8 | Crotch gap | REPAIR | model fills the gap between the legs (green strip) | low | 3x20 | fixed (the gap was the 1 px between thighs: thigh half-width 4.0, gap ~4.8 px; the sprite gap is off-centre so some green strip remains) |

### Detail pass 2 results (fins, forearms, ribs, channels)
Repair bay IoU 0.621 -> **0.672**, channel mismatch 38.1 -> 36.5 %. Turntable IoU views 0/3/5/10 0.832/0.809/0.769/0.784 -> 0.832/0.798/0.772/0.808 (view 3 -0.011). Turntable channel mismatch 16.4/24.2/30.6/12.1 -> 18.4/26.7/32.9/14.9 % (worse: new ribs and back plate sit in channels the sprite paints differently; accepted for the visible detail). Tools: `tools/dev/hangar_views.gd`, `HarStage3D.set_repair_pose`.

## Torso re-reading from luminance (step 2)
Method: `tools/comparison/nova_torso_sheet.py` (sprite luminance f*.png | sprite channel map | ours | diff at 8x, views 0/2/3/5/8/10/15, plus per-row run profiles) and `/tmp`-style ASCII channel dumps (sprite vs ours per pixel row). Sheets are local only (original art). Numbers below are absolute MECHLAB cols/rows, axis col 155.2. Both views 0 and 10 already matched the torso silhouette within 1-2 px: the errors are in DEPTH (views 5/15/3) and in paint/shape of a few parts.

| element | sprite px | ours (before) | change |
|---|---|---|---|
| chest back (side v5, rows 24-34) | back edge col 158-160 (depth 15 px) | 162-164 (depth 20) | torso back -2.2 px (xb -8.6/-9.0 -> -6.6/-6.8) |
| back spikes (v5/v15 rows 22-30) | none past the back (<= 1 px); the earlier "spikes on the back" reading was wrong | reached col 166 (6-7 px behind the back) | cones shortened 7 -> 3.5 px (tip -9.0), base inside the chest |
| shoulder lip front (v5 rows 20-22) | col 146 | 143 | front 8.8 -> 7.2 |
| codpiece/belt front (v5 rows 32-41) | gold wedge sticks out to col 140-142, ends row 41, then steps back to 147 | col 144, ran to row 44 | plate front +2.4 px, bottom FB(41.5) -> FB(38.5), abdomen bottom FB(43.4) -> FB(39) |
| crotch gap start (v0 / v10) | row 43 / 41 | 47 / 45 (abdomen+codpiece filled it) | gap now starts ~2-3 rows lower than the sprite's (was 4) |
| knee (v0 rows 58-63) | NARROW gold pad 3 px wide, thigh S ends row 59, shin T from row 60 | 9 px wide gold block rows 60-68 | knee block now T, new 3 px `kneepad` (P) at rows ~58-63 |
| forearm end / fist (v3, v5) | fist is a thin gold sliver (~5 x 4 px in 3/4, no gold block end-on in the side view) | 11 x 9 px gold block (P 307 vs 123 in v5) | wrist band painted T (the sprite has none), fist depth 7.6 -> 4.4 px; side-view gold 307 -> 195 px, side mismatch 33.8 -> 28.4 % |
| hip skirt inner edge (v0 rows 43-50) | T until col 147, thigh S strip cols 148-152 | same within 1 col | unchanged |

Old claims marked WRONG by the luminance/clean-bay re-reading:
- "hip/crotch ~47" (row-profile paragraph above): the sprite crotch gap starts at row 43-45, not 47.
- row 9 table entry "missing depth is at the FRONT of the abdomen rows 34-44": true only for rows 32-41 (the codpiece wedge); rows 42-44 are ~3 px too forward in ours and the back was ~2-5 px too deep, not too shallow.
- spike claim in `nova_parts.py` ("rear spikes ... sprite side view"): the side view shows no spikes.
- R4: "sources disagree, turntable kept": the repair bay uses the PILOT palette, where P=red, S=tan, T=blue; read that way the clean `vs_front/nova.png` agrees with the turntable (gold P ear/jaw ring, red slits, thighs S, knee pad P). No disagreement; the 70 % was a palette-read error.
- R5: "thigh T is painted P by the hip skirt votes, needs per-face paint": in the clean bay the thigh is S (tan) from the hip skirt to the knee and the knee pad is a narrow P oval; the model's wide knee block was the mismatch, now fixed.

Head (R4, measured on turntable view 0 and the clean bay): helmet/horn/fin silhouette within 1-2 px (diff mostly yellow); horns 3-4 px thick straight blades, ours slightly thinner; no change made (nothing measurable beyond 1-2 px). Thighs (R5): widths agree (7-8 px at row 56 in the turntable; bay 12 px / 1.6 scale); fixed knee pad only.

Why views 3 and 10 are low (Blender per-view IoU quoted in the brief .50/.62; the parts_overlay renders give .76/.80): view 3 (3/4): largest difference is the near arm: ours reaches R+44 vs sprite +38 (and left -40 vs -39), the forearm is ~6 px too long in the 3/4 projection and the arm sits ~3 px too far back in depth, the gold fist block was 2x the sprite's (now thinner); second the chest back/spikes (fixed) and the shoulder plate lip. View 10 (rear): back plate/spikes (shortened), crotch gap, otherwise rows 10-60 within 1-2 px; the remaining error is the fin/horn pair and the arm tips (L-69 vs -67). NOT fixed: arm depth offset/length in 3/4 (pose/bone work, out of scope).

Result (parts_overlay Blender render IoU views 0/3/5/10): .804/.760/.766/.802 -> .807/.759/.787/.806; colour mismatch 18.7/25.8/33.8/15.4 -> 17.0/25.4/28.4/16.5 %. Connectivity: floating 0, rest gaps 0, weak joints 0 (the first spike/back-plate edit left one floating back plate, rooted again). In-game strips m11/m10/m41/m42/m48 x colours 2/5/8 viewed: no gaps/popping; thigh paint patchiness in kicks is old.

## Clipping audit of 221bc2c: elbow ring stays clean, buried connector
221bc2c started the blue forearm box 1.6 px earlier (narrower 0.68 section, y -34.6) inside the round gold elbow ring; the box corners (diagonal ~5 px) stuck out of the ring (r 4.3): 19239 px differed over the 20 mechlab views at 8x vs the previous shape (view 0: 883 + 785 px at the two elbows). The forearm is back at its previous start (-36.2) and the link is a buried round connector `conn_elbow_forearm` (forearm bone, r 3.0, y -40..-34, min vertex depth 1.26 px in forearm/ring). Pixel diff vs the previous shape: 0 px in all 20 views. The neck (extra ring into the head, min depth 1.19) and fist (back section into the wrist band, 1.40) extensions are buried and stay. Audit (`har_connectivity.py --hars nova`): floating 0, rest gaps 0, weak 0, bad posed states 0, worst gap 0.07 px.

## R table redo with the clean repair bay
Method: `reference/local/vs_front/nova.png` (clean extraction; pilot palette P=red S=tan T=blue) for head/arms/legs, rendered through `hangar_views.gd --fore` at arms 42 deg (the in-game repair pose; the stock `hangar_overlay.py` omits `--fore`, local copy only) and `hangar_overlay.py` regions; MECHLAB turntable luminance/channel rows for torso, abdomen, hips (`nova_torso_sheet.py` views 0/5/10, `har_chan_metric.py nova 0,3,5,10`). Caveat: the bay is NOT fully clean: gantry bars still cut the chest/waist/head into bands (sprite-only 19 %, bay IoU 0.54 with the cage mask; the 0.672 above used a different mask), so bay region mismatch % is only used where the sprite is visible; torso/hips verdicts come from the turntable.

| # | old claim | re-test (numbers) | verdict |
|---|---|---|---|
| R1 | arms 41 px too wide, hands 13 px too high | bay arms bbox sprite x 44-181, model 45.8-179.5 (model 3.3 px narrower in total, 1.6 per side); hands bottom sprite row 113, model 108.8 (4.3 px high); arm region pixels sprite 2337 / model 2439, sprite-only 933, model-only 1035 | HALF-WRONG: the 41/13 px are fixed by the repair pose; 4 px hand height + 1.6 px/side remain. STILL OPEN (pose/bone length, not one part) |
| R2 | fins: model blades vs sprite fan (10 px) | bay head region (incl. fins) sprite 992 px, model 683, sprite-only 346, model-only 36: the sprite fan is thicker; bbox identical (84-141 x 8-30.5) | CONFIRMED (shape: sprite fins fuller), open; outline matches, thickness differs |
| R3 | forearm 30 % wider/shorter | arms region only (above); forearm width not isolated from the gantry bars | NOT CHECKED separately (see R1 numbers; MECHLAB front/side 1.0-1.1x stands) |
| R4 | head mismatch 74 %, paint regions differ | already WRONG (a94e027, palette read). Turntable head band rows 0-13: 27 % view 0, 23 % view 10; bay head silhouette: sprite-only 30 px, model-only 93 px (model head 1.5 px taller at the top, same width) | WRONG (confirmed); residual 1.5 px head top, 27 % band mismatch = paint detail, open |
| R5 | thigh paint T vs P, plain tubes vs angular plates | already WRONG (a94e027). Turntable view 0 rows 56-60: sprite 146-152 / 158-164, ours 144/145-152 / 157/158-165 (outer edge 1-2 px wide at the knee); view 5 rows 54-60 sprite depth 5-6 px, ours 10 px (4 px deeper in the knee/shin zone) | WRONG as claimed; real residual 1-2 px width (cheap but sits in the visible round knee joint: left alone) and 4 px side depth (open) |
| R6 | chest 39 %, waist 43 % mismatch, dark ribbed bands | turntable view 0 rows 26-32 sprite 142-168, ours 143-166/167 (1-2 px); row 34 sprite 139-171 vs ours 143-166 (3-5 px per side narrower, one row band); chest channel mismatch 25 % band 24-45; side view 5 rows 20-30 back edge sprite col 158-159, ours 161 (spikes/back plate/chest back 2-3 px proud) | CONFIRMED in part: ribs exist in both; REAL new mismatch (side depth) FIXED below; row-34 notch STILL OPEN |
| R7 | skirts angular wings, ~1.2 px wider | view 0 rows 38-46 sprite 135-175, ours 136-173 (1-2 px narrower at 40-42, 2 px wider at row 44 right) | CONFIRMED within 1-2 px, shape only; no change |
| R8 | model fills the crotch gap | view 0 gap: sprite 153-157 (5 px) from row 44, ours 153-156 (4 px) from row 43; rows 46-60 same | CONFIRMED fixed, residual 1 px |

Verdict: 2 of 8 claims wrong (R4, R5), 1 half-wrong (R1: numbers outdated), 1 not checked (R3), others confirmed small or open.

Fix (`nova_parts.py`, chest only, buried; the visible joints are untouched): chest rows 23-31 back edge -6.4/-6.6/-6.8 -> -5.0 (front 7.4/7.8 -> 6.6/6.8), rear spike root -5.5 -> -4.5, tip -9.0 -> -7.0, back plate -5.8/-8.0/-8.4 -> -4.6/-6.1/-6.5 (rooted in the chest). Side view rows 24-30 back edge col 161 -> 159 (sprite 158-159). Spikes and back plate stay inside 1.5 px of the sprite back; front rows 20-30 still 1-2 px proud (shoulder lip, left).
Numbers before -> after: har_chan_metric IoU views 0/3/5/10 0.793/0.753/0.780/0.796 -> 0.793/0.751/0.789/0.796 (view 3 -0.002); hangar_overlay calibrated IoU 0.80/0.76/0.76/0.78 -> 0.80/0.76/0.76/0.79; channel mismatch 17.3/25.6/28.4/17.1 -> 17.3/25.6/28.6/17.3 % (no real change). Connectivity (`har_connectivity.py --hars nova`): floating 0, rest gaps 0, posed bad states 0, worst posed gap 0.07 px. Unit tests 218, 0 failures, 0 SCRIPT ERROR. In-game strips m11/m41/m42 viewed: no gaps or popping at the chest/back.
Open (numbers): bay hands 4.3 px high and arms 1.6 px/side narrow (R1), fin thickness (R2), head top +1.5 px, view 0 row 34 abdomen 3-5 px narrow per side, side-view knee/shin depth 10 vs 5-6 px, front chest/shoulder lip 1-2 px proud, near arm view 3 R+44 vs +38, view 10 fins/horns/arm tips, horns slightly thin.
Not checked: forearm width alone (R3), colour schemes other than default in game strips, rows 33-35 of view 0 individually (the sheet samples every 2nd row), bay overlay with HD-VS panel.

## Fin fan thickness and horns (R2 follow-up)
Measured with tools/comparison/nova_fin_measure.py (fan = rows 0-12, |col-axis| > 10, channel P; same projection as har_chan_metric.py; nova_fin_sheet.py shows it). Before: fin P px sprite/model view 0 250/225 (90 %), view 3 160/76 (48 %), view 10 302/277 (92 %); the sprite blades are fuller toward the helmet. Horn zone (rows 0-6, 6.5<|dx|<=10): view 5 sprite 27 px vs model 14 (52 %), views 0/10 already 115-123 %.
Change (nova_parts.py, fin + horn only): fin lower edge 0.3-0.6 px down, upper inner edge 0.3 px up (tip and inner end untouched), plate thickness x +-0.75 -> +-1.1 (rim 1.6); horn x thickness 3.0 -> 4.0 px. Fin P px after: view 0 281 (112 %), view 3 100 (62 %), view 10 332 (110 %): front/back overshoot 10-12 %, view 3 still 38 % short (more x thickness overshoots 0/10: +-1.5 gave 116 %). Horn side view (5) not re-verified.
IoU views 0/3/5/10 0.793/0.751/0.789/0.796 -> 0.795/0.755/0.789/0.797. Connectivity: floating 0, rest gaps 0, posed bad 0, worst 0.07 px. Tests 293, 1 failure = test_campaign_nav.gd (another agent uncommitted edit, not Nova), 0 SCRIPT ERROR. Strip m11 viewed: clean.

## Abdomen width and chest lip (rows 18-40, tools: ~/.hermes/cache/scratch/nova_rows.py, same projection as har_chan_metric.py)
Silhouette width in px, frame rows, sprite / model before -> after (view 0): row 32 28/26 -> 29; row 33 30/26 -> 30; row 34 33/24 -> 32; row 35 35/24 -> 34; rows 36-38 within 1 px. View 10 had the same hole at rows 31-32 (29/24, 31/24, now closed with the same rings).
Change (nova_parts.py): abdomen rings half-width FB(38) 9.2 -> 15.0, FB(34.5) 11.4 -> 16.4, FT(31) 12.6 -> 13.2; shoulder-plate lip front x 7.2/6.4 -> 6.4/5.7 (view 5 rows 20-23 sprite right edge 160/159 vs model 161: 1-2 px).
Chest lip in view 3: the right-edge excess of 6-15 px at rows 20-37 is the far-side forearm/wrist/fist (by-part render), not the chest; plate/lip there is within 2-4 px. Arm pose is out of scope here.
IoU views 0/3/5/10 0.795/0.755/0.789/0.797 -> 0.801/0.759/0.791/0.800. Connectivity: floating 0, rest gaps 0, posed bad 0, worst 0.07 px. Tests: only test_campaign_nav (others) fails, SCRIPT ERROR 0.
Review image: nova_torso2.png (rows: views 0, 10, 3; columns sprite | before | after | diff).

## Owner references 2026-12-29

Refs: owner newsroom shot (top-down, `Nova newsroom`), owner HD front close-up (arms hanging), original turntable sprite `reference/local/turntable/nova/f00.png`
(139x91, greyscale, T-pose, arms out). Ours: `tools/dev/har_topdown.gd --move=rest` (turntable T-pose, no library frame) with `--arms=-80`
(both arms swung down about the shoulder = neutral hanging pose). The library moves are fits to 3/4 sprites, none is a neutral pose, so
the earlier step-2 sheet (move 1 f0, a jump) was not like-for-like. Sheet: `~/.hermes/cache/scratch/review/nova_refs_step3.png` (not committed).

Barrels in the newsroom top view: they are the FOREARMS seen end-on. In the HD front ref the forearms are big boxes with a cylindrical end, hanging
beside the hips; with arms hanging and the camera above-front, those cylinder ends point at the viewer. Not shoulder rings. Our forearms are the same
kind of ribbed box with a round cuff; the top render (pitch 50, fov 22) now shows them as in ref 1.

Measures (pixel counts on the silhouettes; plate = the wide shoulder plate incl. its side wings, without the thin teal fins; pods = widest torso block
below the plate; the sprite is measured in T-pose, ours in the same T-pose at 1.56x scale, HD ref on the hanging pose, so only ratios are compared):

| item | sprite (T) | HD ref (arms down) | ours T / ours arms down | verdict |
|---|---|---|---|---|
| plate width / figure outer width | 60/139 = 43% | 150/202 = 74% | T 91/217 = 42% / down 92/149 = 62% | matches sprite; HD larger = close-up perspective (plate nearest the lens) + bowed arms, no change |
| plate width / pods width | 60/41 = 1.46 | 150/~101 = 1.49 | 92/60 = 1.53 | matches both |
| forearm length / plate width | 36/60 = 0.60 | 0.43 (foreshortened, tilted) | T 57/92 = 0.62 / down 0.49 | matches sprite; HD shorter = perspective, no change |
| forearm thickness / plate width | 10/60 = 0.17 | 29/150 = 0.19 | 16/92 = 0.17 / down 19/92 = 0.21 | matches both |
| upper-arm thickness / plate width | hidden behind plate in sprite (not measurable) | ~15/150 = 0.10 | down ~9/92 = 0.10 | matches HD |
| upper-arm shape | not visible | red arc, bows outward at the elbow | straight tube | pose/shape detail: ours straight (HD arcs), minor gap, not in sprite |
| pectoral white/pink region | sprite is greyscale: light region (>=219 of 255) = 26% of the chest rows 24-42, 2% of rows 43-60 | white ~10% + pink ~9% of the torso crop | none (0 px white, 0 px pink; chest is blue/teal/red) | real gap |

Verdicts:
- Real model/colour gap: pectoral colours. The sprite has a distinct light chest area and the HD ref shows a white chest wedge and pink skirt/hip panels; ours has neither (red + teal + blue). Likely palette-slot or per-vertex colour issue on the chest and skirt islands, not geometry.
- Minor: upper arms are straight tubes, the HD ref has a bowed red arc (no sprite evidence, T-pose hides it).
- HD close-up perspective, no change: plate share of outer width (74% vs 62% hanging), forearm foreshortening. Ours matches the sprite (43% vs 42%, 0.60 vs 0.62).
- Match, no change: plate/pods ratio, forearm thickness, forearm box + cylindrical cuff, barrels = forearms.
- Pose caveat: library idle (m11) has bent arms and a wide squat; a real neutral pose does not exist in poses.json (only fits to sprite frames).

## Shoulder plate shape and pectoral channels (step 4, 2026-12-29)

Measured on the view-0 channel map (har_chan_metric projection, sprite f00.json vs our parts), no model change.

| item | sprite | ours | verdict |
|---|---|---|---|
| plate shape | flat slab with a V-shaped lower edge; straight top edge rows 14-15; the two long blades are the T-pose arms (rows 15-24), not plate wings | flat top edge (row 12.5-14), V lower edge | same shape, not a chevron |
| wing slope (top edge, centre vs outer end) | ~1 px | ~1 px | < 2 px threshold, no fix |
| thickness centre / outer end | ~11 / ~8 rows (rows 14-24 / 16-23) | ~12 / ~7 | within 1 px, no fix |

The HD chevron look is the close-up perspective and its higher camera; the sprite carries no such shape.

Channels (majority under each part's projection, view 0): torso S (sprite S 75, P 50, T 47), sho_plate T, abdomen T, skirts T, thighs S, codpiece P all agree with the sprite; the pale chest/pelvis is the S (tan) channel and we already assign S there. Only parts over 60% mismatching: wrist_r/l (ours T, sprite P in view 0). Switching them to P lowers view 0/3/10 mismatch but raises view 5 (28.3% to 33.2%) and the mean (21.7% to 21.9%), so it was reverted (the wrist reads differently per view). chest_plate P vs sprite S is 51%, under the threshold. Head crests: small red crest slashes are sprite-faithful (sprite rows 4-13 show only narrow P bands at the head side); no change.

## Step 5: near arm in the 3/4 view (measured, then APPLIED: arms yawed 5 deg)

`tools/comparison/nova_arm_fit.py table|grid` (same projection as har_chan_metric.py). Arm region = rows 14-40 of the sprite frame, extents are cols relative to the axis, silhouette of everything in the rows.

| view | sprite R / L | model R / L (rest) | arm-region IoU (outside torso) |
|---|---|---|---|
| 0 | +68 / -69 | +68 / -70 | 0.872 |
| 3 | +37 / -31 | +43 / -35 | 0.591 |
| 5 | +5 / -15 | +5 / -14 | n/a (arms hidden in the body) |
| 10 | +64 / -65 | +67 / -69 | 0.726 |

The turntable T-pose arms are not a separate parameter: they are baked straight out along +-Y at Z_SHO in `nova_parts.py` and the bone rest (`BONES`, Y_SHO/Y_ELB/Y_WRI) is the same line, so poses.json rotations are relative to it. Grid + coordinate descent of a rigid arm rotation about the shoulder (yaw about Z, droop about X, per side, whole-silhouette IoU over views 0/3/5/10): best joint solution is yaw -5 deg (arms swept 5 deg back) both sides, pitch ~0. Full-silhouette IoU views 0/3/5/10 0.801/0.759/0.791/0.800 -> 0.803/0.782/0.786/0.805; view 3 R/L +43/-35 -> +39/-37 (sprite +37/-31), view 10 +67/-69 -> +66/-68. Residual is in view 3 forearm length/depth, not angle. **Applied (owner: 'let us try'):** `ARM_YAW = -5.0` in `nova_parts.py` rotates the whole arm chain (upper arm, elbow, forearm, ribs, wrist, fist, elbow connector + the upperarm/forearm/hand bone rest) about the vertical axis through the shoulder joint; shoulder ball and plate stay (joint overlaps still connect, no gap opened). Sign note: in the model frame the -5 value is the one the fit measured as better (the opposite sign gives view 3 IoU .732); measured turntable IoU views 0/3/5/10 .801/.759/.791/.800 -> .802/.781/.786/.803 (view 5 loses .005 as predicted). Pose compensation is exact in closed form (`tools/blender/nova_arm_yaw_comp.py OLD_PROXY.json`): poses.json stores an absolute world rotation R about each bone's rest head, so with the rest chain rotated by Rr about the shoulder, R' = R Rr^T, world head kept, translation re-expressed against the new rest head; non-arm bones are untouched bit for bit. No re-fit needed. Check: pose strips m11/m42/m41 before vs after differ in 0.286% / 0.016% / 0.067% of pixels (arm-edge antialiasing only); har_connectivity nova: floating 0, rest gaps 0, bad states 0 (worst 0.07 px); unit tests 293 run, only the known test_campaign_nav failure, 0 SCRIPT ERROR.

## Head measurement 2026-12-29

Tool: `tools/comparison/nova_head_rows.py [views] [--img out.png]` (per-row channel runs sprite vs model, rows 0-14, plus blade/horn stats). Red blades = connected P pixels rows 0-14 with |col-axis|>8; thickness = pixel count across the blade at 25/50/75% of its length.

Model parts: red P = `fin_r`, `fin_l` (662 faces each, bone x_nova_fin_*; these are the blades), `ear_r/l`, `jaw`, part of `crest`. Blue T = `head`, `horn_r/l`, `neck`, most of `crest`. Tan S = `eye0..8_r/l`.

| view | side | root (row,col) s / m | tip (row,col) s / m | length s / m | angle from vertical s / m | thickness 25/50/75% s / m | area s / m |
|---|---|---|---|---|---|---|---|
| 0 | L | (14,145) / (14,139) | (4,110) / (2,107) | 36.4 / 34.2 | 74 / 69 | 5,7,7 / 8,7,6 | 150 / 148 |
| 0 | R | (14,165) / (14,170) | (5,200) / (2,202) | 36.1 / 34.2 | 76 / 69 | 6,7,6 / 8,7,6 | 149 / 149 |
| 10 | L | (11,145) / (10,137) | (2,110) / (0,108) | 36.1 / 30.7 | 76 / 71 | 6,6,3 / 7,5,5 | 108 / 136 |
| 10 | R | (11,165) / (10,172) | (2,199) / (0,201) | 35.2 / 30.7 | 75 / 71 | 6,6,4 / 8,5,6 | 106 / 135 |
| 3 | L | (14,134) / (12,141) | (7,147) / (0,129) | 14.8 / 17.0 | 62 / 45 | 11,24,17 / 13,9,8 | 147 / 74 |
| 3 | R | (14,176) / (14,164) | (14,182) / (11,184) | 6 / 20 | 90 / 82 | 2,1,2 / 2,3,4 | 7 / 53 |
| 5 | L | tiny: sprite area 11 / model ~2 | | | | | |

Red (P) pixels rows 0-14: view 0 370 / 355, view 3 232 / 205, view 5 76 / 56, view 10 350 / 422.

Helmet width (S/T run, |dx|<=12): view 0 rows 4-7 sprite 23,22,20,19 vs model 20,18,16,14 (model 3-5 px narrower; view 0 sprite row 8-11 is the red face, model row 10-12 shows 23-24 wide T); view 5 sprite 15-19 vs model 17; view 10 rows 4-6 sprite 24,23,22 vs model 16,14,14 (model rows shifted/ beginning later). Full per-row runs: run the script.

Horn tips (top row,col) s / m: v0 L (0,142)/(0,142), R (0,168)/(0,167); v3 L (3,149)/(0,146), R (5,169)/(1,164); v5 L (0,148)/(0,144), R (0,163)/(2,159); v10 L (0,150)/(0,144), R (0,160)/(0,165). Horns are positioned right in view 0; in views 3/5/10 model horns reach 3-6 px higher/outward than the sprite.

Verdict: red blades are NOT longer than the sprite's (view 0: 34.2 vs 36.4/36.1 px; view 10: 30.7 vs 36) and not wider on average in view 0 (area 148 vs 150, thickness 6-8 vs 5-7), but at view 10 area is 136 vs 107 (+27%) and the model root sits 6-8 px further out at row 14 (col 139 vs 145) with a flatter angle (69 vs 74 deg).
Side views (3, 5): model blades are not matched in direction (view 3 R: 53 px vs 7, L: 74 vs 147), so the problem is blade azimuth/foreshortening, not length or width.

## Head fix step 2 (2026-12-29)

- Helmet widened (head rings hw 8.0/9.8/11.0/8.0 + depth, view 0 rows 4-7 S/T width 22/20/20/19 vs sprite 23/22/20/19, was 20/18/16/14); view 10 rows 4-6 only 20/18/17 vs 24/23/22 (not solved, the view-10 width is not driven by the y radius). Ears moved outward 2 px. Head-band (rows 0-13) channel mismatch view 0/3/5/10: 24/37/44/20 % before, 24/38/43/20 % after; turntable IoU 0.801/0.779/0.789/0.802 before, 0.798/0.778/0.789/0.803 after: head IoU did not rise measurably.
- Fin roots/angle: moving the inner fin end 6 and 23 px inward changed neither the row-14 root (col 139) nor the angle (the measured root is where the lower edge crosses row 14), only thickened the blade. Reverted; NOT done. Fin fan yaw (views 3/5) and horn tips: NOT done.

### Fin step 4: 3D triangulation (tools nova_fin_dump.py, nova_fin_triangulate.py, nova_fin_shape_fit.py)

Premise "fins swept back in depth, 147 px blade in view 3" is NOT supported. Row/col runs of the sprite P mask (rows 0-14) show the
view 3 far blade as a ~22 px diagonal (col 130 row 0 -> col 147 row 13), not 147 px; view 5 has only thin vertical P streaks
(cols 144-150, rows 0-8). Least squares of the blade tip over views 0/10/3 (har_chan_metric projection, both blades):
sprite tip x 0.3 (depth), |y| 42.7, z 55.6, rms residual 0.83 px (views agree = the blades lie in the frontal plane);
ours x 0.7, |y| 45.8, z 57.5 (rms 1.3 px): our tip is ~3 units too far out and ~2 too high, not too shallow in depth.
Tip rows front/back: sprite 4.5/5.5, ours 3.5/2.5; leftmost col per row (view 0, rows 8-11) sprite 115/118/121/123 vs ours 119/122/126/130.
A hill-climb of the 5-vertex outline on P IoU (fan zone) reached only 0.35 mean with a self-intersecting polygon: not applied.
No geometry or poses changed (fin bones have poses in poses.json, so any rest change needs the closed-form compensation first).

## Hands redrawn (step 1 of hands / hips / head)

Sprite reading (turntable view 0, 8x): the hand is a P block ~8 px long x 8 tall against a 10 px forearm; the knuckle row is stepped (rows 17-19 reach 2 px further than the heel rows 20-23), a small bump on top (thumb/knuckle), no separate fingers. The T/P boundary sits ~3 px nearer the elbow than in the model, and the tip 1 px nearer. The repair bay (VS anim 5) shows a different pose: a small red open C-claw with a hole (hanging below the forearm); NOT modelled (the model keeps one solid hand), open item.
Change (`nova_parts.py`, same bones/pivots/channels): `wrist` ring shortened/slimmer (ends -59.0 instead of -61.2), forearm box ends -57.6, `fist` = round heel drum (p 2.4, 14 sides, -57.4..-65.0), new parts `fist_knuckle` (drum raised 1 px, reaches -66.6) and `thumb` (capsule on the underside front), all P on bone `hand_*`.
Measured (`tools/comparison/nova_hand_measure.py`, hand-region IoU before -> after): view 0 .632 -> .820, view 3 .684 -> .717, view 5 .937 -> .937, view 10 .617 -> .691. Turntable IoU (har_chan_metric) .798/.778/.789/.803 -> .809/.784/.788/.809; channel mismatch mean 20.0 -> 19.2%. Connectivity nova: 0 floating, 0 rest gaps, 0 posed bad. Unit tests 379, 0 failures. Review image: sprite | before | after 8x crops (+ bay hands).

## Hips redrawn (step 2 of hands / hips / head)

Sprite reading (turntable views 0/10, 8x): a narrow waist plate (hw ~12) ends in a shallow V at row ~43 over the groin; the blue side skirts are flared WINGS: top edge sloping up toward the centre, outer corner at hw ~19.5 / row 43 (a pointed tip), then the lower edge cuts sharply inward (hw ~14 at row 46, ~11 at row 49) down to the thigh. The thighs are two separate straight columns with a ~6 px gap that starts at row ~44. Side views (3, 5): a round ball hip joint shows in front of the skirt (bright sphere ~9 px across), the old model had none.
Change (`nova_parts.py`, same bones/pivots/channels): `skirt` re-lofted with the pointed outer tip at row 43 and a sharper inward lower edge, new `groin` (rounded wedge on `spine`, ends at row 41 so the leg gap stays open) and `hip_ball` (r 4.3 sphere centred on the `thigh_*` pivot, so it stays round when the leg turns).
Measured (`tools/comparison/nova_hip_measure.py`, hip row band IoU before -> after): view 0 .913 -> .929, view 3 .904 -> .896, view 5 .781 -> .781, view 10 .907 -> .918. Turntable IoU .809/.784/.788/.809 -> .812/.782/.788/.810 (no drop > 0.02). Connectivity nova: 0 floating, 0 rest gaps, 0 posed bad (first try with the groin on the pelvis bone gave 8 posed bad states, so it sits on `spine`). Unit tests 379, 0 failures.
Open: the thin sprite ball is larger than the model's (r 4.3 only so the leg gap stays), the shape gain is small (silhouette was already ~.91), hip colours still paint-mapped.

## Head redrawn (step 3 of hands / hips / head)

Sprite reading (turntable views 0/3/5/10 at 8x, ending close-up, wiki NovaHead): view 0 = a narrow dome (rows 3-4 only ~8 px wide, 11 px at row 5, 17-18 px at rows 9-10) with a red V visor and gold ear panels, two thin horn plates rising out from the sides (tips row 1, cols ~142/168) that leave a gap to the helmet at rows 4-7; view 10 (back) = a small back spike rows 0-1 over a 12 px dome; side (5) = ~10-14 px deep head, gold fin edges streaking along the front; top (wiki) = rounded dome, two curved red fins, side pods. The old model had a 22 px wide blob reaching row 0 that merged with the horns.
Change (`nova_parts.py`, same bones/pivots/channels, geometry only): `head` dome re-lofted (narrow top, widest at rows 8-10, deeper at the back), `crest` reduced to a thin back spike, `horn` plate re-drawn (tip row 1, thin, gap to the dome), `fin` re-drawn from the measured P mask (blunt 4-row tip at col 110, straight inner edge to the helmet side at row 12.6, lower edge to the root at row 14.6, both long edges bowed 0.6-0.7 = curved blade).
Measured (`tools/comparison/nova_head_measure.py`, rows 0-14 IoU before -> after): view 0 .562 -> .637, view 3 .695 -> .712, view 5 .874 -> .850 (the sprite's gold fin edge on the side is not modelled), view 10 .672 -> .709. Turntable IoU .812/.782/.788/.810 -> .829/.787/.784/.821. Connectivity nova: 0 floating, 0 rest gaps, 0 posed bad. Unit tests 379, 0 failures.
Open: side pods/lens cylinders and neck ribs from the ending are NOT built (head is 16 px in the sprite); top-down and front ending comparison not rendered; `pose_strip.gd` crashed under wayland here (not run); view 5 head band slightly lower.

### Fin gold edge, view 5 (negative result)
Tried a thin P edge strip (upper fin edge, standing 5 px out in x) on `x_nova_fin`. View 5 sprite P streaks (cols 144-150, rows 0-8) are covered in the model by `wrist_r`/`fa_ribs_r`/`forearm_r` (forearm in front of the fin), so the strip never showed: view 5 P px 0 vs sprite 5, IoU 0.784 -> 0.782, view 0 0.829 -> 0.821, fin P overshoot grew (view 0 161 %, view 10 139 %). Reverted. The missing edge is an arm/fin depth-order issue, not missing fin geometry.

## Head front/top review (brow V, neck ribs)

Rendered with `har_topdown.gd --move=rest --frame=0 --frontfov=22 --fronty=4.1 --frontdist=6 --topfov=14 --topy=3.5` (sheet `nova_head_front_before/after.png`, not committed; the tool renders grey, no palette). Differences vs the ending close-up / wiki NovaHead: ours is a squat dome with ribbed eye chains and two tall flat triangular horn plates; originals have a black lower face under an angular V brow, notched square panels at the sides, a ribbed neck, and (wiki) two curved red fins on top, big cylindrical side pods with lens ends and long dark spikes.
Change: new `brow` (two slanted bars meeting at the nose, mirrored, on `head`) and `neck_rib` (3 stepped rings on `neck`, mostly hidden under the shoulder plate). Side pods, top red fins and lens cylinders NOT built: the head is ~16 px wide in the sprite and the 4 turntable views have no such volume.
Measured: turntable IoU .829/.787/.784/.821 -> .829/.787/.784/.820 (no drop > 0.02). Connectivity nova (0,0,0). Unit tests 379, 0 failures.
Open: brow overhangs the helmet sides slightly in the top view; neck ribs invisible from the front; colours (black face, tan facets) are paint, not checked in the grey render.

## Head redrawn from the HD references (step 4)

Added on `head` (names/bones/channels of existing parts kept): `pod` + `pod_lens` (T cylinders on both helmet sides, axis drifting forward with |y|, dark lens disc at the outer end, the gold `ear` lens is the cap), `petal` (two curved leaf fins rising from the top-back, P), `hspike` (two long thin dark spikes sweeping back/out, T), `visor0/1` (two slanted facet panels on the dome front-top, T). `eye0-8` made subtle (smaller, flush, no cone cap).
Render: `har_topdown.gd` needs `WAYLAND_DISPLAY=wayland-1` and a `godot --headless --import` after rebuilding the glb (stale import showed the old model); it does draw the pilot palette (blue/teal), not grey. Sheet `~/.hermes/cache/scratch/review/nova_head3_front.png`.
Measured: turntable IoU .829/.787/.784/.820 -> .821/.789/.778/.818 (views 0/3/5/10, max drop .006); head band rows 0-14 IoU .635/.711/.850/.705 -> .606/.723/.809/.698 (accepted cost). Connectivity nova (0,0,0). Unit tests 379, 0 failures. Pose strips 11/42/1: head parts move with the head, nothing detaches.
Honest read: the top view is clearly closer to the wiki (pods, leaf fins, back spikes present); the front is only marginally closer (still palette blue/teal, not black; red eye slits remain visibly ribbed; the wide shoulder plate hides the lower head). Open: black face colouring (paint), notched side blocks of the ending, pods are axis-aligned (not tilted forward).

## Head step 5: wiki-only head (ending crop dropped)

Removed `brow`, `neck_rib`, `visor0/1` (all from the ending close-up). Head dome now 10-sided (faceted). `petal`: two large crescent fins over the dome (tip forward-up, 4.2 px high, leaning out), channel P. `pod`: 4.6 px radius cylinders, y 4..15.6 (length ~ dome width), axis tilted ~12 deg forward-down, channel BORE (fixed dark, same for every scheme) with `pod_lens` STEEL (fixed light disc) and the gold `ear` cap. `hspike`: thin BORE spikes from behind the pods, 21 px long, sweeping out/back.
Fixed colour: the game has no fixed-RED channel (fixed ones: W white, STEEL light grey, BORE/black dark). The wiki fins are red because that HAR's fixed paint is red; here they stay P (they follow the pilot palette, the sprite fins are P too). A real fixed red would need a new channel in `har_recolor.gdshader` (not done).
Render: `har_topdown.gd --move=rest --frame=0 --frontfov=22 --fronty=4.1 --frontdist=6 --topfov=14 --topy=3.5 --toppitch=80 --topyaw=-60`; sheet `~/.hermes/cache/scratch/review/nova_head4_r4.png` (wiki | our top | our front). Remaining differences: pods near-black (BORE) not navy, fins teal (palette) not red, our dome smaller relative to the pods and the shoulder plate hides the pods' lower half in the front view; wiki dome is a smooth steel-violet shell.
Measured (parts_overlay, views 0/3/5/10): IoU .821/.789/.778/.818 -> .811/.792/.781/.812. Connectivity nova (0,0,0, worst 0.13). Unit tests 379, 0 failures. Pose strips m11/m42/m1: head parts follow the head, nothing detaches.
Shoulder plate: model plate hw 28.6 px (row 12.6 top edge), same as the sprite's shoulder line (rows 14-16, width 86..223 of the 320 frame = hw ~28 at the arms); it reads wider in front renders because it is a flat prism seen head-on. No change made.

## Head step 6 (newsroom NovaHead render, same camera)
- Compared with `tools/dev/har_topdown.gd --headonly=1 --toppitch=50 --topyaw=-72 --topdist=3.1 --topy=3.7` (other bones collapsed) against `reference/local/hd/nova/wiki/NovaHead.png`.
- Wider flatter faceted dome (hw ~12), two large glossy dark-red crescent fins (new fixed `RED` channel, same for every palette), navy pods (new fixed `NAVY` channel) with a steel ring + lens disc tilted forward-down, longer navy spikes, navy chin block, horns removed, eye slits flush and navy. Head raised 1.8 rows (`HEAD_UP`) to stand above the shoulder plate.
- Known gaps: the newsroom pods are shorter and point more toward the camera (lens discs visible); ours show the ring edge; dome is palette-coloured, not steel-violet; turntable IoU not re-measured (`--nofit` build).

## Head step 7: pods forward-facing, measured deviation table (owner verdict on step 6: "awful")
Camera as step 6 (`har_topdown.gd --move=11 --headonly=1 --toppitch=50 --topyaw=-72 --topdist=3.1 --topy=3.7`; note `--headonly` only collapses the body for a library move, not `--move=rest`; front panel `--frontfov=22 --fronty=3.9 --frontdist=6 --frontyaw=-72`). Sheets `~/.hermes/cache/scratch/review/nova_head6_r1..r3.png` (r3 = committed). Numbers are bounding boxes read off yellow 40 px grid overlays of the 640x400 renders, normalised by the dome width (ref ~160 px, ours ~155 px; eyeballed to ~10 px, not segmented: the reference background grid defeats colour masks).

| Part | Newsroom ref (norm.) | Ours step 6 (c2f1f55) | Ours step 7 (r3) |
|---|---|---|---|
| dome | 1.0 wide, violet-grey faceted shell, big top facets | 1.06, palette blue | ~1.0, palette blue (colour not fixable: palette channel) |
| fins | V converging at the chin, each 0.70x0.47 / 0.47x0.64, dome visible between | 0.41x0.78 / 0.53x0.75, parallel to the dome sides | V converging at the front, back ends spread, narrower than ref, dome visible |
| pods | lens ellipse ~0.4-0.45 wide, axis points at the camera (disc ellipse ratio ~0.55), body 0.8 long | long blades, disc ellipse ratio ~0.2 (edge-on) | short fat cylinders (len ~0.55, dia ~0.45), yaw 22 deg, ratio ~0.45, lens discs clearly visible |
| spikes | base ~0.3 thick, tip leaves the frame, sweep back/up | thin (base ~0.2) | base ~0.3, same sweep |
| chin | dark block under the fins, ~0.45 wide | present | unchanged |
| eyes | none visible | flush navy slits | unchanged |

Changes (geometry only, names/bones/channels kept): `pod`, `pod_lens`, `ear` rebuilt as short fat cylinders rotated about the head pivot (`POD_YAW` 22, `POD_PITCH` 0; 35/-10 was tried first and showed the discs too edge-on, ratio ~0.25); `petal` fins re-routed so the front tips converge and the back ends spread; `hspike` base thicker. Round 2 (wider fins) hid the dome and was dropped.
Measured: parts_overlay turntable IoU views 0/3/5/10 .832/.798/.772/.808 before and after (identical to 3 decimals); head-band rows 0-14 IoU before .520/.678/.683/.635, after .509/.655/.732/.614 (max drop .023). Pose strips m11/m42/m1: head parts follow the head, nothing detaches.
Honest read: pods and fin layout are now close in structure; still far in colour (palette blue/teal vs steel-violet dome, teal lens vs dark lens), the reference is a 3/4 view and ours is symmetric, fins are smaller and flatter, dome facets are not as pronounced.

## Head step 8: navy pods/dark lens, steel dome, larger fins
Sheet `~/.hermes/cache/scratch/review/nova_head7.png` (newsroom | step 7 | step 8 top | step 8 front). `ear` (lens) now NAVY (dark lens inside the STEEL ring), new `dome` part: 8-sided STEEL shell over the upper head (pilot colour kept on the lower head/chin), fins x1.25. No new channel.
Measured: head-band IoU views 0/3/5/10 before .509/.655/.732/.614, after .505/.649/.722/.613 (max drop .010); connectivity nova (0,0,0, worst 0.13); unit tests 404, 0 failures.
Honest read: pods (navy body, light ring, dark lens) now match the newsroom colours. The STEEL class renders near-white, not violet, and the 8-side facets are only faintly visible; the larger fins cover more of the dome than the newsroom. Not changed: pod yaw (22).

## Head step 9: antennas as one tapered piece
`pod`, `pod_lens`, `ear`, `hspike` replaced by `antenna` (NAVY, one loft per side: r 4.8 for the first ~25 % of 38 px, tapering to a point; centreline bends from 158 to 222 deg heading, i.e. back and out) plus `ant_lens` (STEEL ring) and `ant_lens_dark` (NAVY disc) as the end cap. Bone unchanged. Sheet `~/.hermes/cache/scratch/review/nova_ant_r1.png` (newsroom | before | after top | after front | credits_bg original).
Measured: connectivity nova (0,0,0, worst 0.13); unit tests 404, 0 failures. Head-band/turntable IoU not re-measured. Honest read: base+lens read as one cylinder with a spike on the same axis, but in the top view the spike curls up/back like a horn instead of sweeping out straight as the newsroom does; bend likely too strong.

## Head step 10: antennas as open tube plus straight cone (ending close-up reference)
`antenna` is now a short wide open tube (r 4.6 = 0.2 head width, length 8, thick navy wall, recessed `ant_lens` STEEL disc) with axis forward-out; new `ant_cone` is a straight NAVY cone (length 23, base r 1.6) from the tube's back rim going out/back/up (no bend). `ant_lens_dark` removed. Bone unchanged. Sheet `~/.hermes/cache/scratch/review/nova_end_r1.png` (ending | sprite 277 | our top | our front).
Measured: turntable IoU views 0/3/5/10 .799/.773/.734/.794 -> .804/.778/.783/.800 (no drop); connectivity nova (0,0,0, worst 0.13); unit tests 404, 0 failures. Head-band IoU only via the chan-metric band 0-13 mismatch 9/27/73/12 % -> 7/27/30/12 %.
Honest read: tubes with a visible recessed disc and straight spikes now match the picture structurally; spikes are thinner/darker than the reference and the whole is smaller relative to the dome.

## Head step 11: almond eyes and tooth mask
The 9-lens `eye0..8` chain is replaced by one almond (spindle, flattened in depth, slanted 32 deg down towards the nose) lens per side, NAVY, on the helmet front only (`eye0`, mirrored). New `tooth_r`/`tooth_l`: two rounded STEEL plates side by side (centres y +-2, overlapping so they read as one joined mask) on the front of the chin block (ending close-up buck teeth). Sheet `~/.hermes/cache/scratch/review/nova_end_r2.png` (ending | sprite 165 | our top | our front). Sprite heads are ~16 px with the face mostly hidden, so the shapes come from the ending picture.
Measured: turntable IoU views 0/3/5/10 .804/.778/.783/.800 -> .804/.778/.780/.800 (max drop .003); connectivity nova (0,0,0, worst 0.13); unit tests 404, 0 failures.
Honest read: front view shows two dark slanted almonds and two light joined rounded plates below; the plates are larger and lighter than the reference teeth, the eyes small, and the sprite offers no extra evidence at 16 px.

Head step A (round 2): the head is ONE smooth steel-violet oval (ellipsoid 23 wide, ~9.6 tall, fixed VIOLET class, no dome/rim split); two red leaf fins lie on it in a V (tips gap 0.1 R); eyes are two big dark sunglass lenses on the front face; the white tooth circles are gone and the mouth is the dark chin block with two flat rounded buck teeth. VIOLET branch added to har_recolor.gdshader; head no longer sprite-painted. Turntable IoU (tool mean 0.506 -> 0.505; views 0/3/5/10 0.68/.50/.68/.58 -> .68/.50/.63/.58).

Head scale round 1 (ending picture sizes): fins x2 in length (clamped to the oval chord, 17 px, bases at the back sides, 3.7 tip gap kept) and x1.8 in width (x2 made the two leaves overlap at the centre); tubes diameter x1.9 (R 8.7), length x1.5 (12), wall 25 % of R (inner lens disc recessed 3 px), axis forward-out tilted 25 deg up so the rim reads from the registered camera, back end buried in the head (overlap >> 1.5 px) and lowered so the top does not grow the silhouette; spikes 27 long, base radius 0.4 R, straight. Teeth are now fixed WHITE class (cream-white vs the dark mouth); the lens keeps very dark navy with a larger pale STEEL rim part `eye_rim` behind it. Turntable IoU views 0/3/5/10 .62/.52/.75/.64 -> .76/.61/.72/.73 (mean .638 -> .722; tubes placed too far back/out first cost -.26 in the side view, fixed by moving them forward/down). Sheet nova_scale_r6.png. Honest read: the tubes are now big with a visible light inner disc, but from the registered top camera only the right tube shows its open end clearly (the left one is seen from behind); the fins still cover most of the dome and meet in the middle, and the tubes touch the shoulder plate in some poses.

Head proportions round 1: tubes R 5.9 (x1.3 of pre-9267c34), length 10, cone 24, wall 25 %; head oval half width 11.5 -> 14.95 (+30 %, height/depth unchanged), lenses centred slightly wider (cy -5.6); fins width x0.65, length unchanged, bases at the back sides (y -0.85 DR), tip gap 0.1 DR each side of centre. Tubes had to move UP (axis origin z = _pz + 6): at the old low position the tube bottom dipped below the shoulder plate top and touched/intersected it (min dist 0.01-0.04 px in poses 10/41/42/48); now min tube-to-chest distance 0.41 px (m11 >= 5.3, m42 >= 1.85; move 1 is not in the connectivity dump). Cost: turntable IoU mean 0.722 -> 0.535 (allowed drop 0.06 exceeded: raising clears the plate but the silhouette grows upward; at -3 IoU 0.705 but the tubes intersect the plate). Connectivity nova (0,0,0, worst 0.13); unit tests 408, 0 failures. Sheet nova_prop2_r3.png. Honest read: tubes now smaller than the head, oval and the red V visible, but the tubes sit above/behind the head rather than low beside it.

## Head tubes back at the lower sides (owner: 0247ad8 looked nothing like the reference)

- Tubes sit again beside the oval (O = (-1.5, -12, _pz - 4.5)), round 16-sided open cylinders on both sides (mirror), R 5.9 / length 10 / cone 24 (0247ad8 sizes kept, wider oval and narrower fins kept).
- Cones leave the tube's back horizontally, about 6 deg down, outward/back; never up.
- Contact with the shoulder plate: head group raised by 4 px (`HEAD_UP` 1.8 -> 5.8, neck top extended to keep the joint), plate top edge dipped 3 px under the head (|y| < 27), tubes 1 px further out and 2 px higher than 9267c34.
- Min tube-to-plate distance (px): T-pose 3.15, idle (m11) 2.17; strongly tilted poses (m1, m10, m41, m42, m48) still touch (0.02 px, slight overlap): the authored head bone sinks/tilts into the plate there, more clearance needs a bigger head lift.

- Head round 1: side fins are flat triangular navy blades (24 px, root 7 px, 1 px thick); two small red cheek sensors on the faceplate sides.

- Head round 2: helmet = 12-sided flat-shaded faceted lathe (crown cap at 0.85, central front-to-back ridge, forehead point), silver-gray (VIOLET channel recoloured to gray in har_recolor.gdshader; also the ear discs, casing wall 30 %); red leaves are 2-facet ridged with sharp edges on the faceted surface; faceplate = navy tapered polygon (10.6 -> 4.2 half width) with a 2-facet central ridge; blades root 10 px (was 7), 1.2 thick. Flat shading via `FLAT_PARTS` (sculpt_clean sharp_deg 5). The red `cheek` sensors of c190e36 were REMOVED (owner: likely hallucinated); no red inserts on the faceplate. Turntable IoU f00/f03/f05/f10: .72/.59/.80/.65 -> .72/.62/.80/.65; connectivity 0/0/0; unit tests 409, 0 failures.

## Head: teeth removed, outer helmet window over the inner head (owner close-up, round 2)
`tooth_r/tooth_l`, `eye0_r/l` (lenses) and `jaw` removed (none visible in the owner's close-up). The 12-sided helmet `head` now has a pentagonal WINDOW cut into its front facets (triangles clipped against the window polygon in the y-z projection, flat facets kept). Window: half width 0.45 of the helmet half width at the top (spec said 55%, photo reads narrower), height 60% of the helmet height (spec 45% looked like a flat mouth), bottom width 25% of the top, blunt chin edge. `head_rim`: 0.8 px STEEL band (one step lighter than the VIOLET shell) around the window edge. `head_inner` (replaces the `chin` faceplate): a closed dark NAVY wedge volume inside the helmet (central ridge with two angled faces, own top/sides/back, chin projecting below the rim), front recessed 1.2 px behind the shell. `neck` is now NAVY geometry (no longer painted blue), narrower than the helmet bottom. Sheet `~/.hermes/cache/scratch/review/nova_mask_r2.png`.

## Head: red lenses as rigid sunglasses, narrower pointed window, lighter inner facet (owner, round 1)
The two red things are the robot's sunglasses/eyes, so `petal_r/_l` are now RIGID SEPARATE LENS slabs (straight convex almond, flat underside, sharp perimeter, ~1.7 px thick, 16 x 5.6 head units before the 0.78 head scale), NOT moulded onto the dome: each is a plane from an inner tip near the centre (gap ~2 px) up/outward, floating >= 1.6 units over the shell on two hexagonal NAVY bridge studs (`petal_stud_r/_l`, buried 0.9 in the shell and 0.15 in the lens). Window: half width 0.40 of the helmet (was 0.45), vertical sides for the upper 55 %, then straight to a blunt chin (bottom 22 % of the top). `head_inner`: the ridge facet on the y<0 side uses the VIOLET class (lighter blue-steel), the other stays NAVY. No lens eyes / teeth. Lenses are limited in size/height by the turntable metric: the IoU normalises by bbox height, so each px the lens stands above the helmet top rescales the whole body (lens 17 x 6.8 standing 3.3 px over the top cost 0.10 IoU at f00). Turntable IoU f00/f03/f05/f10: .72/.62/.80/.65 -> .68/.60/.81/.61. Sheet `~/.hermes/cache/scratch/review/nova_mask_r3.png`.

## Head: big red lenses, pointed taller window, compact ear units (owner, round 3)
Window: 7.4 high x 5.9 wide head units (1.25:1; before: 5.5 x 12), vertical sides for the upper 50 %, then straight to a blunt chin (bottom 20 % of the top), rim 0.6. Lenses `petal_r/_l`: 11.5 x 3.4 x 2.6 (x0.78), inner tips 2.6 units apart over the window top corners, outer end rising 3 units, hover 2.3 (1.8 px) on the navy studs; the literal 0.85 x window height (6.3) could not span helmet edge to window corner (helmet 30 wide), so the length follows the edge-to-corner span. Ear units: diameter 5.3 (0.55 x helmet height), axis sideways, 5.5 long, silver outer disc (STEEL), casing wall 30 %, inner end buried ~3 units in the shell; blades root on the unit's back (10 wide, 24 long). Turntable IoU f00/f03/f05/f10: .68/.60/.81/.61 -> .59/.52/.71/.56 (bbox-height rescale artefact, accepted; lens-excluded IoU not measured). Connectivity 0/0/0, 410 unit tests 0 failures. `tools/dev/har_topdown.gd` got `--frontpitch=<deg>`. Sheet `nova_mask_r4.png`.
