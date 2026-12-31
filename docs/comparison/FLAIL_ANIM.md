# Flail — existing rig playback QA

Baseline `20f40b3`, pose revision `b157627`, Godot 4.7.1, locally supplied FIGHTR7. **Follow-up: idle support registration and victim blast coverage fixed; rig continuity still fails.** No new poses, geometry, effects or imported art. Local review only: `~/.hermes/cache/scratch/flail_anim_review.png`. Columns: AF channel reference, Godot, occupancy difference (red reference, green rig, yellow shared), 50% blend toward next stored index, mirrored rig. Shared pixel scale and pivot; 40:2 uses a lower common crop. Raw poses, not a reconstruction of world motion. The blend column is diagnostic, not necessarily script order.

## Coverage and fallback

- 49 AF entries: 41 body tracks (1–6, 9–11, 15–44, 48–49) and eight object tracks below. Rendered all 268 stored keys with `pose_strip.gd` in both directions plus midpoint blends. 196 distinct keys referenced by primary body scripts; 72 additional stored keys are not primary-script coverage (e.g. alternate/victim frames). The standard crop cuts long reaches; the review uses wider captures. No claim of natural input coverage or original-game timing parity.
- Forced `set_ani` / `dynamic_tick` through `runtime_ground.gd`'s `_show` on each side: 13,144 visible updates, no rejected 3D draws, 2,008 null ticks (5/6:B and 40:Z1000). The long hold of 49 accounts for 10,600 updates. The initial 32 probe walked instead of playing scrap (`bm10`); separately started in training scrap state 60 px from the victim on each side: 32:A–E rendered and advanced to 33. Forced entries do not prove every branch or follow-up.
- CPU Flail mirror match (sim seed 18, AI seeds 10/16, difficulty 4) finished in 1,630 steps; 3,260 visible fighter updates, zero `_show` failures. This tests rig availability, not image fidelity or object replacement.

## Contact and continuity (baseline)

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
- 55 and 57 have identical six-frame channel maps (up to 45×45); 56 has six smaller effect frames (up to 22×23). Forced move 40 produced object 55, covered by the explosion preset. No primary Flail `m56` or `m57` spawn found; the victim playback below explains why that search missed them.
- `HarFx.update` at quality 2 produced both body emitters on every forced tick of 26/27/31/39 (26/26/43/28 ticks respectively). The `metal_sparks` trail resolves `x_flail_chain_l/r` and `hand_l/r`; particles use hands. Each chain helper carries zero rigid vertices, each hand 112 and each thigh 256 on both skeletons. Visible pillar links are chest-bound and wheel links thigh-bound. Resolving helper names is not proof of trail alignment; the missing long chain silhouette cannot be repaired by renaming emitters. Repair-only struts are not combat chains. Particle appearance and exact world-space tip alignment remain unverified.

Across all 268 Godot pose dumps, sampled the rigid mesh surfaces at 0.5 px spacing with `har_connectivity.py` helpers and measured nearest distances for pelvis → thigh → shin → foot on each side. Only two pairs exceeded 0.5 px: pelvis → left thigh at 2:1 (2.70 px) and 9:15 (3.41 px). Both are primary script keys. The right upper attachment stayed within 0.21 px; lower joints within 0.25 px on both sides. These are endpoint samples, not blend-time clearance or proof that links never intersect other parts. The separate whole-model connectivity sweep was not used for this verdict.

## Follow-up: idle support (`1375eee`)

Static graph: `~/.hermes/cache/scratch/flail_wheel_contact.png`. Compared baseline and patched `runtime_ground.gd` playback at 2 ms blend intervals plus held ticks (365 samples per facing including the loop seam). Actual opaque idle edges span +5…+7 px. The renderer already found both wheel bones, but the shared +5 ceiling and 1 px width rejected the entire idle before registration. Allowing +7 and 2 px **only for idle** changed just Flail among all 11 loaded idle bands. Attack limits and airborne guards are unchanged.

The lower tip moved from +4.8315…+7.2574 to +5.0000…+7.0000 on both sides. Residual outside the band is now zero, not zero motion. Using the skinned axle cylinder and drum barrel vertex centroids (not the offset bone pivots), peak-to-peak travel in logical px was:

| Track | Lowest tip | Axle centre | Left / right drum centres | Tip depth below supporting drum centre |
|---|---:|---:|---:|---:|
| Idle before | 2.43 | 4.99 | 35.94 / 2.30 | 1.58 |
| Idle after | 2.00 | 4.99 | 35.94 / 2.19 | 1.58 |
| Walk both | 1.99 | 0.08 | 5.41 / 1.61 | 1.20 |

Tip depth varies as the spiked wheel rotates and tilts. It is not a measure of axle translation. Walking has nearly constant axle height; idle does not. The extreme left drum excursion relative to the axle cannot be corrected by moving the entire model. No wheel lock, axle retargeting or pose edits.

## Follow-up: chain gaps during playback

Sampled the same pelvis and left thigh surfaces on the actual parent-space blended transforms from forced tracks 2 and 9, not the midpoint strip. At 2:1, samples over 0.5 px occurred at 172–224 ms (peak 2.83 px), continuing into 2:2 at 252–260 ms. At 9:15 the peak was 2.67 px at sampled times within 426–446 ms, rising to 2.75 px during 9:16. Other transient gaps occurred at 9:6–7 and 9:9–11. A new target can interrupt a blend before its endpoint, so these values differ from the stored keys. Whole-model registration and mirroring preserve inter-part distances. No generic attachment fix established.

## Follow-up: victim blasts (`ba746c9`)

`Har.take_damage` plays the attacker's footer on the victim's damage track. The victim spawns and owns its blast, so the renderer uses **Flail's** object map. Forced incoming move probes with Flail as player index 1, ticking the victim directly (not natural-input timing):

| Attacker / move | Object | Probe tick | `HarFx.covers` before → after, quality 2 |
|---|---:|---:|---|
| Flail 38 | 55 | 1, 2, 3 | yes → yes |
| Jaguar 20 | 56 | 17 | yes → yes |
| Katana 34 | 57 | 3 | no → yes |
| Chronos 35 | 57 | 31 | no → yes |
| Nova 51 | 57 | 44 | no → yes |

57 now uses the existing explosion preset for Flail only. This verifies object replacement, not particle appearance. Other victims were not changed.

## Live victim blasts: Arena 0 composite

Scratch `flail_fx_live.png` (attacker P1 | P2): 1280×720 Versus render with HUD, 3D arena and mirrored controller inputs, not forced damage. Seed 5, Flail at 1% starting HP. Shadow walked 35 ticks then kicked, entered 61 at JF and 64 at JF2; Pyros punched from x=139/181, entered 35 at JF and chained up/down punches at JN. All four matches finished. The probe stepped the camera manually (14 ms, speed 2), not a realtime replay.

- **56 and 57 visible both ways.** Six victim-owned 56s during Shadow 61 (42 emitter updates per side); one 57 during Pyros 39 (8 updates). On update four, hiding just the emitter changed over 2,000 pixels in each blast region on the final composite (luma difference >20/255). Adjacent draws can include other moving particles; counts are not isolated blast areas.
- **55 runs but leaves the winner shot.** Shadow 64, eight emitter updates per side. At update four the 45×45 logical blast occupied x=257–302 versus camera right edge 239.49, or x=17–62 versus left edge 80.95. At the same sim tick, changing only the camera to 1× restored both blasts. Emitter on/off differences above 8% grey in the corresponding lower 350×150 corner: 0/0 pixels zoomed, 7,296/9,057 wide. The blast spans y=168–213, so even at 1× the bottom extends below the 200-high frame. Neither crop establishes a viewport regression. No camera, FX or sim changes.

## Checks

Both new tests failed on the baseline (infinite idle band, empty blast preset). `godot --headless --path . -s tests/unit/test_runner.gd` after both fixes: 320 tests, 0 failures, no `SCRIPT ERROR`. Negative-input diagnostics and dummy-renderer resource warnings at shutdown remain.
