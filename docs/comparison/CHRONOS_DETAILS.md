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

## v3 legs (owner: kick leg too short)
Step 1, measurement (m41 f2/f3 channel sprites vs model, px in fight scale, 1 model unit ~ 1 sprite px, HEIGHT_PX 82):
- Sprite kick, f3 (leg horizontal): hip ball ~col 34 -> knee ring col 53.5 = thigh ~19-20; knee -> ankle ring col 78 = shin ~24.5;
  ankle -> toe tip col 85 = foot ~8. Reach hip->toe ~51 px. f2 (diagonal): thigh ~22, shin ~20, foot ~9.
- Sprite standing leg (f3 left leg): hip row 40 -> knee 58.5 = 18.5, knee -> ankle ring row 75 = 16.5, foot 4 high.
- Model BEFORE (chronos_parts.py BONES): thigh Z_HIPJ(row 50)->Z_KNEE(row 60) = 10.4, shin 60->75.5 = 16.0, foot ~4 + toe 4:
  reach hip->toe ~34. The thigh bone started far below the hip ball (rows 41-45), so a kicked leg was ~15 px short
  (m41 mean IoU 0.68: f0 .70 f1 .69 f2 .69 f3 .63; sheet `~/.hermes/cache/scratch/chr_m41_before.png`).
Step 2, geometry: leg bones now start at the hip ball (`Z_HIPL` = row 43): thigh 18.0, shin 18.0 (was 10.4 / 16.0), foot unchanged;
knee/ankle rings follow their bones. Hip->ankle 36 (sprite kick 44, standing 35): a compromise, since bones are rigid and the
sprite's kicking leg is drawn longer than its standing leg. Same-scale MECHLAB leg overlay IoU 0.93 (f00/f05). Pose library legs
re-solved in step 3.
Step 3, legs re-solved: `tools/blender/fit_chronos_legs.py` (3-segment chain thigh/shin/foot from the posed hip ball, channel match +
reverse chamfer, backward-only knee, continuity) on all 313 frames of 45 moves (~25 min, 3 procs, nice 19). Spot IoU after:
m41 0.678 -> 0.713 (f3 0.63 -> 0.68, the extended kick now reaches the sprite's toe within ~3 px), m11 idle 0.77, m1 walk 0.73.
Known: a bent rear leg in walk f0 hangs shorter than the sprite's (bones are rigid, sprite legs vary in length).
Step 4, head: `tools/blender/fit_chronos_head.py` re-solves neck+head of every frame (3-axis local angles, limits neck 20 / head 25 deg,
3 starts, head pixels + eye pixels + unexplained-pixel chamfer, continuity); `tools/comparison/chronos_head_eval.py` renders both
libraries, scores the head window (26x26 px) and keeps the old neck/head where the new one is worse by > 0.01 IoU.
Result on 246 frames with a head window: IoU old 0.727, new 0.722, merged 0.733 (61 frames kept old). m42 f0-f4 head window
0.77/0.83/0.81/0.78/0.81 -> 0.79/0.84/0.82/0.80/0.84. The head hits the 20+25 deg limit in ~40% of frames: the body is yawed 65 deg and
the sprite head is drawn nearly frontal, so the head turns toward the camera. Frames with head-window IoU < 0.2 (m8 f2-3, m12 f8-12, m37 f0-2,
m38/m39 f1-2) are knockdown/throw frames whose BODY trace is off: head cannot be fixed there without re-tracing the body.
Honest: the metric is silhouette-only, so a forward lean in depth (m42 f3-f4) cannot be measured; the gain is small.
Step 5, ground: `tools/dev/pose_ground.gd --har=chronos` + `tools/blender/fit_chronos_ground.py` (copy of the Pyros one, hars/9): 276 frames
shifted vertically (max 11 px; the longer legs moved the soles) so the model's lowest pixel row equals the sprite's; re-measured:
2 frames still off (4 px max, airborne frames the flat measurement skips).
Step 6, in game: `tools/dev/pose_strip.gd --colors=a,b,c` now takes ALTPALS ids (the melee/fight recolour path, `SpriteCache.setup`) instead of an
empty palette; strips m11/m10/m42/m41/m48/m49 with colours 5,11,8 look clean (no limb flips, feet on one ground line, kick reaches).
Fight screenshot (Crystal's colours): crystal visible in the open chest frame, cream/white, facets differ between frames 40 and 100
(spin is wall-time 0.9 rad/s, so it is slow: ~7 s per turn). Tests: 141, 2 failures (test_dialogue_box, known). Local sheet
`~/.hermes/cache/scratch/chronos_v2_sheet.png`.
Still open: kinked/short rear leg in some walk frames (rigid bones), knockdown/throw frames' BODY trace (m8/m12/m37-39) is old,
head lean in depth is not measurable from silhouettes, no RUNNING_ORIGINAL comparison, crystal glow is soft (colour = pilot secondary).

## FX pass step 1 (owner bugs 2026-12-27)
- "grab (presa) effect missing": the grab is AF move 22 (`P6`, throw category, 2 sprites). Original has no painted effect, so the effect is ours: body preset `chronos_grip` (gold/violet bone arcs + particles on hand/forearm/upper arm) and victim preset `chronos_grip_victim` while the victim is held/recoiling after move 22. Verified in game on the attacker (screenshot); the victim-side preset is mapped and unit-tested but its in-game look was not captured (throw needs to connect).
- "head animation problems": NOT reproduced as one specific defect. Strips of m1 (jump), m22 (grab), m48 (victory) show the head following the body; remaining head errors are in knockdown/hit frames (m9 f6-f10, f16-f23: head tucked or hidden behind the arms), the already documented body-trace misfits (needs a body re-trace). Candidates: head in knockdown frames; head lean in depth in the grab; head vs shoulder clipping in m22 f0. Not changed.

## Damage anim 9 head diagnosis
Data: silhouette IoU per frame of the committed pose library (`/tmp/chr_before.json`, 313 frames, mean 0.474), in-game strip
`pose_strip.gd --har=chronos --moves=9,22 --colors=2,2,2`, sheet `~/.hermes/cache/scratch/review/chronos_diag.png` (sprite silhouette on top, model below).
**No frame of m9/m22 is below 0.5** (min 0.505); mean m9 = 0.662, m22 = 0.73. Weakest frames (<0.65): 0,1,10,11,12,13,17,19,20,22,23. The sprite row is a silhouette only (channel mask), so head pitch/yaw cannot be judged from it; verdicts below are from the model strip against the silhouette.

| frame | IoU | frame | IoU | frame | IoU | frame | IoU |
|---|---|---|---|---|---|---|---|
| 0 | 0.604 | 6 | 0.686 | 12 | 0.619 | 18 | 0.657 |
| 1 | 0.621 | 7 | 0.798 | 13 | 0.511 | 19 | 0.607 |
| 2 | 0.721 | 8 | 0.797 | 14 | 0.662 | 20 | 0.563 |
| 3 | 0.742 | 9 | 0.715 | 15 | 0.786 | 21 | 0.721 |
| 4 | 0.744 | 10 | 0.641 | 16 | 0.704 | 22 | 0.614 |
| 5 | 0.709 | 11 | 0.505 | 17 | 0.634 | 23 | 0.522 |

m22 (grab): f0 0.774, f1 0.693 (both fine; f1 arm/shoulder slightly low, head follows the body).

Worst frames and what is wrong:
- **f11 (0.505)**: whole body. Sprite is a diagonal fall (head high, feet low-right); model is a compact crouched lump, head tucked into the shoulders.
- **f13 (0.511)**: lying on the back; model is flatter/shorter than the sprite, head merged into the torso (hidden), legs not extended.
- **f23 (0.522)**: lying, sprite long and arm extended; model heap with head hidden behind the arms.
- **f20 (0.563)**: whole body. Sprite is upright with a long stride; model is a small crouched pose with head tucked low.
- **f0/f1 (0.60/0.62)**: head OK; arms/torso lean misfit (silhouette only).
- **f10 (0.641)**: sprite upright-falling, model already bent over (whole body, head forward/tucked).
- **f12, f22 (0.62/0.61)**: lying frames, head not distinguishable from the arms (hidden).
- **f17/f19 (0.63/0.61)**: standing recovery, body mismatch (not inspected closely).

Proposed fix (re-fit with tumble starts, then re-run IoU + strip; check the head by eye on the blend, since IoU cannot see it):
`uv run -q --no-project --with numpy python tools/blender/fit_pose_library_3d.py chronos --moves 9 --frames 9:11,9:13,9:23,9:20,9:10,9:12,9:22,9:0,9:1 --tumble`
(use only `--moves 22` untouched: no fix needed). Head tuck/hide frames (11,13,20,23) may also need a head-bone `lock`/`prerot` override as for Pyros if the fit still hides it.

## Damage anim 9 re-fit (step 2)
Command: `fit_pose_library_3d.py chronos --moves 9 --frames 9:11,9:13,9:23,9:20,9:10,9:12,9:22,9:0,9:1,9:17,9:19 --tumble --yaw 45`
(`--yaw 45` is required: view.json says 65 but the library is stored at 45, and without it the tool drops every other pose; only the 11 listed frames changed, checked against the backup).
Silhouette IoU before -> after: f11 .505 -> .758, f13 .511 -> .755, f23 .522 -> .668, f20 .563 -> .786, f10 .641 -> .691, f12 .619 -> .758,
f22 .614 -> .843, f0 .604 -> .715, f1 .621 -> .726, f17 .634 -> .747, f19 .607 -> .730. All 11 improved by > 0.01 and were kept; m9 mean .662 -> .734.
Connectivity (`har_connectivity.py --hars chronos --all`): floating 0, rest gaps 0, posed bad 0.
Viewed in strips (colours 2,2,2): f11/f13/f20 now read as the sprite poses (diagonal fall, lying on the back, striding) and the head is a distinct sphere.
Still weak: f23 (.668; lying, the head sits against the arm and the model is shorter than the sprite), f10 (.691), and lying frames f14/f21
where the head is small and close to the arms; silhouette IoU cannot judge head pitch. No head-bone override was added.
Review image: `~/.hermes/cache/scratch/review/chronos_head.png`.
