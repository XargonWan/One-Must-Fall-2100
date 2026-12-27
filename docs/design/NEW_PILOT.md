# New pilot flow (tournament)

Owner rules: the player picks the CHARACTER first, then types the NAME; a new pilot starts with
NO TOURNAMENT and must choose one actively.

## Steps (`NewPilotFlow`, src/modes/new_pilot_flow.gd; mechlab.gd only draws)

| # | Step | Confirm goes to | ESC goes to |
|---|------|-----------------|-------------|
| 1 | PHOTO: character P1-P6 | NAME | mechlab main menu |
| 2 | NAME (keyboard / OSK, see OSK.md) | DIFFICULTY | PHOTO |
| 3 | DIFFICULTY | TOURNAMENT (only advances, nothing is registered) | NAME |
| 4 | TOURNAMENT: list starts on **NO TOURNAMENT** (entry 0), then the circuit tournaments | start the chosen tournament, or NO TOURNAMENT -> mechlab main menu | mechlab main menu |

Selection at step 4: `initial_selection()` = NONE, left/right `move_selection`, `confirm_tournament`
returns the tournament index or -1. Confirming the name or difficulty never commits a tournament.

## Paths that create a pilot

| Path | Steps | Goes through NewPilotFlow |
|------|-------|---------------------------|
| Main menu TOURNAMENT PLAY -> mechlab NEW button (`_open_new_player`) | PHOTO, NAME, DIFFICULTY, TOURNAMENT | yes (the only runtime path) |
| `--mechlab-menu=new` | same as above | yes |
| `--mechlab-menu=photo\|name\|difficulty\|tournament` | dev entry at that step | yes (step functions) |
| `--mechlab-dev-pilot`, `--dev-trn=N` | creates DEV PILOT without UI | n/a (dev, not saved as last pilot) |

There is no other pilot-creation UI (melee/versus pilots are roster entries, not saves). Builds
older than commit e89253b (2026-12-27 13:16 CET, in CI run of be3a59f, success) asked for the name first.

## NO TOURNAMENT

- Save: `tournament = "none"`, pilot `trn_name = ""`, `rank = 0`, no enemies (docs/design/SAVES.md
  version 2 unchanged). Older saves keep their tournament; an old save with an empty tournament loads as none.
- `TournamentRun.has_tournament()` is false; `start_without_tournament(pilot)` creates the record.
- Mechlab: dashboard shows NO ACTIVE TOURNAMENT, hint "NO ACTIVE TOURNAMENT: CHOOSE ONE IN THE
  TOURNAMENT MENU (ENTER TOURNAMENT)"; TRAINING, TUNING, HANGAR work; ARENA and SIM stay disabled;
  the NEW TOURNAMENT button reads ENTER TOURNAMENT and opens the list (no NONE entry there).
- Readers (`next_opponent`, `enemies`, `standings`, `plug_text`) return empty/-1 without errors.
