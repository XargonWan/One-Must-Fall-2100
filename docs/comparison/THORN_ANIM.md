# Thorn animation audit vs original AF sprites

HAR id 2 (`FIGHTR2.AF`, `fighter_id 2` in `reference/local/hars/2/animations.json`).

Method (same as `JAGUAR_ANIM.md`): every frame of every Thorn move in `data/hars/thorn/poses.json` rendered with
`render_pose3d_batch.py` (library yaw 45, sprite-box framing) and compared with `tools/comparison/anim_sheet.py`
(sprite | model | blend | diff: yellow both, red sprite only, green model only), plus compact review pages
(sprite | model | diff at 1-2x). Sheets contain original art and stay local
(`~/.hermes/cache/scratch/thorn_anim/s_0/m<N>.png`, `c0/page*.png`). IoU is a guide only; verdicts are by eye.
Thorn's thin limbs, horns and claws give a lower IoU baseline than the Jaguar (~0.55-0.65 for a correct pose).

Moves 7, 8, 12, 13, 14, 55, 56, 57 are effect objects (sprite height 7-45 px: sparks, debris, spike-dash trail),
drawn by HarFx or as objects, not HAR body poses: n/a.
Moves sharing one sprite set (checked by md5 of the channel maps): 15/16/17, 18/19, 30/32, 36/37, 39/50.
Fixes are made on the first move of each group and copied to the others.

## Audit before fixes (poses at 2178f14)

| move | what | mean IoU | verdict | wrong frames + why |
|---|---|---|---|---|
| 1 | jump | 0.53 | partly wrong | f2-f3 tuck: legs/horn offset, f3 trailing leg missing |
| 2 | stand up | 0.51 | partly wrong | f0 lying: legs short; f1 torso turned to face the camera, legs missing; f2 torso flipped (horn points down-left, sprite up-right) |
| 3 | stunned | 0.65 | ok | |
| 4 | crouch | 0.64 | ok | |
| 5 | stand block | 0.56 | ok-ish | legs slightly narrow |
| 6 | crouch block | 0.75 | ok | |
| 9 | damage / knockdown | 0.50 | partly wrong | f2 upright hit: body leaning/turned, arm across the chest (0.26); f12-f14, f21-f22 lying: chest turned up to the camera instead of lying in profile, legs short |
| 10 | walk | 0.57 | partly wrong | f1 legs crossed wrong (0.38); all frames: near elbow horn missing, legs narrower than the sprite's wide stance |
| 11 | idle | 0.46 | partly wrong | all frames: legs more vertical than the sprite's wide stance, near arm hangs down the middle instead of bent out with the elbow horn trailing to the floor |
| 15/16/17 | spike charge (K63) | 0.46 | partly wrong | f3 arms/horns tangle; f5-f6 horizontal lunge: model crumpled, spikes up, leg not trailing; f7 offset |
| 18/19 | crouch kick (K3/K2) | 0.47 | WRONG | f2-f3: the sprite kicks one LEG out horizontally (claw foot at the far right); the model has no extended limb (limb swap / leg folded) |
| 20 | P6 uppercut | 0.38 | WRONG | f0-f4: sprite stands tall with the claws raised high, model hunched and lower |
| 23 | P3 punch | 0.59 | ok | |
| 24 | K4 high kick | 0.51 | WRONG | f0 crouch offset; f3-f6: sprite kicks a LEG up-forward (claw foot at the top right), the model raises an ARM there (limb swap) |
| 29 | P4 punch | 0.54 | ok-ish | f2 arm short |
| 30/32 | crouch punch / P1 | 0.46 | partly wrong | f0-f1: whole body ~8 px too low (root height); f4 arm high, offset |
| 33 | K1 sweep | 0.47 | WRONG | f3-f5: sprite splits both legs wide and flat (sweep), model stays compact with folded legs |
| 34 | spike dash (P656) | 0.49 | partly wrong | f1-f4 trailing rear leg missing/short; f6-f7 offset |
| 35 | P6 punch | 0.46 | ok-ish | f1 arms a bit low |
| 36/37 | special P565454 / P258 | 0.49 | ok-ish | frontal frames read fine; f4-f6 arms raised lower than the sprite's |
| 38 | special P258585 | 0.53 | ok | |
| 39/50 | jump kick K3 / K412 | 0.46 | partly wrong | f2 tilt wrong; f4 body too low and limbs swapped (0.19); f6 lying stretch: limbs offset |
| 40 | land | 0.57 | ok | |
| 41 | K kick | 0.56 | ok-ish | f3 kick leg slightly low (earlier IK + stretch) |
| 42 | P punch | 0.52 | ok-ish | arms ambiguous (see THORN_DETAILS.md) |
| 43 | K jump kick | 0.42 | WRONG | f1-f3: whole body ~10 px too low and left; kicking leg folded |
| 44 | P jump punch | 0.36 | WRONG | f1-f3: body too low/turned, punching arm not along the sprite's diagonal |
| 48 | victory | 0.55 | partly wrong | f1 arm low; f3 sprite raises both arms overhead, model holds them horizontal |
| 49 | defeat (lying) | 0.41 | partly wrong | f0 lying: torso turned up, legs short |

## After fixes

Pipeline (scripts in `~/.hermes/cache/scratch/thorn_anim/`, model geometry unchanged, proxy re-exported from the
current blend):
1. `fit_pose_library_3d.py thorn --yaw 45 --tumble --frames ...` multi-start refits of the 45 worst frames; merged where the
   sheet IoU gained >= 0.04 AND the pelvis/chest orientation stayed within 60 deg of the neighbouring frames (no 180-deg
   basin flip; 26 of 43 candidates rejected as flips, e.g. 2 f0, 9 f12-f14/f22, 15 f5-f7, 20 f1-f4, 30 f0/f1/f4, 33 f3-f5).
2. `trace_pose_3d.py` re-trace (`TRACE_NO_BLOBS=1`, continuity solve) of moves 2, 9, 10, 11, 15, 20, 24, 30, 33, 34, 39,
   43, 44, 48 from that merge; frames taken at >= 0.03 gain with the same flip guard (72 frames).
3. Hand 2-bone IK (`thorn_kick_overrides.py --only`, targets read on 4x gridded channel maps, `thorn_kick_targets.json`):
   - limb swaps: crouch kick 18 f2-f3 and high kick 24 f3-f6 now kick with the LEG (thigh/shin/foot to the sprite ankle,
     stretch 1.09-1.17); sweep 33 f3-f5 both legs (swept leg + planted leg, stretch up to 1.40 on f5).
     The trace fitted these frames' silhouettes with a folded leg (ankle at the head on 24 f3), so IK wins there.
   - leg in mouth (foot folded up into the head, `thorn_pose_lint.py`): 2 f2, 3 f1, 20 f0-f1, 34 f0, 41 f0 now stand on
     both legs. Frames with a limb inside the head sphere: 16 -> 7.
   - idle 11 f0-f4: existing targets plus `stretch`/`fit_knee` so the knees reach the sprite's wide stance (1.05-1.25).
4. Copies for shared sprite sets (16/17 <- 15, 19 <- 18, 32 <- 30, 37 <- 36, 50 <- 39).
5. Ground contact (`tools/dev/pose_ground.gd`, in-game camera) on changed planted frames (|offset| <= 5 px, standing moves
   only); 37 frames shifted, then 21 of them reverted because the shift lowered the sprite match by > 0.02 (Blender
   sheets and the in-game lowest-pixel measure disagree by 1-4 px on those, see remaining issues).

| move | before | after | note |
|---|---|---|---|
| 1 jump | 0.53 | 0.59 | f3 tuck fixed |
| 2 stand up | 0.51 | 0.64 | lying/turn frames, f2 leg out of the head |
| 3 stunned | 0.65 | 0.67 | f1 foot out of the head |
| 9 damage | 0.50 | 0.58 | f2 upright hit, lying frames f12-f14 lie in profile; f21-f23 still weak |
| 10 walk | 0.57 | 0.67 | |
| 11 idle | 0.46 | 0.53 | wider stance; near elbow horn still higher than the sprite's |
| 15/16/17 spike charge | 0.46 | 0.56 | f5-f6 lunge still crumpled (better fits were 180-deg flips) |
| 18/19 crouch kick | 0.47 | 0.48 | leg now kicks out (was folded); upper body still offset, IoU flat |
| 20 uppercut | 0.38 | 0.50 | legs planted, claws higher |
| 24 high kick | 0.50 | 0.64 | kick done by the leg |
| 30/32 crouch punch | 0.46 | 0.63 | root height fixed (re-trace) |
| 33 sweep | 0.47 | 0.63 | legs split wide |
| 34 spike dash | 0.49 | 0.54 | f0 legs out of the head (IoU 0.64 -> 0.51 accepted: the old fit put a foot in the face) |
| 36/37 special | 0.49 | 0.54 | |
| 39/50 jump kick | 0.46 | 0.62 | |
| 41 kick | 0.56 | 0.58 | f0 leg out of the head |
| 43 jump kick | 0.42 | 0.63 | root height fixed |
| 44 jump punch | 0.35 | 0.61 | |
| 48 victory | 0.55 | 0.65 | |
| 49 defeat | 0.41 | 0.63 | lies in profile |
| 4, 5, 6, 23, 29, 35, 38, 40, 42 | unchanged | | ok in the audit |
| all body frames | 0.491 | 0.576 | |

In game: `pose_strip.gd --colors=0,1,2` for moves 1-6, 9-11, 15, 18, 20, 23, 24, 29, 30, 33-36, 38-44, 48, 49 (rows: pose,
50% blend, mirrored P2) viewed; no limb through the face in idle/walk/kicks, no 180-deg flips in the blend rows.
CPU matches with `--log-3d-fallbacks` (Thorn vs Thorn, Thorn vs Jaguar): `3D_FALLBACK_TOTAL 0` both.
`--fx-test=thorn,34` both facings: 3D model with the spike-dash ghost trail; `--fx-test=thorn,39` fires spike_dash
(FX_SPAWN logged for both sides).

## Live Versus follow-up (Thorn vs Thorn, 60 render frames/s)

Both controllers used mirrored InputMap actions, not `set_ani` or `--fx-test`. Ticks below start at FIGHT.

- 39 requires wall contact. Jumping straight up in midfield then down-forward + kick gave 43 instead. Walk back for 40 ticks, jump back, hold down-forward from tick 45 and press kick at 50: both slots showed 39 f0–4 at ticks 51/53/55/57/59. Both `spike_dash` trails were visible by f4. `bone_emitters=0` counts particle attachments, not the trail built separately by `_build_trail`. Contact at tick 62 switched P1 to 40 and P2 to recoil 9; this does not verify whiff f5–6.
- 18 and 19 (down-forward / down + kick) both displayed 1,2,3,2,1,0 on both sides at y=190, with f3 entering at 234/326 respectively. The leg extends and retracts without reversing sides. These were range misses, not hit tests. `runtime_ground.gd` measured 9.70/9.74 px sole travel including blends, with no stable AF contact band. The grounded pivot does not prove planted soles.
- 44 (jump then punch) displayed f1/2/3 at 126/128/130 on both sides, airborne throughout (P1 y=113/117/126, P2 119/120/126). The opening arm overlaps the upper body; f0 was not isolated in live playback. Do not ground-register this track.

Both runs reported zero 3D fallbacks. No shared playback or FX defect reproduced; pose caveats below remain open.

### Live vertex check: the rear foot is not planted

Separate Versus run: walk apart 15 ticks, jump at 16, punch at 26, down-forward at 65 + kick at 70, down at 125 + kick at 130. Both players mirrored. First rendered sample of each simulation tick (60 fps fixed delta, 60 fps cap; blends use real time). `runtime_ground._bottoms` on the live `view3d` transforms rigid vertices from `HarStage3D.rest_points` through the current skeleton and model. Signed logical pixels relative to floor y=190, positive below. Only exact floor positions scored. No fallbacks.

| Move | Grounded ticks per side | foot_l (kick) | foot_r (rear) | Both soles above floor, both sides |
|---|---|---|---|---|
| 18 | 71–79 | −5.27…−2.05 | −2.74…+6.58 P1 / +6.61 P2 peak | 74–79 |
| 19 | 131–148 | −5.27…+2.09 | −13.88…+1.97 | 134–143 |

`foot_l` reaches 70.04 px forward while `foot_r` stays behind the pivot. At full extension the rear support candidate clears by 2.67 px, the kicking foot by 2.05 px, and `upperarm_r` reaches 10.17 px below the line. This is sole hover, **not** whole-model hover. The 13.88 px rear lift in 19 is recovery (147–148), when the other foot is already 2.09 px below. The blend peak in 18 is sample-dependent. Neither forcing the lowest foot to zero nor moving the whole model to the arm would establish a valid plant.

44 excluded: all 11 P1 / 12 P2 ticks airborne. Closest sole clearance 17.29 / 22.29 px; closest mesh clearance 13.97 / 18.97 px. Blender BVH on posed GLB triangles (not projected overlap): `hand_r` intersects head at ticks 27–29 (124 triangle pairs each side), then chest from 30 through 37 P1 / 38 P2 (100–131 pairs); `forearm_r` also crosses chest (38–107 pairs). Pair counts are not penetration depths. The intersections persist at settled f1 and f3, not just during blends. No live f0 sample. These are pose issues, not evidence for a shared floor or playback change.

## Remaining issues (honest)

- 44 f0-f1: the near arm/hand still passes through the head/chest (lint 0.6); the sprite's arm roles are ambiguous there.
- 15/16/17 f5-f6 (horizontal lunge) and 9 f21-f23 (bounce): the better silhouette fits are 180-deg mirror basins and were
  rejected; the kept poses read crumpled.
- 18/19 f2-f3: leg extends correctly but the upper body sits ~5 px high/left of the sprite.
- 33 f5 kick leg carries a 1.40 limb stretch (sprite leg is that long); judge in game.
- Idle legs use a per-frame stretch 1.05-1.25; no pop was visible in the strip, but the owner should check it at speed.
- Ground contact: on 21 changed standing frames (10, 11 f0/f1, 24, 30/32 f3/f4, 33, 36/37 f4, 41 f0, 48) the in-game
  lowest-pixel measure says the model sits 1-4 px above (or 3-5 px below on idle) the sprite floor while the Blender
  sheets say it is aligned; those frames were left at the sheet-aligned height. Root cause not found.
- 42 (punch) limb roles still ambiguous (see THORN_DETAILS.md); 35 unchanged at 0.46 (the only refit put a shin in the torso).
