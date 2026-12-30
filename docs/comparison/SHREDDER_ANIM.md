# Shredder — existing rig playback QA

Godot 4.7.1, local FIGHTR6, pose revision `9f9df01`. No asset or animation changes. Local static review: `~/.hermes/cache/scratch/shredder_anim_review.png` (AF channels | rig right | rig left | occupancy difference; red AF, green rig, yellow shared). Shared pivot and scale, not palette comparison. Raw poses before floor registration, not a match capture. Bottom strip enlarges the five local object frames.

## What leaves the fighter?

Mirrored 214P (AF P412) triggered 21 on both sides. At sprite 2 it spawned **object 38**, mapped to `spin_head_object`. No fighter fallback in 440 visible updates per run. Both hands remain parented to their forearms: 1,628 wrist checks across both skeletons, all body keys and adjacent distinct primary-script midpoint blends; largest local pivot displacement from rest 0.020 px. This measures attachment, not clearance or guaranteed mesh overlap.

**The preset name is not visual proof of a thrown head.** It retains the object sprite (`hide_sprite: false`) and adds particles. Object 38 shows two claw shapes; AF 21:3 retains the helmet but loses the end claws. The pinned OpenOMF `src/controller/ai_controller.c:2196` calls that same input Flying Hands. The current rig retains both head and hands at 21:3; there is no detached head mesh. The requested head interpretation therefore differs from the reference and is not visibly implemented. No reinterpretation or character edits made. Move 22 is separate: mirrored 252K reached 0–8 and `spin_trail` resolved one head history on all 18 side/frame checks.

## Coverage and remaining pose issues

- 42 tracks: 33 body and nine object/effect (7, 8, 12–14, 38, 55–57). `pose_strip.gd` wide crop, both facings and midpoint row: all 195 body keys nonblank, 183 distinct primary-script keys, none missing. Worst mirrored mask difference 1.52% of union (48:5). Numeric strip neighbours are not necessarily playback order.
- Forced `set_ani` / `dynamic_tick` plus `runtime_ground._show`: 11,082 visible body draws across sides, no rejection. Includes the long hold on 49. Null B on 5/6 and Z on 29 excluded. 34 redirected to walk; training scrap 2565P reached 34:0–3,7–9 then 48 on P1, but the mirrored input returned to idle on P2. P2 scrap activation unresolved; stored 34:4–6 not demonstrated as live frames. Training destruction 35 played on both sides. CPU mirror match (seed 18, difficulty 4, AI seeds 10/16) finished in 1,305 steps, 2,610 visible fighter draws, zero fallback. Not all branches or original-game timing verified.
- 212 adjacent distinct scripted transitions checked via normalized absolute quaternion dot. **35:13→14 pelvis 180°**: rig upside down while reference upright. 22:6→7 left forearm 179.65°, 28:3↔4 right hand 179.33°, 33:9→8 right hand 179.17°, 21:2→1 left hand 178.90° are pop risks, not wrist detachments. Short stance/reach on 11:0 and 42:0, misplaced limbs on 9:12–13 and 22:3, detached reference elements absent above the hands on 48:6. No visual parity claim.

## Ground and FX fixes

`godot --headless -s tools/dev/runtime_ground.gd -- --har=shredder --moves=11,21,27,42` (positive below pivot, both sides, 0.5 px tolerance):

| Move | Result |
|---|---|
| 11 | +2 constant through seam, 306 samples/side. Exit to 43 eases from +2 to −0.99 over 50 ms. |
| 21 | Before: −2.766 to +1. At 144 ms the rotated right shin box reached −2.759 but its vertices only −5.171. Empty space suppressed correction. `ca09175` uses boxes for rejection and posed vertices for actual clearance. After: +1 constant, 177 samples/side. |
| 27 | 0…+1 inside band, 172 samples/side. |
| 42 | **Still fails**: −6.286…+2, 8.286 px residual at opener exceeds the intentional large-offset guard. Do not relax it globally for this pose. |

No stable band for walk 10 (−5.96…+4.20), crouch 4 (−6.52…−4.98), or airborne 9/22; unscored. Null frames preclude complete ground traces on 5/6/29.

Victim-side `take_damage` probes: Katana 34, Chronos 35 and Nova 51 spawned Shredder 57 at ticks 3/31/44. `HarFx.covers` false before `85c1286`, true after using the existing explosion preset. Control 55/56 remained covered. Mapping and emitters tested, not particle appearance. Both regression tests failed before their respective fixes. Full headless runner: **322 tests, 0 failures**, no `SCRIPT ERROR`; shutdown resource warnings remain.
