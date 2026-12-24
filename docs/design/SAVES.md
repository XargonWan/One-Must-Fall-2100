# Tournament save format

One JSON file per pilot in `user://saves/<SANITIZED_NAME>.json` (Linux:
`~/.local/share/godot/app_userdata/One Must Fall- 2100/saves/`), written by
`TournamentRun.save()` (src/tournament/tournament_run.gd). Deviation from OpenOMF's binary `.CHR`.

## Version 2 (slim, current)

A save holds only what changes during play. Everything static (tournament texts, BK name, winnings
multiplier, enemy names/quotes/AI tables, rank index) is rebuilt on load from the tournament
definition: `data/tournaments/omf2100_tournaments.json` + the original `.TRN` files, through the
same `static_enemies()` / `_static_chr()` code `start_tournament()` uses.

```json
{
  "version": 2,
  "tournament": "NARA_OPEN",
  "cutscene_har": 0,
  "pilot": { "name": "...", "money": 500, "rank": 7, "wins": 3, "losses": 1, "har_id": 0,
             "power": 0, "agility": 0, "endurance_level": 0, "arm_power": 0, "...": "...",
             "color_1": 16, "color_2": 16, "color_3": 16, "photo_id": 1, "difficulty": 1,
             "enhancements": [0, ...], "trn_name": "NARA_OPEN", "hangar": [...], "hangar_active": 0,
             "paint_*": "...", "trn_rank_money": 10.0 },
  "enemies": [ { "money": 762, "rank": 3, "wins": 22 }, { "money": 73 }, ... ]
}
```

- `tournament`: definition filename (circuit id upper-cased, e.g. `NARA_OPEN`, or an original
  TRN such as `NORTH_AM.TRN`). Kept even when the pilot is kicked out (`trn_name` = "").
- `cutscene_har`: the player's HAR at registration; picks the champion cutscene `end_texts[h]`.
- `pilot`: the player record. Always written: identity, stats, upgrades, money, rank, wins/losses,
  colours, photo, difficulty, enhancements, hangar, `trn_name`. Other fields only when they differ
  from `TrnFormats.new_pilot()` (paint unlock/owned sets and presets, `trn_rank_money`, etc.).
  Never written: `trn_desc`, `trn_image`, `quotes` (rebuilt from the definition).
- `enemies`: one entry per definition enemy, same order (index = `trn_index`). Each entry has only
  the fields that differ from the definition's registration record (`static_enemies()`): typically
  money, rank, wins, losses, bought upgrades/HAR. No names, quotes or AI data. f32 values from the
  TRN are compared approximately, so JSON rounding never stores them.

Load: `_read()` -> `from_slim()`: `new_pilot()` defaults + saved pilot, `trn_desc`/`trn_image`
from the definition, `static_enemies(def)` with each progress entry merged on top, then
`load_chr()` rebuilds `rank_to_index`. Save -> load reproduces the in-memory state exactly
(tests/unit/test_tournament_saves.gd).

Fallback: if the definition cannot be built (original TRN data missing, enemy count mismatch), the
save writes full enemy records plus the static chr fields and `"enemies_embedded": true`, and loads
them as is.

## Version 1 / no `version` (old fat saves)

The whole in-memory CHR-like dict: `pilot`, full `enemies` (with quotes), `bk_name`,
`cutscene_text`, all `end_texts`, `rank_to_index`, `winnings_multiplier`, `tournament_id`.
`migrate()` takes the pilot + enemy records, finds the definition from `pilot.trn_name`, derives
`cutscene_har` by matching `cutscene_text`, and runs it through `to_slim()`/`from_slim()`; the next
save writes version 2. Owner saves shrank 24100 -> 2243 bytes (XARGON), 48700 -> 11044 (TEST).

Tests redirect `TournamentRun.save_dir` and `settings_path` (the test runner sets
`user://test_runner_saves/`), so they never touch real saves.
