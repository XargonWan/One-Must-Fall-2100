# Score and flying score text (OMF 2097 parity)

Owner: "make sure that, as in OMF 2097, the scores are shown the same way during the fight with the flying text".
Source (read-only): `reference/openomf-upstream/src/game/utils/score.c` (`chr_score_*`), hooks in
`src/game/scenes/arena.c`. 2100: `src/modes/score_keeper.gd` (pure logic), hooks in `src/modes/match_sim.gd`,
drawing in `scenes/modes/versus_proto.gd` (`_draw_scores`). Tests: `tests/unit/test_score_text.gd`.

## What 2097 does

| Event | Source | Text / effect |
|---|---|---|
| Hit lands (`HAR_EVENT_TAKE_HIT`, also projectiles) | `arena_har_take_hit_hook`, `chr_score_hit` | Total += `move.points` x difficulty multiplier x secret multiplier, immediately. No text per hit. Moves with 0 points score nothing but still count as hits. Points of an attacker that is not human (`selectable == false`) are 0. |
| Hit (victim side) | `chr_score_interrupt(victim_score, victim_pos)` | The VICTIM's own streak ends: more than 3 consecutive hits -> `N consecutive hits <points>` (points omitted when 0), at x = victim HAR, y = 130. |
| Victim recovers (`HAR_EVENT_RECOVER`) | `arena_har_recover_hook`, `chr_score_end_combo` | The ENEMY's combo ends: more than 1 hit -> `N hit combo <4 x combo points>`, at x = recovering HAR, y = 130. |
| Round won | `arena_har_defeat_hook` | `chr_score_award_streaks` (flush combo + consecutive, at 160,100). Human winner vs AI loser only: `perfect round <200,000 x mult>` if health == 100 %, always `vitality <200,000 x mult x health%>` at 160,100. |
| Scrap / Destruction performed | `HAR_EVENT_SCRAP/DESTRUCTION/DONE` | On DONE (finisher animation over, once): `destruction bonus <200,000 x mult>` (wins) or `scrap bonus <100,000 x mult>` at 160,100. |
| Not shown | | No text for throws, launches, slams or single hits; no "HIT" label. |

Multipliers (`score.c`): standard `0.2 0.4 0.6 0.8 1.0 1.2 1.4` (punching bag ... ultimate); tournament
(difficulty = aluminum 2 / iron 4 / steel 5 / heavy metal 6) `0.5 1.0 1.5 2.0`. Secret fire/ice fights 5 and 50.
Points are formatted with thousands commas (`score_format`).

### Where / how
- Font `FONT_SMALL`, colour palette 0xE7, shadow 0xF8 right+bottom, no word wrap (`create_text_obj`). A plain overlay.
- Total: top corner under the name plates, P1 at (4, 32) left-aligned, P2 at (316, 32) right-aligned (`chr_score_set_pos`).
  Shown only for human players (`chr_score_render(score, selectable)`).
- Floating text: created centred on its start point, hangs `SLIDER_HANG_TIME` = 25 ticks, then moves 1 % per tick
  (100 ticks) along the line to the total, ending justified at the anchor. When it arrives its points are
  ADDED to the total (so combo/streak/bonus text points are paid on arrival; hits already counted on impact).
- Queue: a text only starts to move/draw once the previous one is `SLIDER_DISTANCE` = 50 ticks ahead.
- Ticked once per arena tick (`arena.c` dynamic tick), texts persist across rounds; total is reset per fight.
- In every mode with a fight (arcade, tournament, VS 2P, demo). Tournament only changes the multiplier table.
  2097 has no training mode.

## 2100 before / after
Before: no scoring at all (`tournament_run.gd` noted "arcade score counter is not ported"); only the TRAINING
HIT INFO panel (`training_hud.gd`) which stays as is (a dev/training tool, not a score).
After: ported 1:1 (events, strings, multipliers, timing, start positions, queue). Differences, deliberate:
- Plain overlay in 2097 -> drawn in the green holographic HUD colour with the HUD's bitmap font (same as the names).
- Strings in UPPERCASE (the 2100 HUD convention; 2097's small font is uppercase-only anyway).
- Total is at y = 45 (below the round pips) instead of 32, because the 2100 HUD name plates are two lines deeper.
  HD layout: anchors follow the screen corners like the bars; texts start in the 320x200 arena box.
- Not shown in TRAINING (no rounds, HIT INFO already covers it).
- `points` per move = AF byte x 400 (existing loader `af_file.gd`, kept; upstream uses the raw byte). NOT verified
  against the original game's numbers (no original build to run here).
- `selectable` = not AI controlled; difficulty = `MatchSetup.ai_difficulty`; tournament table when `TournamentRun.active`.
