# Pyros playback QA — existing rig

**Result:** mirrored playback and visible-key coverage checked; not a pose-fidelity sign-off. No mesh, animation, AF or effect-preset edits. Local sheet: `~/.hermes/cache/scratch/pyros_anim_review.png` (AF channel mask, Godot right, Godot left, difference: yellow overlap, red AF only, green model only). The comparison uses the same pivot and scale; the rig-only renders omit particles while the AF can include painted fire.

## Coverage and visual findings

- Godot 4.7.1, local FIGHTR3, `AnimScript.parse` on each primary script: 44 entries including objects, 387 visible frame occurrences, 233 distinct visible move/sprite pairs. All resolve with `HarView3D.has_pose`. Four occurrences of sprite 25 in 40/55/57 have no sprite, not a missing body pose. This is not a census of opponent-supplied scripts.
- `tools/dev/pose_strip.gd -- --har=pyros --colors=0,1,2` with every pose key: 257 right, midpoint and mirrored triplets. No empty key tile. After reflecting left back, the largest mask symmetric difference divided by union was 1.24% or less (9:21, background luminance difference threshold 6). The standard 110×120 crop touched 121 right silhouettes. Rechecked the review moves at 240×200 before composing the sheet: e.g. 20:1 and 26:3 have intact extended arms. A strip boundary is not evidence of arena clipping. This does not exclude internal intersections or off-screen clipping near arena walls.
- Compared local channel frames at AF offsets. Idle 11:0 foreshortens the near arm and hides a lower nozzle. 16:1 is upright in profile instead of low with spread arms; 18:2 tips the robe nearly horizontal; 30:2 also stands too tall. These are existing pose differences, not mirror failures. No pose edits.
- Scanned 309 changes between distinct consecutive visible keys in script order, using shortest quaternion angles on pelvis, chest, head, forearms and lower nozzles. Investigate the 177.5° right nozzle change at 9:10→11. Large rotations in scrap/explosion entries (12, 55, 57) do not imply body flips. Strip midpoints use numeric neighbors, not necessarily script order.
- Pyros vs Pyros CPU run, `--fixed-fps 60 --quit-after 1500` with `--versus-autostart --versus-mode=2 --versus-hars=3,3 --versus-view=1 --log-3d-fallbacks --fx-log`: 0 sprite fallbacks, 0 flipped/squashed draws, no unmapped FX logged. Hand flame, thrust, twin jets and victim burn spawned. Missing original menu OGG and shutdown resource warnings in this local run.

## Ground contact

Stock `godot --headless -s tools/dev/runtime_ground.gd -- --har=pyros --moves=11` exits incomplete: both foot bones have **zero** rigid vertices. Pyros rides on a pelvis-bound robe (`fit_pyros_ground.py`), not boots. Do not claim a sole pass or use the lowest arm as support. A scratch subclass (`~/.hermes/cache/scratch/pyrosqa/robe.gd`) overrides only `_bottoms`: transform all 3,380 pelvis vertices with the current posed bone and model transform, use `200 - FLOOR - min_y / PX` for both support slots. Same AF clock, 2 ms blend sampling, loop seam, both facings, 0.5 px limit. This measures the hem, not a change to runtime registration.

| Move | AF band px | Hem range px, both sides | Result |
|---|---|---|---|
| 11 | 0 | −0.078…+0.047 | pass, 0.124 px travel, 300 samples per side |
| 16, 21 | +3 | +2.885…+2.936 | pass |
| 27 | 0 | −0.643…+0.008 | **fail**, hover at 184 ms on both sides |
| 30 | +1…+2 | +0.996…+2.157 | pass |
| 42 | 0 | −0.116…+0.009 | pass |

Ran each entry separately. 31 had no stable AF band, including walk 10 (0.126 px travel). 36–40, 55 and 57 did not complete as isolated continuous HAR tracks. Neither group is scored as planted. Move 27 is a measured rig-specific residual, not evidence that the generic two-foot correction should clamp a robe.

## FX regression

For each of 19 `body.pyros` mappings, applied every stored key in each facing through `HarView3D.update` and `HarFx.update_list`. Compared each particle emitter's `emitting` state with the active jet bones after 0.2 s. Across 164 key/facing cases, **58 layer disagreements before, zero after**. Example: 20:0, the 29.8 px layer emitted on bone 17 while the jet selected 15 on both sides. Particle selection compared one offset position with the other bone's origin. `HarFx.Emitter._picked` now compares origins for both jets and particles; `along` still positions the layer. The unit test covers front/rear and both directions. Activation remains move-wide, not a verification of frame-specific fire timing against the original.

`godot --headless -s tests/unit/test_runner.gd`: 312 tests, 0 failures, no `SCRIPT ERROR`. Existing negative-test and shutdown diagnostics remain. Review images and scratch probes are local only.
