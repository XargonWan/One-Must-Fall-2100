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
| R1 | Slab ends | sprite slab stops ~8 px short each side at this pose; model slab tips are wider and flare out (green wedges) | H | ~10 per side | open |
| R2 | Arm/strut | sprite shows a long slanted strut/chain from the slab end to below the drums (bottom corners); model arm is a short rod ending in a ball | H | ~25 long | open (geometry) |
| R3 | Fists | sprite fists are not visible as boxes at the strut ends; model fist boxes sit beside the drums | M | ~12 box | open |
| R4 | Pillars | sprite pillars: dark segmented rod with small cap, thinner; model rod is plain with a big ball top, slightly left of the sprite's (red/green strip) | M | 2-3 offset, ball +2 | open |
| R5 | Slab top/head | sprite dome is a flat dark dish with a ridge; model dome is a taller trapezoid block | M | ~4 high | open |
| R6 | Slab front | sprite has a dark striped/ribbed front band; model is a flat grey chamfer | L | band ~6 | open (paint) |
| R7 | Drums | sprite drums are lower/darker with only a few spikes; model drums sit ~4 px higher with 8+ spikes each | M | ~4 down | open |
| R8 | Axle | sprite axle is a dark bar slightly below the drum centre; model axle is thin and level | L | 2 | open |
| R9 | Column | sprite ribbed column is shorter with a thicker dark collar; model column is longer, with 5 rings | L | ~3 | open |
| R10 | Clamps/chains | sprite has hanging chains between slab and drums; model has small gold crowns | L | ~6 | open |

Repair arm/forearm angles fitted by scan (done). R1-R10 are for the next stages.
