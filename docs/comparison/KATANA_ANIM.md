# Katana — existing rig playback QA

Tested the pose library last changed in `cc26fc8` with Godot 4.7.1 and local FIGHTR5 data. **Not a visual sign-off.** No pose, model or effect edits. Local review: `~/.hermes/cache/scratch/katana_anim_review.png` (AF channels, right, left, mask difference: red reference only, green model only, yellow shared). Same pivot and pixel scale; diagnostic lighting, not a palette comparison. This is a static AF comparison, not a recording of the original game.

## Coverage and fallback

- `tools/dev/pose_strip.gd -- --har=katana --moves=...` on Wayland: 1–19, 21–37, 40–44, 48–51, 55–57. All 48 AF entries represented, including non-fighter objects. All 346 stored poses and their half blends rendered nonempty. The strip blends adjacent sprite numbers, **not** necessarily consecutive playback frames. 113 right-facing tiles touched the default crop; the review uses wider captures, not evidence of viewport clipping. Maximum reflected mask disagreement was 1.46% of union (threshold 6/255, standard crops).
- Compared 298 distinct scripted keys with local channel masks. The parsed scripts contain 399 sprite-bearing entries and five blank entries. A separate `runtime_ground`-based probe called `set_ani`, `_show` and `dynamic_tick` for each ID on both sides until animation change or nominal duration. 17,060 successful displays; all failed display calls were blank sprite −1 in 5/6/51/55/57. No observed visible body fallback. This does not cover every branch or object draw.
- `MatchSim.step` with forced moves from both sides at 20 px separation: 22/23 returned to idle, zero missed visible updates across both fighters (116/78 checks per attacking side respectively); 51 had zero misses in 196 checks per side over 150 ticks, including a hidden interval. Direct 24 returned to idle after one frame; direct 40 switched immediately to 10 even at 5 px separation. **Full live 24/40 not verified**; their stored frames are included below. A forced animation is not a successful throw input.

## Blades, clipping and continuity

- Both `x_katana_blade_*` bones descend from the corresponding forearm. Across 1,384 side × facing × pose checks, no blade/hilt bounding box was separated from both wrist and forearm boxes. This does not prove surface contact. Peak local blade pivot displacement from rest: 7.60 px (9:6 L). In one facing, 63 blade/target pairs had vertices inside head or chest bounds inset 2 px, including 3:0 R against both. These are intersection candidates, not triangle collision counts.
- At 3:0 the extended arm disappears into the projected body; 22:3 lacks both long blade silhouettes, and 48:5 lacks the crossed blades. Walk 10:2 has a much shorter forward blade. Mirroring preserves these differences. They are present before blending.
- Scanned 339 changing adjacent AF keys using shortest global quaternion angles. Right blade and forearm turn 179.16° at 40:7→8 and 179.06° at 9:12→13. Left blade turns 178.83° at 23/24:5→6. The 9 pair stays prone but the blade falls nearly horizontal; 24:6 loses the long leftward sweep. These are stored orientation changes, not proof of a shared interpolation defect.
- `blade_rise` (22/23/24): both blade trail histories populated in all 90 stored-frame/facing checks using `HarFx.Emitter._build_trail`. Trail binding does not establish glint timing or visibility. Object 55 is mapped to explosion; its in-fight appearance was not verified.

## Support and tests

`godot --headless -s tools/dev/runtime_ground.gd -- --har=katana --moves=11,10,30,31,32` and `--moves=41,42,43,44,24`. Positive is below floor, in sprite pixels. Idle including seam: both facings PASS, 381 samples each, sole +0.727…+1.000, travel 0.273, AF band +1…+2, residual −0.273…0 (limit 0.5). No idle hover. Separate 11→43 exit probe at 0/10/20/30/40/50 ms: +1.00, +0.18, −1.78, −4.11, −6.06, −6.88 on both sides. No persistent idle lock.

No stable AF band for walk (−2.15…+5.59), 30/31/32 (travel 7.87/1.67/5.92) or 41–44 (1.67/1.01/12.68/20.45). Unscored, not passes. Single-frame 24 is not a contact test. No generic renderer defect isolated; no change to ground registration or playback.

`godot --headless --path . -s tests/unit/test_runner.gd`: 316 tests, 0 failures, no SCRIPT ERROR. Dummy renderer resource leaks logged on shutdown.
