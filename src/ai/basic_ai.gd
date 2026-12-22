## Basic CPU opponent: reads simulation state, produces held buttons like a pad would.
## Not a port of OpenOMF's ai_controller.c (planned); deterministic (own seeded OmfRandom).
## HAR-agnostic: specials are taken from the HAR's own move strings.
class_name BasicAi
extends RefCounted

const A = preload("res://src/simulation/arena_const.gd")

var player: int = 1
var rng: OmfRandom
var queue: Array = [] # [held_bits_relative, ticks] with F/B resolved at push time
var cooldown: int = 0
var block_ticks: int = 0
var specials: Array = [] # move strings starting with P/K and >1 char


func _init(p_player: int, seed: int) -> void:
	player = p_player
	rng = OmfRandom.new(seed)


func _setup(h: Har) -> void:
	if not specials.is_empty():
		return
	for i: int in range(15, 70):
		var m: AfFile.AfMove = h.af.get_move(i)
		if m == null or m.move_string.length() < 2 or m.category == Har.CAT_SCRAP or m.category == Har.CAT_DESTRUCTION:
			continue
		var c: String = m.move_string[0]
		if c == "P" or c == "K":
			specials.append(m.move_string)


## Relative direction char ('1'..'9', facing right) -> absolute held bits.
static func dir_bits(c: String, facing: int) -> int:
	var fwd: int = A.ACT_RIGHT if facing == A.FACE_RIGHT else A.ACT_LEFT
	var back: int = A.ACT_LEFT if facing == A.FACE_RIGHT else A.ACT_RIGHT
	match c:
		"1": return A.ACT_DOWN | back
		"2": return A.ACT_DOWN
		"3": return A.ACT_DOWN | fwd
		"4": return back
		"6": return fwd
		"7": return A.ACT_UP | back
		"8": return A.ACT_UP
		"9": return A.ACT_UP | fwd
	return 0


func _queue_move_string(ms: String, facing: int) -> void:
	# move strings are newest-first: "P41" = press 1, then 4, then 4+punch
	var btn: int = A.ACT_PUNCH if ms[0] == "P" else A.ACT_KICK
	var dirs: String = ms.substr(1)
	for i: int in range(dirs.length() - 1, -1, -1):
		queue.append([dir_bits(dirs[i], facing), 2])
	var last: int = dir_bits(dirs[0], facing) if dirs.length() > 0 else 0
	queue.append([last | btn, 1])
	queue.append([0, 2])


func think(sim: MatchSim) -> int:
	var h: Har = sim.hars[player]
	var e: Har = sim.hars[1 - player]
	_setup(h)
	if sim.arena_state != MatchSim.ARENA_FIGHTING:
		return 0
	if not queue.is_empty():
		var q: Array = queue[0]
		q[1] -= 1
		if q[1] <= 0:
			queue.pop_front()
		return q[0]
	var facing: int = A.FACE_RIGHT if h.px() < e.px() else A.FACE_LEFT
	var dist: int = absi(h.px() - e.px())
	if block_ticks > 0:
		block_ticks -= 1
		return dir_bits("1" if e.height == Har.HEIGHT_CROUCHING else "4", facing)
	if e.executing_move and dist < 110 and rng.next_int(100) < 45:
		block_ticks = 12
		return dir_bits("4", facing)
	if cooldown > 0:
		cooldown -= 1
		return dir_bits("6", facing) if dist > 70 else 0
	var r: int = rng.next_int(100)
	if dist > 90:
		if r < 4:
			queue.append([dir_bits("9", facing), 3])
			return 0
		if r < 10 and not specials.is_empty():
			_queue_move_string(specials[rng.next_int(specials.size())], facing)
			cooldown = 20
			return 0
		return dir_bits("6", facing)
	cooldown = 8 + rng.next_int(14)
	if r < 25:
		queue.append([A.ACT_PUNCH, 1])
	elif r < 45:
		queue.append([A.ACT_KICK, 1])
	elif r < 58:
		queue.append([A.ACT_DOWN, 2])
		queue.append([A.ACT_DOWN | A.ACT_KICK, 1])
		queue.append([A.ACT_DOWN, 6])
	elif r < 66:
		queue.append([dir_bits("6", facing) | A.ACT_PUNCH, 1])
	elif r < 88 and not specials.is_empty():
		_queue_move_string(specials[rng.next_int(specials.size())], facing)
	else:
		queue.append([dir_bits("4", facing), 10])
	return 0
