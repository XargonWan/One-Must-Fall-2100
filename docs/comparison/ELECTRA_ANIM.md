# Electra — existing rig playback QA

## Shield and discharge correction (supersedes the corresponding checks below)

Godot component isolation showed that `body_r/l` on the chest formed the two
rails; `pelvis_v_r/l` formed their fixed point. The arms and legs alone did
not draw the V. The shell now sits behind the shield and the lower plates
travel with their respective thighs. No palette or shader change.

27 and 28 have identical AF channel frames for keys 0–10. Both now use the
same upright, planted poses rather than rolling the chest sideways and
lifting a leg behind the head. Checked both facings, next-index half blends
and idle 11 in Godot. Across these 32 keys the largest sampled joint gap
was 0.06 px; the 22 discharge keys ended at the ground pivot. This is a
pose-strip check, not a timing or particle playback test. Remaining: 27:1
and 28:4/7/9/10 still differ in claw reach, leg spread and shoulder shape;
11 retains its existing crouched leg stance. AF arcs are not in the mesh.

## Earlier playback audit

Tested develop `2527d48`, Godot 4.7.1, local FIGHTR4. **Coverage and reflection passed; contact and pose continuity did not.** No animation, model, preset or renderer changes. Local only: `~/.hermes/cache/scratch/electra_anim_review.png`. Each group shows the AF channel image at its pivot, right and left Godot rig, then right mask difference (yellow overlap, red AF only, green rig only). No particle layer in these strips; the AF can include painted arcs. This compares static frames, not original-game timing.

## Coverage and visual checks

- Parsed all 50 primary AF scripts including spawned objects. `HarView3D.has_pose` resolved all 609 visible occurrences (296 distinct move/sprite pairs). Fourteen null sprites: 5/6 index 1 and 29/50/55/57/58 index 25. Not a check of every opponent-supplied script.
- `tools/dev/pose_strip.gd -- --har=electra --colors=0,1,2` over all library keys: 340 right, midpoint and mirrored triplets. No blank right or midpoint. Maximum reflected mask disagreement 0.94% of union (29:1; luminance difference from background >6). Used 240×200 logical crops for the 12 review moves, standard 110×120 elsewhere; 137 right tiles touched a crop edge in that mixed scan. These are inspection limits, not confirmed fight camera clipping. Internal intersections and arena-edge clipping are not ruled out.
- Idle 11:0 crosses the lower legs rather than spreading them. At 16:1 and 17:2 the legs tuck under the torso instead of crossing diagonally. 26:2 loses forward reach; 30:6 raises the far foot; 41:2 shortens the kick. At 48:5 the AF lightning extends beyond the hand; compare the discharge separately.
- Scanned 509 adjacent distinct-key transitions in script order with both keys available (shortest normalized quaternion angle, pelvis/chest/head/forearms/hands). Strip midpoints are numeric neighbors, not script order.
- Move 40 is a rolling follow-up (`!`), not a standing attack. Forced it in a fighting MatchSim on each side with neutral inputs. Both traversed 3→4→5→6 three times, then 3→4 and returned to 11, with zero missing draws and finite sampled chest transforms. This tests playback, not natural entry or the full static script. Local reference frames turn through the cycle. The 180° global chest change at 4→5 is already in the stored keys; the blended midpoint projects a limb downward outside the compact roll. Flag the silhouette excursion for pose review, not a confirmed renderer flip: runtime interpolation is parent-relative, not a direct global chest slerp.

## Sole contact

Run `godot --headless -s tools/dev/runtime_ground.gd -- --har=electra --moves=11,16,17,22,23,24,26,31,41,43 --dump`. Also probed every ID independently so incomplete tracks did not stop the sweep. Both sides agreed on classification. Positive is below floor, in logical pixels. At 0.5 px tolerance:

| Move | AF band | Lowest sole range (rounded) | Finding |
|---|---|---|---|
| 11 | 2–3 | 2–3 | Pass, 978 samples per side including seam, zero residual drift |
| 16 | 4 | −26.47…19.58 | Fail |
| 17 | 4 | −26.47…21.51 | Fail |
| 22 | 5 | 3.82…12.34 | Fail |
| 26 | 3–4 | 1.53…6.38 | Fail |
| 31 | 4–5 | −3.37…19.64 | Fail |
| 23, 24, 41, 43 | respective AF bands | — | Pass |

30 tracks had no stable band, including walk 10; 10 incomplete (5, 6, 27–30, 50, 55, 57, 58). Do not score object tracks, airborne motion or hidden frames as planted. A separate idle→43 first-key exit sampled every 10 ms eased from +2.005 to +3.000 over 50 ms on both sides.

At 16:1, 44 ms, the right hand reaches +3.26 while the lowest sole is −26.47. This is not a 26 px whole-body hover. Conversely at 17:2, 102 ms, the left foot reaches +21.51 in the blend. The existing registration deliberately fades out for large errors and alternate support. Forcing the silhouette to the floor would conceal the pose issue. No generic renderer fault isolated.

## Follow-up — natural playback in both player slots

- MatchSim, seed 5, one round, starting x=139/181, loser at 1% HP. Punch KO → victory 48 → JF scrap 27 (step 149) → JF2 destruction 28 (186) using mirrored controller inputs. Both slots produced attacker storm 29 (6 ticks each of sprites 0 and 1, 35 null ticks) and victim blasts 56 then 55 ×3. The old HarFx fallback put an 8×8 emitter on null frames. `sprite_timed` now stops flashes without a fade through those gaps. Pyros finishing Electra produced victim blast 57 (previously unmapped) and nested storm 58 in both slots. `test_electra_storm_as_attacker_and_victim` checks ownership, presets and live emitter timing with test rectangles, not rendered pixels.
- Both directions: back vs punch and down-back vs down+punch entered 5:0 and 6:0 only (`Har.block` substitutes A1). Separately, connecting 34 naturally reached 40 at step 105 in both slots. The JN30 input at 28 was rejected both ways: constraint 24640 includes both Fire/Ice bits, unavailable in Versus (`Har.is_move_chain_allowed`, upstream har.c:2234). Therefore 30 and its BJ50 transition remain **unplayed**, not passes. Objects and null intervals are not sole-contact samples.
- Local `~/.hermes/cache/scratch/electra_storm_review.png`: static AF channels | rig R | rig L | mask difference, same pivot and scale, no FX. 28:4 leg angles and 28:7/9/10 raised arm and bent knee still differ. No pose edits or original-game frame-timing comparison.

## Rendered storm check — ef1ce8e

Replayed the controller sequences above in both slots using Godot 4.7.1 Compatibility, `versus_proto._update_3d`, 1280×800 HarView3D viewport, particle quality 2. Local `~/.hermes/cache/scratch/electra_storm_live.png`: fight layer then isolated effect per side. Isolation is an extra render without advancing MatchSim; for 29 it leaves **all** storm emitters visible, including any fading ones. At steps 221 and 252 both sides show lightning; at 224 and 258 all four isolated captures have max alpha 0. Orange victim effects in the fight layer are separate. Pyros vs Electra shows victim blast 57 at steps 256/257 (P1/P2 attacking) and nested storm 58 at 261/262. No additional rendering defect confirmed. This is a fixed-step layer check, not an arena composite or original-game timing comparison.

## FX and fallback (earlier pass)

- Exercised `HarFx.update_list` with all 11 body mappings across 164 key/facing cases. Two hand emitters on 1, 22, 23, 28, 30 and four discharge emitters on 48 at key zero on each side. This checks instantiation, not arc timing.
- `versus_proto.tscn --fixed-fps 60 --quit-after 1500 -- --versus-autostart --versus-mode=2 --versus-hars=4,4 --versus-view=1 --log-3d-fallbacks --fx-log`: zero 3D fallbacks, four flipped/squashed draws in 3D. Saw electric ball, electric shock, sparks, discharge and shock victim (both targets); no unmapped FX logged. Storm not witnessed in this match.
- `godot --headless --path . -s tests/unit/test_runner.gd`: 316 tests, zero failures, zero script errors. Local logs also include missing original menu audio and resource leak warnings at shutdown.
