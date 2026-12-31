# Nova — existing rig playback QA

Develop `0984d8a`, Godot 4.7.1, local FIGHTR10. **Coverage is good; pose continuity and attachment are not cleared.** No generic renderer failure isolated. No pose, model or asset changes.

Local only: `~/.hermes/cache/scratch/nova_anim_review.png`. AF channel map | Godot | occupancy (red AF, green rig, yellow shared) | half blend to next stored index, wrapping | mirrored Godot. Fixed pixel scale and pivot within each group, lower common crop for 9. Raw poses, not floor-corrected. The diagnostic blend need not be a gameplay transition. Compared local frames, not a timed replay of the original game.

## What ran

- `pose_strip.gd -- --har=nova --colors=0,1,2 --moves=$(seq -s, 0 57)` with Wayland and an absolute `--out`: all 315 stored keys, both facings and midpoint blends. Re-rendered selected comparisons with a wider crop. The 52 AF entries include object tracks 7–8, 12–14, 25–30, 35–38 and 55–57. Forcing a fighter rig onto those is not a body test. Of 166 stored body keys, 158 are referenced by 288 visible primary-script occurrences across 34 tracks; none missing. 5:B and 6:B have null sprites.
- Scratch harness using `runtime_ground.gd` `_show`, `set_ani` and `dynamic_tick` on both players: 13,220 visible body updates accepted, dominated by 47's long hold. 50 redirected to walk at normal distance; reran in training scrap state at 60 px on both sides, saw 50:0–9. Forced entry does not verify input gates, chained destruction or all alternative victim scripts. CPU mirror match (seed 18, difficulty 4, AI seeds 10/16) finished in 1,072 steps; 2,144 visible fighter updates, zero rejected draws. Not a zero-sprite claim for objects: missile bodies, grenade and defeat debris still use sprites.

## Remaining pose issues

`har_connectivity.gd -- --har=nova --all` (22 bones): transformed each joint back into parent space and compared to rest at all body keys. Wrist offsets ≤0.074 px, elbows ≤0.021, knees and ankles ≤0.007. Shoulder/upper arm offsets reach 2.61 px; **both thigh origins move 24 px at 40:2**. This measures pivot displacement, not triangle clearance. Hip attachment needs mesh inspection; small wrist offsets don't exclude elbow ring clipping.

Normalized parent-relative shortest rotations in primary script order: 9:13→14 pelvis 179.95° (both prone but midpoint turns vertical), 2:1→2 right upper arm 179.84°, 40:0↔1 left upper arm 178.86° and left foot 178.43°, 34:1→2 right forearm 178.84°. These are stored endpoint discontinuities, not evidence that interpolation chose the long arc. Damage scripts may override the primary order. Also unresolved: 4:0 looks rolled rather than crouched, 11:1 and 41:2 stance too narrow, 22:1 forward reach overshoots, 40:2 legs fold under the body, 32:3 fin crosses the body. No new animation authored.

## Sole support

`godot --headless -s tools/dev/runtime_ground.gd -- --har=nova --moves=11,10,24,41,42,4,9,22,40,31,32,33,34,48`. Positive below floor; both facings agree within 0.001 px. Idle including seam +1.00 (297 samples per side), 22 +3…+4 and 41 +2 all pass with zero residual drift. Idle→42:0 blends from +1.00 to +4.45 over 50 ms. This measures lowest support, not both feet independently.

No stable AF band, **unscored**: 10 −4.58…+1.35, 24 −6.18…+3.15, 42 +0.44…+10.87, 4 −21.95, 31 −6.33…+3.14, 32 −22.43…+4.03, 33 −6.41…+2.91, 48 −1.34…+4.13 px. Recheck crouch and walk first. Damage 9, air 40 and descending 34 are not planted tests; forcing 34 without landing physics runs past the floor.

## Live FX follow-up — supersedes the forced-launch coverage below

Local `~/.hermes/cache/scratch/nova_fx_live.png`: attacker P1 | P2, each full arena plus 4× absolute difference hiding only the indicated emitter. Godot 4.7.1 Wayland, arena 0, 1280×720. Scratch SceneTree fed mirrored InputController masks to MatchSim, stepped the winner camera at 14 ms and called versus_proto `_update_3d` and redraw. Counts are whole-frame luma deltas >12; unrelated moving particles can contribute. Not a keyboard or original-game timing comparison.

- Jump at fighting tick 0, queue move 40's demo inputs at 2. Both aerial 36 launches flashed on first visible tick (sim 110), tips (159.44/160.56, 70.93). The muzzle is subtle but visible and the trail follows the missile. Before: an extra glow at the unadjusted 8×8 fallback one tick before any missile sprite. Enabled existing `sprite_timed` on `missile_trail` (also used by 35); now 17 rather than 18 trail updates each, starting on the same 32×20 rect as the missile. No new hand identity or pose checks; standing 35 not re-rendered here.
- 1% HP Nova, input KO and finishers from either side. Pyros 39 spawned victim 57 but logged FX_UNMAPPED; now `explosion`, visible on both sides. Shadow 61 spawned six victim 56s (edge partly clipped), 64 spawned one 55. At sample 4 the winner camera ends at x≈239 / starts at x≈81 while 55 spans 257–302 / 17–62. Only bottom-edge noise (8/23 pixels); same state at zoom 1 clearly shows the floor blast (12,570/13,984). Not a missing emitter. Camera unchanged.

### Launch synchronization — supersedes the timing control below

`825fabe` added a proximity heuristic, not a second AF event. It waited for the hand tip to come within 16 px of the moving simulation pivot or timed out after six ticks. The standing tip was already at x=178.96/140.04 and the rendered missile already anchored there, but the sim pivot was x=158/161. The existing `nova_muzzle` preset explicitly describes departure, so that wait delayed the wrong thing. `HarFx.launch_offset` now records the first visible launch once for both rect passes; the 12-tick visual offset decay and simulation are unchanged.

Local `~/.hermes/cache/scratch/nova_muzzle_timing.png`: standing before/after at 106, standing at 112, aerial at 110, both facings. Full arena plus detail and separate emitter-off deltas. One launch each: 35 spawn 105, missile/trail/flash 106 (was flash 112); 36 spawn 109, all visible 110 as before. No FX on either null spawn tick. This checks our presentation contract, not original-game timing parity.

### Standing 22 → 35 timing control (before synchronization)

Same arena harness and facings, no jump, move 22 input sequence from fighting tick 2. Local `~/.hermes/cache/scratch/nova_35_live.png`: full composite, detail and emitter-off difference. Object 35 spawned on sim tick 105 at (158/161,133), sprite −1, no trail or muzzle flash. Missile and trail first appeared together at 106; trail rect equalled the launch-adjusted sprite rect on all 10 P1 / 9 P2 visible updates before impact. The muzzle flash is **not simultaneous**: it fired at tick 112 at (178.96/140.04,135.20), seven ticks after spawn, six after first display. With `sprite_timed` removed in memory, the same inputs restored a detached trail at 105 but gave identical flash ticks and positions. The delay is the existing launch timeout, not a regression from gating the trail. No change to that policy or claim of original-game timing parity.

## Missile origin and tracking

- Both sides, forced MatchSim with `HarFx.launch_point` on the current rig (unblended, logical px relative to fighter, ± right/left): 22:1 → 35 tip (±54.96, −54.80), sim (±34, −57); airborne 40:2 → 36 tip (±49.44, −48.07), sim (±37, −53) relative to moving pilot. At age 6 the latter tip was (±36.99, −51.13). Both objects survived to age 12. The rig's reach difference matters; don't move collision coordinates to compensate.
- `versus_proto` uses the forwardmost hand +3 px, not a locked near-hand identity. `_sprite_rect` supplies both sprite and trail with the same live offset, tapering to zero at 12 ticks. `--fx-test=nova,22 --fx-log` with/without `--fx-p2` logged flash at +6, mirrored x 164.96/155.04, y 135.20. Standing `--fx-test=nova,40` produced no launch; the airborne probe above verifies spawn and bone positions, not rendered aerial flash/trail or absence of hand switching. Scene probes also logged missing local menu.ogg.

Suite: `godot --headless -s tests/unit/test_runner.gd` exited 0, 325 tests, 0 failures, no SCRIPT ERROR; shutdown resource/RID diagnostics remain.
