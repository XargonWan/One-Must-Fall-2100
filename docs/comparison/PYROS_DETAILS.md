# Pyros: rebuilt to match the sprites (owner method, Jaguar quality bar)

Model: `tools/blender/hars/pyros_parts.py` (rounded superellipse lofts and cylinders, resampled into dense
watertight grids) + `tools/blender/sculpt_paint.py` (painted markings: every surface quad of head/chest/waist/robe
takes the channel the 20 MECHLAB turntable sprites show there, voted by the views that face it, with a point
z-buffer; flames and eyes are colour regions, not geometry). The old model (box yoke, rod-streamer hands, flame
slabs and back streaks as geometry, red hem shell) was replaced entirely; `pyros_tune.json` is no longer read.
Skeleton (BONES) unchanged, so the traced pose library stays valid.

Acceptance sheet: `tools/comparison/region_diff.py pyros build/pyros/mech out.png 0,3,5,10,15` (HD | model |
50% blend | chromaticity diff; model rendered in the default-scheme preview colours from `pyros.json`
preview_colors). Final sheet `~/.hermes/cache/scratch/pyros_final_sheet.png` (local only, contains HD art).
Channels (default scheme = sprite): T = blue body/robe, S = red rods and eyes, P = gold hands, caps, flames, belt.

| View | Sprite feature | Model part | Matches by eye |
|---|---|---|---|
| front/back | hooded head, wide at rows 2-5, narrowing to the chin rows 8-11 | `head` superellipse loft | yes |
| front/back | two cat-ear points on the outer top corners (rows 0-1) | `ear_r/l` tapered lofts | yes (a bit smaller than HD) |
| front | red slanted eye slits (S rows 5-8) | `eye_r/l`: real 3D slit domes on the hood, glow channel G (emissive, secondary hue) | yes |
| front/3-4 | flat yoke with square shoulder corners, hw 22.5 rows 13-16 | `chest` top sections (p 6) | yes |
| front | torso tapering in a V to the waist (rows 17-38) | `chest` loft | yes |
| 3-4/back | vertical pleats on the torso | fluted `chest` rings | partly (HD pleats deeper) |
| front/back | gold flame tongues rising on the chest | smooth decal texture (`pyros_decal.png`) on `chest` | yes, smooth edges + core gradient |
| all | gold belt with blue drips (rows 39-46) | `waist` loft, painted | yes |
| all | three stacked red rods per arm (rows 16-22) | `upper_rod0-2`, `fore_rod0-2` cylinders | yes |
| all | gold claw hand: cuff + pointed claws (rows 14-24 cols 0-28) | `cuff`, `palm`, `claw0-5` | yes |
| all | lower red staff through the waist (rows 35-38) | `lower_rod` cylinder | yes |
| all | flared gold end caps (rows 33-40 cols 37-41) | `lower_cap` | yes |
| front/side/back | robe narrow under the belt, bulge rows 53-58, flare to the flat hem row 79 | `robe` loft (24 sides, fluted) | yes |
| all | blue robe with gold flames licking up from the hem | smooth decal texture on `robe` | yes |
| all | scalloped hem edge | none (flat hem) | no (only readable in HD) |

Same-scale silhouette IoU f00/f03/f05/f10/f15: 0.88 / 0.78 / 0.85 / 0.90 / 0.83 (guide only, not evidence).
In game: 0 sprite fallbacks in 2 CPU matches; strips m11/1/42/41/18/35/4/10 clean (poses unchanged, traced on the
same skeleton); melee HAR page clean for Crystal and Jean-Paul colours.
Known gaps: painted flames follow the sprite pixels, so their edges are stepped at 1 MECHLAB px; the 3/4 view
(f03) still reads slightly wide at the yoke; head ears a little small; the pose library is the previous trace
(some arm poses, e.g. m42 f0, only roughly follow the sprite).

## v2 (owner notes: tubes, smooth flames, 3D eyes, idle)
- Flames: `hars/pyros_flames.py`. chest/waist/robe have UVs = their loft grid (atlas 2048x1472, 16 texels per cell,
  padded, seam-continuous). The mask is baked from the same sprite votes as a soft field (grid blur, cubic upsample,
  smoothstep, specks removed): R = coverage, G = heat. `har_recolor.gdshader` paints it with the PRIMARY ramp over the
  tertiary body (`decal_mask` uniform, mipmaps + anisotropic filtering), so paint schemes still recolour it.
  Rebuild: `python tools/blender/hars/pyros_parts.py assets/hars/pyros/models/pyros_decal.png` (needs local sprites).
  HarView3D.decal_for() loads `<har>_decal.png` for any HAR that has one.
- Eyes: `eye_part` lens-shaped domes along the sprite slit, channel G (glow, shared with Chronos' crystal).
- Tubes: lower tube bones now pivot at the belt centre (head y +-2, rod from y -1). `tools/blender/fit_pyros_tubes.py`
  re-solves the 4 tube bones of EVERY pose frame from the sprites (channel match of rod S / cap P points + flame blobs
  '#', nozzles of the two tubes kept apart, idle hang direction as prior/fallback) and rewrites only those bones.
- Idle (m11): hand targets in `data/hars/pyros/pose_overrides.json` + 12 deg torso twist ramp A..E (`prerot`
  spine/chest z), re-traced with `trace_pose_3d.py`, then tubes re-solved.
Known gaps: sprite arms are longer than the model's (fight sprites), so idle arm joints only approximate; 25 tube
direction jumps >90 deg between consecutive frames remain (mostly moves where the sprite itself changes violently);
tube length is fixed (sprite tubes look up to ~8 px longer in thrusts); flame texture follows sprite layout, tongue
tips are rounded; idle twist sign/amount chosen by eye (silhouette IoU cannot judge it).

## v3 (owner: arms and hands wrong)
- Sprite reading: the arm is TWO rigid segments, not three bones: a bundle of three round red rods (upper arm, ~26 px,
  ~7 px thick, the thick S bar of every fight sprite) and, after the bend, a gold gauntlet (flared round cuff + five
  flat pointed blades stacked vertically, ~29 px, rows 14-24 in front view). Every punch/thrust bends at the rod/gauntlet
  junction; the old model bent inside the rods (elbow at 34) and used six round claws.
- Skeleton (arms only): upperarm 22->46 (rods), forearm 46->74 (gauntlet), hand = empty tip stub 74->80. Rest of the skeleton unchanged.
- Parts: `rod0-2` (r 1.3), `cuff` (16-sided flared), `blade0-4` (flat, slight fan). Shared smooth shading now applies (feat(har) smooth shading).
- Poses: `tools/blender/fit_pyros_arms.py` re-solves upperarm/forearm/hand of all 257 frames (rod pixels S, gauntlet pixels P,
  coverage of unexplained arm pixels, lateral prior for the depth sign, 125 deg elbow limit, continuity, roll keeps the
  blades vertical); tubes re-solved afterwards with fit_pyros_tubes.py. Idle mean IoU 0.76 -> 0.82, m42 0.74 -> 0.79.
- Known gaps: knockdown/spin frames (m2, m20/25, m34, m56 effect frames) still have body-pose mismatches from the old body
  trace; HD side view shows the gauntlet as a wider flat block than ours; no finger detail beyond the five blades.

## v4 (owner: hands are tubes narrow at the wrist with points at the end, hollow nozzles, flame physics, idle)
Evidence: ORIGINAL OpenOMF 0.8.6 run and captured (docs/comparison/RUNNING_ORIGINAL.md), HD turntable T-pose.
- Gauntlet (`cuff_*`, `blade0-4_*` in pyros_parts.py): a gold CONE, wrist collar r 4.0 x 3.7, pinched neck 3.5 x 3.3,
  widening to 6.3 x 5.3 at the far end, five flat blades (centre longest, 75 px from the shoulder frame y) with sharp
  tips. No more fat parallel bars.
- Nozzles (`nozzle_*`, `revolve()` solid of revolution): thin tube wall flaring to a bell with a rim lip and a real 5.5 px
  bored opening, closed at the bottom; the bore faces use the new paint channel BORE (7, vertex grey ~0.1, drawn nearly
  black by har_recolor.gdshader, never recoloured).
- Flames: HarFx `jets` component (src/presentation/har_jet.gdshader): one continuous tapered tongue per layer
  (outer red/orange, mid orange/yellow, hot core), base at the nozzle opening (`along` 5.8 px on the tube bone),
  direction = tube axis, noise sway + edge flicker, upward bend (buoyancy), ramp in/out like a burner; embers rise
  (negative gravity), smoke starts at the flame tip and drifts up. Presets pyros_jets / pyros_thrust / pyros_hand_flame.
  The old per-particle 'feather' flames flew off the nozzle as detached bullets.
- Idle arms re-solved with fit_pyros_arms.py on the new gauntlet (idle mean IoU 0.67 -> 0.71; other moves' arm poses
  unchanged). Known gaps: arms in the idle sprites still reach further across the belly than the model; torso 'twist' of
  the original is a ~8 px sway of the yoke (the model keeps its ~4 deg ramp); burn flash of the victim (solid orange
  silhouette) is not reproduced yet.

## v5 (owner: hands completely wrong: "a kind of TUBE, narrower at the base, with the POINTS at the far end")
Evidence: HD fight frames + original sprites cropped at 8x (idle, m42 punch, m43/m44, m48 victory), crops side by side with
our render (local sheet only). What the original hand IS: ONE gold barrel, ~1.7x as thick as the red rod, ~30 px long
(about the rod's 26 px), a short collar at the wrist that pinches to a neck where it meets the red rod, then a faceted
barrel that widens slightly to its far end; the far end face is a dark bored SOCKET (rectangular recess) and out of it
stand a few short thin pins/points stacked vertically (3, the middle one longest). Seen from the side it reads as a
stepped end with 2-3 small tabs. Held horizontally in idle (across the belly), forward in punches, hanging in victory.
It is NOT a cone with a fan of five blades (our v4 error: too thin in the middle, flat blades read as a spiky claw).
- Geometry (`cuff`, `blade0-2` in pyros_parts.py, `revolve()` solid of revolution, smooth shaded): collar r 3.9, neck 3.6,
  barrel r 4.5 -> 5.4, rim, bored socket (BORE channel, same as the nozzles), three round pins r 1.05 with tapered tips.
  Same P (gold) paint channel as before; decoration stays texture.
- Poses: proxy re-exported and `fit_pyros_arms.py` re-run on ALL 257 frames (rod S / gauntlet P pixels), body/legs/tubes untouched.
  Punch m42 and m44 now overlay the HD hand; victory L aligns.
- Known gaps: barrel is round (HD is faceted/octagonal with a stepped slot); idle hands are foreshortened in the yawed
  camera (they point towards it), the original idle shows them flat; tube poses not re-solved.

## FX pass step 2: incandescence (owner: "Pyros: idle wrong; fire should tint the opponent red (incandescence glow on the victim), maybe particles")
- Reproduced: the model's only hot parts are the two gold nozzles (`nozzle_r/l`, part ids 11/12), and they stayed cold (dark) while the flame played. Victim burn tint (`burn_victim`) and flame jets already existed (0f0859f).
- Fix: shader uniform `glow` (0..1) + `glow_ids` in `har_recolor.gdshader`, driven per frame by `HarView3D._update_heat` from `effects.json` `"heat"` (idle slow pulse 0.12 + 0.1 sin, rises to 1.0 at 6/s while a Pyros fire move (any anim in `body.pyros`) plays, cools at 1.2/s). Mask = part tags (class TINTED_METAL with `--har-materials=on`, vertex part ids otherwise). No geometry change; `--har-heat=off` for before/after shots.
- Open: ramp is by anim id + time, not per AF frame range; idle "wrong" pose (arms/twist) is a pose issue, unchanged here; peak colour is a flat pale yellow (could use a gradient).

## Idle pose fix (ROADMAP: "Pyros: idle wrong")
Diagnosis (m11 = anim `A4-B3-C3-D3-E4-D3-C3-B3`, 5 sprites A-E, loop seam B->A): the old library carried a hand-set torso twist ramp
(`pose_overrides.json` `prerot` spine/chest z 0 -> -6 deg per frame, i.e. ~10-12 deg yaw about the vertical axis by frame E)
and neck/head yaw up to ~27 deg (neck quat y -0.23). The sprites show no such twist: yoke and head stay square, only the arms move.
The arms were then solved against that twisted body, so they followed it. Silhouette IoU cannot see the twist (0.732 mean with, 0.734 without).
Fix (poses.json only, model and bones unchanged): spine/chest/neck/head of frames B-E set to frame A's rotation (closed form),
then `fit_pyros_arms.py --moves 11` and `fit_pyros_tubes.py --moves 11` re-solved on the untwisted body.
Per-frame silhouette IoU A-E before -> after: 0.707/0.735/0.745/0.732/0.743 -> 0.744/0.760/0.770/0.761/0.757 (mean 0.732 -> 0.758).
Connectivity (`har_connectivity.py --hars pyros`): floating 0, rest gaps 0, bad posed states 0, worst gap 0.21 px, unchanged.
Left: sprite arms are two red rods held horizontally across the belly, the model's rods still go up-and-out from the shoulders before the
gauntlet (red/green in the diff at the arm ends); the loop seam B->A is smooth (frame deltas are as small as inside the loop).

## Idle arms held across the belly (m11)
Sprite reading (channel rows of `reference/local/hars/3/channels/m11_f0*.json`): per arm the S rod (thick bar, ~7 px) runs from the shoulder
down-and-out to the elbow (screen-left arm: elbow at col ~2-8, row ~34; screen-right arm: short, near vertical, elbow at col ~45, row ~32),
then the P gauntlet lies HORIZONTAL across the belly (rows 33-40; the left one reaches the centre, the right one points outward). In the
sprite palette used for review the P bars look red and the S rods cream: the colours depend on the pilot palette order, the geometry does not.
Solver: `fit_pyros_arms.py --belly` (m11 only) adds, per side, a penalty on the elbow's screen distance to the end of the sprite's S bar
(`belly_targets`: bottom 3 rows of each S component above row 37) and on the gauntlet's screen slope (horizontal), in all three stages
(rod direction, gauntlet direction, refinement). Head/torso untouched (2bab934). Re-fit: `--moves 11 --belly`, then `fit_pyros_tubes.py --moves 11`.
Result: the screen-right arm no longer folds out-and-back in frames A/B (elbow was at col 58, now 46); both gauntlets are horizontal across the belly.
IoU A-E before -> after: .744/.760/.770/.761/.757 -> .732/.759/.769/.750/.750 (mean .758 -> .752: slightly lower, the arm structure now follows the sprite).
Gaps still open: the model's gauntlet (~29 px + stub) is shorter than the sprite's belly bar (~38 px), so the left bar does not reach the
centre (needs a longer forearm bone = model change, not done); frame A left hand shows the barrel end-on; forearm_r turns 25 deg between A and B
(the loop seam B->A is that step, the other steps are <= 14 deg).
Connectivity (pyros): floating 0, rest gaps 0, weak 0, posed bad 0, worst gap 0.21 px.
