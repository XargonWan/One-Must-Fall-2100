## Tournament NEW PILOT step order (owner: CHARACTER first, then NAME; the rest stays like
## OpenOMF's mechlab chain). Pure logic so it runs in -s tests; mechlab.gd only draws.
## PHOTO (character P1-P6) -> NAME -> DIFFICULTY -> TOURNAMENT. docs/design/NEW_PILOT.md
## The TOURNAMENT step starts on NO TOURNAMENT (entry 0) and never commits by itself: the
## player moves the selection and confirms (entry 0 = free play, entry n = tournament n-1).
class_name NewPilotFlow
extends RefCounted

const PHOTO: int = 0
const NAME: int = 1
const DIFFICULTY: int = 2
const TOURNAMENT: int = 3
const DONE: int = 4
const EXIT: int = -1 ## back from the first step: return to the mechlab main menu

const ORDER: Array[int] = [PHOTO, NAME, DIFFICULTY, TOURNAMENT]
const MAX_NAME: int = 16
const NAME_CHARS: String = " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"


static func first() -> int:
	return ORDER[0]


## Step after `step` (DONE after the last one).
static func next(step: int) -> int:
	var i: int = ORDER.find(step)
	if i < 0:
		return EXIT
	return ORDER[i + 1] if i + 1 < ORDER.size() else DONE


## Step reached by ESC/BACK from `step` (EXIT from the first one).
static func back(step: int) -> int:
	var i: int = ORDER.find(step)
	if i <= 0:
		return EXIT
	return ORDER[i - 1]


## Name rules shared by the keyboard path and the on-screen keyboard: upper case,
## A-Z 0-9 and space, at most MAX_NAME characters.
static func accepts(name: String, c: String) -> bool:
	c = c.to_upper()
	return c.length() == 1 and NAME_CHARS.contains(c) and name.length() < MAX_NAME


static func can_confirm(name: String) -> bool:
	return not name.strip_edges().is_empty()


## One on-screen-keyboard key applied to the name: {name, confirm}. Keys: a single
## character, "SPACE", "BACK" (backspace), "OK" (confirm).
static func apply_key(name: String, key: String) -> Dictionary:
	match key:
		"BACK":
			return {"name": name.left(maxi(0, name.length() - 1)), "confirm": false}
		"OK":
			return {"name": name, "confirm": can_confirm(name)}
		"SPACE":
			key = " "
	if accepts(name, key):
		return {"name": name + key.to_upper(), "confirm": false}
	return {"name": name, "confirm": false}


# ---- TOURNAMENT step: entry 0 = NO TOURNAMENT, entries 1.. = the available tournaments ----

const SEL_NONE: int = 0


## Selection when the step opens: NO TOURNAMENT, never a tournament (nothing is pre-committed
## by confirming the name or difficulty step).
static func initial_selection() -> int:
	return SEL_NONE


## Entries shown: NO TOURNAMENT + the tournaments.
static func entry_count(tournaments: int) -> int:
	return tournaments + 1


static func move_selection(sel: int, d: int, tournaments: int) -> int:
	var n: int = entry_count(tournaments)
	return posmod(sel + d, n)


## Tournament index (into the list) chosen by `sel`, or -1 for NO TOURNAMENT.
static func tournament_index(sel: int) -> int:
	return sel - 1


## Confirm on the TOURNAMENT step: {tournament: index or -1, done: true}. Only called by an
## explicit confirm; the previous steps' confirms only advance via next().
static func confirm_tournament(sel: int, tournaments: int) -> Dictionary:
	var i: int = tournament_index(sel)
	return {"tournament": i if i < tournaments else -1, "done": true}
