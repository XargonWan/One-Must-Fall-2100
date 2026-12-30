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

## Wings, pose differences and FX

- Mirroring keeps the same near wing. The wing reads as a broad fan in 22:2 and 24:2 where AF is nearly edge-on. The hook and kicking foot overlap in 41:2; 48:1 shows substantially less bilateral spread. No design changes requested. In 32, consecutive global rotations reach ~171° on wings (0→1) and ~172° on pelvis (3→4); half blends turn edge-on. These are stored pose discontinuity risks, not evidence of a left-facing renderer error.
- Screened all 175 body keys via `HarStage3D.rest_points` and the posed skeleton. Non-root wing vertices more than 1 px inside convex hulls of rigid body groups: head 0 keys, chest 3 (31:4, 35:4, 31:5; deepest 7.96 px), left forearm 12 (9:6 deepest at 3.13 px), right forearm 1 (43:1, 1.62 px). Candidates for manual review: hulls bridge gaps, vertex checks miss edge crossings and exclude blends. Not a triangle-level clearance guarantee.
- `--fx-test=gargoyle,<id>` with `--fx-log`: 22 produced air_rush, 33 spawned two explosions (55). Air rush uses a wing trail plus particles and ghosts, not bone particle emitters. 24/35 map to air_rush but forced standing runs did not log its spawn; airborne entry and mirrored visual attachment still need confirmation. No unmapped effect observed in the CPU sample. No new animations or reference assets included.
