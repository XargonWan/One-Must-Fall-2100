# Flail: rebuilt to match the sprites (clean authoring, Jaguar bar)

Reference: native MECHLAB turntable (anim 22, `reference/local/turntable/flail`) = shape authority; HD remaster
(local only) read for detail. Parts: `tools/blender/hars/flail_parts.py`, hook `flail_sculpt.py` (sculpt_clean
writer, hull only for scale/skeleton). Skeleton as before: legs = chain (thigh) + wheel hub (shin) + wheel (foot).

Acceptance sheet per view (orig colourised | model recoloured the same way | 50% blend | channel diff):
`~/.hermes/cache/scratch/flail_final_sheet.png` (local, contains original art).
Same-scale silhouette IoU / channel agreement: f00 0.75/0.79, f03 0.70/0.67, f05 0.69/0.53, f10 0.78/0.78,
f15 0.72/0.61. IoU is a guide only.

Default scheme: T = blue, P = gold, S = red.

| View | Feature (sprite) | Model part | Matches by eye |
|---|---|---|---|
| front | wide flat blue slab out to the shoulders, full height cols 18-98, thin tapered tips cols 8-18 (rows 35-41) | `slab` (loft along y, tapered end sections) | yes |
| front/side | raised trapezoid head block ("dome") on top centre, red visor slit, small gold emblem | `head`, `visor`, `emblem` | yes |
| front/side | two big gold fangs curving down/forward under the front | `fang*` | yes |
| all | two gold pillars with blue ball tops and red collars at the base | `pil_rod`, `pil_ball`, `pil_collar` | yes |
| side/back/HD | blue chain running down behind each pillar from the ball into the slab | `pil_link0-8` | yes |
| front | gold arm rod out to a red ball joint, gold rod down to a blue fist box with two red bands | `arm_rod`, `arm_ball`, `fore_rod`, `fist`, `fist_band*` | yes |
| front | gold ribbed column down the middle with a red collar on top, blue axle | `column0-4`, `col_collar`, `axle` | yes |
| front | short blue chains under the slab to gold spiked clamps on the drums | `link0-3`, `clamp`, `clamp_spike*` | yes |
| front/3-4 | blue drums (cols 29-48) with two rings of 8 gold cone spikes, sprite size | `drum`, `spike*` | yes (size from the front columns/rows) |
| 3-4/HD | red hub boss on the drum's outer face | `hub` | yes |

Still different (honest list): in the 3/4 view (f03) the sprite's arm line slopes more steeply (near fist and
wheels lower) than the model, so the blend shows a vertical offset there; in the side view (f05) the sprite's
near slab end reads as a forward wedge (cols 0-12) which a forward-swept tip did not reproduce (tried: IoU
dropped, reverted); slab top is a plain chamfered box, the HD's segmented chevron plates are not modelled
(HD-only detail).

## Repair bay (VS.BK anim 5), stage 1

Sprite `reference/local/vs_front/flail.png` vs the model through the production `HarStage3D.set_repair_pose`
(`tools/dev/hangar_views.gd` + `hangar_overlay.eval_rep`, 4x, calibrated scale). Fitted entry in
`plug_report.gd`: `REPAIR_ARM_DEG[7]=55`, `REPAIR_FOREARM_DOWN` += 7, `REPAIR_FOREARM_OUT[7]=-40`.
Scan (arm 15-90 x forearm none/-40/+40/-80/0): IoU 0.474-0.508, i.e. flat; the pose cannot fix the table below
(arm length/shape is geometry). Baseline arm 48: 0.500; chosen 55/-40: 0.508 (sprite-only 18%, model-only 31%).
Review image: `~/.hermes/cache/scratch/review/flail_repair.png` (local, contains original art).

| # | Part | Sprite vs model | Sev | px (sprite px) | Status |
|---|---|---|---|---|---|
| R1 | Slab ends | sprite slab stops ~8 px short each side at this pose; model slab tips are wider and flare out (green wedges) | H | ~10 per side | open (slab end is the arm root; no repair-only bone for it) |
| R2 | Arm/strut | sprite shows a long slanted strut/chain from the slab end to below the drums (bottom corners); model arm is a short rod ending in a ball | H | ~25 long | open (geometry; turntable arm rod wins) |
| R3 | Fists | sprite fists are not visible as boxes at the strut ends; model fist boxes sit beside the drums | M | ~12 box | tried `hide` hand_l/r via REPAIR_PART_ADJ: repair IoU 0.508 -> 0.501, reverted |
| R4 | Pillars | sprite pillars: dark segmented rod with small cap, thinner; model rod is plain with a big ball top, slightly left of the sprite's (red/green strip) | M | 2-3 offset, ball +2 | tried (rod r 2.3 -> 2.8 / ball 4.0): front/back turntable IoU -0.02..-0.03, reverted |
| R5 | Slab top/head | sprite dome is a flat dark dish with a ridge; model dome is a taller trapezoid block | M | ~4 high | tried (head block 1 px lower/narrower): view 10 -0.02, reverted |
| R6 | Slab front | sprite has a dark striped/ribbed front band; model is a flat grey chamfer | L | band ~6 | open (paint) |
| R7 | Drums | sprite drums are lower/darker with only a few spikes; model drums sit ~4 px higher with 8+ spikes each | M | ~4 down | tried (drums 1.5 px lower, r 8.3, spikes +0.4): front views 0/10 -0.06, reverted |
| R8 | Axle | sprite axle is a dark bar slightly below the drum centre; model axle is thin and level | L | 2 | open |
| R9 | Column | sprite ribbed column is shorter with a thicker dark collar; model column is longer, with 5 rings | L | ~3 | open |
| R10 | Clamps/chains | sprite has hanging chains between slab and drums; model has small gold crowns | L | ~6 | open |

Repair arm/forearm angles fitted by scan (done). R1-R10 are for the next stages.


## Stage 2: 20 turntable views (perspective D=500, in-game hangar_views + hangar_overlay.eval_tt), 5 sheets x top/low

Baseline IoU per view 0..19: .787 .726 .637 .628 .731 .719 .722 .719 .735 .774 .705 .740 .717 .727 .738 .718 .702 .629 .646 .734, mean 0.712.
Repair bay (arm 55, forearm down, out -40): 0.508.

| # | Part | View(s) | Sprite vs model | Sev | px | Status |
|---|---|---|---|---|---|---|
| T1 | Head block | 0, 8-11, 19 | model top ~1 px too tall and ~1 px wide on each side (green rim) | L | 1 | tried (top -1, sides -0.7): IoU change +-0.01, back view 10 -0.02: reverted |
| T2 | Slab ends | 0, 8-10, 19 | model slab end top ~1 px high (green band at the tips) | L | 1 | tried (-0.7): no gain, reverted |
| T3 | Pillars | 4-7, 12-15, 16-18 | sprite pillar + chain read ~2 px thicker than the model rod (red strip beside it), ball ~0.5 px bigger | M | 2 | tried (rod 2.8, ball 4.0, chain wider): side views +0.00, front/back 0/10 -0.03..-0.06: reverted (pillars show in front/back too) |
| T4 | Drums/spikes | 0-3, 8-9, 11-13, 16-19 | sprite drums+spikes reach ~1.5 px lower (red along the bottom), sprite is spikier; model drum inner edge 1 px too close to the column (green in the windows) | M | 1.5 | tried (drums -1.5, r 8.3, spikes +0.4): front views 0/10 -0.06: reverted |
| T5 | Axle | 0, 8, 10 | sprite axle is a dark bar 2 px below the model's (red bar) | L | 2 | tried with T4 (lower, r 2.9): reverted with it |
| T6 | Fangs/clamps | 2-3, 12-14 | clamp crowns and fang tips differ by 2-3 px in the 3/4 views (red/green blotches) | M | 2-3 | not fixed |
| T7 | Column | 0-3 | sprite column flares wider at the top collar | L | 1 | not fixed |
| T8 | Chain links | 4-7, 12-19 | sprite chains are lacy/thicker, model boxes thin and regular | L | 1-2 | not fixed (see T3) |

Result: every geometry change that helped one group of views cost the front/back views (0, 9, 10: .787/.774/.705), which carry the largest area, by more than the 0.02 limit, so
all were reverted; `flail_parts.py` is unchanged from stage 1 and the turntable IoU is unchanged (mean 0.712). A combined variant (head, slab ends, pillars, drums) averaged 0.697-0.713.
Repair-only adjustment tried (hide fists) lowered the repair IoU 0.508 -> 0.501: reverted. Net: no model change this stage; the measured numbers above are the next stage's input.


## Stage 3: structural fixes judged by eye (owner: up to -0.04 turntable IoU accepted)

Repair bay IoU 0.508 -> 0.574; turntable (20 views, persp) mean 0.712 -> 0.708 (views 0/5/10/15: .787/.719/.705/.718 -> .778/.705/.686/.700).
Review image (local): `~/.hermes/cache/scratch/review/flail_stage3.png`. Repair-only geometry uses `_rp_` bones (collapsed outside the
repair pose) and `REPAIR_PART_ADJ[7]` in `har_stage_3d.gd`.

| # | Status | What changed |
|---|---|---|
| R1 | fixed (repair) | slab end tips are own bones `x_flail_tip_r/l`, folded (scale y 0.05) in the repair pose; turntable unchanged |
| R2 | fixed (repair) | the turntable shows only the short arm rod + fist (no strut), so the long slanted strut/chain is repair-only `x_flail_rp_strut_r/l` (4-point tube chain with ball joints, slab end to below the drums); arm rod/ball/fist are hidden in the repair pose |
| R3 | fixed (repair) | fists hidden with the arm (the strut replaces them) |
| R4 | partly | pillars slimmer (rod r 2.3 -> 2.05 with slim rings, cap ball 3.6 -> 3.1); the turntable pillar is a plain smooth rod, so beads/thin rod (tried r 1.5-1.9) cost the side views and were relaxed |
| R5 | fixed | dome top ~1.4 rows lower, flatter dish, thin ridge box on top |
| R6 | fixed (repair) | dark ribbed front band is repair-only `x_flail_rp_band` (BORE plate + 14 steel ribs) |
| R7 | partly | drums 1 px lower on the turntable (axle with them) and ~4 px lower in the repair pose; 4 spikes per ring (was 8) instead of the requested 5-6 per drum, since the turntable sprite is spiky in side views (3 per ring: views 5/15 -0.05). Darker drums: not done (paint channel is the player colour) |
| R8 | partly | axle follows the drums (1 px lower) |
| R9 | fixed | column 4 rings (was 5), thicker collar (4.4 rows, r 5.8) |
| R10 | not fixed | clamps/chains unchanged |

## Pose library format 2: first look

Library committed in 0d19940 (370 poses, fit mean IoU 0.437, unvalidated). This is a LOOK only: no pose was changed.
In-game strips (`tools/dev/pose_strip.gd --har=flail --colors=2,5,8`, rows: P1 / 50% blend / P2 mirrored) and
sprite | 3D | blend sheets (`render_pose3d_batch.py` + `limb_sheet.py`) for the moves below were inspected by eye.
IoU = mean over the move's frames, format 1 (cee9e6e) vs format 2 (0d19940); the format-1 values are from an older,
different model and were fitted in a different camera, so the comparison is indicative only.

| move | frames | what looks right | what is wrong | severity | IoU f1 -> f2 |
|---|---|---|---|---|---|
| 11 idle | 10 | slab, two pillar rods, spiked drums and axle column read as Flail; base sits at the ground point, no visible sinking | pose changes frame to frame (slab tilt, drum offset flips between frames: popping in the blend row); fists are boxes beside the drums instead of at the strut ends; chain/strut hanging from the slab ends is a short stiff rod, sprite has a long slanted chain | M | 0.648 -> 0.652 |
| 10 walk | 5 | slab + pillars + drums coherent in f2-f4 | f0 and f1 (and the blend between them): drum ball detached to the side, slab turned edge-on, fist box floats away from the arm; drums bob up/down more than the sprite | H | 0.715 -> 0.734 |
| 41 kick | 5 | slab lifts and tilts like the sprite in f2-f4; drums stay under the slab | f0-f1 slab/drums intertwined with arms (limbs through the body); the sprite's long chain arc above the slab is missing; fists float below the slab ends, not attached to a strut; base not planted in f3 (drums swing out) | M | 0.605 -> 0.630 |
| 42 punch | 4 | f0-f1 compact guard fine | f2-f3 slab swings flat and wide, one drum goes up beside the slab (drum on the strut at the wrong place), the other drum stays under; fists box out of reach of the strut | H | 0.599 -> 0.585 |
| 48 victory | 6 | steady slab with drums; no flips | drums and fists alternate side between frames; slab nearly edge-on in blend frames; fists dangle on thin rods instead of the sprite's arms | M | 0.551 -> 0.593 |
| 20 (cat 2, long attack) | 9 | slab horizontal with drum pair, base planted | the thin strut rods hang as stiff legs from the slab ends (sprite has none there); slab tilts up in f5-f7 and the drum pair rolls (f5/f8); roll not matching sprite | M | 0.552 -> 0.544 |
| 23 (cat 2) | 8 | roughly slab over drums | not inspected closely | L | 0.545 -> 0.580 |
| 25 | 8 | not inspected closely | not inspected closely | ? | 0.598 -> 0.630 |
| 31 / 39 (cat 6) | 9 | not inspected closely | not inspected closely | ? | 0.510 -> 0.565 |
| 32-38 (grab/throw, 12 frames) | 12 | f0-f2 ok | f3-f4 the throw tumble: slab/drums tipped over and drum column detached; f5-f11 (held-pose, ~0.42 IoU) all frames near identical, slab squashed on the body with the arm out; mirrored P2 row consistent | H | 0.501 -> 0.511 |
| 44 | 4 | f0-f1 | f2-f3 IoU 0.49 (lower half of the body wrong), not inspected visually | M | 0.627 -> 0.621 |
| 7 | 5 | - | IoU collapses (0.01-0.03): 3D does not cover the sprite at all; not inspected visually | H | 0.759 -> 0.013 |
| 12 / 13 / 14 (25 frames) | 25 | - | IoU 0.01-0.11 (was ~0.75); strip shows tiny upright models far from the sprite, probably scale/position of small or effect frames wrong | H | 0.747 -> 0.065 |
| 55 / 56 / 57 | 6 | f2 only (0.74) | other frames 0.07-0.59 (lying/fall frames): model lying pose does not match; flip/roll handling | H | 0.755 -> 0.434 |

Cross-cutting: (1) the model has no chain: the sprite's slanted chain/strut from the slab end to below the drums is a stiff
rod pair that shows as two thin legs hanging from the slab in the side-on frames (20:3, 11:0); (2) fists are separate boxes
that drift away from the strut ends; (3) drum position flips between neighbouring frames (left/right of the axle),
so blends pop; (4) roll of the slab in kick/punch is large and not in the sprite; (5) ground contact looks right in idle
and walk, and the base is not seen sinking; it swings out only in 41 f3 and the throw.

## Connectivity pass (rest audit `tools/comparison/har_connectivity.py --hars flail`)

Before: 5 floating groups (drum/axle assembly of 21 parts, three column blocks), 4 rest gaps, 6 weak joints, 33 components.
After: floating 0, rest gaps 0, weak joints 0 (posed-state gaps are the pose library's, untouched here).

| joint | before gap/overlap px | after | change (all buried, silhouette change <= 0.5 px) |
|---|---|---|---|
| shin>foot (clamp > drum spike) | 0.74 / 0 | 0.02 / 1.8 | the up-pointing drum spike (spike0_0) is 2.4 px longer and ends 0.5 px wide, tip inside the clamp |
| forearm>hand | 0.05 / 0.8 | 0.15 / 4.85 | `fore_rod` reaches 4.5 px further into the fist box |
| pelvis blocks 2-5 | 0.44 apart | overlap | each column block's top ring reaches 1.9 rows into the block above; collar top buried in the slab |
| column > axle | 2 px see-through slit | solid | new gold stub `col_neck` (r 2.2) joins the last column block and the axle |
| upperarm>forearm | 0.01 / 1.27 | 0.02 / 2.01 | `arm_rod` ends at the red ball centre |
| visor / emblem | visor floated 0.4 px off the chamfered slab | joined | both boxes start 2.4-2.8 px inside the slab |
| pelvis>thigh | 20.4 / 0 | 0.05 / 1.27 | NOT a skinning artefact: the chain links hang from the slab (chest bone) while the skeleton parents the thighs to the pelvis, whose only geometry (column, axle) is 20 px below. Fixed with a hidden pelvis `hip_beam` inside the slab that crosses the top chain link (that link reaches 4.5 px up into it). Overlap is capped by the 1 px thick link. |

## Stray slab (owner report: grey striped rectangle on the face)

It was `rp_band` + 14 `rp_rib` (bone `x_flail_rp_band`, R6): a BORE-grey plate with steel ribs across the slab front. R6 was
read from the VS.BK repair sprite, whose ribbed band is the gantry bars crossing the sprite (see the SOURCE LIMITS note), and
no turntable view or fight frame has it. Removed (parts and bone); R6 is void. In the T-pose mechlab render it was visible as a grey
striped bar across the slab front (the `_rp_` collapse only happens in the game's pose path), review `flail_head.png`.

## Muzzle (owner: the sprite's snout protrudes)

Turntable view 5 (sprite, leftmost opaque column per row, col 1 = most forward): row 25 col 19 (head top front) -> row 29 col 14
-> row 33 col 10 (slab front) -> row 34-40 col 7..3 (red) -> row 44-48 col 1. The snout is a red wedge that juts 9 px forward of
the slab front (18 px ahead of the head top) over ~11 rows; the front view shows it as a ~4 px wide red bar under the visor.
Model before: only a flat 1.3 px emblem plate and the fang tusks (tips at col 2). Now: head-bone `muzzle` loft (S red; back 2.8 px
inside the slab so it is connected, chest>head overlap 3.0 px, tip at col 1, 4 px wide tapering to 2); the emblem plate is
shortened to rows 32.6-34.4 above it. View 5 IoU 0.730 -> 0.744, views 0/3 0.741/0.750 -> 0.743/0.751.

## Muzzle re-reading (car-like?)

Step A, reading only, NO model change. Owner: "re-check the muzzle, it should look more like... a CAR maybe?". Sources: turntable
views 0, 1, 2, 3, 4, 5, 6, 8, 10, 12, 15, 19 (luminance `f*.png`, channel map `c*.png`/`f*.json`, rows 12-58), fight idle m11 f0-4,
HD sprites `fighter-FLAIL` (entries 439, 526, idle; HD only used where the sprite shows the same thing). Sheet (views 0, 3, 5 at 8x:
sprite | channel map | our model | annotations, cyan = sprite outline, yellow = ours): `~/.hermes/cache/scratch/review/flail_muzzle_reading.png`.
Rows/cols are MECHLAB frame px of each view; P = red, S = cream, T = blue in the channel map.

What the sprite head is: a wide flat blue slab (rows 28-41 in view 0, cols 18-97 = 80 px, ~14 rows) with a 28x5 px dome on top (rows 23-27),
a recessed face plate on the slab front and a RAKED nose. It is a predator/serpent head (HD: gold fangs, two slanted red eye slits, gold
slotted vent on the cheek, red round pods at the outer corners), not a vehicle front. Nothing in views 1, 2, 4, 6, 8, 10, 12, 15, 19
adds a snout element: 8/10/12 show a plain boat-hull slab + dome (no front elements, they are the back/side of it), 15 is edge-on.

| element | measured (sprite) | ours | channel (sprite / ours) |
|---|---|---|---|
| snout length, side view 5 | tip col 1 (rows 44-50, col 0 at 50-51); slab front col 10 at row 33 -> juts 9 px; 16-18 px ahead of the head top (col 17-19, rows 25-26) | tip col 3-5 (rows 44-50) -> 2-4 px short; slab front col 11 | P (red wedge edge, rows 34-40 cols 3-9, rows 43-50 cols 1-5) / S |
| nose profile, view 5 | ONE straight raked line from head top (r25 c17) to tip (r49 c1): 16 cols x 24 rows = ~56 deg below horizontal (34 deg from vertical); segments 25-33: 41 deg from vertical, 33-44: 39 deg; last 4 rows vertical at col 1 | vertical slab front at col 11 for rows 32-37, then slopes (col 10 at r38 -> col 3 at r46-48): the rake starts ~5 rows late and is 4-8 px behind the sprite at rows 34-40 (sprite col 7..3, ours col 11..8) | T body + P edge / T + S |
| hood (top plane sloping toward the front) | none: the top is the dome (rows 23-27, 28 px wide, flat 15 px crest) on a flat slab; no separate long, shallow top plane. The only forward slope is the 56 deg nose rake, far steeper than a hood (a car hood is 5-15 deg) | dome + slab, same | T / T |
| bumper-like flat front face | none: no vertical front face and no full-width lower lip. The lowest forward point is a 2-4 px wide red keel. Front view: red bar is 4 px (rows 33-36) then 2 px (rows 37-40) = 8 rows tall, ~5 % of the slab width | red wedge 4 px wide (S), parts file rows 34-44.5, tip rows 44.5; no 2 px lower half | P / S |
| front face plate (view 0) | rectangular recessed plate, 22 px wide x 13 rows (cols 48-70, rows 29-41), dark frame 1-2 px (cols 47-49 and 68-70), lit inside; it is the only flat frontal element, and the visor + red slot sit on it | no plate: visor box (20 px wide, rows 29.6-31.6) and emblem only | T frame / T |
| grille slats | no horizontal slats anywhere. One vertical centre slot (the red bar, 4 -> 2 px wide, rows 33-40, i.e. a single centre bar like an old radiator split, not several bars) = 1 bar, 0 horizontal bars. HD shows a small gold slotted vent (5-6 vertical slits) on the cheek of the slab in one 3/4 frame only (not in sprite views: NOT used) | none (single red wedge) | P / S |
| lamps / eyes | no round lamps. Eyes = two cream S strokes forming a shallow chevron (peak at centre), view 0 rows 30-31: row 30 cols 55-62, row 31 cols 49-57 and 60-68, i.e. each stroke ~9 px long, 1-2 px thick, ~10 deg; in view 3 it is one diagonal S stroke rows 33-41 (the same two slits seen from 54 deg). HD agrees: 2 slanted red slits. Round red pods exist only at the outer slab corners (HD), 3-4 px | visor box, 20 px x 2 rows, flat (no chevron) | S (the sprite's red in HD is the recolour channel S) / S |
| side fenders / wheel arches | none on the head. The slab ends flare into two flat wing plates (view 0 rows 28-35, out to the arm mounts) = wings, not arches. Wheels are the discs on the legs, far below | wing plates exist | T / T |
| lower air dam / splitter | the red keel (rows 43-50 side view) is the only lower front part; the 20 px red mass under the slab in view 0 (rows 42-53, cols 46-69) is the hub/stem top, not the snout | fang tusks P (cols 49/66, rows 41-47) | P / P |
| fangs | red in the channel map (P; gold in HD): view 0 rows 42-47 cols 46-52 and 63-69, side forward to col 1-3 | matches (P tubes) | P / P |

Verdict: the sprite snout does NOT read as a car front. There is no hood plane, no flat bumper face and no grille bars, and no round
headlamps or wheel arches on the head. What it has is a raked wedge nose (one ~56 deg line from the head top to a red keel at the lowest
front), a recessed rectangular face plate (22x13 px, the closest thing to a car grille opening, with a single vertical red centre slot),
a chevron of two slanted eye slits (the closest thing to headlamps, but 1-2 px thin, not round) and flat wing plates at the slab ends
(the closest thing to fenders). If the owner wants a "car-like" reading, the elements that carry it are the face plate + centre slot
(grille), the eye chevron (lamps) and the single raked line (low wedge nose); hood/bumper/slats would be HD-less inventions.
Differences to ours to fix in step B (not done here): (1) the nose rake must start at the head top and run straight to the keel (ours is
a vertical front until row 37, 4-8 px short at rows 34-40, tip 2-4 px short); (2) the red keel is P in the sprite, ours is S; (3) ours
has no face-plate frame (22x13 recessed rectangle) and a flat visor instead of the chevron; (4) our front-view bar stays 4 px wide to
the tip (sprite: 4 px rows 33-36, then 2 px rows 37-40).

## Wheel assembly measured (step A, measure only, no model change)

Owner: "two PARALLEL WHEELS on a crooked (skewed) T with a SHOCK-ABSORBER ROD holding them". Measured on the Flail MECHLAB turntable
(`reference/local/turntable/flail/`, `fNN` luminance, `cNN` channel map, har id 7; views 0, 2, 3, 5, 8, 10, 15) and the fight frames
m11 f0-4 / m10 f0-4 (`reference/local/hars/7/frames/`), 8x crops of the lower body. Our model = `build/flail/mech/mNN.png`
(MECHLAB camera, resized to 320x200 and cropped like `parts_overlay.py --render`). Coordinates are sprite px of the turntable
frame (view 0 frame = 115x77, view 3 = 73x89, view 5 = 41x91); fight-frame numbers are in FIGHT scale, about 1.3x the turntable scale
(wheel tip D ~24 in the turntable, ~31 in the fight frames). Sheet (views 0, 3, 5: luminance | channel map | our model | annotations):
`~/.hermes/cache/scratch/review/flail_wheels_measured.png`. Scripts: `~/.hermes/cache/scratch/fs/wm*.py`.
Confidence: **C** = read exactly from pixels/mask rows, **E** = estimated (fit or by eye on a noisy region, +-2 px / +-5 deg).

### Wheel discs

| element | sprite (measured) | conf | our model | difference |
|---|---|---|---|---|
| layout | view 0: two wheels side by side, centres x=38.5 and 77.0, symmetric about x=57.5 (the stem axis), same rows (body rows 58-72) | C | `Y_WHEEL` = FY(38.5), mirrored, same rows (50-76 bbox) | same |
| gap between wheels | view 0: left wheel x 30-48, right x 68-86 -> clear gap x 49-67 = **19 px** (centre-to-centre 38.5) | C | wheels x 31-50 / 68-87 -> gap 17-18 px | ours 1-2 px too close |
| wheel width (axle direction) | **19-20 px** (left 30..48 = 19, right 68..86 = 19); barrel-like, NOT thin: two spike rings (cols 31-35 and 41-46) over one drum | C | 19.8 px drum (`_yd0..._yd1`) + 12-gon | width equal; the earlier "thin disc" reading was wrong |
| wheel diameter, rim body | view 0 body rows 58-72 = **15 px** edge-on (turntable); view 5 face-on rim ~17 (r ~8.5); fight scale r ~12 (silhouette valleys), tyre ring outer r ~9-10, dark hub disc r ~4-5 | E (r), C (rows) | `R_DRUM` 8.6 (D 17.2) | equal |
| diameter incl. spikes | view 0 rows 55-75 (D ~21 edge-on, 15 deg camera); view 5 ~24-25 wide x 23 tall (tip r ~12-13); fight scale tip r 14-18 (mean ~15.5) | C/E | tip r 13.8 (R 8.6 + 5.2), longest 16.2 | equal within 1 px |
| rim spikes | silhouette peaks of the face-on wheel every ~36 deg (m10 f1: 21, 60, 96, 135, 165 deg; m11 f3: 45, 78, 120, 153, 189 deg) = **about 10 per revolution**, length ~3 px turntable / ~4 px fight scale above the rim, red (P) pyramids on the blue (T) tyre; in view 0 two rings (cols ~33 and ~43) | E | 4 gold cone spikes per ring x 2 rings (stagger 45 deg), 5.2 px long | ours: 4/ring vs ~10/rev, and 5.2 px vs ~3-4 px: too few and too long |
| hub | dark disc r ~4-5 inside a grey tyre ring (outer r ~9-10 fight scale), no boss sticking out; in view 3 the near wheel shows tyre ring + hub dish | E | red boss r 4.4 sticking 1.2 px out of the face | ours is a protruding red boss, sprite hub is a dish |
| axle between wheels | view 0 rows **63-67 = 5 px** thick, x 49-67 (19 long), dark (lum ~60), blue (T) | C | `axle` 5.2 px (R 2.6), rows 62-66, same x | ours ~1 row higher |

### T mount (stem and crossbar)

| element | sprite (measured) | conf | our model | difference |
|---|---|---|---|---|
| stem position/size | view 0: ribbed column x 53-62 (**10 px** wide) from the slab underside (row 43) to the axle (row 63), **19-20 px** long, centred x=57.5; side view 5: ~16 px deep (x 13-29, may include slab shadow) | C (view 0), E (depth) | `column0-3` x 53-62 equivalent | same footprint |
| stem skew, T-pose turntable | view 0: left-right skew **0 deg** (axis x=57.5 top and bottom, wheels symmetric); view 3: axis (33,47)->(32,66) = ~2 deg; view 5: vertical. **The turntable T-pose is NOT crooked.** | C (view 0), E (3, 5) | vertical | same |
| skew in the fight frames | the column leans with the body: bottom toward the BACK by ~5-12 deg (m11 f0 ~3 deg, m11 f3/f4 ~10-12 deg, m10 f1/f3 ~10 deg), and the wheel hub hangs OFF the stem foot: hub-to-stem-foot offset (7 px behind, 6 px below) in m11 f0, i.e. the wheel is carried forward/aside of the stem (this is the "crooked T" the owner sees) | E (the dark-pixel fit was contaminated by the body shadow, values are by eye on the 14x grids) | stem + axle rigid on `pelvis`/`foot`; pose library moves them with the bones, no offset | the offset hub is a pose/rig effect: check after re-fit, not a T-pose shape error |
| crossbar (axle) tilt | view 0: **0 deg** (rows 63-67 both ends); view 3: wheel centres (18,64) and (42,76.5): 29 deg on screen, expected 22 deg for a horizontal axle at yaw 54 deg and 15 deg camera -> **~6 deg extra pitch** (near wheel lower), within the noise of the centre estimates | E | horizontal | at most ~6 deg, not clearly crooked |
| stem/crossbar thickness | stem 10 px wide x ~16 deep, axle 5 px | C | stem 8.8 x 9.2 (R 4.4/4.6), axle 5.2 | our stem ~1 px thinner, side depth ~7 px thinner (view 5: sprite 16 deep, model ~9-10) |

### Shock-absorber rod and struts

| element | sprite (measured) | conf | our model | difference |
|---|---|---|---|---|
| ribbed stem as damper | the central column has 4 horizontal collars/ribs, pitch **5 px** (rows 48, 53, 58, 62 in view 0), red (S) top collar over gold (P) body; this is the only part that reads as a piston-and-collar shock absorber | C | `column0-3`, 4 blocks, red top collar | same idea; collars need the 5 px pitch check |
| thin bright rod | view 5: bright straight bar x 19-22, rows 53-58 (**4 px wide x 6 long**) inside the stem; fight frames: light vertical bar next to the dark stem, m11 f0 x 49-51, y 47-56 (2 px x 10); no separate second rod was found in any turntable view | E | none | missing (small); there is no independent strut parallel to the stem |
| slab-to-wheel struts | view 0: blue chain x 29-32 (left) and 83-86 (right), rows 43-50 (3-4 px wide), then a red clamp cone x 30-36 / 80-88, rows 49-57; total **16 px** (rows 42-58) from the slab underside to the wheel top, vertical (0 deg); views 2/8: chain with links, ~20 px, leaning ~10 deg | C (view 0), E (2/8) | `link0-3` + `clamp`: reaches lower than the sprite's (green model-only sliver) | roughly ok; if the owner's "rod" is this, it is a chain + clamp, not a straight rod |

### Verdict for step B (not done here)

1. Turntable: wheel size, gap (19), axle (5 px) and stem footprint already match within 1-2 px. Real differences: **spikes ~10/rev, 3-4 px long** (ours 4/ring, 5.2), **dish hub** (ours red boss), stem side depth ~16 (ours ~9), gap 19 (ours 17-18).
2. "Crooked T": absent in the T-pose (0 deg); it is a fight-frame effect (stem leans ~5-12 deg back, hub offset from the stem foot, near wheel ~6 deg lower). Needs the pose library, not a new part.
3. "Shock-absorber rod": the only rod-like element with collars is the central stem (4 collars, 5 px pitch) plus a 4x6 bright piston inside it; no extra parallel rod exists in the turntable. Ask the owner whether he means the stem or the slab chains before adding geometry.

### Connectivity (har_connectivity.py --hars flail, CONNECTIVITY.md restored)

- 114 parts, 33 connected components at rest; 5 floating groups (largest: foot_l/foot_r/pelvis, 21 parts, 0.74 px gap at shin>foot; three pelvis plates 0.44 px; one head part 0.4 px).
- Weak rest joints: 6 (pelvis>thigh_r gap 20.96 px, pelvis>thigh_l 20.38 px, shin>foot l/r 0.74 px, forearm>hand l/r overlap only 0.8 px).
- Posed: 32 bad posed states (rest-attached pairs separating when posed); 127 joint-states over 0.5 px; worst gap 6.00 px (capped): tpose pelvis>thigh both, m11 f8 shin_l>foot_l 5.81, m10 f3 shin_r>foot_r 5.16, m10 f0-f3 chest/forearm and thigh/shin 6.0 px.
- Repair-bay pose is included in these numbers.

### Wheels step B: rebuilt (status)

Review image: `~/.hermes/cache/scratch/review/flail_wheels_rebuilt.png` (sprite | before | after, views 0/3/5 at 8x + in-game idle strip).

| item | status |
|---|---|
| wheels: 19 px barrel, centres x 38.5/77, gap 19 px (was 17.5), rim r 8.5, tip r 12 | fixed |
| rim spikes: 10 SHORT pyramids per revolution (every 36 deg, 3.5 px), two aligned rings, channel P (red in the c-map) on the T tyre | fixed (was 4/ring, 5.2 px) |
| hub: dark dish (BORE) r 4.6, only 0.2 px proud, inside a grey (STEEL) ring r 4.4-6.8 standing 0.9 px proud = recessed; no red boss | fixed |
| axle 5 px thick (R 2.5), 1 row lower (rows 63-67), ends buried 1.6 px in the barrels | fixed |
| central stem = damper: 10 px wide (collars 10, body 8.8), 16 px deep (was ~9), rows 43-63, collars at rows 48/53/58/62 (5 px pitch), top collar + body P, rib collars T (the c-map has blue ribs there, not a gold/red colour split: sprite stem body = P), steel piston bar 4 px wide, rows 52-59, 1.4 px proud of the front with its own steel collar | fixed |
| chain struts: link chain + red (P) cone clamp ending on the wheel top (clamp no longer floats, no spike under it) | fixed; the long slanted blue struts still visible in the MECHLAB T-pose render are the repair-only `rp_strut` (collapsed in game), left alone (R2) |
| crooked T in fight frames | NOT a part. Pose library check: stem/hub parts sit on `pelvis`/`foot_*` so they follow the bones, but `pelvis` rotation is CONSTANT within m11 f2-f9 (150 deg from f0, spread < 0.1 deg) and within m10 f1-f4: the 5-12 deg backward lean of the stem and the hub offset (7 px behind, 6 px below in m11 f0) are missing in the strips. Report only; needs a pose re-trace of pelvis/foot offsets, no hack added. m11 f0/f1 sit in another pelvis basin (150 deg apart), visible as the odd first two strip tiles |
| ground contact | tip radius fell 13.8 -> 12: re-ran `fit_flail_ground.py --apply` (21 frames shifted, max 4.0 px; re-measure 0 frames to shift) |
| connectivity (`har_connectivity.py --hars flail`) | floating 0, rest gaps 0, weak 0 (min rest overlap 1.27 px at pelvis>thigh, pre-existing); bad posed states 32 -> 23; CONNECTIVITY.md restored |
| turntable IoU views 0/3/5/10 (parts_overlay) | 0.746/0.765/0.716/0.761 -> 0.764/0.771/0.742/0.775; channel mismatch 30.0 -> 29.7 % |

## Head/slab shell per owner annotation: reading

Step A (read + compare only, no model change). Sources: owner's annotated turntable luminance view 17 (local only,
never committed), `reference/local/turntable/flail/f17.png`/`c17.png` and views 16, 18, 19, 0, 1, 3, 5 at 4-8x; our
model through `parts_overlay.py flail out.png 17 1` (flat paint, same camera, IoU 0.751 in view 17). Sheet (local):
`~/.hermes/cache/scratch/review/flail_shell_reading.png` = sprite f17 | owner annotation | channel map c17 | ours | diff, 7x.
The annotation was registered to the sprite by mask correlation (scale 6.85, offset 22,30), so green/light-blue
strokes map to sprite pixels (px = turntable frame pixels; cols/rows inside the 76x89 f17 box unless noted).

Owner reading: WHITE = upper shell (domed hull), seen as a CAR HOOD (cofano): a smoothly domed top plane, crowned
across, with a soft raised swell on it (LIGHT BLUE) and an arced screen/eyes band across it (GREEN, arced because the
hood is bulged); red circle = ball tip of the left pillar.

| element | the sprite shows | ours now | what to change |
|---|---|---|---|
| Hood (upper shell) crown | View 0 (front): hood top row 23 (15 px flat crown, cols 50-64), widening 1.6 px/row to 28 px (cols 44-71) at row 27; the slab top edge is row 28 (81 px wide, cols 18-98) -> crown ~5 rows above the slab edge. Seen from view 17 the white outline covers the hood plus swept wing plates: cols ~12-65, rows ~24-47, i.e. one long smoothly curved top plane, no panel seams on the crown | `head` loft (4 rings, z rows 29 -> 23.9): height 5.1 OK, but top 17 px wide (sprite 15) and 11 px deep (sprite ~8), base 28 x 19 (sprite 28 x 22); reads as a flat dish | keep height 5; narrow the crown to ~15 x 8, add a 5th ring so the shoulder rounds (circular section, not chamfered rect); base depth 22 |
| Hood length / front rake | View 5 (side): top row 24 is cols 19-28 (8 px), rows 27/29/33 are cols 16-32 / 14-32 / 10-32: front edge rakes 1:1 (~45 deg) over 9 cols, rear edge ~0.55:1 (steeper). The hood is a long wedge-like bonnet sloping DOWN to the nose, not a symmetric dome | rings centred on the slab: symmetric, rear and front slope equal, nose reaches the slab front only at the base | offset the crown toward the rear (x cols ~19-28), slope the front ring forward to col 10; this is what gives the bonnet look in view 17 |
| Side curvature (crowned) | Views 0/19: the sides roll down smoothly from the 15 px crown to the slab edge (rim highlight band continuous with the wing plates in view 17); no vertical flanks | chamfer 2.0-2.5 flat facets, visible edge line | smooth-shaded ring set (24+ segments or 35-50 deg autosmooth), sides curve over ~6 px of y per row of drop |
| Soft raised swell (light blue) | Strokes: 3 parallel arcs on each side of the screen on the hood (cols ~30-53, rows 31-47 in f17, red-mask lum 204, mostly T, ~2 S/P pixels) plus a short group at the slab root near the left pillar (cols 18-30, rows 40-47). They run ACROSS the hood parallel to the screen, i.e. the surface swells gently in bands each side of the eyes, ~1-2 px high. Colour stays T (a shading swell, not a part) | `head_ridge`: one hard box along y, x cols 17.6-24.4, 20 long, 1.6 high | replace by a soft low swell (lofted bump ~1.5 px, rounded) following the hood crown on both sides of the screen; no hard box edge |
| Screen = eyes (green) | f17 green mask: cols 43-52, rows 32-38 (10 x 7 px diagonal band, ~12 px long in the view) across the hood; channel S (9 px) with T edge (10, stroke slack). In view 0 it is the S band rows 30-31, cols 46-67 (21 y wide, 2 rows high), the centre one row higher than the flanks (sag ~1 px over 21 -> arc radius ~55 px); view 19 shows it as a dark rounded-rectangle window with a V mark (front plate recessed below the hood rim) | `visor`: flat box S, y 47.5-67.5, rows 29.6-31.6 at the slab front face (x -2.8..0.6): right width/rows but flat and on the front face | bend the band to the hood cross-section (centre up, ends 1 px lower, radius ~55 px), lay it ON the dome surface, 2 px high, 21 px wide, S channel; keep the V emblem (P) under it |
| Wing plates / rim | The shell edge flares into two plates swept up/back (cream S tips at cols ~60-75, rows 24-36 in c17, rim lum ~230) | slab ends are flat thin tips (`slab_tip_*`) | DONE (wing step): `wing_plate` (T, chest bone, 5-station loft cols 36->19, crest rows 28.6->25.2, 2.4 px thick, window slides rearward 12-30 -> 20.5-32 side cols) + `wing_tip` cream S rim at the outer end, buried in the plate; spallina steps replaced. Bonnet/screen/swells/splitter untouched (owner-approved f84347c, tag owner-approved/flail-hood). Turntable mean 0.680 -> 0.682, IoU views 0/1/3/5/10/17 not lower. Plates are subtle: the sprite plate is a few rows high |
| Left pillar ball tip (red circle) | Ball at cols 19-26, rows 11-17 (7 px wide, centre ~22.5, 14), channel T (grey-blue), stalk 4-5 px wide P/T rising from the slab root at cols ~20-25 | `pil_ball` r 3.1 on T, `pil_rod` P; ball centre falls on the sprite's in the diff (green only at the ring) | no change needed; just keep T on the ball |
| Channels (c17 under the strokes) | green: S 9 / T 10; light blue: T 58 / S 17 / P 2; whole hood is T, with S only on the screen and wing tips | head/ridge T, visor/muzzle S, emblem P | same assignment, screen stays the only S on the hood top |

Next step (B, model change): rebuild `head` as the hood (rear-offset crown 15 x 8, front rake 1:1, smooth rings), add the
soft swell bands, arc the screen onto it, then re-check views 17, 16, 18, 19, 0, 5 with the 50% blend.

### Hood rebuild (step B) - status
- `head` = hood: 24-segment superellipse rings (smooth shaded, no chamfer facets), crest 9 rows above the slab edge (owner's red outline overrode the 5-row reading: the hood must be prominent), crown ~15 x 8 px shifted rearward (cols 19-27), front rake 1:1 landing on the slab front (col 10) at the slab edge (row 28), rear 0.55:1, base 28 x 22 buried 2.5 rows in the slab. Done.
- `head_ridge` box replaced by `hood_swell_f0-2` / `hood_swell_b0-2` (three soft low arcs each side of the screen) plus `root_swell0-2` (both slab roots, next to the pillars); each 1 px high, overlap >= 0.9 px. Done.
- `visor` = arced S panel (21 px wide, 2 rows, centre 1 px above the ends, r~55) laid on the hood front flank, 0.2 px proud. Done.
- Turntable IoU before -> after (views 0/3/5/10/17): 0.741/0.728/0.718/0.751/0.752 -> 0.724/0.711/0.719/0.741/0.738 (max drop 0.017). Connectivity: floating 0, rest gaps 0, weak joints 0.
- Not matching: hood does not yet arch over the whole front-right half like the owner's outline (it is a crowned raised shell, narrower than his canopy); wing plates/rim untouched (step C).
- SPALLINA (owner: 'anche la spallina e errata', outline around the left pillar foot): sprite view 17 shows the pillar rising from a bulged base with the short swell group at the slab root. Added `spallina` (16-segment cap around each pillar foot, crest ~4.5 rows over the slab edge, buried 2 rows, the pillar rod passes through it) + `spallina_step1/2` (two stepped plates sweeping outward toward the wing), T channel, both sides, on the chest bone. Not matching: the outline's notched rear edge is only approximated by the two steps; views 16/18/15 not re-measured.
- IoU after the spallina (0/3/5/10/17): 0.711/0.706/0.719/0.728/0.735 (view 17 -0.017 vs 0.752). Connectivity unchanged (floating 0, rest gaps 0).

## Upper shell v2: wide forward bonnet (owner: not a dome)
Owner feedback: the shell is a long, wide, solid nose thrusting forward, refined to a 1990s race-car bonnet (low, flat-ish, wide, soft crown, wedge nose, splitter lip, arced screen on top). Built as one x-axis loft (`head`, 24-segment superellipse rings, exponent 3.2): crest ~4.5 rows over the slab edge (row 23.6), full width (half 14 px) to 60% of the length, blunt rounded nose 9 px past the slab front (col 10 -> col 1.5), low tip (row 37), `splitter` lip (S, wide red-keel plate) merged with the muzzle, six soft swells arc across the top, the arced eye screen lies on the sloped top. Spallinas, wings, bones unchanged. Turntable IoU view 17 .763 -> .779, view 5 .788, view 3 .729; connectivity floating 0, rest gaps 0; unit tests 197/0 failures. Review: review/flail_beak.png.

## Clipping audit of e4d4a20: arm rod restored, buried pin, column neck taper
e4d4a20 pushed the gold arm rod's end 2 px further (to the ball centre); the rod axis sits below the ball's centre, so the red rod end poked out under the round red ball (rod end 162 px at 8x in view 0, 3308 px over the 20 mechlab views vs the restored rod). The arm rod is back at its pre-e4d4a20 length (FY(7.0)); the joint is now a 0.4 px buried pin (`conn_arm_rod_ball`, upperarm bone, tilted from the rod axis up to the ball centre line, every vertex >= 0.6 px deep except the 1 px stretch across the thin rod/ball gap). `col_neck` (gold stub between the last collar ring and the axle) poked 0.25 px out of the axle: its lower end now tapers to r 1.4 and ends inside the axle. Pixel diff vs the restored shapes: 757 px (neck taper only). Audit: floating 0, rest gaps 0 (posed bad states 23 / worst 4.86 px are identical at e4d4a20 HEAD, not touched here). Fist rod, hip beam, top chain link, collar flange: checked, buried (min depth 1.1-4.2 px), unchanged.

## Poses step 1: collapsed moves diagnosed (poses2)

Looked at in-game strips (`pose_strip.gd --har=flail --moves=... --colors=2,5,8`) next to the AF sprite frames at the same scale.

| move | cause | action |
|---|---|---|
| 7 (5 fr, 1-7 px), 8 (4 fr) | not a body anim: tiny dot/spark effect objects (category 9, move string `0`); the fitter put a full body on a 3 px sprite (IoU 0.013/0.038) | pose entries removed (sprite drawn as is) |
| 12/13/14 (25 fr each, 9-17 px) | debris/shard effect objects (`!` moves), same spurious fit (IoU 0.065/0.023/0.016) | removed |
| 55/57 (6 fr), 56 (6 fr) | fireball / flame-crescent effect sprites (19-45 px, round), not the lying body (IoU 0.434/0.155/0.434) | removed |
| 23, 25, 31, 44 | real body frames, genuine fit limit (IoU 0.586/0.628/0.565/0.612): the sprite body is rolled 15-35 deg (44 f2/f3, idle, walk slab slanted) while the fitted slab stays near level; re-fit of 44,10,23,25,41,42,20 (new proxy, ~35 min) changed means by under 0.015 (10 +.005, 44 -.009, 41 -.014, 42 -.007) so the old library was kept | unchanged |

Damper stem tilt: sprite idle f2-f9 and walk f1-f4 lean the stem ~10 deg (bottom back). Tried a 10 deg screen-plane roll on `pelvis` for those frames: strips show no visible change (the stem does not follow the pelvis global quaternion alone), reverted. Still open: needs a tilt of pelvis + stem skinning, or the fit allowed a body roll.

After: connectivity `--hars flail` 0 floating / 0 rest gaps / 23 bad posed states / worst 4.86 px (unchanged); unit tests 218, 0 failures, 0 SCRIPT ERROR. Review image: review/flail_poses2.png.

## Poses step 2: body roll + damper stem lean (roll)

Rig: new bone `x_flail_stem` (child of `pelvis`, pivot = axle centre, tail = slab underside; declared in `tools/blender/hars/flail.json` extra_bones, placed in `flail_parts.py` BONES). The stem parts (`stem`, `col_collar`, `col_ring*`, `piston*`, `col_neck`) moved from `pelvis` to it; axle and hip beam stay on `pelvis`. Rest model identical: 20 MECHLAB views re-rendered before/after, 0 differing pixels. `hip_beam` top raised 14.6 -> 17.6 (buried in the slab) because the stem used to be the only pelvis part touching the chest at rest (rest gap 1.1 px otherwise); still 0 pixels different. The sprite stem lean measured from P pixels below the slab (rough, by eye-checked fit of column pixels): about -7..-9 deg in idle, -3..-6 in walk (bottom back).

Fit: `fit_pose_library_3d.py --roll` adds a regularised search (chest 3-axis, spine/pelvis roll, stem lean +-30 deg in 5 deg steps), roll penalty beyond 40 deg, stem beyond 25 deg, stem depth axes 0.05/rad. Re-fitted moves 11, 10, 44, 23, 25, 31 only, 4 jobs.

| move | mean IoU before | after |
|---|---|---|
| 11 idle | .652 | .676 |
| 10 walk | .734 | .766 |
| 44 | .621 | .670 |
| 23 | .580 | .599 |
| 25 | .630 | .629 (unchanged) |
| 31 | .565 | .572 |

(41/42/20 not re-fitted.) The stem now leans in 44 poses (idle/walk/44/23/25/31). Not better: idle f4 alone is .618 -> .610; 25 does not improve; the slab/chain roll is limited because the chains (thigh bones) hang from `pelvis`, so rolling the chest relative to the pelvis can pull the chain tops off the slab. Connectivity `--hars flail`: 0 floating / 0 rest gaps / 26 bad posed states (was 23) / worst 4.86 px: three more posed bad states from the roll, the one regression of this step. Review image: review/flail_roll.png.

### Poses step 2b: posed connectivity after the roll

Audit (`har_connectivity.py --hars flail`, core moves 11/10/41/42/48 + T-pose + repair): before the roll 23 bad posed states (worst 4.86 px), after 633fa08 26 (worst 4.86). EVERY bad state was a `pelvis>thigh_l/r` gap (pelvis-bone hip block vs thigh): the fit places each bone independently (global quaternion + offset), so a thigh solved to the sprite leg can sit up to ~5 px from the pelvis hip block. It is leg-vs-hip fit slack, not stem/chain stretch. The 3 new states were m10/f1 (0.98), m11/f6 (2.84), m11/f8 (0.75); m10/f0 also grew 1.90 -> 4.86 and m11/f1, f3 to 4.3-4.5. m41/m42/m48 are identical before and after the roll.

Fix: the `pelvis` bone offset (poses.json b.pelvis[4:7]) of the 26 bad frames is moved by a per-frame vector (Nelder-Mead on min |d| + gap penalty over all pelvis>X pairs, 0.67-5.6 px; the chest/spine/thigh pairs are part of the objective) so every pelvis pair gap is <= 0.15 px in the solver and 0.38 px in the full audit. Only the pelvis island moves; legs, chest and stem keep their fitted places, so the silhouette changes only inside the hip block (hidden under the slab in the strips). Result: 0 floating, 0 rest gaps, 0 bad posed states, worst posed gap 0.38 px. Model, GLB and rest renders untouched. Silhouette IoU was not re-measured (the `iou` fields in poses.json are fit-time values); in the strips (11, 10, 44, 23, 41, colours 2) before/after are indistinguishable by eye at the hip. Remaining: none in the audited states; moves outside the core set (`--all`: 248 states at 633fa08^, same pelvis>thigh cause) are not fixed.

## Hip snap (step B2): thigh and stem starts in poses

Per frame, the thigh bone (l/r) is translated toward the pelvis hip block by the minimal vector that closes the
pelvis>thigh gap plus 0.5 px (nearest-sample vector from the connectivity audit, gaps 0.3..6.5 px), consecutive-frame
change of the correction limited to 1.9 px. The lower leg (shin/foot) follows by the smallest fraction lambda of that
vector (bisection) that keeps thigh>shin <= 0.25 px, so the fitted foot/knee positions barely move (IoU unchanged, +-0.004
on the nine tracked moves). Stem (`x_flail_stem`) with its subtree takes the full vector.
Audit: core 20 -> 0 bad states (worst 0.25 px); --all 228 -> 12 bad. Remaining (listed, not fixed): m1 and m40 f0-3 and
m9 f15/f17 pelvis>x_flail_stem (stem fitted ~21 px from the axle block, correction would exceed the 6.5 px cap), m9/f15
pelvis>thigh_l 3.41 and m2/f1 pelvis>thigh_l 2.70 (neighbouring-frame targets point in different directions, guard blocks it).
Rejected: moving thigh only (opens thigh>shin gaps, 13 bad core states) and moving the whole leg by the full vector
(closes everything but costs 0.013-0.027 IoU on moves 44/25/41/48 and lifts the foot by ~4 px).
Tool: `flail_hip_snap_l.py` (scratch).
