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
