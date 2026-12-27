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
