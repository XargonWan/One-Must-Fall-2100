# Katana — existing rig playback QA

Tested the pose library last changed in `cc26fc8` with Godot 4.7.1 and local FIGHTR5 data. **Not a visual sign-off.** No pose, model or effect edits. Local review: `~/.hermes/cache/scratch/katana_anim_review.png` (AF channels, right, left, mask difference: red reference only, green model only, yellow shared). Same pivot and pixel scale; diagnostic lighting, not a palette comparison. This is a static AF comparison, not a recording of the original game.

## Coverage and fallback

- `tools/dev/pose_strip.gd -- --har=katana --moves=...` on Wayland: 1–19, 21–37, 40–44, 48–51, 55–57. All 48 AF entries represented, including non-fighter objects. All 346 stored poses and their half blends rendered nonempty. The strip blends adjacent sprite numbers, **not** necessarily consecutive playback frames. 113 right-facing tiles touched the default crop; the review uses wider captures, not evidence of viewport clipping. Maximum reflected mask disagreement was 1.46% of union (threshold 6/255, standard crops).
- Compared 298 distinct scripted keys with local channel masks. The parsed scripts contain 399 sprite-bearing entries and five blank entries. A separate `runtime_ground`-based probe called `set_ani`, `_show` and `dynamic_tick` for each ID on both sides until animation change or nominal duration. 17,060 successful displays; all failed display calls were blank sprite −1 in 5/6/51/55/57. No observed visible body fallback. This does not cover every branch or object draw.
- `MatchSim.step` with forced moves from both sides at 20 px separation: 22/23 returned to idle, zero missed visible updates across both fighters (116/78 checks per attacking side respectively); 51 had zero misses in 196 checks per side over 150 ticks, including a hidden interval. Direct 24 returned to idle after one frame; direct 40 switched immediately to 10 even at 5 px separation. These forced starts used the wrong contexts. See the input-driven checks below; 40 is scrap, not a throw.

## Live input checks and blade close-ups

Ran `InputController.poll` → `MatchSim.step` → `runtime_ground._show` with Katana on both sides, swapping attacker and mirroring directions. No forced animation IDs or position edits. Two ticks per input, last direction retained with punch, then neutral. Each run lasted 220 ticks with **0/440 visible fighter updates falling back**.

- **24:** Hyper mode, jump straight up, eight neutral ticks, down-forward, forward, punch. Both sides played 24:0–11 and returned to idle 11. Normal mode selects the AF `A1` override and disables that move; the same airborne input produced 44. This explains the earlier one-frame probe.
- **40:** Normal mode with training's `scrap_anytime` enabled, 63214P facing right. Both sides walked into position (10), played 40:0–8 and reached victory 48:0–8. The earlier switch to walk was the `bm10` approach, not a dropped animation. This checks training, not the post-KO input window.

Local `~/.hermes/cache/scratch/katana_anim_closeup.png`: each panel shows start, 50% parent-space blend and end, at fight yaw and +90°. Crops follow the three-frame union per view. These are isolated blends, not a claim that every short AF hold reaches its endpoint in combat.

For 3:0→1, 9:6→7, 9:12→13, 22:3→4, 23/24:5→6, 40:7→8 and 48:5→6, tested the imported rigid triangles after Godot `set_globals` at 0/25/50/75/100% with FCL mesh collision and distance queries. Bone suffixes identify sides. Reflection preserves distances. Results supersede the bounds-only screen below:

- **No detached blade assembly** in the sample. Both blade/hilt assemblies touched their own hand or forearm geometry throughout. At 48:6 L the hilt alone cleared the carrier by 0.229 px, but the blade itself still intersected it.
- **Real intersections:** 3:0→1 R cuts through torso core, chest, helmet and visor throughout, also the left thigh from halfway. 9:12→13 L crosses the waist at 75% and hip/belt at 13. 9:6→7 L hits its upper arm throughout. These already occur at stored keys, not just between them.
- **Projection:** no non-carrier blade contacts detected on the sampled 22, 23, 24, 40 or 48 pairs. The orthogonal view reveals extended blades hidden or foreshortened at 22:3, 40:8 and 48:5. The missing crossed silhouette at 48:5 is still a pose mismatch.
- **Rotation:** measuring the directed longest blade chord in 3D gives 178.9° at 9:12→13 R, 90.2° at 23/24:5→6 L and 128.7° at 40:7→8 R. These are real changes, not quaternion sign flips. The global rotation angle includes twist and overstates blade-axis motion in the latter cases. No generic playback defect reproduced; pose changes remain out of scope.

Follow-up suite: 317 tests, 0 failures, no `SCRIPT ERROR`.

## Blades, clipping and continuity

- Both `x_katana_blade_*` bones descend from the corresponding forearm. Across 1,384 side × facing × pose checks, no blade/hilt bounding box was separated from both wrist and forearm boxes. This does not prove surface contact. Peak local blade pivot displacement from rest: 7.60 px (9:6 L). In one facing, 63 blade/target pairs had vertices inside head or chest bounds inset 2 px, including 3:0 R against both. These are intersection candidates, not triangle collision counts.
- At 3:0 the extended arm disappears into the projected body; 22:3 lacks both long blade silhouettes, and 48:5 lacks the crossed blades. Walk 10:2 has a much shorter forward blade. Mirroring preserves these differences. They are present before blending.
- Scanned 339 changing adjacent AF keys using shortest global quaternion angles. Right blade and forearm turn 179.16° at 40:7→8 and 179.06° at 9:12→13. Left blade turns 178.83° at 23/24:5→6. The 9 pair stays prone but the blade falls nearly horizontal; 24:6 loses the long leftward sweep. These are stored orientation changes, not proof of a shared interpolation defect.
- `blade_rise` (22/23/24): both blade trail histories populated in all 90 stored-frame/facing checks using `HarFx.Emitter._build_trail`. Trail binding does not establish glint timing or visibility. Object 55 is mapped to explosion; its in-fight appearance was not verified.

## Live FX follow-up (1301fe0)

- `_check_footer_blasts` with local AFs, 1% victim HP, both slots, mirrored controller inputs through KO and finisher windows: Pyros (42 px initial spacing) reached 39 and spawned Katana-owned 57 once; Shadow 61→64 produced six 56s then 55 per run. Matches finished with the expected winner. Only 57 lacked `explosion` coverage; the new test failed on both sides before mapping it. 376 tests passed after, no script errors. This verifies ownership and preset selection, not rendered blast appearance.
- `~/.hermes/cache/scratch/katana_fx_live.png`: controller-driven Katana mirror matches, `MatchSim.step` → `HarView3D` + `HarFx.update`, Wayland GL. Moves 22/23/airborne Hyper 24 ran 53/38/29 ticks respectively in each slot before returning to 11. Five sampled ticks per run (7/12/17/22/27); sheet shows largest changed area per run. Same sim tick with trail mesh visible, hidden, then amplified difference. Ribbons visible in all six runs; no generic trail fix indicated. Adjacent render frames also capture particle motion. Isolated fight viewport with approximate body FX bounds, not a full arena capture or original-game timing comparison.

## Support and tests

`godot --headless -s tools/dev/runtime_ground.gd -- --har=katana --moves=11,10,30,31,32` and `--moves=41,42,43,44,24`. Positive is below floor, in sprite pixels. Idle including seam: both facings PASS, 381 samples each, sole +0.727…+1.000, travel 0.273, AF band +1…+2, residual −0.273…0 (limit 0.5). No idle hover. Separate 11→43 exit probe at 0/10/20/30/40/50 ms: +1.00, +0.18, −1.78, −4.11, −6.06, −6.88 on both sides. No persistent idle lock.

No stable AF band for walk (−2.15…+5.59), 30/31/32 (travel 7.87/1.67/5.92) or 41–44 (1.67/1.01/12.68/20.45). Unscored, not passes. Single-frame 24 is not a contact test. No generic renderer defect isolated; no change to ground registration or playback.

`godot --headless --path . -s tests/unit/test_runner.gd`: 316 tests, 0 failures, no SCRIPT ERROR. Dummy renderer resource leaks logged on shutdown.
