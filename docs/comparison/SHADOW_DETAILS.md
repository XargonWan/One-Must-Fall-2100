# Shadow: rounded rebuild (v2)

The owner's review (front f00 and back views, HD | model) said v1 was a different robot that only matched the silhouette.
v1 had box head, flat cross rivets, blade spikes and stacked-box legs. v2 rebuilds every part in
`tools/blender/hars/shadow_parts.py` as a rounded low-poly solid: superellipse lofts, cylinders, domes and cones.
Every number is authored by hand and there is no `parts_fit` tune (`shadow_tune.json` was removed).
Bones/pivots are unchanged from v1, so the traced pose library was kept. The in-game strips show no broken frames.

Review sheet (local only, contains HD art): `~/.hermes/cache/scratch/shadow_rev/shadow_hd_model_v2.png`. Rows are
views f00, f03, f05, f10 and f15. Columns: HD | model | 50% blend | |HD - model| heat map, with the mean colour error
for each region. The model is rendered with MECHLAB-like flat colours (T blue, S red, P gold, F dark) by
`shadow_rev/hdcol_render.py` and laid out by `shadow_rev/sheet.py`.

Paint channels follow the MECHLAB sprite: T = body (blue), S = studs/spikes/eyes/belt/hand balls (red),
P = crescent, elbow cuffs, flank bands and leg segments (gold), F = hood interior. In game these are the pilot colours,
like the original palette remap. With Crystal they are blue body and cream studs; with Jean-Paul they are red/orange.

## Checklist: sprite feature -> model part -> matches by eye

| Sprite / HD feature | Model part | Match by eye |
|---|---|---|
| Small round helmet that sweeps back into a ridge down the upper back | `head` (16-sided superellipse loft, crown behind centre, tail to row 12.6) | yes (front/back); 3/4 hood a bit smaller than HD |
| Hood open on the sides, dark interior | `hood_gap` (F, pass 2: larger, higher, set back) | yes |
| Red eyes under the brim, lower corners | `eye` domes | yes |
| Thin dark neck | `neck` cylinder | yes |
| Inverted-triangle chest, rounded surface | `chest` (9 superellipse rings, hw 23.6 -> 8) | yes (f00/f10); HD front face is flatter |
| ~20 red domed studs (chest, shoulders, flanks, back) | `studf*`, `studb*`, `studs*`, `stud_belly`, `stud_back`, `sho_stud` | yes (domes, positions from the sprite S clusters) |
| Gold crescent with horns, red stud in the notch | `crescent` (quad ribbon on the chest surface) + `stud_belly` | yes |
| Gold segmented bands up the flanks (HD f03) | `band0-5` (pass 2: 3.4 px wide, 44-116 deg path) | yes (at 30 deg they showed as a V on the front, HD f00 has none) |
| Red belt | `belt` | yes |
| Pelvis with front V flap, hip studs | `pelvis`, `flap`, `studh*` | yes |
| Slim cylindrical upper arms, gold elbow cuff | `upperarm`, `cuff` (ribbed P) | yes |
| Red cone fins on the forearm (up/down) | `fin_up`, `fin_dn` | yes |
| Hand: red ball with a star of blue spikes | `hand` + `hspike0-6` cones | yes |
| Slim rounded thighs, blue front, gold segmented back | `thigh_core` (ribbed P), `thigh_shell_o/i` | yes |
| Blue knee guard | `knee` | yes (HD guard is more pointed) |
| Gold segmented shins with a pointed blue front plate | `shin_core` (ribbed P), `greave` | yes |
| Blue ankle cuff | `ankle` | yes |
| Foot: red spike forward and red spike behind | `toe_spike`, `heel_spike` cones + `toe_spike2` | yes |
| Helmet size at 54 deg / side | `head` rings widened (pass 2) | yes |

Pass 2 closed the open lines. The blend still shows soft doubling at f03 and the side views, where the HD chest is deeper
and more sculpted than the low-poly superellipse. That doubling is about shading and volume, not missing parts.
The colour-error metric stays at ~40-70/255 per region for all views (v1: 55-78). Most of the remaining error is
the HD's glossy pre-rendered shading against flat Blender colours, so judge the heat map together with the blend.

Numbers (front f00 head/chest/pelvis/legs mean |HD - model|): v1 58/65/62/78 -> v2 55/54/49/62.
Native MECHLAB silhouette turntable mean IoU: 0.722 -> 0.712. IoU is not acceptance evidence. The small drop comes
from the slimmer limbs and the round cross-sections.
Faces 4.4k, GLB 0.97 MB.

In game: 0 sprite fallbacks in 2 CPU matches. Pose strips m11/10/42/41/48/49 have no broken frames. The melee HAR page
is clean for both colour schemes (Crystal, Jean-Paul).

## Detail check against the original hangar model (stage A)

Method: repair bay first (VS.BK anim 5 front sprite vs `HarStage3D.set_repair_pose`, sprite | model | diff at 4x, full/head/arms/legs
crops), then all 20 MECHLAB turntable views with the calibrated perspective (D=500) in 5 sheets of 4 views (top and low halves).
Scripts (local): `~/.hermes/cache/scratch/sh/` (run.sh, ev.py, sheet.py, tsheet.py).

### Repair bay (R)

| # | Part | Sprite vs model | Sev | px | Status |
|---|---|---|---|---|---|
| R1 | arms | pose angle: model arms 48 deg were too flat/wide (model bbox 28..190 vs sprite 48..171) | H | ~19 each side | **STILL OPEN (old claim half right).** Clean bay: filled-mask IoU is flat over arm 40-62 deg x arm_len 0.8-1.0 (0.50-0.55, scan `rs/scan.sh`; 62/1.0 = 0.533, 55/0.9 = 0.552: within noise), so the 62 deg choice is neither confirmed nor refuted by IoU. The real mismatch is the arm SHAPE: sprite outer edge x 22 at bay rows 45-57, hands at rows 62-72 (x 10-22 / 116-126), model hands at rows 75-90 (x 1-20): ~15 bay px too low and ~8 px too wide. Needs an elbow-bent repair pose (`fore_down`/per-bone), > 2 px, not a part fix |
| R2 | hand star | sprite hands are small and merge with the cage; model star spikes read ~12 px wider | M | 8 | **CONFIRMED, smaller than claimed.** Clean bay star spans ~12 px (x 10-22), model ~20 px (x 1-20): 8 px wider, and 15 px lower (see R1). The turntable shows the star (spikes), so shape kept; pose is the open part |
| R3 | head | sprite head is a small dark egg ~19 px (scale artefact included); model dome is pale and larger in the repair crop | L | 2-3 | **CONFIRMED, within noise.** Bay rows 9-21: sprite 14-15 wide (59-76 incl. spikes at rows 3-6), model 21; bay scale is 1.4x the turntable (126 vs 90 rows): turntable sprite head 13 px (rows 4-6, cols 60-72) vs ours 14.4 (ry 7.2) = 1.4 px. Also back views want it ~1.5 px bigger (T4), so no change |
| R4 | legs | sprite legs are wider, right leg shifted ~2 px; model legs slim and parallel | M | 0-1 | **WRONG.** Clean bay thigh rows 75-84: sprite x 56-80 (25 wide), model 53-77 (25 wide); shin rows 105-121 sprite 58-79 (22), model 55-77 (21-25). The 3 px offset is my bbox alignment (head centres: sprite 67.5, model 65); after re-centring the residual is <= 1 px. Sprite palette read: thighs T (blue) with two small P (red) windows, shins P (red) upper + T cone-shaped foot: matches the turntable (model shin mismatch 55 % in the whole-bay metric comes from the bars/fill, not the legs) |
| R5 | torso studs/detail | sprite chest is dark and cluttered (VS art lighting); model reads cleaner | L | - | **WRONG (as 'accepted/lighting').** Chest/abdomen are not readable in the bay (gantry bars); redone from turntable luminance: the front silhouette is within 1-2 px, but the **hip skirt rows 42-47 was too small** (sprite 22-24 wide / 15-16 deep, ours 18 / 11): FIXED, see 'R table redo'. Still open: the gold crescent (sprite rows 28-35 is a bold smile; ours is thinner/broken) and chest paint mismatch 34-47 % in the 24-45 band (`har_chan_metric.py`) |

### Turntable (T), perspective, 20 views

| # | Part | View(s) | Sprite vs model | Sev | px | Status |
|---|---|---|---|---|---|---|
| T1 | hood side recess (F) | 4-7, 13-17 | flat round disc standing off the head | H | 1 | FIXED: shallow oval, low and forward, end at the shell |
| T2 | gold flank bands | 1-3, 12-19 | thin plates on the steep flank edge looked scratchy, V visible at the front | M | 1 | FIXED: 4 wider plates, path 66-114 deg, flush (lift +0.3, base -1.0) |
| T3 | toe tip | 0, 4-7 | cone too thick/short vs the sprite's thin white spike | M | 1 | FIXED: r 2.3 -> 1.9 (a longer tip and an outward-splayed 2nd toe both lowered side-view IoU 0.01-0.03: reverted) |
| T4 | head size | 8-15 | sprite egg ~1.5 px taller/wider | M | 1.5 | tried x1.07 + 0.5 px up: IoU -0.01..-0.03 on 12 views: reverted |
| T5 | arms height | 0, 10 | calibrated report says arms 1.5 px low | M | 1.5 | tried +1.4: front IoU 0.817 -> 0.798 and back 0.831 -> 0.796: reverted (scale artefact) |
| T6 | torso depth | 1-3, 9-19 | sprite chest offset 2-3 px (red left/green right) | L | 2-3 | not fixed (shading/volume, no clean depth fix) |
| T7 | toe claws from behind | 8-12 | sprite shows forked claws spreading sideways | L | 2 | not fixed (see T3) |
| T8 | knee ring | 2-4, 12-14 | ring 1 px wider than the sprite leg | L | 1 | not fixed |

Turntable IoU (perspective, calibrated) before -> after: mean unchanged (0 .817 -> .817, 5 .757 -> .764, 10 .832 -> .831, 15 .764 -> .763,
others within 0.01-0.03 noise except 17 .654 -> .638). Repair IoU 0.575 -> 0.628. Channel mismatch unchanged (no channel changes).
Unit tests: 187, 0 failures, 0 SCRIPT ERROR.

## R table redo with the clean repair bay
Method: `reference/local/vs_front/shadow.png` (01413ac clean extraction; palette P=red S=tan T=blue) for head/arms/legs; MECHLAB turntable luminance/channel rows for torso, abdomen and hips (the bay hides them behind the gantry bars). Tools: `hangar_views.gd` + `hangar_overlay.py` (bay IoU, region mismatch), a filled-mask row-profile script, new `tools/comparison/shadow_torso_sheet.py` (sprite lum | channel | ours | diff at 8x + per-row runs, views 0/5), `har_chan_metric.py shadow 0,3,5,10`.
Verdict: R1 STILL OPEN (angle claim not provable, hand/arm shape mismatch real), R2 CONFIRMED (8 px, not 12), R3 CONFIRMED (<= 1.5 px turntable-equivalent), R4 WRONG, R5 WRONG. 2 of 5 claims wrong, 1 half-wrong.

Fix (`shadow_parts.py`, pelvis only, buried: the ring grows around the existing belt/flap/thigh cores): front rows 42-47 hw 8.4 -> 9.6/10.8/9.8, rf 5.0-5.4 -> 7.6/8.4/7.6, rb 4.9-5.2 -> 6.6/7.0/6.2. Turntable row runs (cols): view 0 row 44 sprite 144-167, ours 146-164 -> 145-166; view 5 row 44 sprite 146-162, ours 150-160 -> 147-161.
Numbers before -> after: turntable IoU views 0/3/5/10 0.817/0.703/0.764/0.831 -> 0.821/0.708/0.791/0.837 (har_chan_metric 0.822/0.815/0.791/0.816 -> 0.826/0.824/0.816/0.820); channel mismatch 21.6/28.2/31.3/24.0 -> 21.2/27.5/29.7/23.6 %; bay waist-region mismatch 23.8 -> 16.3 %, bay overall 32.6 -> 31.4 %. Connectivity: floating 0, rest gaps 0, weak 0. Unit tests 218, 0 failures, 0 SCRIPT ERROR. In-game strips m11, m41, m42 viewed: no gaps, popping or hip interpenetration.
Open (> 2 px or needs pose work): bay arm/hand pose (R1/R2), gold crescent shape, chest paint mismatch 34-47 %, view-3/10 band 45-73 mismatch 22-34 %.
Not checked: forearm/hand shape beyond the star, other colour schemes of the new hip skirt in the melee page, bay overlay after a repair-pose change.

## FX pass step 2: real shadow (owner: "Shadow: still shows the SPRITES of the shadows instead of really sending his own shadow (3D shadow copies must be the effect)")
- Finding: the 3D shadow copies already existed (`shadow_clone`, 0f0859f), but `_draw_world` still drew the ORIGINAL squashed sprite shadow of every HAR and of the clone objects (`cast_shadow`), so sprite shadows stayed on the floor.
- Fix (reading A): `HarView3D` draws a projected silhouette shadow of the posed model for ALL HARs (mesh copy flattened to 0.14 and sheared away from the key light, stencil keeps overlaps from doubling, fades with height, lifts while Shadow's images travel). The sprite shadow is skipped for HARs drawn in 3D and for effect objects drawn as 3D presets. Setting HAR SHADOWS (default ON, OFF on low-end), `--har-shadows=on|off`.
- Open (reading B, not done): a dark ghost/afterimage trail on his dash moves is the existing `shadow_afterimage`; not retuned. Frame time not measured (one extra skinned draw per HAR; skeleton copied only when the pose changes).

## Head + bolts pass (v3, owner: "head and external bolts not coherent")

8x nearest-neighbour contact sheets (original MECHLAB | HD | ours | 50% blend | diff), views 0/3/5/10/13, head crop
cols 138-174 rows 0-22; torso/bolt crop views 0/2/3/10/18 (kept local in build/, never committed).

Head in the original, in words: a ROUND smooth dome, front widths 8/10/12/13/13/14/13/11/10 px on rows 0-8, with no
crest or ridge. The brim sits at row ~6 all round. Under it is a lower block (face in front, broad nape behind, 13 px
deep, channel T, darker only by shading), with the red eyes forward at the lower face corners (rows 8-9). The back view
is a broad rounded nape running down onto the shoulders, not a pointed tail; there are no side discs.

Mismatches found -> fixes:
- old head: an egg leaning back with a pointed tail, plus flat dark side discs (hood_gap) that are not in the sprite ->
  rebuilt as a 28-segment smooth dome loft + lower face/nape block; hood_gap removed; eyes moved forward/down.
- shoulder line ~0.7 px too high (model-only band in front/back diff) -> lowered.
- shoulder bolt (sho_stud) too small: the sprite bolt protrudes 5-6 px wide, 3 rows above the shoulder line -> r 2.6.
- chest studs: 2 flank studs duplicated the edge-bead column -> removed; edge beads moved to rows 26/29.5/33/36.5.
- crescent band (views 1-3/17-19): ours ran along the far flank onto the back; the sprite's band is the crescent horn
  climbing the near flank (16->50 deg, rows 31->24.6, ~5 px wide), symmetric -> re-pathed and widened.
- upper arm gold: not a full cuff ring; an underside strip near the elbow thinning to the shoulder -> half-shell strips.

Still different (accepted): the HD art shows the helmet with a visor slit and a tip spike; the original sprite does not,
so neither does the model. The wrist/hand spikes and the leg plates were not changed in this pass.

### Animation re-trace on the v3 model

fit_pose_library_3d (yaw 45, 359 frames, mean 0.532) then trace_pose_3d (TRACE_NO_BLOBS=1); per-move splat IoU old->new is
within +-0.04 for every body move, up on idle-family/punches/kicks (39-43, 61/64/66 +0.04-0.06), down on 2, 6, 19, 20, 60
(-0.03..-0.04, poses still read correctly in anim sheets). No limb flips or head-in-torso seen in the 11/10/42/20/19/2
sheets or in-game strips. Moves 7, 8, 12-14, 54-57, 65, 67 are effect/clone object sprites (orb, sparks, shadow
clone): IoU there is not a pose metric. CPU match --log-3d-fallbacks: 0. --fx-test 21/44/61/62/64 both facings: clones
follow; anim 53 object still FX_UNMAPPED (pre-existing). Remaining: fight-sprite limbs are ~1-2 px thicker than the
model (red margins on legs/forearms in idle/walk diffs); no per-frame overrides were added in this pass.

## v4 paint + limb pass (parent review)

- Legs, side view f05: the thigh is red (P) on its back half widening to the knee, and the shin is almost all red with a
  1-2 px blue front strip. Shells now stop at 78 deg (red core shows behind); greave narrowed to the sprite strip.
- Thickness from the sprite: thigh 11 deep x 8 wide (was 8.7 x 7.5), shin 8 deep, knee/ankle +0.3-0.4, forearm
  r 3.4/3.0 (was 2.9/2.5), elbow +0.4, hand spikes +0.05; legs 0.3 px further apart (Y_LEG 4.1).
- Arm red: a FRONT-lower patch at front cols 27-37 (rows 17-20), not an underside strip; the shoulder-side strip is gone.
- The dark navy in the MECHLAB/review renders is lighting in the offline render. In game (melee HAR page, pilots 0/1/3)
  the T blue is bright and P/S follow each pilot scheme.

### v4 animation pass

- Re-trace on the v4 model (trace_pose_3d, TRACE_NO_BLOBS=1); then tools/blender/shadow_pose_overrides.py (2-bone IK,
  targets in tools/blender/shadow_kick_targets.json read on the gridded sprites) for idle 11 f0-4, walk 10 f0-4 and
  kick 42 f0/f3. The fight sprites draw the legs ~1.5x longer than the MECHLAB model (hip->ankle 40 px vs a 26 px
  chain), so the frames carry per-frame `scale` stretch; `fit_knee` (new, opt-in) sizes it from the sprite hip->knee->ankle
  polyline so bent front legs reach their knee. Splat IoU: idle 0.69 -> 0.71, walk 0.71 -> 0.68 (legs now yellow, the
  rest is arm spikes), kick 0.69 -> 0.68 (kick leg reaches). In-game strips: legs intact, no flips.
- pose_scale.py: stretched parents no longer skew their children in Blender renders (inherit_scale NONE). Godot
  set_bone_pose cannot hold shear either; in-game strips show no visible skew at these angles, but watch it.
- NOT fixed: 19 (split sweep) and 20 (fall) need a body/root placement the limb IK cannot do (tried, IoU 0.56 -> 0.41,
  reverted); 2, 6, 60 left at the trace result (0.03-0.04 below the v2 library).

## v5 leg-length question: model or scale? (settled: model, hip pivot)

The v4 note said the fight sprites draw the legs ~1.5x longer than the model (hip->ankle 40 px vs 26) and v4 papered
over it with per-frame `scale` stretch. Measured rows (sprite channel masks, `reference/local`; turntable rows are
MECHLAB f00/f05, which look down 15 deg, so vertical turntable rows x 1/cos15 x 0.952 = fight px):

| Landmark (row from head top) | MECHLAB f00 (T-pose) | fight idle m11 f0 | fight kick m42 f3 (standing leg) | v4 model | v5 model |
|---|---|---|---|---|---|
| helmet rows / width | 0-8 / 14 | 0-7 / 15 | 0-8 / 14 | = MECHLAB | = MECHLAB |
| shoulder line | 12 | 12 | 12-13 | 12 | 12 |
| belt (S) | 40-41 | 39-40 | 38-39 | 39-41 | 39-41 |
| top of the gold thigh strip | 53 (under the hip skirt/flap) | 43-44 (front leg) | 46 | - | - |
| hip pivot (thigh bone head) | - | ~43 (legs split at 47) | ~43 | 51 | 45 |
| knee | 62-64 | - | 61-62 | 63.5 | 63.5 |
| ankle | 75-78 | ~70-71 (bent stance) | 77 | 77 | 77 |
| total height | 86 (straight) | 78 (wide stance) | 83 | 80 fight px | 80 fight px |
| hip pivot -> ankle, fight px | - | ~40 (front leg, diagonal) | ~34 + bend | 25.6 | 31.5 |

Verdict: NOT a fight-camera scale issue. Head, shoulder line and belt land on the same rows in MECHLAB and in the fight
frames (scale 0.952 fight px per hull px, `height_px` 80, is right), and the model already overlays the MECHLAB
turntable 1:1 (f00/f05 IoU 0.83/0.82). The error was the model's HIP PIVOT: v4 put the thigh head at the crotch
(row 51) and kept rows 42-52 (hip skirt + V flap) rigid on the pelvis. In the fight sprites that block is the top of
the legs: the gold thigh strips start at rows 43-46 and the legs split at row 47, so the leg swings from just under the
belt. Fix (`shadow_parts.py` v5): `Z_HIPJ` row 51 -> 45, thigh core and shells start at row 45, the pelvis V flap
shortened to row 48.6 (the thigh tops below it now swing with the legs). Leg chain 25.6 -> 31.5 fight px; knee/ankle
unchanged, so MECHLAB stays 1:1 (f00 0.833 -> 0.831, f05 0.817 -> 0.817, f03 0.832, f10 0.802).

Residual (not a model error): the fight art still draws the legs longer than the standing MECHLAB figure. Idle front
leg hip (43,42) -> knee (29,57) -> ankle (13,71) = 41.5 px path, walk m10 f2 is 85 px tall with the belt at row 40
(belt -> sole 45 px vs 39 on the model and the MECHLAB figure), while the standing kick leg m42 f3 (knee row 61,
ankle 77) and the overall standing height (~81-83) agree with the model. So the hand-drawn/pre-rendered fight poses
lengthen bent legs ~1.15-1.35x frame by frame; by the project rule the MECHLAB standing height stays the authority
(do not lengthen standing legs), and the per-frame `scale` stretch is kept only where it reads better.
v5 pass: the re-trace alone (fit 0.549, then trace) gives idle 0.716 / walk 0.737 / kick 0.691 (anim_sheet mean,
v4 with stretch overrides: 0.71 / 0.68 / 0.68). Re-applying the v4 stretch targets on top lowered walk (0.737 -> 0.687)
and 4 of 5 idle frames; 11:0 alone rose 0.67 -> 0.71 but one 1.4-1.5x frame in a 5-frame loop pops, so only the
kick extension 42:3 (0.60 -> 0.63) keeps its stretch (`shadow_kick_targets.json`).

### v5 step 2: moves 19, 20, 2, 6, 60

Candidates per frame: plain v5 trace, `fit_pose_library_3d.py --tumble --frames` (multi-start roll/yaw) and a trace
from that tumble fit; picked per frame by anim_sheet IoU, then checked in the in-game pose_strip for blend popping
(a per-frame mix of basins popped on m19 f3->f4/f5->f6, so m19 uses one source for every frame).

| Move | What it is | Before (v5 trace) | After | Source | Strip |
|---|---|---|---|---|---|
| 2 | stand-up from lying | 0.563 | 0.655 | tumble fit | consistent, no flips |
| 6 | burning (1 frame) | 0.686 | 0.686 | trace | ok |
| 19 | low split sweep (hunched, head forward) | 0.661 | 0.664 | tumble -> trace, all frames | continuous; f6 0.56 |
| 20 | knockdown fall | 0.591 | 0.633 | f0/f8 trace, f1 tumble-trace, f2-7 tumble fit | no upright-between-lying blend |
| 60 | solid grey shadow-form silhouette (no interior detail) | 0.671 | 0.720 | tumble fit | outline only |

Not "mostly yellow" yet: 20 f1-f3 (0.56-0.61) and 19 f3/f4/f6 (0.56-0.63) still have red limbs where the sprite's
legs are longer (same fight-art stretch as above) and the hunched torso is rotated a few degrees off. `prerot` +
`lock` overrides were not tried in this pass.

### v5 step 3: front foot and hands in idle/walk

- Front foot: the trace left the front foot pointing down-left along the shin; the sprite plants it flat with the toe
  spike pointing back along the floor. Idle 11 f0-4: front leg (side r) 2-bone override with `stretch` (1.38-1.50,
  present in all 5 frames so the loop does not pop) and the new use of `level_foot`; walk 10 f0-4: `level_foot` only,
  on the traced knee/ankle (no stretch: the leg in front changes as the legs cross and a moving stretch pops).
  anim_sheet IoU idle 0.716 -> 0.711, walk 0.737 -> 0.729; by eye the toe now lies flat (8x close-ups) and the idle
  front leg reaches the sprite foot. The walk front leg is still ~5 px short of the sprite toe.
- Hand spikes: MECHLAB front/back stars already match (thin red/green fringe only); the fight 3/4 view shows the
  depth spikes, which were short: front/back hand spikes 4.6 -> 6.4 px (turntable mean IoU 0.726 -> 0.731, f00 0.831,
  f05 0.817 unchanged). A trace `tip_r` target for the front claw did not move the hand (splat IoU 0.775 -> 0.778
  with no visible change), so the front hand stays ~3-4 px short of the sprite's longest spike.
- In-game pose_strip 11/10 (pose, blend, P2 mirror): no gaps, skew or popping.

### v5 step 4: every move vs the original sprites, in game, fallbacks, shadow images

Per-move anim_sheet mean IoU on the final v5 library (render at 8 px/sprite px, splat of the real model; IoU is a
guide, frames were judged on the sheets and in-game strips):

| Move | IoU | Status |
|---|---|---|
| 1 jump | 0.719 | ok |
| 2 stand-up | 0.655 | tumble fit, lying basin consistent |
| 3 stunned | 0.729 | ok |
| 4 crouch | 0.599 | ok by eye (small sprite, legs folded) |
| 5 / 6 block (stand / crouch) | 0.705 / 0.686 | ok |
| 9 damage (24 frames) | - (sheet tool skips the 118 px frame) | f14 re-solved from f13 (`pose_overrides.json` start): lay head-right and the 13->14 blend swung upright; strip clean now |
| 10 walk / 11 idle | 0.729 / 0.711 | front foot planted (step 3) |
| 15-18, 21-26, 30-37, 39-46, 48-53, 61-64, 66, 68, 69 | 0.63-0.74 | ok in sheets and strips |
| 19 sweep / 20 fall | 0.665 / 0.634 | step 2; still the weakest body moves |
| 27 / 28 / 29 / 38 (same sprites) | 0.534 -> 0.606 | f0 was traced LYING while the sprite stands on one leg kicking high: f0 from the v5 library fit |
| 33 | 0.636 | f3 fit tried (+0.08) but its head sank into the chest in game: kept the trace |
| 62 / 63 | 0.689 -> 0.692 | f2 from the library fit (+0.06) |
| 60 shadow-form | 0.720 | outline only (solid grey sprite) |
| 7, 8, 12-14, 54-57, 65, 67 | 0.15-0.67 | effect/clone object sprites, not body poses |

In game: pose_strip for all 62 posed moves (pose, 50% blend, mirrored P2 = other facing) viewed; problems found and
fixed: 9 f13->14 flip, 33 f3 head. CPU vs CPU Shadow/Shadow and Shadow/Jaguar (6000 frames, `--log-3d-fallbacks`):
`3D_FALLBACK_TOTAL 0`. Shadow images with contact (training, P1 specials 0-6 vs the dummy, `--fx-log`): objects
39, 40, 50, 51 (special 1, the grab that reaches the dummy) and 26, 53 (specials 2-3) were drawn as 2D sprites
(`FX_UNMAPPED`): now mapped to `shadow_clone` in `data/hars/effects.json` (they are full Shadow body frames with poses);
re-run: no FX_UNMAPPED, the dark 3D copy reaches and overlaps the dummy.

### Hood point, eye slits, side studs (owner review of the original HD renders)

Owner: hood should come down to a point, eye shape wrong, number/position of side studs wrong. Changes in `shadow_parts.py`
(geometry only, part names unchanged except new `studs4..6`): the hood lower lip drops up to 3.8 rows at the front centre
(`_TIP`, cos^14 falloff, V over the neck); the eye is a slanted oval lens (`eye_slit`, 1.9 x 0.8 px, -25 deg, embedded 1.3 px)
instead of a round dome; the flank stud column goes from 4 to 7 per side (rows 20.5-35.5, 2.5 row pitch). Checked by eye on
head crops of the turntable (pointed hood, both slits visible, no clipping) and the orig | before | after sheet; the
low-res sheet cannot resolve individual studs, so their exact positions were not re-measured against the HD screenshots.
Validation: unit suite 394 tests, 0 failures; `har_connectivity --hars shadow` shows 1 floating head group (hood vs mask,
0.35 px), which is identical at HEAD before this change (pre-existing, from the widened hood opening). Turntable IoU and
pose strips for moves 11/42 were not re-measured (the tree had other chats' uncommitted src edits). Not done: stud
positions on the chest/shoulder from a measured HD count.

### Stud inventory from the 3 HD screenshots (owner review round 2)

Sheet `~/.hermes/cache/scratch/review/shadow_cmp.png` (orig | ours, same views: front T-pose, 3/4, side) and
`shadow_cmp_after.png`. Counted by eye on the HD images (torso width W = collar width; y down from the collar):

| Region | Original (HD) | Ours before | Ours after |
|---|---|---|---|
| shoulder tips | 2 large flat domes (~0.1 W) on the collar corners | 2 | 2 (unchanged) |
| upper chest | 2 just inside the shoulders (+-0.38 W, 0.15 H), 2 at (+-0.22 W, 0.35 H) | 4 | 4 |
| chest centre | 3 in a V: (-0.12 W, 0.5 H), (+0.12 W, 0.5 H), (0, 0.68 H) | 3 | 3 |
| flank edge (front view) | 4 per side, lower 60% of the torso, ~0.08 W, partly hidden behind the edge | 7 per side, dense from the collar down | 4 per side (rows 26-35, 3 row pitch) |
| side view green box | 2 columns x 4 rows (front-edge and back-edge flank studs) + 1-2 outside the box | one dense clump | 4 per edge, still reads as a clump (pitch too small at this scale) |
| back | not visible in the 3 screenshots | unchanged | unchanged |
| hood | hemisphere dome, level rim, black face under it; owner: rim must come to a point | thin crescent with 3.8 row tip | unchanged |
| eyes | round pale-blue sphere ~0.15 of the head width, on the black face (visible in views 2 and 3) | slanted oval 1.9x0.8 | round-ish lens 1.25x1.1, tilt -8 deg, embedded 1.3 px (hidden by the hood in the front view) |

Hood-mask gap: the mask was 1-1.5 px narrower than the hood opening; widened rings (front 6.8/6.4, half-width 5.5/5.2) so the
two overlap. `har_connectivity --hars shadow`: 0 floating, 0 rest gaps, 0 bad states (worst 0.18) - was 1 floating group.
Turntable chan_metric IoU before -> after (views 0/3/5/10/12): .839/.835/.853/.822/.839 -> .844/.835/.855/.819/.841 (mean .838 -> .839).
Unit suite: 395 tests, 0 failures. Not done: 2x4 column layout in the side view, back studs (no HD view of the back), pose strips for moves 11/42, the hood tip itself (the HD hood has a level rim; the
"point" request is not visible in the screenshots beyond the arrow).

## Head dome / shoulder discs (round 1)
Head is now a closed egg dome (widest near the top, tapering to a rounded point at the chin end) with a black BORE face
block in front and two round eye spheres; shoulder studs are flat wide discs (`dome(..., h=0.4)`, r 4). Connectivity: 0 floating,
0 rest gaps, 0 bad poses; unit suite 396/0 failures. Red blades: not changed (they match the sprite's pale spikes
at the shoulders/elbows; colour/size not clearly wrong). Flank stud columns and a bigger egg not done (T4: larger head lowered IoU).

- Round 1: head rings scaled 1.2x wide (front 1.1x); flank studs now 4 rows x 2 columns (x +-1.9, pitch 3.5) per side as in the HD side view. Connectivity 0/0/0. Not measured: same-camera sheets, IoU, unit suite.

## Head and studs round 2 (verification)
Round 1 verified: unit suite 399/0 failures; connectivity 0 floating/0 rest gaps/0 bad states. Same-camera sheet showed the 1.2x head too big
vs torso (head/collar ~0.35 vs HD 0.27), so the egg is back to ~1.0x (0.97/1.04 front/back). Turntable IoU views 0/3/5/10/12 (before a529898 .844/.835/.855/.819/.841):
round 1 .837/.828/.840/.817/.842 -> round 2 .844/.830/.847/.820/.845. Open: collar narrower than HD (~0.74x), head sits lower, black face not visible in 3/4, flank columns still dense.

## HD render round 3 (owner screenshots, same-camera sheet `shadow_r3.png`)
Finding: the previous sheets (frontyaw 90/125/0) showed the HAR's BACK, so the face never appeared. Owner views are: back T-pose (yaw 90, the arrow at the head), FRONT 3/4 with the face and the crescent (yaw 235), side facing left (yaw 180). Sheet cameras are now 90/235/180.

| Item | Owner HD (px, ratio) | Ours before | Ours after |
|---|---|---|---|
| collar width / torso height (collar top to belt) | 375/295 = 1.27 | 270/175 = 1.54 | unchanged: NOT narrower than the HD (the earlier "0.74x" came from comparing different framings); widening would be wrong |
| head width / collar width | 0.27 | 0.29 | unchanged |
| head height above collar rim / collar width | 0.24 (tip overlaps the rim ~0.05) | 0.26, tip touches the rim | unchanged (already matches) |
| shoulder disc | light blue-grey flat dome, ~0.10 W | red, r 4 | STEEL class, r 5 |
| studs | light blue-grey spheres | red (S) | STEEL (fixed class, same for every colour scheme) |
| eyes | 2 pale round spheres, ~0.18 head width | 1 round, hidden (back view) | 2 round STEEL, r 1.35, on the face block |
| black face | big black opening in front of the dome | block 7.4-8.0 front, narrow | block 7.6-9.0 front, half-width up to 5.0, visible at 3/4 and side |
| flank studs | 2 cols x 4, pitch ~0.18 of torso height | pitch 3.5 rows, dx +-1.9 (clump) | pitch 5 rows (rows 20.5-35.5), dx +-3.0, r 1.45 |

Turntable chan_metric IoU views 0/3/5/10/12: .844/.830/.847/.820/.845 -> .843/.831/.840/.822/.841 (all within 0.04). Connectivity 0 floating / 0 rest gaps / 0 bad states (0.18). Unit suite 402 tests, 0 failures. Moves 11 and 42 videos opened: nothing detaches, head follows the torso (`~/.hermes/cache/scratch/review/anim_shadow/`).

## Head revert (owner: "the head got drastically WORSE; it was enough to make the hood longer at the back; eyes almond-shaped")

The head experiments of 1738fcc..cfd3149 (egg dome, black face block, round STEEL eye spheres, lip-drop V) are undone: the whole
head block (`_HOOD`, `head`, `mask`, `eye`) is back to 5579941 (open crescent helmet, rim swept back to the nape, recessed dark mask).
Two changes on top of that initial head: (1) the rear rows of `_HOOD` run 25-35 % lower/further back (nape rows 6.4/9/12.4/12.6/12.3/7.2 ->
7.4/11/15.6/16/15.4/9, rear x about -0.4..-0.7 deeper), so the hood trails down the back like the HD back and 3/4 views;
(2) `eye` is a flat almond (vesica) lens (`almond()`, half-length 2.3 x half-height 0.85, outer tip slanted up 22 deg, sunk 0.8 into the mask)
instead of a dome, matching the 3-4 px wide, 1-2 px tall slanted slits of `vs_front/shadow.png`.
Kept from the later commits: flank studs (2 columns x 4) and the flat shoulder domes (`dome(h=)`), plus the `STEEL` import.
Turntable mean IoU 0.752 (5579941 model: 0.746, same camera). Connectivity ok, unit suite 404 tests 0 failures.
Review sheet: `~/.hermes/cache/scratch/review/shadow_r5.png`.

## Sprite study (owner: the sprites decide) - hood point, regular shoulder studs
Sheet `~/.hermes/cache/scratch/review/shadow_sprite_study.png` (+ `shadow_sprite_heads.png`, 16x heads), turntable c00/c03/c05/c08/c10/c13/c15.
- Hood: front (c00) is a smooth egg whose lower edge narrows to a dark point over the neck (about 2-3 rows below the temples); side/3-4 views show an open
  hood with a dark recess. `hood_ring` now drops the lip linearly (V flanks, not a U) to a tip of 3.8 rows at front centre (`_HOOD` 6th column).
- Eyes: 3-4 px wide, 1 row, flat slits, channel P (red in the sprite, e.g. f03 rows 11-13), visible only in side/3-4 views. Eye is now a thinner almond on P (not S).
- Shoulders: no large disc/dot; the shoulder tips carry ordinary cream studs about 2-3 px wide (same as the chest studs), plus the spikes. `sho_stud` is a r=1.8 dome, one per side.
- Torso sides: small cream studs, about 2 px, in a ragged column of 4-6 per flank (as ours: 2 columns x 4).
- Studs and belt are both S (cream) in the sprite, so `dome()` default is now S (renders in the belt's paint channel). Channel mismatch rose 23.0 -> 25.1 %
  because stud positions are not pixel-exact; turntable IoU 0.840/0.840/0.855/0.823 -> 0.841/0.837/0.856/0.821.
Connectivity shadow: 0 floating, 0 rest gaps, 0 bad states (worst 0.18). Unit suite 404 tests 0 failures. Review: `shadow_r6.png`.

## Body study (owner correction: no smile decal; striped inner body under armour)
Study: `~/.hermes/cache/scratch/review/shadow_body_study.png` (sprite torso 12x, c00/02/04/05/10/15) + HD `reference/local/ref_sheets/shadow.png`.
- Verdict: channel P (red in the sprite, gold in the HD) is a RIBBED inner body that shows only where the blue armour is cut away: the V-shaped
  lower-abdomen opening of the chest plate (concentric ribs under a cream stud), the diagonal flank strip, the upper-arm cuff (3 ribs), the thigh strips
  and shin segments. Everything else (chest plate, shoulder plates, hip skirt, forearm/shin guards) is blue armour with cream studs/spikes/belt (S).
  Sprite resolution (1 px = ~1 rib) cannot show the stripe count; HD shows about 4 ribs on the abdomen, 3 on the cuff, horizontal/concentric.
- Model: `crescent` is now 4 concentric rib parts `crescent0..3` (grooves show the chest), lifted 1.1 so the middle is no longer buried (front view had only the
  horns), lower edge raised 1.3 rows to clear the belt; `cuff` is 3 rib parts `cuff0..2`. Spikes/fins were already S (cream in the sprite; the preview palette draws S red).
- Studs on the front: sprite c00 has 3 pairs + belly stud; ours 4 pairs (`studf`) + belly stud, plus 2x4 per flank.
- Hood front close-up: dome with a pointed lip, thin neck; fine. Channel mismatch 25.1 -> 25.1 % (ribs are sub-pixel; c00 20.5 %), IoU .841/.838/.857/.821 unchanged.
  Connectivity 0 floating / 0 rest gaps / 0 bad states. Unit suite 404 tests 0 failures. Review `shadow_r7.png`.
