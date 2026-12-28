# Gargoyle: rebuilt to match the sprites (owner: "mostly garbage, redo like the Jaguar")

Reference: native MECHLAB turntable (anim 23, `reference/local/turntable/gargoyle`) = shape authority; HD
remaster (local only) read for detail. Parts: `tools/blender/hars/gargoyle_parts.py` (new clean build, replaces
the old visual-hull model in main), hook `gargoyle_sculpt.py` (sculpt_clean writer, hull only for scale).

Projection used for measuring (exact `sculpt_hull.project`, camera 15 deg down):
front row = 60 - z cos15 + x sin15, back row = 60 - z cos15 - x sin15, side row = 60 - z cos15 + y sin15.
The wings sweep far back, so they sit ~10 rows higher in the front view than in the back view: every wing
point is solved from its front + back rows (x from the difference, z from the mean), y from the columns.

Acceptance sheet per view (orig colourised with the default scheme | model recoloured the same way | 50% blend |
channel diff): `~/.hermes/cache/scratch/gargoyle_final_sheet.png` (local, contains original art).
Same-scale silhouette IoU / channel agreement: f00 0.72/0.66, f03 0.70/0.65, f05 0.78/0.63, f10 0.73/0.66,
f15 0.71/0.63. IoU is a guide only; the wings' thin ribs and membranes keep it lower than on solid HARs.

Default scheme: T = blue, P = gold (wing membranes, head side panel), S = red.

| View | Feature (sprite) | Model part | Matches by eye |
|---|---|---|---|
| side | long blue hood pointing forward (side cols 0-20, rows 11-21) | `head` (loft along x, elliptic rings) | yes |
| side/front | red beak/jaw under the hood front; from the front: red flanks either side of a blue ridge | `beak` | yes |
| side | thin red crest blade along the top, running down the back of the head | `crest` | yes |
| side | gold panel on the side of the head | `cheek` | mostly (a little small) |
| back | head blue from behind (no red rim) | (no rim part) | yes |
| front | narrow blue chest tapering to a thin waist | `neck`, `chest`, `abdomen` | mostly: chest still ~1-2 px wide at rows 25-30 |
| front/side | red ribbed grille under each arm (diagonal slats) | `grille` (red) + `slat0-5` (blue, thin flush plates = painted-style gill ribs) | yes (6 fine slats like the sprite) |
| front | thin straight blue arm rods, red disc at the elbow and near the shoulder | `upperarm`, `forearm`, `elbow`, `sho_disc` | yes |
| front/back | red C-shaped pincers (the red bits beside the wing tips in the back view are these, not wing claws) | `pincer` | yes |
| all | bat wings rooted on the back, up-out and swept back, gold membranes on blue spars | `membrane_out/mid/in` (3 sectors), `spar0/1`, `edge*`, `finger_a/b/c`, `rib0-6`, `root` | mostly: membrane reaches the frame edge, trailing edge SCALLOPED with three finger tips (back cols ~110/90/75) and two notches; 7 thin ribs fan across the gold. The front view wants the outer edge ~4 px further in than the back view (turntable perspective): outer edge set between the two |
| front/side | red curved claw on the top wing joint | `top_claw*` | yes |
| front | red 'thumb' horn rising from the wing root past the head | `thumb*` | yes |
| front | thin legs in an A stance | `hip`, `thigh`, `knee`, `shin` | yes |
| front | red discs either side of each knee | `knee_out`, `knee_in` | yes |
| front/side | feet = red talons fanned forward/sideways + heel spur (front: crescent with hooks) | `talon*`, `spur*`, `ankle` | mostly: from the front the sprite reads as a solid crescent, ours as three separate talons |

Still different (honest list): the sprite membranes are mostly blue with gold patches between many 1-px ribs, ours gold with 7 ribs; outer wing edge is a front/back compromise (green in f00 diff, red in f10); feet less crescent-like from
the front; chest slightly wide.

---

# Visual audit (step 1 of the drastic rebuild; no model/pose changes in this step)

Owner: "the Gargoyle model must be fixed DRASTICALLY". Evidence: sprite | 3D | 50% blend | diff sheets (`anim_sheet.py`, local,
contain original art) for m11 idle, m10 walk, m42 punch, m41 kick, m30, m31 (flight), m9, m1, m7, m22, m35, m48 (victory), m55;
hangar overlay (`hangar_overlay.py gargoyle`: MECHLAB 0/3/5/10/15 + VS front + HD VS); training screenshot (`versus_proto -- --training
--versus-hars=8,0`). Sprites win over HD (HD VS only tagged "AI may have artifacts"). `poses.json` = re-fit 6d2e431, yaw 45, 277 frames.

Measured: fight-frame IoU (sprite vs 3D, same scale): idle 0.71, walk 0.74, punch 0.69, kick 0.69, m30 0.66, m9 0.68, m1 0.56,
m22 0.59, m35 0.56, m48 0.60, m31 (flight) 0.51, m7 0.46, m55 0.66 (frames 0.30-0.87). Hangar: front 0.70, 3/4 0.62, side 0.77,
back 0.71, 270deg 0.61, VS front 0.51 (sprite-only 19%, model-only 29%), HD VS 0.46. Paint-channel mismatch 36-47% in every view.

## Problem table

| # | Area | Sprite has | Model has / is wrong | Numbers |
|---|---|---|---|---|
| 1 | Wings: posing | Wings move per frame: folded and trailing back on hits (m1: long red streak behind), spread flat/horizontal in flight (m31), spread V in victory (m48) | Wing bone rotation is IDENTICAL to the chest bone in all 277 poses (median 37.8, p90 76.5 deg in both): wings are rigid on the back, never fold, flap or spread | m31 IoU 0.39-0.60, m1 0.47-0.58, m48 0.55-0.70; m48 diff shows wing tips red (sprite only) and the legs/feet green |
| 2 | Wings: structure/colour | Blue spars with red strips and bone-white spikes along the leading edge, scalloped trailing edge, ~7 fine ribs | One flat maroon/gold angular fan (straight edges, "box" silhouette, in game dark grey membrane with blue ribs), no leading-edge spikes, no scallops | back view arms/wings region sprite 1849 px vs model 1638 (-11%), mismatch 26%; shoulders channel mismatch 35-51% |
| 3 | Wings: attachment | Wing roots on the back/shoulder blades, sweep up and back; from the front they stand behind the shoulders | Root is a box block on the back, wing starts higher and further out, side view: 3/4 view model-only (green) on the near wing | MECHLAB 3 IoU 0.62 (sprite-only 23%), 270deg 0.61, arms bbox dH 2.8, width -9 px at 270deg |
| 4 | Torso / chest | Wide barrel chest covered by white rib slats (grille) down to a narrow waist, hunched forward | Narrow dark tube chest, slats absent in render (too thin/flush), reads as a different robot from side | chest IoU region ok (5-11% mismatch, same width) but channel mismatch chest 37-43%: colours/slat pattern wrong; VS front: model body is a plain block, model-only 29% |
| 5 | Head | Long narrow hood pointing forward, red crest and red/white beak, white horn spikes | Boxy head with a red cap block on top (flat), hood too short/blocky, no white spike horns above the head | head region mismatch front 72%, side 46%, 270deg 55% (dTop -2.5..-3.5 px: head too low/short), front width +9 px |
| 6 | Horns / spikes | 2 long curved bone-white spines from shoulders (m42: curved up and back), several white horn tips on head/shoulders | Only a few short tan horns; spines too short and straight | shoulder/head diff red tips on every sheet (m11, m42, m41) |
| 7 | Arms / claws | Long thin arms ending in a forked white pincer, bone-white elbow barbs | Arms ok in length (arms px 1480 vs 1466 front) but hands are almost absent: tiny forks | hands px: front 14 vs 39, side 2 vs 41, back 5 vs 141 (97% mismatch), 3/4 15 vs 37; side hands bbox dW -46 px |
| 8 | Legs | Digitigrade, thicker blue thighs/shins with a bent hock, ankle spur | Thin dark tubes, shins 59-61% mismatch front/3/4/back; legs read as a mannequin | shins sprite 157/199/157 px vs model 127/157/115; thighs 3/4 mismatch 59% |
| 9 | Feet / talons | Large bone-white pointed talon feet, crescent from the front | Small separate tan claws (3 loose talons) | feet px side 69 vs 37 (58% mismatch), back 87% mismatch, front dW -17 px |
| 10 | Tail | Sprites show no separate tail beyond the wing/leg trail; no tail in model either | none missing (not a finding), but the white "tail-like" streak in m1/m5 hits is the folded wing | - |
| 11 | Proportions | Hunched forward, wide wingspan, long arms | Model stands too upright; idle diff: red at back of head/spikes, green on the front of the chest and wing underside; overall 15-23% sprite-only | bbox front sprite [14,7,136,96] vs model [16.75,6.5,133.25,96] (span -5 px); side head -2.5 px |
| 12 | Colours / channels (palette order is NOT the bug: primary->chest 32-47, secondary->body 16-31, tertiary->legs 0-15) | Wings blue with red strips, chest white slats, legs blue; head blue + red crest | Wing membrane painted P/gold (renders grey in game with pilot colours), body T-blue, red parts S: wing and chest channels disagree with the sprite | channel mismatch: front 40%, 3/4 38%, side 36%, back 36%, 270 40%, VS 47%, HD VS 51%; by region front arms 47, chest 40, shoulders 35, back feet 62, hands 51 |
| 13 | Poses: swaps/clipping (lint) | - | 158 of ~350 frames flagged, but most are shin/foot sphere hits in crouched/knockdown/effect-like frames (m7 shin through head 0.7-0.79, m2, m4, m5); true cases: m41 kick foot_r in head 0.73-0.86 (kick frames f1-f3), m9 hand roll 160 deg (f3-f5), m2 f0 foot roll 109 deg | see docs/comparison/GARGOYLE_POSE_LINT.txt; idle m11/m10 only wing-near-head 0.03-0.06 (wing root close to the head, below the 0.08 threshold) |
| 14 | Poses: IoU | - | Whole-library mean IoU 0.43 (6d2e431); fights: idle/walk/punch/kick 0.69-0.74 but all other moves 0.46-0.66; m31 flight leg/arm placement does not follow the sprite | see top |
| 15 | Ground | Feet on the floor line | In training the model stands correctly (feet at the floor), but the talons read tiny; not yet measured per frame (fit_gargoyle_ground.py does not exist) | in-game idle OK |

Training screenshot (Crystal's colours): body bright blue, horns/claws tan, wings dark grey/blue ribs; silhouette reads as a
blocky bird-monster, not the sprite's sleek insect-like Gargoyle; wings are far smaller in mass than the sprite's.

Ignored HD (AI) features: none copied; HD VS only used to confirm that sprite wings are wide in the VS front pose.

## REBUILD PLAN (ordered by impact)

1. **Wings (rig + poses, biggest impact on every non-idle move).** Give each wing 3 independent bones (root/arm, mid, tip) so wings
   fold, trail and spread; re-fit m1, m31, m48, m35, m55 from the sprite wing silhouettes by hand overrides; stop wing bone == chest bone.
2. **Wing model.** Rebuild as blue spars + red strips with scalloped trailing edge, leading-edge white spikes, ~7 ribs; thin membrane
   plates as decals; correct the root (shoulder blade, not a back box) and the 3/4/270deg outline.
3. **Hands / pincers and talons.** Forked white pincers 2.5-3x the current volume (hands px target 39/41/141 vs 14/2/5), big bone-white
   talon feet, crescent from the front; both are bone-white, fixed channel.
4. **Head.** Long narrow forward hood with red crest and beak, white horns; lower/lengthen by 2.5-3.5 px, drop the flat red cap.
5. **Torso.** Wider barrel chest with visible white rib slats, hunched forward (spine lean), narrow waist.
6. **Legs.** Digitigrade thicker thighs/shins (+25% shin volume), hock, ankle spur.
7. **Channels.** Wings T/S (blue + red), slats fixed white, re-check with `melee_select --melee-har-page` under both default and
   pilot colour schemes; re-run `hangar_overlay.py` (target channel mismatch < 25%).
8. **Re-fit poses** on the new rig (`fit_pose_library_3d.py gargoyle --yaw 45`), then `gargoyle_pose_lint.py` clean on core moves
   (m41 kick foot-in-head, m9 hand roll first), ground contact script, in-game strips with `--colors`.

Targets: hangar IoU >= 0.8 front/side/back, VS front >= 0.7, channel mismatch < 25%, core-move fight IoU >= 0.8, lint 0 on core moves.

Lint: `uv run -q --no-project --with numpy python tools/blender/gargoyle_pose_lint.py [--moves 11,41]` (adapted from nova_pose_lint.py plus
a wing-through-head test). It is a first-order check: the head sphere comes from the long hood, so shin/foot "head" hits in
crumpled frames (m7, m2, m4) are partly false positives; read them with the sheets.

## STEP 1 DONE: independent wing bones + wing poses on key frames

Rig (`gargoyle_parts.py` BONES, `gargoyle.json` extra_bones): per wing `wing_root_{l,r}` (shoulder blade -> leading-spar joint W1,
parent chest) -> `wing_mid_*` (W1 -> W2) -> `wing_tip_*` (W2 -> outer corner W3); `x_gargoyle_wing_*` keeps its name and rides on
wing_root. The old wing geometry is split over the bones by name (`_WING_BONE`): tip = membrane_out, spar1, edge*, finger_a, rib0-2;
mid = membrane_mid, joint_w1, top_claw*, finger_b/c, rib3-4; root = the rest. Same shapes, so the rest pose is unchanged.
`gargoyle_wing_migrate.py` copies the old wing motion to the new bones in every pose (idle/old frames render the same, <200 px of
8x renders differ), so the old library stays valid. Rebuild: `blender -b -P tools/blender/build_har.py -- gargoyle build/gargoyle --nofit`,
`export_pose_proxy.py`, `gargoyle_wing_migrate.py`, install glb/blend/components.json.

Targets: `gargoyle_wing_measured.json` = root/elbow(leading edge)/tip per wing for the key frames m1, m11, m31, m35, m48 (read off the
red membrane mask of the sprite; two wings on the front views m31/m48, one on profile frames; m55 has no visible membrane, no
target). `gargoyle_wing_targets.json` = the frames where the new wing pose beat the old one. Solver: `gargoyle_pose_overrides.py`
(wrapper) -> `thorn_kick_overrides.solve_wings` (wing chain option; screen-plane 2-bone IK on root/mid with real bone lengths, membrane
rolled face-on, `depth`, `tip_scale`, `tip_bend`, `roll` per frame; Thorn/Nova/Electra outputs verified byte-identical with cmp).

Result (IoU sprite vs 3D, mean per move, old -> best-of old/new): m1 0.570 -> 0.570, m11 0.714 -> 0.714, m31 0.490 -> 0.506,
m35 0.565 -> 0.567, m48 0.596 -> 0.596. Only 4 of 43 key frames use the new poses (m31 f2, f4 0.55->0.66, f5, m35 f4); on the others
the old rigid wing scored higher because the CURRENT wing geometry is much smaller than the sprite's wings (span ~56 model px vs
sprite half-span ~75 px, membrane hangs below the spar only): the poses point the right way (m48 wings spread V, m1 trailing) but
cannot cover the sprite wing. Honest conclusion: the pose gain waits for PLAN STEP 2 (wing geometry), then re-run
`gargoyle_pose_overrides.py` with a `--targets` of all measured frames and re-pick per frame.

## STEP 2 (partial): wing geometry per sprite

Measured (mechlab turntable channel maps, rows 0-45, `tools/comparison/gargoyle_wing_sheet.py`): sprite wing span ~122 px (views 0/10), 59 px
side (5); channel pixels view 0 P580/S452/T1312, view 10 P1355/S195/T1270. In the channel maps the membrane is P (gold, palette
32-47 range under default scheme, NOT red), spars/ribs T (blue), claws/hooks S (red); there is no fixed-white pixel in the wing.
Trailing edge: ~7 strips between thick blue ribs, shallow chevron scallops.
Model change: box root tube removed; 7 gold strips (two triangles each, notch pulled 8% to the joint) between 8 tapered blue ribs
(r 1.1 -> 0.5) fanning from W1, root fill R1-W1-R2, thicker 8-sided spars, red leading-edge spikes (2 on the spar + 1 at the tip).
Same bones, so poses stay valid. Result: view 0/3/5/10/15 IoU 0.751/.715/.798/.757/.710 -> 0.750/.724/.792/.758/.714 (mean 0.746 -> 0.748);
channel mismatch 35.7% -> 37.3% (not improved). Deeper notches (12-30%) lowered IoU (0.72/0.70), so kept shallow.
Not done: hangar overlay / strips rerun, true white spikes, ribs not yet matched to the sprite's chevron layout; pose re-pick produced
no new geometry-dependent targets (solver aims the same bones), poses.json left unchanged.

## HANDS + FEET (big pincers, crescent talons)

Measured at 8x on MECHLAB views 0/5/10 (`tools/comparison/gargoyle_hand_foot.py out.png 0,5,10 [--ascii] [--render=build/gargoyle/mech]`:
sprite channel map | model | 50% blend, crops grown 7 px round the model part pixels). Channel of both parts per the json masks: **S (red)**
only (hand pixels: S; foot pixels: S, the thin blue shin T enters from above).

| Part | View | Sprite | Model before | Model after |
|---|---|---|---|---|
| hand (red px, whole view) | f00 front | 309 px (both hands + elbow discs), pincer ~10 px long, jaws 8-9 rows apart, C opening outward | 80 | 175 |
| hand | f05 side (end-on) | 11-56 px, 5 x 12 box | 27 | 46 (5 x 34 incl. arm) |
| hand | f10 back | 68 px | 56 | 101 |
| foot (red px, both feet) | f00 | 139 px, hollow crescent 14 wide x 12 tall per foot: pad on top, tips curl down at both ends | 138 | 197 (13 rows) |
| foot | f05 | 105 px, 12 x 17, talons fan forward | ~37 | 122 (17 x 16) |
| foot | f10 | 98 px, 35 x 6 | 119 | 173 |

Hangar overlay (`hangar_overlay.py gargoyle --no-hd`, region px sprite / model before -> after, mismatch % before -> after):
hands f00 39 / 14 -> 67 (78 -> 69%); f03 37 / 15 -> 21 (64 -> 48%); f05 41 / 2 -> 0 (95 -> 98%, end-on hand still hidden behind the
forearm); f10 141 / 5 -> 26 (97 -> 90%; the sprite region also counts wing pixels, unreachable by hands); feet f00 36 / 26 -> 58 (70 -> 76%),
f05 69 / 37 -> 16 (58 -> 83%), f10 28 / 41 -> 36 (87 -> 93%) - the sprite-pixel-box "feet" region is a crude row band, the crop above
(S px, hollow crescent) is the better gauge. IoU f00 0.699 -> 0.743, f03 0.623 -> 0.663, f05 0.769 -> 0.774, f10 0.710 -> 0.743, f15 0.613 -> 0.626;
channel mismatch f00 39.5 -> 35.2, f03 37.7 -> 36.0, f05 36.2 -> 37.3, f10 36.5 -> 37.2.

Model: `wrist` (S box overlapping the forearm end, 5.2 x 5.4 x 5.6) + `pincer0/1_*` (two tapered 8-sided claws, r 2.6, C curl, tips ~11 px out)
on bone `hand_*`; `foot_pad` (loft, overlaps the shin end and ankle disc) + three tapered claws `talon0-2_*` (outer/inner curl down at the pad
ends, middle one forward) + heel spur on bone `foot_*`. Bone names unchanged, poses unchanged. Honest gaps: the sprite's crescent is hollow
under the pad and thinner than ours; the side/back hand numbers do not move much because the sprite "hand" region there is mostly arm/wing.

## BARREL CHEST + RIB SLATS

`tools/comparison/gargoyle_torso_sheet.py out.png 0,5,10 [--render=build/gargoyle/mech]` (sprite | model | 50% blend, 8x).
Measured on MECHLAB views 0/5/10 (blue chest block at shoulder rows 25-31, arms/wings excluded by eye):

| View | Sprite | Model before | Model after |
|---|---|---|---|
| f00 front, chest width | ~24-26 px at the shoulders, tapering to ~8 px at the waist | 14 px (hw 7) | 24 px (hw 12) |
| f05 side, chest depth | ~20-22 px, leaning forward (top front further out) | ~16 px (cols 5-21) | ~18 px (cols 3.5-21.5) |
| f10 back, chest width | ~24 px | 14 px | 24 px |

Change (geometry only, no bone changes): `chest` loft widened to hw 8 / 11 / 12 / 10.5 at rows 36 / 31 / 27 / 24.5 and deepened at the front;
four thin white plates `rib0-3` (channel W) on the chest front at side rows 25.5-33.
Hangar overlay (`hangar_overlay.py gargoyle --no-hd`) before -> after: IoU f00 0.74 -> 0.75, f03 0.66 -> 0.68, f05 0.77 -> 0.76, f10 0.74 -> 0.74;
channel mismatch f00 34 -> 34%, f03 35 -> 35%, f05 36 -> 36%, f10 37 -> 37%, f15 43 -> 43%; sprite-only f00 8.2 -> 7.2%.
The whole-view channel mismatch hardly moves (the rest of the body dominates it); the front blend now reads as a broad barrel instead of a tube.
Gaps: the sprite's ribs are fine dithered red/white chevrons under the arms (the existing grille/slats), our white plates are four plain bands.

## STEP: legs + spines (digitigrade, hock, ankle spur)

Sheet: `tools/comparison/gargoyle_legs_sheet.py <out.png> 0,5,10 [--render=build/gargoyle/mech]` (8x sprite | model | 50% blend; local, contains original art).
Seen before (sprite vs model): legs ~5 px wide in the front view and ~8 px deep in the side view, the shin kinks back at the hock (side
view, ~55% down the shin) and ends in a blue ankle spur pointing down/back (back view: spike 4-5 px below the foot pad); the model was
a straight thin tube (side ~6 px) with a tiny red heel stub. The "long curved spines" are these two blue ankle/heel spines (one per leg);
the sprite has no other long spines (the red crest is the head crest, unchanged).
Change (geometry only, same bones, poses stay valid): thigh/shin lofts thicker mostly in depth (x), shin loft knee -> hock (swept back
2.2 px) -> ankle, `hock` block (r 2.8, overlaps shin above and below), bigger `knee` block (overlaps thigh end and shin top by ~3 px),
`spur_*` = 4-segment blue claw 1.7 px root, 8-9 px long, curving back and down (was a 1.2 px red stub, ~5 px).
Hangar overlay (`--scale game`/HEAD tool, same mode before/after), shin px sprite/model: front 157/127 -> 157/183, 3/4 199/157 -> 199/209,
side 137/-> 137/137, back 157/115 -> 157/173; shin mismatch front/3-4/back 59-61% -> 31/51/31%. MECHLAB IoU f00/f03/f05/f10 0.74/0.67/0.75/0.73
(mean 0.71 -> 0.72). Remaining: front-view stance offset (model legs ~2 px outside the sprite at the hip), model front shin ~15% too wide,
the leg-sheet group metric stays ~46-58% because the crescent feet and the stance offset dominate it.

### m41 kick f1-f3 IK attempt (rejected)
Leg targets read by eye from the sprite (tools/blender/gargoyle_kick_targets.json, applied with `gargoyle_pose_overrides.py --targets tools/blender/gargoyle_kick_targets.json --only 41:1,41:2,41:3`). IoU old -> new: f1 0.684 -> 0.593, f2 0.685 -> 0.612, f3 0.627 -> 0.560; the sheet showed no visible gain, so poses.json keeps the old frames. Lint still reports m41 foot_r in head 0.74-0.87: the sprite's extended horizontal limb may be the arm/claw rather than the leg (limb-swap like Thorn), needs a closer look before a retry.

### m41 kick limb assignment (retry, no swap found; poses.json unchanged)
Sprite read at 8x (m41 f0-f3 against m42 punch and m11 idle). In f1-f3 two limbs reach right: the UPPER one is thin, bends once and ends in a
hooked white claw (same hand as in the m42 punch and the idle guard): it is the ARM (f1 elbow ~(90,31) hand ~(105,30); f2 (94,27)->(113,23);
f3 (100,20)->(115,14)). The LOWER one is thick, starts at the hip and ends in the flat white blade foot (f1 down-right to (104,45), f2 and f3
nearly horizontal to ~(119,33) / (122,26)): it is the kicking LEG. So the first attempt's leg targets were on the right limb; there is no limb swap
as in Thorn. The wings sit behind the torso (red membrane at left), the standing leg goes down-left to the foot at ~(55,78).
Retry with the arm targets added (`arms` entries in gargoyle_kick_targets.json, shoulder side l and r both tried): IoU old -> new f1 0.684 -> 0.57/0.58,
f2 0.685 -> 0.61/0.60, f3 0.627 -> 0.54/0.57; the sheet shows the model's kicking leg still hanging while the arm reaches, so poses.json stays on the old
frames (not applied). The stored library already extends the arm and raises thigh_r; the remaining defect (lint: m41 foot_r in head 0.74-0.87) is
therefore a model/bone-length or hip-offset problem (leg bones shorter than the sprite's ~45 px leg), to fix by lengthening the leg before any retarget.

### Kick limb stretch tried (m41 f1-f3), not kept
`"stretch": true` on the kicking-leg targets (first leg of 41:1..3) and the arm targets renamed `arms_read` (so only legs are solved), applied with
`gargoyle_pose_overrides.py --targets tools/blender/gargoyle_kick_targets.json --only 41:1,41:2,41:3`: scales thigh/shin_r 1.08 (f1), 1.37 (f2), thigh/shin_l 1.47 (f3).
The foot now leaves the head area and reaches toward the sprite foot, but silhouette IoU old -> new f1 0.684 -> 0.592, f2 0.685 -> 0.613, f3 0.627 -> 0.589
(all worse than the -0.03 tolerance, the old arm-driven reach covers more of the sprite), so poses.json stays on the old frames. Flags are kept in the
targets file for a retry once the arm/leg roles are settled.

## Stage 1: repair bay (R), 2100 detail pass

Method: VS.BK anim 5 front sprite (`reference/local/vs_front/gargoyle.png`, har_id 8) vs `HarStage3D.set_repair_pose`
through `tools/dev/hangar_views.gd` (box 95,7,121,83), sprite | model | diff, crops = sprite bbox + 10%
(full/head/arms/legs). Local scripts: `~/.hermes/cache/scratch/gg/` (run.sh, sc2.sh, ev.py, sheet.py).
CAVEAT: the extracted repair sprite has a horizontal text-band artifact across the chest/wing roots and the head is not
legible, so head/chest rows are low-confidence; wings, arms, legs, feet read fine.
New in `set_repair_pose`: `wing_deg` (rotates the `wing_root_*` chain in the screen plane; `REPAIR_WING_DEG[8]=28`,
`--wing=` in hangar_views). Scan (IoU / model bbox x, sprite bbox 44..181): arm 40 .520 (28..196), 48 .527, 56 .533 at
T-pose wings; wings +20 .516 (34..191), +35/arm 55 .492 (40..185), +50 .427 (46..179); arm 46/wing 28 .483, 52/wing 28 .508
(37..188, final). IoU drops as wings rise because the sprite's wings are fuller than the model's; fit by eye: wing
leading edge ~50 deg up in the sprite, 28 compromise keeps the model's thinner membrane from leaving a hole; upper arm
~50-52 deg down, straight.

| # | Part | Sprite vs model | Sev | px | Status |
|---|---|---|---|---|---|
| R1 | wing pose | sprite: wings stand up-out (~50 deg), tips at the top corners; model T-pose wings spread ~10 deg, bbox 29..196 vs sprite 44..181 | H | ~15 per side | FIXED (pose): `wing_deg` 28, bbox 37..188 |
| R2 | wing area/shape | sprite wings are broad and fill the corner under the leading edge down to shoulder height (gold panels between blue spars); model membrane is thin, spars sparse, leaves green/red holes (diff ~17% sprite-only) | H | 10-15 | not fixed: structural (membrane width/panels, wing_mid/tip lengths) |
| R3 | arm pose | sprite: straight thin arm ~50 deg down; model was 40 deg | M | ~6 | FIXED: `REPAIR_ARM_DEG[8]=52` |
| R4 | arm length | model arms ~8 px longer per side, hands overshoot the sprite's hands | M | 8 | FIXED for the repair bay only: `REPAIR_ARM_LEN[8]=0.8` (plug_report.gd -> `set_repair_pose(arm_len)`, scales upperarm/forearm along their axis and pulls the children toward the shoulder). The MECHLAB turntable (view 0, arm span sprite 119 px vs model 120 px) shows the model arms are NOT too long, so the model, bones and poses.json stay unchanged (no pose rebase needed) |
| R5 | hands | sprite: small red pincer hooking outward-up at the arm end; model: larger open C pincer with thick jaws pointing down | M | 5 | not fixed: structural (hand rework) |
| R6 | legs | sprite: two thin close-set legs (gap ~4 px at the hip, nearly parallel), model: A-stance, ~2 px thicker, wider apart at the feet | M | 3-5 | not fixed: leg part/stance (repair pose may also close the hips) |
| R7 | feet | sprite: red crescent/fan feet 14 px wide with up-curled tips; model: flat plate + 3 separate cone talons | M | 6 | not fixed: structural (foot talon rework) |
| R8 | head | sprite head hidden behind the extraction text band (a black oval at ~chest top); model: small helmet dome with side plates | L | n/a | unjudged (sprite artifact); head ~85% channel mismatch is the band |
| R9 | chest/ribs | sprite chest grey/blue wedge narrowing to the waist; model barrel with 3 wide slats reads stacked | L | 3 | not fixed: low confidence (text band) |
| R10 | thumb horns | sprite shows a dark spike above the head; model's two thin white horns rise either side | L | 2 | not fixed |

Structural rework needed: R2 (wing membranes), R5 (hands), R7 (feet), R6/R4 (legs/arm length).

## HANDS + FEET round 2 (pincer hands, fan feet; R5/R7)
Crops at 8x, turntable views 0/3/5/10/15 (`tools/comparison/gargoyle_hand_foot.py out.png 0,3,5,10,15 --render=build/gargoyle/mech`) and the
repair bay (`hangar_overlay.py gargoyle`, arm 48). Sprite hand: thin red C, ~9-10 px long, jaws ~8 rows apart, tips hooking outward-up; end-on in
side views (5 x 12 px). Sprite foot: solid red crescent/fan, 14 px wide x 12 tall (front), U with up-curled tips, three finger lobes fanning forward
in side/3-4 views (12-17 px). Old model: hand = 2.6-radius C pointing down (174 front px vs sprite ~39), foot = flat pad + 3 cone talons pointing down.
Rebuilt: hands = small wrist block + two r1.3 tapered lobes (upper hooks up at the tip, lower curls up slightly); feet = small hub pad + three r2.3
tapered claws fanning out/forward, tips curling up (outer/inner splay in y, middle reaches forward); bone names unchanged, claws start inside the
pad/wrist (overlap >= 1.5 px).
Numbers sprite S px / model S px (mismatch %), before -> after: hand f00 (sprite count includes elbow discs) model 174 -> 70; hand f05 67 -> 23;
foot f00 139 / 214 -> 221 (52 -> 67%), f05 105 / 135 -> 137 (61 -> 61%), f10 98 / 167 -> 149 (57 -> 72%). Hand shape now matches (small hooked pincer);
foot mismatch % rose slightly because the claw tips no longer sit on the sprite's filled crescent: the sprite foot is a solid fan, ours is three
separate slim claws. Remaining gap: fill the crescent between the claws (web/pad), hand tips could curl further.

## Fight poses pass (ground + kick)
- `tools/blender/fit_gargoyle_ground.py` (new): shifts planted frames of m11/m10/m42/m48 to the sprite's lowest row (15 frames, max 2.5 px; m11 f1 and m10 f2 restored, IoU drop > 0.03). Flight, kicks, hits untouched.
- m41 f1-f3 re-solved from `gargoyle_kick_targets.json` (legs only; thigh/shin scale up to 1.47): kick leg no longer in the helmet (lint 16 -> 14 violating frames on core moves), IoU m41 0.665 -> 0.615 (kept by eye + lint).
- Still open: m31 f1/f2/f9 and m48 f0-f4 shins through the head, m48 f4-f6 hand/foot roll ~80 deg, m48 wing r through head; m31 airborne frames have no planted ground.

## Flight and victory legs (m31 f1/f2/f9, m48 f0-f6)
Legs re-solved from `tools/blender/gargoyle_flight_targets.json` (hip/knee/ankle/toe read by eye on 6x grid sheets, `level_foot`, stretch <= 1.04 used):
`gargoyle_pose_overrides.py --targets tools/blender/gargoyle_flight_targets.json`. Lint m31+m48: 11 -> 8 violating frames; all shins/feet in head/torso and
foot rolls (m31 f1 136, m48 f4-f6) gone. By eye the new legs hang/plant like the sprite (m48 symmetric, feet parallel); IoU m48 f0 .63->.65, f4 .55->.56, f6 .55->.58,
others -0.02..-0.06 (kept: no limb through head). Wing chain targets from gargoyle_wing_measured.json on m48 f2-f6 gave IoU -0.1 and did not clear
`x_gargoyle_wing_r` in head (bind-pose root), so not applied. Open: m48 f2 forearm_l in head (0.71), m48 f5/f6 hand_r roll 78, wing_r head 0.2 (f2-f6), m31 f1/f7/f9 minor (<=0.1); airborne ground not addressed.

## Connectivity + solid body pass
`har_connectivity.py --hars gargoyle`: floating groups 4 -> 0, rest gaps>0.3 5 -> 0, weak joints 10 -> 0, bad posed states 26 -> 2 (worst 6.00 -> 2.19 px).
- forearm>hand 12.76 px was an audit artefact + real: the forearm rod welded to the upper-arm rod (island owned by upperarm), leaving only the elbow disc on forearm. Forearm rod now starts 1.2 px inside the upper arm (own island) and the wrist block reaches 3 px into it (overlap 1.6 px at the island level, wrist box 4+ px).
- chest>wing_mid 11.17 px: wing_root had no parts. New `scapula` block (T) on wing_root, buried ~3.8 px in the chest back and holding R1/R2; spar0 + strip_root moved to wing_root so wing_root>wing_mid overlaps through joint_w1.
- neck>head: neck top runs 5 px up into the hood (overlap 2.6 px). Rib slats sunk into the chest (were 0.7 px off it).
- SOLID: `chest_core` (T, under barrel chest/rib slats, overlaps abdomen/neck) and `pelvis_core` (T, hip to hip, overlaps abdomen and thigh tops); thigh tops extended 7 px into the pelvis, hip ball r 3.4; ankle disc 2 px into the shin.
- m48 f1/f2 pelvis>thigh opening (5.2 px) is pose-driven (thigh_l/r quaternions up to ~66 deg, no stretch on that frame); it is now 1.8 px (m48 f2) and 2.2 px (m41 f3): hidden by the deeper overlap, still > 0.5 px in those 2 frames.
- Turntable IoU f00 0.76/0.76, f05 0.62/0.63, f10 0.75/0.75 (before/after).

## Clipping audit of 54203f9: visible joints restored, buried connectors
54203f9 made the hip joint bigger (r 2.6 -> 3.4), moved/lengthened the ankle and wrist pieces, extended thigh/neck/forearm, and added a large `scapula` block on the wing root plus `chest_core`/`pelvis_core`; at 8x (20 mechlab views) that changed 352766 px vs the previous model (blue slabs over the back grille in view 10: 23950 px; a blob at each hip; a wide neck/chest outline). Now `hip`, `ankle`, `wrist`, `forearm`, `thigh`, `neck` have their pre-54203f9 shapes again, `scapula`/`chest_core`/`pelvis_core` are gone, and the links are buried pins (`CONNECTORS` + `conn_thumb_upperarm`, `conn_wingroot_chest`): neck>head (the 1.2 px gap is crossed by a visible 1.2 px stub), abdomen>chest, hip>thigh, ankle>shin, wrist>forearm (r 0.6-1.6, >= 0.6 px deep except across rest gaps). Wing root: first spar and root plate only touch the chest back (thin plate + tube), no pin fits with margin 0.6, so a 1 px pin on the chest bone ends in the spar cap (short visible stub). The rib slats keep their back faces sunk into the chest (flat decals; rib3 floated without it): 1888 px left vs the pre-54203f9 model in view 0. Strip_root/spar0 stay on the `wing_root` bone.
Pixel diff vs the pre-54203f9 model over 20 views: 352766 (HEAD) -> 42892 (fixed). Audit (`har_connectivity.py --hars gargoyle`): floating 0, rest gaps 0, weak joints 0. Posed: 8 bad states / worst 5.22 px (m48 victory, pelvis>thigh; HEAD had 2 / 2.19 thanks to the stretched hip) = the same 5.22 px as before 54203f9: known cost of keeping the hip ball round.

## R table redo with the clean bay
Method: clean bay `reference/local/vs_front/gargoyle.png` (gantry bars band chest/waist/head, so torso/head verdicts use the turntable views 0/3/5/10). Model drawn with the production repair pose (a throwaway copy of `hangar_overlay.py`: `--arm 52 --armlen=0.8 --wing=28`, no forearm flags because Gargoyle is not in `REPAIR_FOREARM_DOWN`; deleted afterwards, `HANGAR_OVERLAY.md` not touched by me). Bay IoU 0.40 (model-only 47.6 %, the sprite wings are narrower), turntable IoU 0.74 / 0.69 / 0.76 / 0.71 (views 0/3/5/10). Deltas are logical 320x200 px, model minus sprite. Review image `r_gargoyle.png` (bay | sprite | before | after, R4 and R2).

| # | claim | measurement | verdict | fix |
|---|---|---|---|---|
| R1 | wing pose: wings up-out ~50 deg | bay wing bbox x 35.25..189.75 vs 44..181 (model +8.75 px per side at `wing_deg` 28); turntable view 0 arms 20..130 vs 19.25..130.75 (<= 1 px). Wing scan in the bay (IoU .40 / .39 / .36 at 28 / 40 / 52 deg): raising wings lowers IoU | STILL OPEN (bay only, model angle right on the turntable) | none (the angle scan says 28 is best) |
| R2 | model wing membrane thin, sparse | arms/wing px bay 4016 vs 2708 (model-only 2220, sprite-only 912), turntable view 0 1774 vs 1466 (+21 %), mismatch 26 %. The model wings are LARGER, not thinner; the shape (broad panels) still differs | WRONG (area); shape mismatch STILL OPEN | none (structural) |
| R3 | arm ~50 deg down | arms bbox bottom 94.5 vs 95 (-0.5 px) with `REPAIR_ARM_DEG[8]` 52 | SETTLED (arm angle) | - |
| R4 | arms ~8 px too long, hands overshoot | bay hand bbox x 48.25..176.75 vs 55..171 (+12.5 px total, 6.25 per side) at armlen 0.8; turntable view 0 hands 15.5..134.25 vs 14..136: model 3 px SHORTER. Combat/turntable arms are not too long | CONFIRMED in the repair bay only, WRONG on the turntable | FIXED (repair only): `REPAIR_ARM_LEN[8]` 0.8 -> 0.7 in plug_report.gd: hands x 51.75..173.25 (+5.5 total, 2.75 per side), hand top -1.5 / bottom +0.5 px, hand px 95 vs 108. Armlen 0.6 overshoots the other way (hands 4.5 px too high). Bay IoU 0.40 -> 0.39 (noise) |
| R5 | hands: small red pincer vs larger C pincer | bay hand px 144 vs 108 (+33 %, 64 % mismatch); turntable view 0 hand px 27 vs 39 (model SMALLER, 75 % mismatch) | STILL OPEN (bay and turntable disagree) | none |
| R6 | legs: sprite thin and close, model thicker and wider | bay shins x 87.5..137.5 vs 94..133 (+11 px total), thigh bbox unusable (arm bleed); turntable view 0 thighs 64.5..85.5 vs 65..86 (<= 0.5 px), shins -3.5 px narrower, view 3 shins -3 px | CONFIRMED in the bay (repair stance), WRONG on the turntable | none (> 2 px, repair-only `REPAIR_PART_ADJ` item: shin offset ~3 px inward) |
| R7 | feet: crescent fan, model plate + 3 cones | bay feet 85.75..139.25 vs 90..136 (+7.5 px total), px 237 vs 152; turntable view 0 feet 58..92 vs 57..94 (-3 px), view 3 +4.5 | STILL OPEN (bay wider, turntable narrower) | none |
| R8 | head hidden behind the extraction band | bay head px 76 vs 515 (band), turntable view 0 head region 6 vs 28 px (band too) | UNJUDGED (sprite artifact) | - |
| R9 | chest/ribs: wedge vs barrel | turntable view 0 chest px 589 vs 618, bbox identical, mismatch 5 %; views 3 and 10 10 % / similar; bay bottom +5.75 is the torso/waist split | WRONG (no 3 px error on the turntable) | none |
| R10 | thumb horns: dark spike above the head | view 0 head top -0.25 px; view 3 sprite spike top 6.0 vs model 8.75 (+2.75 px taller in the sprite) | STILL OPEN (one view, 2.75 px) | none |

Verdicts: 2 WRONG (R2 area, R9), 1 SETTLED (R3), 1 FIXED repair-only (R4), 5 STILL OPEN (R1, R5, R6, R7, R10; R4/R5/R6/R7 bay-only claims are contradicted by the turntable), 1 UNJUDGED (R8).

**Pelvis>thigh posed gap (m48 f1 5.22 px, f2 4.37 px)**: tried a longer `conn_hip_thigh` (t1 12.862 -> 18.9, 6 px beyond the ball): the audit pair is the thigh LOFT against the hip ball, the connector is a separate island, so the reported worst stayed 5.22 px (bad states 8 -> 7) and the rod ends in empty space above the ball (the pelvis bone owns only the hip balls, nothing to bury it in). Reverted, `gargoyle_parts.py` unchanged. The gap is pose-driven (thigh quaternions ~66 deg on m48 f1/f2; frames viewed, no visible hole). Closing it needs the pose rebase or a visible deeper thigh top, i.e. a model change the owner rule forbids.

Checks: parts/glb/blend/components untouched, connectivity floating 0 / rest gaps 0 / weak 0 / posed 8 (worst 5.22) unchanged; unit tests 218, 0 failures, 0 SCRIPT ERROR; turntable IoU unchanged (repair-only change); strips of moves 11, 41, 42, 48 viewed. Not checked: row-level turntable profiles for R1/R2 (wing shape), views 15, R10 on views 5/10, HD sprite.
