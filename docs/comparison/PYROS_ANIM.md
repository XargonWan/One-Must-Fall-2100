# Pyros playback QA — existing rig

**Result:** mirrored playback and visible-key coverage checked; not a pose-fidelity sign-off. No mesh, animation, AF or effect-preset edits. Local sheet: `~/.hermes/cache/scratch/pyros_anim_review.png` (AF channel mask, Godot right, Godot left, difference: yellow overlap, red AF only, green model only). The comparison uses the same pivot and scale; the rig-only renders omit particles while the AF can include painted fire.

## Coverage and visual findings

- Godot 4.7.1, local FIGHTR3, `AnimScript.parse` on each primary script: 44 entries including objects, 387 visible frame occurrences, 233 distinct visible move/sprite pairs. All resolve with `HarView3D.has_pose`. Four occurrences of sprite 25 in 40/55/57 have no sprite, not a missing body pose. This is not a census of opponent-supplied scripts.
- `tools/dev/pose_strip.gd -- --har=pyros --colors=0,1,2` with every pose key: 257 right, midpoint and mirrored triplets. No empty key tile. After reflecting left back, the largest mask symmetric difference divided by union was 1.24% or less (9:21, background luminance difference threshold 6). The standard 110×120 crop touched 121 right silhouettes. Rechecked the review moves at 240×200 before composing the sheet: e.g. 20:1 and 26:3 have intact extended arms. A strip boundary is not evidence of arena clipping. This does not exclude internal intersections or off-screen clipping near arena walls.
- Compared local channel frames at AF offsets. Idle 11:0 foreshortens the near arm and hides a lower nozzle. 16:1 is upright in profile instead of low with spread arms; 18:2 tips the robe nearly horizontal; 30:2 also stands too tall. These are existing pose differences, not mirror failures. No pose edits.
- Scanned 309 changes between distinct consecutive visible keys in script order, using shortest quaternion angles on pelvis, chest, head, forearms and lower nozzles. Investigate the 177.5° right nozzle change at 9:10→11. Large rotations in scrap/explosion entries (12, 55, 57) do not imply body flips. Strip midpoints use numeric neighbors, not necessarily script order.
- Pyros vs Pyros CPU run, `--fixed-fps 60 --quit-after 1500` with `--versus-autostart --versus-mode=2 --versus-hars=3,3 --versus-view=1 --log-3d-fallbacks --fx-log`: 0 sprite fallbacks, 0 flipped/squashed draws, no unmapped FX logged. Hand flame, thrust, twin jets and victim burn spawned. Missing original menu OGG and shutdown resource warnings in this local run.

## Ground contact

Both foot bones have **zero** rigid vertices. Pyros rides on a pelvis-bound robe (`fit_pyros_ground.py`), not boots. `view.json` now opts into one rigid `support_bone` (pelvis, 3,380 vertices). `HarView3D` and `runtime_ground` share that selection; absent metadata still requires both feet. No arm fallback. The probe clears idle support and release between independent matches: previously `11,16` measured an inherited −3 px error at time zero that was absent with `16` alone.

Run `godot --headless -s tools/dev/runtime_ground.gd -- --har=pyros --moves=11,16,21,27,30,42 --dump` with and without `--unregistered`. The table below is the **unregistered baseline**. Both facings, 2 ms blend samples, 0.5 px threshold. With registration all six passed on both sides: 11/27/42 held zero, 16/21 held +3, 30 retained +1…+2, all residual drift 0.0000 px at printed precision.

| Move | AF band px | Hem range px, both sides | Result |
|---|---|---|---|
| 11 | 0 | −0.078…+0.047 | pass, 0.124 px travel, 300 samples per side |
| 16, 21 | +3 | +2.885…+2.936 | pass |
| 27 | 0 | −0.643…+0.008 | **fail**, hover at 184 ms on both sides |
| 30 | +1…+2 | +0.996…+2.157 | pass |
| 42 | 0 | −0.116…+0.009 | pass |

Move 27: the 2→3 blend started at 168 ms (−0.016 px), reached −0.6433 at 184 ms and settled at −0.008 by 218 ms. Registration reduced peak absolute hem error to 0.0000024 px across 354 samples. A mirrored regression also checks the airborne exemption. 31 entries lack stable AF bands, including walk 10 (0.126 px travel); the other seven below are not planted tests.

## Seven isolated-track failures explained

`MatchSim.step`, seed 5, Pyros mirror match, swapped attacker sides, one round, starting gap 42 px, victim set to 1 HP then KO by punch. At victory `JF`, feed move 35 through `InputController`, then up+punch and down+punch during the two `JN` windows. Step indices below are relative to the first finisher input. No missing visible fighter keys on either side. The original probe advances both fighters as the same move, so a victim's `UA` script, a `BJ` handoff or a blank sprite breaks its continuous-track assumption.

| Entry | Observed role and termination |
|---|---|
| 36 | After 35 at step 8 and auto-walk at 14, starts at 24. Victim changes to 9 at 25. `BJ37` exits at 49. |
| 37 | Starts at 49, `JN38` accepted at 80. |
| 38 | Starts at 80, `JN39` accepted at 102. |
| 39 | Starts at 102, victim footer spawns 57, attacker returns to victory 48 at 129. |
| 40 | `JN40` offered but refused on both sides: Fire/Ice flags, not a versus move. Upstream `arena_can_perform_fire_ice` requires special single-player conditions; this port does not implement that route. Forced destruction-state diagnostic only: sprite A until step 18, blank Z for 3 ticks, A again at 21, Z at 47 for 2,000 ticks, then victory. Finite hold, not a loop. |
| 55 | Object, not a fighter. Only 40 issues `m55` here. Two projectiles per side in the forced diagnostic; each observed as blank then sprite 1 before removal, not a full six-key playback. No claim of natural Fire/Ice access. |
| 57 | Object spawned by the victim footer of 39 in the real KO chain. Observed blank, sprites 1–5, blank and removal. Now uses the existing `explosion` object preset like 55/56. The mirrored KO regression checks victim ownership, facing and sprite replacement. With 1% starting HP, P1/P2 attacks spawned 57 at zero-based steps 253/254 respectively. Isolated same-scale renders (`pyros_blast_review.png`, local) show dimmer scattered sparks, not the AF's bright disc and mirrored crescent. Mapping verified, not visual parity. |

Training had a separate playback defect: Always Allow Scrap admitted chain-only 37/38 from idle while suppressing the actual `JN` window. The bypass now respects opener restrictions and explicit follow-ups. Down+punch in that mode now selects 39 rather than 37 in the mirror test. Versus gates unchanged.

## Move 9: library adjacency versus hit playback

Keys 10→11 (K→L): the right lower arm and nozzle each rotate 177.502° globally; the nozzle changes **0° relative to its parent**. Its origin travels 53.91 logical px in 3D. A forced parent-space halfway blend projects to x=37.47 versus endpoint x=12.71 and 7.68. This is a real sweep in a numeric strip, not independent nozzle detachment. Damage uses attacker footers: no K in Pyros attack footers. Move 20 hit on either side showed D/E/F/L/M/N/O; 27 showed A/B/C. Neither the KO chain nor those hits played K→L. Other attackers' scripts were not audited. No damping or key edits. The lower panel of the static sheet shows numeric blends, the measured hem trace and selected finisher keys, not a capture of continuous gameplay.

## FX regression

For each of 19 `body.pyros` mappings, applied every stored key in each facing through `HarView3D.update` and `HarFx.update_list`. Compared each particle emitter's `emitting` state with the active jet bones after 0.2 s. Across 164 key/facing cases, **58 layer disagreements before, zero after**. Example: 20:0, the 29.8 px layer emitted on bone 17 while the jet selected 15 on both sides. Particle selection compared one offset position with the other bone's origin. `HarFx.Emitter._picked` now compares origins for both jets and particles; `along` still positions the layer. The unit test covers front/rear and both directions. Activation remains move-wide, not a verification of frame-specific fire timing against the original.

`godot --headless -s tests/unit/test_runner.gd`: 316 tests, 0 failures, no `SCRIPT ERROR`. Existing negative-test and shutdown diagnostics remain. Review images and scratch probes are local only.
