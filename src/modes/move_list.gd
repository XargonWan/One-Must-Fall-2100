## MOVE LIST of a HAR (pause menu), built from the AF move table: every move with a
## `move_string` that Har.match_move_prefix can match (animations ANIM_SCREW+1 .. 69).
## Move string format (har.c): first char P/K = button, the digits are the direction inputs
## NEWEST FIRST, numpad notation relative to facing (6 = forward, 4 = back, 2 = down, 5 = neutral).
## So "P63" is DOWN-FORWARD, FORWARD, PUNCH and "P" alone is a plain punch.
## No hand-typed move data: groups/notation/names come from category, string and damage.
class_name MoveList
extends RefCounted

const A = preload("res://src/simulation/arena_const.gd")

const DIR_LABELS: Dictionary = {1: "DOWN-BACK", 2: "DOWN", 3: "DOWN-FORWARD", 4: "BACK", 5: "NEUTRAL",
	6: "FORWARD", 7: "UP-BACK", 8: "UP", 9: "UP-FORWARD"}
const GROUPS: PackedStringArray = ["SPECIALS", "THROWS", "SCRAP", "DESTRUCTION", "BASIC MOVES"]
enum { G_SPECIAL, G_THROW, G_SCRAP, G_DESTRUCTION, G_BASIC }
const CAT_LABELS: Dictionary = {4: "LOW", 5: "MID", 6: "HIGH", 7: "AIR", 8: "PROJECTILE", 2: "GRAB RANGE"}
const INPUT_CATEGORIES: Array = [2, 4, 5, 6, 7, 8, 12, 13] # throw, low/mid/high, air, projectile, scrap, destruction
const FIRST_ID: int = 15 # Har.ANIM_SCREW + 1
const LAST_ID: int = 69
const HOLD_TICKS: int = 3 # each direction is held this long when a move is demonstrated
const END_PAD_TICKS: int = 45


## "P63" -> {"button": "P", "dirs": [3, 6]} (dirs in EXECUTION order); {} when not a move input.
static func parse(ms: String) -> Dictionary:
	if ms.length() == 0 or (ms[0] != "P" and ms[0] != "K"):
		return {}
	var dirs: Array[int] = []
	for i: int in range(ms.length() - 1, 0, -1): # stored newest first: reverse = execution order
		var c: String = ms[i]
		if not c.is_valid_int() or not DIR_LABELS.has(int(c)):
			return {}
		dirs.append(int(c))
	return {"button": ms[0], "dirs": dirs}


static func button_name(b: String) -> String:
	return "PUNCH" if b == "P" else "KICK"


static func _group_of(m: AfFile.AfMove, dirs: Array) -> int:
	match m.category:
		Har.CAT_CLOSE: return G_THROW
		Har.CAT_SCRAP: return G_SCRAP
		Har.CAT_DESTRUCTION: return G_DESTRUCTION
	return G_BASIC if dirs.size() <= 1 else G_SPECIAL


## Notation as text: "DOWN, DOWN-FORWARD, PUNCH".
static func notation(parsed: Dictionary) -> String:
	var parts: PackedStringArray = []
	for d: int in parsed.dirs:
		parts.append(String(DIR_LABELS[d]))
	parts.append(button_name(parsed.button))
	return ", ".join(parts)


## [{title, moves: [{id, name, notation, dirs, button, desc, group, ms}]}] with non-empty groups only.
static func build(af: AfFile) -> Array:
	var buckets: Array = []
	for g: int in GROUPS.size():
		buckets.append([])
	if af == null:
		return []
	for id: int in range(FIRST_ID, LAST_ID + 1):
		var m: AfFile.AfMove = af.get_move(id)
		if m == null:
			continue
		var p: Dictionary = parse(m.move_string)
		if p.is_empty() or not INPUT_CATEGORIES.has(m.category):
			continue # victory poses etc. share the table but are not player inputs
		var g: int = _group_of(m, p.dirs)
		var desc: PackedStringArray = []
		if CAT_LABELS.has(m.category) and g != G_BASIC:
			desc.append(String(CAT_LABELS[m.category]))
		if m.damage > 0:
			desc.append("DMG %d" % m.damage)
		(buckets[g] as Array).append({"id": id, "button": p.button, "dirs": p.dirs, "ms": m.move_string,
			"notation": notation(p), "desc": " // ".join(desc), "group": g})
	var out: Array = []
	for g: int in GROUPS.size():
		var moves: Array = buckets[g]
		if moves.is_empty():
			continue
		var n: int = 0
		for mv: Dictionary in moves:
			n += 1
			mv["name"] = _name(g, mv, n)
		out.append({"title": GROUPS[g], "group": g, "moves": moves})
	return out


static func _name(g: int, mv: Dictionary, n: int) -> String:
	var b: String = button_name(mv.button)
	match g:
		G_BASIC:
			return b if (mv.dirs as Array).is_empty() else "%s %s" % [DIR_LABELS[(mv.dirs as Array)[0]], b]
		G_THROW: return "THROW %d" % n
		G_SCRAP: return "SCRAP %d" % n
		G_DESTRUCTION: return "DESTRUCTION %d" % n
	return "SPECIAL %d" % n


## Flat list of every move of a built list (menu navigation order).
static func flatten(groups: Array) -> Array:
	var out: Array = []
	for g: Dictionary in groups:
		out.append_array(g.moves)
	return out


static func dir_mask(d: int) -> int:
	match d:
		1: return A.ACT_DOWN | A.ACT_LEFT
		2: return A.ACT_DOWN
		3: return A.ACT_DOWN | A.ACT_RIGHT
		4: return A.ACT_LEFT
		6: return A.ACT_RIGHT
		7: return A.ACT_UP | A.ACT_LEFT
		8: return A.ACT_UP
		9: return A.ACT_UP | A.ACT_RIGHT
	return A.ACT_STOP # 5 = neutral


## Per-tick controller actions that perform the move for a HAR FACING RIGHT (forward = RIGHT);
## the dummy mirrors them when it faces left. Ends with a neutral pause so loops breathe.
static func demo_actions(mv: Dictionary) -> Array[int]:
	var out: Array[int] = []
	var last: int = A.ACT_STOP
	for d: int in mv.dirs:
		last = dir_mask(d)
		for i: int in HOLD_TICKS:
			out.append(last)
	var btn: int = A.ACT_PUNCH if mv.button == "P" else A.ACT_KICK
	out.append((last if last != A.ACT_STOP else 0) | btn)
	for i: int in END_PAD_TICKS:
		out.append(A.ACT_STOP)
	return out


## Swap LEFT/RIGHT (recorded/demo sequences are stored facing right).
static func mirror(a: int) -> int:
	var l: bool = (a & A.ACT_LEFT) != 0
	var r: bool = (a & A.ACT_RIGHT) != 0
	if l == r:
		return a
	a &= ~(A.ACT_LEFT | A.ACT_RIGHT)
	return a | (A.ACT_RIGHT if l else A.ACT_LEFT)


## Key label of a bound action, e.g. key_label(0, "punch") -> "A" (first keyboard binding).
static func key_label(player: int, action: String) -> String:
	var name: String = "p%d_%s" % [player + 1, action]
	if not InputMap.has_action(name):
		return ""
	for ev: InputEvent in InputMap.action_get_events(name):
		if ev is InputEventKey:
			var k: InputEventKey = ev
			return OS.get_keycode_string(k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode).to_upper()
	return ""
