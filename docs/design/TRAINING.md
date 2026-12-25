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
