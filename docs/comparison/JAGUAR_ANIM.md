# Jaguar animation audit vs original AF sprites

Method: every frame of every Jaguar move in `data/hars/jaguar/poses.json` rendered with
`render_pose3d_batch.py` (yaw 45, sprite-box framing) and compared with `tools/comparison/anim_sheet.py`
(sprite | model | 55% blend | diff: yellow both, red sprite only, green model only). Sheets contain original art
and stay local (`~/.hermes/cache/scratch/jag_anim/s0/m<N>.png`). IoU is a guide only: the baseline for a correct
3/4 pose on this model is ~0.65-0.80 (perspective/pre-render differences); verdicts below are by eye.

Moves 7, 8, 12, 13, 14, 37, 38, 55, 56, 57 are effect objects (burning oil, block scrape, scrap/bolt/screw,
laser hit, laser beam, blasts), drawn by HarFx (`data/hars/effects.json` objects), not HAR body poses: n/a.
Moves sharing one sprite set: 15/16/17 (leap), 18/19, 22/39, 25/26/28.

## Audit before fixes (poses at d0bda78)

| move | what | mean IoU | verdict | wrong frames + why |
|---|---|---|---|---|
| 1 | jump | 0.63 | partly wrong | f1 legs too straight/arm low; f5-f6 tuck: body lying too flat, trailing leg missing (red) |
| 2 | stand up | 0.63 | ok-ish | f0-f1 lying, legs offset; acceptable |
| 3 | stunned | 0.70 | ok | |
| 4 | crouch | 0.73 | ok | |
| 5 | stand block | 0.73 | ok | |
| 6 | crouch block | 0.69 | ok | |
| 9 | damage / knockdown | 0.62 | partly wrong | f13 lying body offset; f16 leaning, arm missing; f19-f20 sitting up: body crumpled, head low; f23 bounce: body shape wrong, legs/arm missing |
| 10 | walk | 0.72 | ok | near shoulder slightly flared (model wider), minor |
| 11 | idle | 0.74 | ok | (hand-traced earlier) |
| 15/16/17 | jaguar leap (P63/P6321) | 0.48 | WRONG | f0 crouch facing camera, sprite crouches in profile; f1-f5 horizontal dive: model crumpled/kneeling, legs not trailing, arms not reaching forward |
| 18/19 | low kicks | 0.70 | ok | |
| 20 | P6 hard punch/uppercut | 0.59 | partly wrong | f2 arm not raised enough; f3-f4 bent-forward lunge: torso folded, legs collapsed |
| 21 | concussion cannon (P41) | 0.55 | partly wrong | f1-f2 arms and legs offset, torso turned; head must keep aiming forward |
| 22/39 | overhead throw / leap kick | 0.59 | ok-ish | f5 lying flat: legs/arms offset |
| 23 | P3 punch | 0.71 | ok | |
| 24 | K4 kick | 0.63 | partly wrong | f3 high kick: kicking leg short/low, arm missing |
| 25/26/28 | scrap / destruction | 0.73 | ok-ish | f2-f3 hunched turn: arms/legs offset |
| 27 | P4 punch | 0.69 | ok | |
| 30 | P2 crouch punch | 0.57 | partly wrong | f1 legs folded wrong, arm short |
| 32 | P1 lunge punch | 0.64 | partly wrong | f1 deep lunge: body too compact, back leg missing |
| 33 | K1 sweep | 0.68 | ok | |
| 41 | K kick | 0.64 | partly wrong | f3 extended kick: leg below the sprite's leg, raised arm missing |
| 42 | P punch | 0.67 | ok-ish | f3 punching arm low by ~2 px |
| 43 | K jump kick | 0.55 | partly wrong | f1 kick legs spread wrong |
| 44 | P jump punch | 0.59 | WRONG | f1 body curled offset; f2 torso flipped (chest up, limbs splayed) |
| 48 | victory | 0.76 | ok | |
| 49 | defeat | 0.57 | partly wrong | f0 lying body offset, f4 offset |

## After fixes (f421a7e)

Fix: `fit_pose_library_3d.py --tumble --frames` multi-start refits of the 40 worst frames (proxy re-exported from
the current blend, model geometry unchanged), merged only where the sheet IoU gained >= 0.04 AND the pelvis
orientation stayed in the same basin as its neighbours (frames whose best fit was the 180-deg mirror were rejected:
15/16/17 f1, 21 f2, 43 f1, 32 f1, 30 f1, 9 f13, 22 f5, 49 f0/f4 tumble results, 1 f6), then `trace_pose_3d.py`
re-trace of moves 9, 15, 20-24, 30, 32, 41-44, 49 starting from that merge. 16/17 copy 15, 39 copies 22.

| move | before | after | note |
|---|---|---|---|
| 1 jump | 0.63 | 0.66 | f1 fixed; f6 tuck kept (better fit lands in mirror basin) |
| 9 damage | 0.62 | 0.64 | f19/f20/f23 still weak (sit-up / bounce) |
| 15/16/17 leap | 0.48 | 0.61 | now a horizontal dive, legs trailing |
| 20 P6 | 0.59 | 0.67 | |
| 21 cannon | 0.54 | 0.60 | head stays forward; f3-f4 slightly lower |
| 22/39 | 0.59 | 0.65 | |
| 24 K4 | 0.63 | 0.65 | f3 kick leg still short |
| 30 P2 | 0.57 | 0.59 | f1 still weak |
| 32 P1 | 0.64 | 0.70 | |
| 41 K | 0.64 | 0.68 | |
| 42 P | 0.67 | 0.76 | |
| 43 K jump | 0.55 | 0.68 | |
| 44 P jump | 0.59 | 0.67 | |
| 49 defeat | 0.57 | 0.67 | |
| others | unchanged | | ok in the audit |

In-game: `pose_strip.gd` for 27 core moves, no flips in the blend rows except the known 9 f11-f19 knockdown
rotation (sprite itself rotates the body). CPU match `--log-3d-fallbacks`: `3D_FALLBACK_TOTAL 0`.
`--fx-test=jaguar,21`: charge glow on the head, beam leaves at head height.

## Live playback recheck — both player slots (f2a5fce)

MatchSim seed 5, agility 10, mirrored MoveList inputs after FIGHT, five UP ticks
before air commands. Sampled HarView3D at sim tick intervals with blending on,
Versus sprite rects and HarFx quality 2. Compared against the active AF sprite at
its actual pivot, not a recentered silhouette. Angles below are consecutive
skeleton-space pelvis rotations; the facing reflection is outside the skeleton.

- Hyper air P63 → 15, ground P6321 → 16, ground P63 → 17. All three enter
  **f1**, not f0, in these post-step samples. The 124.4° entry cut is real:
  the renderer snaps between move IDs. Within each leap the largest sampled
  step was 10.1° on either side, not a mid-dive half-turn. **f1 remains wrong**:
  the legs fold under/in front of the body instead of trailing. On 15:1 the
  foot pivots were −4/+17 px relative to the actor, mirrored for P2; the
  skeleton reached the authored targets. The later f5 dive reads much better.
- Air K → 43, f1/2/3/2/1. Entry 35°, then constant pelvis rotation. **f3 is
  not just occlusion or blend lag**: at the last tick of its ten-tick hold,
  the lead knee was +24 px but the ankle returned to +7 px (P2 −24/−7);
  the other ankle was +10 px (P2 −10). Both matched the loaded targets to
  0.01 px. The AF kick extends well beyond the knee. Revisit the pose, not
  the generic interpolator. Earlier silhouette scores did not catch this.
- Air P2 → 39 produced `leap_trail` with four hand/foot histories and four
  ghosts in both directions. The effect obscures the body on f4. The mapping
  is **39 only**; no body emitter is configured for 15–17. Ground P41 → 21
  produced eye charge, beam 38 and hit 37 on both sides, not 55/56.
- 55 and 56: initial forced probes superseded by the natural KO chain below.

No shared playback/FX fault isolated. Pose corrections remain outstanding;
no pose, asset, timing or preset changes in this check.

## Victim blasts 55/56 — natural KO chain, both slots

`test_jaguar_victim_blasts_after_shadow_ko` uses a one-round MatchSim, seed 5,
Jaguar at 1% starting HP, 35 ticks walking forward then kick. Shadow enters
scrap 61 (`P4789654`) in the victory `jf` window and destruction 64 (`P25252`)
in `jf2`. No training bypass, forced animation, position edit or manual spawn.
`ua` installs Shadow's footer on Jaguar's damage track (9); its `m56`/`m55`
tags resolve against **Jaguar's** AF. In the rendered run, zero-based steps
from FIGHT were:

| Shadow slot | 61 → six Jaguar 56s | 64 → one Jaguar 55 |
|---|---|---|
| P1 | 178, 188, 197, 207, 216, 236 | 317 |
| P2 | 177, 187, 196, 206, 215, 235 | 316 |

HarFx quality 2 selected `explosion` on every observed object tick (42 for
56, 8 for 55 per match). Both matches finished with Shadow winning. The upper
body flashes and floor blast are visible in both directions. The 3D effect is
sparser than the AF disc; the viewport cuts off its lower portion at y=200
(45 px high at y=168). No absent emitter or ownership error. Spawn tick sprite
−1 followed by sprite 1 agrees with upstream `player_init_spawned` skipping
tick zero. Static same-scale crops at +2 and +5 ticks: local scratch
`jaguar_natural_fx.png`; AF body + blast vs 3D including clones, so the
mask also shows the additional clones, not just explosion differences.

Separate normal Jaguar mirror match: walking into close P6 (20) produced
victim 56 at step 63 in both directions, x=217/103, **y=270**. This is a
spawn, not visible coverage. `my+80` adds to the start y=190, not to the
lifted victim's current y (upstream `player.c`, `TAG_MY`). Do not clamp
all projectiles to the viewport to hide this difference.
