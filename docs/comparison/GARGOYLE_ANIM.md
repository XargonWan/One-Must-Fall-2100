# Gargoyle (8) — existing rig playback QA

Tested develop 8ced195 plus dd2ef8b, Godot 4.7.1. No geometry, pose, paint, AF or effect data changed. Local static review: `~/.hermes/cache/scratch/gargoyle_anim_review.png`. AF channel map / raw right / overlap / half blend to next library index / left. Yellow = both, red = AF only, green = rig only. Same pivot and scale, 200×150 logical crop (the stock strip crops extended wings). Channel colours are identifiers, not a pilot paint comparison. The strip does not apply gameplay registration, motion or FX; index order is not always playback order.

## Coverage and fallback

- `pose_strip.gd` rendered all 277 stored keys in 43 tracks, including both facings and intermediate poses. Excluding object tracks 7, 8, 12–14, 55–57 leaves 175 body keys. Inspected selected comparisons, not every transition by eye. Reference was local FIGHTR8 AF data, not a live 2097 timing capture.
- Scratch subclass of `runtime_ground.gd`: start each AF track in a fresh mirrored MatchSim, advance both HARs via dynamic_tick up to script duration or transition, call `_show` on each visible sample. 26,092 successful view updates, zero rejected, 4,108 null-sprite samples (31/33, 5/6, 55/57). Includes long holds and synthetic object-as-HAR checks, not 26,092 distinct frames. Block tracks 5/6 request B but have only A in the local frame tables; the strict contact probe stops as incomplete. Null sprites are not proof of correct block visibility.
- Wayland `versus_proto` CPU 8 vs 8, fixed 60 fps, 1,400 frames with `--log-3d-fallbacks --fx-log`: zero 2D fighter fallbacks, 163 flipped/squashed 3D draws, KO wreck logged. Forced runs also logged zero fallbacks; missing original menu.ogg and shutdown resource warnings were outside this pass.

## Support and continuity

`godot --headless -s tools/dev/runtime_ground.gd -- --har=gargoyle --moves=11,10,3,4,41,42` (add `--dump` for per-foot samples). Positive is below pivot, not necessarily penetration. Both facings:

| Track | Lowest sole, logical px | Interpretation |
|---|---:|---|
| 11 idle | 4.00–14.37 before; 4.00–4.00 after | 329 samples per side including seam; AF +4, residual drift 10.37 → 0.00 |
| 42 | 4–5 | within AF +4…+5 |
| 10 | 2.33–10.77 | unscored |
| 3 | −41.44…6.34 | unscored; severe posture changes |
| 4 | −17.40 | unscored; legs tucked into silhouette |
| 41 | −2.97…14.41 | unscored; changing support |

Idle B→A at 526 ms (22 ms into blend) exceeded the attack fit-error fade cutoff of 8 px. Shared `HarView3D._register_feet` now retains full correction only for grounded idle with a finite band. Attack fade, airborne bypass and release on exit are unchanged. Regression failed before, passed after; 318 tests, zero failures or script errors. This stabilizes support, **not** both feet or upper-body motion: the root still compensates for a large leg swing. No stable AF band means no pass/fail for the other rows.

## Victim FX follow-up (05a3c2d)

With Gargoyle at 1% starting HP, mirrored KO and finisher inputs produced six victim-owned 56s during Shadow 61, then one 55 during 64; Pyros 35 with two follow-ups produced one 57 during 39. All four matches finished. Only 57 lacked a mapping: the shared `_check_footer_blasts` regression failed preset and coverage checks on both sides before the fix. After binding the existing explosion preset: 377 tests, zero failures or script errors.

`~/.hermes/cache/scratch/gargoyle_fx_live.png`: Godot 4.7.1 Versus `_update_3d` viewport, target emitter hidden / normal / absolute difference, fourth live sample. Both facings show small sparks high on 56, a low flash on 55 (partly cropped at the viewport edge), and a glow behind the wing on 57. Adjacent draws without a sim step can still differ in incidental particles. Diagnostic background, not a full arena or an original-game timing comparison; probe reported resource leaks on exit.

## Wings, pose differences and FX

- Mirroring keeps the same near wing. The wing reads as a broad fan in 22:2 and 24:2 where AF is nearly edge-on. The hook and kicking foot overlap in 41:2; 48:1 shows substantially less bilateral spread. No design changes requested. In 32, consecutive global rotations reach ~171° on wings (0→1) and ~172° on pelvis (3→4); half blends turn edge-on. These are stored pose discontinuity risks, not evidence of a left-facing renderer error.
- Screened all 175 body keys via `HarStage3D.rest_points` and the posed skeleton. Non-root wing vertices more than 1 px inside convex hulls of rigid body groups: head 0 keys, chest 3 (31:4, 35:4, 31:5; deepest 7.96 px), left forearm 12 (9:6 deepest at 3.13 px), right forearm 1 (43:1, 1.62 px). Candidates for manual review: hulls bridge gaps, vertex checks miss edge crossings and exclude blends. Not a triangle-level clearance guarantee.
- `--fx-test=gargoyle,<id>` with `--fx-log`: 22 produced air_rush, 33 spawned two explosions (55). No unmapped effect observed in the CPU sample. Forced standing runs were inconclusive for 24/35; see the input-driven check below.

## Follow-up: live inputs and intersections

Local `~/.hermes/cache/scratch/gargoyle_playback_closeup.png` shows isolated actors, recentered after stepping MatchSim and HarView3D. Tick zero is the first action after fight start (after block entry for guards). The scratch probe used both player slots, `MoveList.demo_actions` and mirrored directions; it advanced the blend clock by simulation time. FX used a diagnostic rectangle, so the sheet establishes pose, not particle placement.

- **5/6 are intentionally blank on B.** Upstream `har_block` (`src/game/objects/har.c:1186–1191`) explicitly replaces the blank-containing script with `A1`. `Har.block` does the same. Eight ticks of block stun held sprite 0 in all four cases, then returned to idle at tick 8 without a null. Do not synthesize a B pose or change the reader.
- **Air rush works on both sides.** Jump for four ticks, neutral for six, then forward-neutral-forward + punch in Hyper (`fight_mode=true`) for 24, or down + kick in normal mode for 35. In normal unenhanced play 24 selects extra string 0 (`A1`), disabling its input; the same command gave 44. Hyper 24 entered at y=132, then transitioned to 27; normal 35 entered at y=109 and transitioned to 36 (floor 190). `HarFx.update` produced a live body emitter with both wing trail histories per player: 5/7 sampled updates for 24 (P1/P2), 4/4 for 35. The extra 35:4 pose flagged by the hull scan is not in the active A/B script.
- **31 has real self-intersection.** With training scrap enabled, sampled the posed skin using bind transforms and current bone matrices. Blender BVH overlap of 648 chest triangles against 1,888 non-root wing triangles found 194 intersecting triangle pairs at 31:4 (t35) and 32 at 31:5 (t41) on each side. Counts are pairs, not penetration depth. No such pairs at 35 t16 or the six sampled 32 ticks per side.
- **32 turns during playback.** Training destruction entered at t18. Relative to t21 the left mid-wing rotated 96.47° by t23 and 170.60° by t24. Relative to t34 the pelvis rotated 96.34° by t36 and 172.03° by t37. Same on both sides. Intermediate poses are visible, not a dropped key or mirror reversal. Large turns and the scrap overlap are pose-level issues; no generic bug confirmed in this follow-up. Rig and poses unchanged. Suite: 318 tests, zero failures or script errors.
