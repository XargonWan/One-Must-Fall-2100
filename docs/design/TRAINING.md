# TRAINING MODE and MOVE LIST

Main menu: **ARCADE MODE** (was ONE PLAYER GAME), **VERSUS MODE** (was TWO PLAYER GAME), **TRAINING MODE** (new).

## Flow
TRAINING MODE -> melee (`MatchSetup.MODE_TRAINING`, same screen as VERSUS): the P1 keys pick the player's pilot/HAR/colours,
then (cursor 0 locked) the DUMMY's pilot/HAR/colours -> VS screen with the arena chooser -> fight.
Dev: `versus_proto.tscn -- --training [--versus-hars=a,b --versus-arena=n]` starts straight in the arena.

## Simulation / presentation split
- `MatchSim.training`: a KO never ends the match (no `rounds_won`, no YOU WIN/LOSE, next round after the usual 80 ticks);
  `reset_positions()` goes straight back to the fight at full health. The round timer shows `INF`.
- `TrainingSession` (src/modes/training_session.gd) is the dummy: it only returns the second controller's action per tick
  (input injection, same path as CPU/P2), so the sim stays deterministic. Options persist in `TrainingSession.saved`.
- God mode (`sim.god_mode`) implements infinite health; energy (`endurance`) is refilled each tick for the player.

## Dummy (ESC > TRAINING OPTIONS)
STAND, CROUCH, JUMP, BLOCK ALL (crouching block, standing block vs air attacks), BLOCK AFTER FIRST HIT (arms on the first
hit taken, disarms after 90 ticks without contact), RANDOM BLOCK (seeded LCG, 20-60 tick decisions), CPU (normal AI of the
dummy's pilot), RECORD / PLAYBACK. Dummy health NORMAL / INFINITE / REFILL AFTER N SEC; PLAYER HEALTH + ENERGY infinite on/off;
INPUT DISPLAY and HIT INFO toggles; RESET POSITIONS; RESET HIT INFO.
Hotkeys in the fight: **F6** record/stop (the dummy waits while recording, then loops the sequence), **F7** reset positions.
Sequences are stored facing right and mirrored for the dummy's facing.

## HUD (green holo, edge anchored)
Left: INPUT DISPLAY, live arrow + P/K chips and the last 20 inputs with frame counts. Right: HIT INFO (combo, hits, last/total/best
combo damage, dummy HP/state, P1 state and animation frame, distance). Bottom: dummy mode and key hints.

## SPECIAL MOVE display
When P1 or the dummy starts a non-basic move of the MoveList table (special/throw/scrap/destruction: its animation id is a move
id), `TrainingSession._track_moves` raises an amber holo banner (~1.5 s, fades) under the INPUT panel (P1) / HIT INFO panel (dummy):
group + name (SPECIAL n), arrow notation + button chip, spelled notation, damage. The matching rows of the input history are
highlighted amber. Dev: `--training-p1-special=N`, `--training-dummy-special=N` (Nth special of that HAR).
P1 controller is polled ONCE per tick (`TrainingSession.actions`): it is edge-triggered, a second poll swallows punch/kick.
Infinite dummy health still counts hits/damage (the hit event delta is 0 in god mode: the HUD uses `last_damage_value`).

## MOVE LIST (ESC menu in ALL modes)
`MoveList.build(af)` reads the AF move table (animations 15..69 with a `move_string`, input categories only). A move string is
`P|K` + direction digits newest first (numpad, relative to facing); the list reverses them into execution order and groups:
SPECIALS, THROWS (category CLOSE), SCRAP, DESTRUCTION, BASIC MOVES (button alone or with one direction). Notation is drawn
with arrows and a PUNCH/KICK chip; the footer spells it out ("DOWN, DOWN-FORWARD, PUNCH") and shows the real key bindings read
from the InputMap (`MoveList.key_label`). VERSUS and TRAINING have P1 / P2 (DUMMY) tabs (LEFT/RIGHT). In TRAINING, ENTER on the
dummy's tab sends that move to the dummy's playback loop (`MoveList.demo_actions`, unit-tested: every non-air special starts
from its demo input).

## Known gaps
- The AF files carry no move names: specials are numbered (SPECIAL 1..n) with category/damage as description. Real names need a
  data file from the owner (the 2097 manual lists them).
- Air (JUMPING) specials are listed and sendable, but the dummy only performs them if it is airborne when the input ends.
- Frame data: only P1 animation id + frame counter are shown, no startup/active/recovery or advantage.
- 2D fallback (`--menu-2d`) of the pause menu has no MOVE LIST / TRAINING pages.
- BLOCK ALL is crouch-block (49) except against air attacks (52), derived from `Har.is_blocking`.

## ALWAYS ALLOW SCRAP (training option)

Original rule (har.c `is_move_chain_allowed`, arena over): SCRAP needs `arena_is_over() != -1` and the winner's
animation frame tag `JF`; DESTRUCTION needs frame tag `JF2`. Both tags only exist in the winner's victory
animation after the loser lies defeated at rest, so the finishers cannot be reached in a normal fight.

Training option `ALWAYS ALLOW SCRAP` (TRAINING OPTIONS, default OFF, covers DESTRUCTION too, same gate):
- `TrainingSession.always_scrap` sets `MatchSim.scrap_anytime` each tick (`apply_health`). The flag defaults
  to false and only training sets it, so every other mode keeps the exact original gate (deterministic).
- With the flag, `Har.is_move_chain_allowed` accepts scrap/destruction from idle, walking, crouching or the
  start of a jump (the finisher inputs end with UP) instead of the victory frame tag; `match_move` tries the
  finishers first, because their long input ends with a special's input and the special would win otherwise.
- On execution the victim gets `Har.force_defeat()` (STATE_DEFEAT, defeat animation at rest, no KO/round
  event) and the performer lands; then the normal scrap animation plays. The same works for the dummy
  (MOVE LIST playback or record/playback sending its scrap input), the victim being P1 then.
- After the finisher ends (winner STATE_DONE) the session waits `SCRAP_RESET_SECS` (4 s) and calls
  `reset_positions`. Turning the option off cancels the pending reset.
- MOVE LIST already lists SCRAP / DESTRUCTION per HAR (group, notation); ENTER on one sends it to the dummy.
- Dev: `--training-scrap` (option on, P1 performs SCRAP 1), `--pause-at=N --pause-page=train|moves`.

## MOVE LIST naming

BASIC MOVES come first (standing, crouching, jumping), then SPECIALS, THROWS, SCRAP, DESTRUCTION. Basic
labels are `<STANCE> [DIRECTION] PUNCH|KICK` from input + category (STANDING / CROUCHING / JUMPING; air = AF
category 7). Entries with the same input, description and air flag are dropped; leftover equal labels get
LIGHT/HEAVY (by damage) or a number. `test_move_list_has_no_duplicate_rows_in_any_har` checks all 11 HARs.

## HUD layout

INPUT / HIT INFO panels start below the fight-HUD header (`top = edge - 2hs + 48hs + 8s`, hs = 320x200 HUD
scale) and the input history is shortened so the special-move banner still fits above the footer
(checked at 1920x1080, 1366x768, 1024x768: docs/screenshots/training_hud_*.png).
