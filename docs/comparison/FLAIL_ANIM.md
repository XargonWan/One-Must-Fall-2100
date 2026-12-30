# Flail — existing rig playback QA

Tested on develop at `20f40b3`, pose revision `b157627`, Godot 4.7.1, locally supplied FIGHTR7. **No generic playback defect reproduced; visual continuity fails.** No new poses, geometry, effects or imported art. Local review only: `~/.hermes/cache/scratch/flail_anim_review.png`. Columns: AF channel reference, Godot, occupancy difference (red reference, green rig, yellow shared), 50% blend toward next stored index, mirrored rig. Shared pixel scale and pivot; 40:2 uses a lower common crop. Raw poses, not a reconstruction of world motion. The blend column is diagnostic, not necessarily script order.

## Coverage and fallback

- 49 AF entries: 41 body tracks (1–6, 9–11, 15–44, 48–49) and eight object tracks below. Rendered all 268 stored keys with `pose_strip.gd` in both directions plus midpoint blends. 196 distinct keys referenced by primary body scripts; 72 additional stored keys are not primary-script coverage (e.g. alternate/victim frames). The standard crop cuts long reaches; the review uses wider captures. No claim of natural input coverage or original-game timing parity.
- Forced `set_ani` / `dynamic_tick` through `runtime_ground.gd`'s `_show` on each side: 13,144 visible updates, no rejected 3D draws, 2,008 null ticks (5/6:B and 40:Z1000). The long hold of 49 accounts for 10,600 updates. The initial 32 probe walked instead of playing scrap (`bm10`); separately started in training scrap state 60 px from the victim on each side: 32:A–E rendered and advanced to 33. Forced entries do not prove every branch or follow-up.
- CPU Flail mirror match (sim seed 18, AI seeds 10/16, difficulty 4) finished in 1,630 steps; 3,260 visible fighter updates, zero `_show` failures. This tests rig availability, not image fidelity or object replacement.

## Contact and continuity

`godot --headless -s tools/dev/runtime_ground.gd -- --har=flail --moves=11,10,9,4,26,27,31,39` samples posed wheel support (foot bones), not hands or the whole silhouette. Positive is below logical floor. Both facings agree to 0.001 px. No stable contact band returned, so no automatic pass/fail or zero-floor correction.

| Move | Support min…max px | Travel px |
|---|---:|---:|
| 11 incl. loop seam | +4.83…+7.26 | 2.43 |
| 10 | +6.00…+8.00 | 1.99 |
| 4 | +7.84…+7.84 | 0 |
| 26 / 27 | +8.94…+9.91 | 0.97 |
| 31 | +6.58…+11.18 | 4.60 |
| 39 | +6.78…+10.42 | 3.64 |
| 9 (not a plant test) | −0.57…+23.37 | 23.94 |

AF box bottoms vary too: 11 spans +5…+7, 10 spans +7…+8. These are not individual tyre measurements. The drift is real; constant sinking by the full offset is not established.

Normalized absolute quaternion dots in script order show the chest turning ~140° at 11:1→2, 118° at 6→7, 130° at 7→8 and 160° at 9→0. The halfway view visibly broadens into a frontal slab between narrow views. Also inspect 3:1→2 right chain (~180°), 22:1→2 right wheel (179°), 20:5→6 left hand (180°) and 9:7→8 chest (180°). Rotation flags alone do not prove a visible inversion. 4:0 retains upright pillars; 26:4, 27:3, 31:3, 39:4 and 41:2 miss extended chain reach. 40:2 has a raised wheel instead of the reference's low wheel. Mirroring preserves these mismatches.

## Objects and attachments

- **7, 12–14, 55–57 are effect-only**, as is 8. `Har` identifies 7 as oil, 8 as blocking scrape, 12/13/14 as scrap metal/bolt/screw. Maximum channel extents respectively 7×7, 14×25, 17×14, 11×10, 9×7. No body poses needed.
- 55 and 57 have identical six-frame channel maps (up to 45×45); 56 has six smaller effect frames (up to 22×23). Forced move 40 produced object 55, covered by the explosion preset. 56 also maps to explosion. No primary `m56` or `m57` spawn found; 57 has no explicit replacement. Neither counted as played or as a confirmed live fallback.
- `HarFx.update` at quality 2 produced both body emitters on every forced tick of 26/27/31/39 (26/26/43/28 ticks respectively). The `metal_sparks` trail resolves `x_flail_chain_l/r` and `hand_l/r`; particles use hands. Each chain helper carries zero rigid vertices, each hand 112 and each thigh 256 on both skeletons. Visible pillar links are chest-bound and wheel links thigh-bound. Resolving helper names is not proof of trail alignment; the missing long chain silhouette cannot be repaired by renaming emitters. Repair-only struts are not combat chains. Particle appearance and exact world-space tip alignment remain unverified.

Across all 268 Godot pose dumps, sampled the rigid mesh surfaces at 0.5 px spacing with `har_connectivity.py` helpers and measured nearest distances for pelvis → thigh → shin → foot on each side. Only two pairs exceeded 0.5 px: pelvis → left thigh at 2:1 (2.70 px) and 9:15 (3.41 px). Both are primary script keys. The right upper attachment stayed within 0.21 px; lower joints within 0.25 px on both sides. These are endpoint samples, not blend-time clearance or proof that links never intersect other parts. The separate whole-model connectivity sweep was not used for this verdict.

## Checks

`godot --headless --path . -s tests/unit/test_runner.gd`: 318 tests, 0 failures, no `SCRIPT ERROR`. Negative-input diagnostics and dummy-renderer resource warnings at shutdown remain. No runtime change or new regression test warranted by these results.
