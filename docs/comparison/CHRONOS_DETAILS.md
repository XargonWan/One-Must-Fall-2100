# Chronos: rebuilt to match the sprites (owner method, Jaguar quality bar)

Model: `tools/blender/hars/chronos_parts.py` (cylinders, superellipse lofts; built from scratch in main, the old
generated model is gone). Hull/hook: `chronos_hull.npz`, `chronos_sculpt.py` (scale/offset only).
Acceptance sheet: `tools/comparison/region_diff.py chronos build/chronos/mech out.png 0,3,5,10,15`
(HD | model | 50% blend | chromaticity diff; preview colours from `chronos.json`). Final sheet
`~/.hermes/cache/scratch/chronos_final_sheet.png` (local only).
Channels (default scheme = sprite): T = blue tubes/body, P = gold rings and caps, G (glow) = crystal + eyes
(secondary hue, red by default).

Owner: the crystal is a real faceted gem hanging in the open chest frame, slowly ROTATING about its vertical
axis at runtime (bone `x_chronos_spin`, turned by `src/presentation/har_spin.gd`, a SkeletonModifier3D attached
in HarView3D, HarStage3D and MenuCity3D; not in the pose library, so it spins in every animation and menu), with
the shared crystal/eye GLOW material (`har_recolor.gdshader`: paint (0.5, 1, 0); bright secondary ramp,
view-dependent facet bands, fresnel rim, soft pulsing inner glow).

| View | Sprite feature | Model part | Matches by eye |
|---|---|---|---|
| front/back | boxy inverted-trapezoid head, flat top with a small cap (row 0) | `head`, `head_cap` | yes |
| front | two round red eyes (rows 4-6) | `eyer/eyel` button lofts, glow channel | yes |
| front/back | short neck | `neck` | yes |
| all | arched yoke tube between the shoulder rings (rows 11-19) | `yoke` | yes |
| front/back | OPEN V frame: two diagonal round struts, see-through gaps | `strut_r/l` cylinders | yes |
| front/back/side | faceted red crystal (rows 18-31), proud at the front in side view | `crystal` 8-sided gem on the spin bone | yes (spins in game) |
| all | bevelled abdomen block rows 32-40 | `abdomen` | yes |
| all | straight arm bar: blue tubes r 3.4 | `upper_tube`, `fore_tube` | yes |
| all | gold shoulder and elbow rings, gold dome end caps | `sho_ring`, `elb_ring`, `end_cap` | yes |
| front/back | gold hip balls (rows 41-45, round from the back) | `hip_ring` | yes |
| all | round legs, gold knee rings, slim shins, gold ankle rings | `thigh`, `knee_ring`, `shin`, `ankle_ring` | yes |
| front/side | wedge feet, toe forward | `foot` pentagon lofts | partly (HD toes splay more) |

Same-scale silhouette IoU f00/f03/f05/f10/f15: 0.87 / 0.85 / 0.86 / 0.86 / 0.83 (guide only).
Known gaps: gold reads a little darker than the HD in the preview; the 3/4 head (f03) is ~1 px off; foot splay.

## v2 (owner: arms/hands wrong)
- `tools/blender/fit_chronos_arms.py` (derived from the Pyros arm fitter, scoring per-point model channel T/P vs sprite
  T/P, arm pixels = T/P not explained by the body) re-solves upperarm/forearm/hand of all 313 frames: elbows now bend,
  fists come in front (idle, punch m42 extended arm match the sprite by eye in the pose sheets).
- Hand: chunkier gold fist (`end_cap`, r 4.9) at the same reach; turntable mean IoU 0.79.
- Still open: kick leg (m41) is too short/bent vs the sprite's extended leg (leg bone lengths / leg solve not redone),
  head position/tilt off in some frames (m42 f3-f4 head leans forward), idle/walk body trace is the old one; no
  per-region colour-difference map or RUNNING_ORIGINAL comparison done; crystal spin not re-verified in a fight.
