## Needs original data (FIGHTR0.AF); skips gracefully when absent (CI).
extends TestBase
const A = preload("res://src/simulation/arena_const.gd")


func _af() -> AfFile:
	return OriginalData.load_af(0)


func _sim(seed: int = 1) -> MatchSim:
	var af: AfFile = _af()
	var pil: Dictionary = {"power": 5, "agility": 16, "endurance_level": 9}
	return MatchSim.new([af, af], [0, 0], [pil, pil], seed)


static func script_inputs() -> Array:
	return [[0, 90], [A.ACT_RIGHT, 12], [0, 5], [A.ACT_PUNCH, 1], [0, 30], [A.ACT_KICK, 1], [0, 40],
		[A.ACT_DOWN, 4], [A.ACT_DOWN | A.ACT_KICK, 1], [A.ACT_DOWN, 30], [0, 30],
		[A.ACT_DOWN | A.ACT_LEFT, 3], [A.ACT_LEFT, 1], [A.ACT_LEFT | A.ACT_PUNCH, 1], [0, 80],
		[A.ACT_UP | A.ACT_RIGHT, 2], [0, 10], [A.ACT_KICK, 1], [0, 60]]


static func run_script(sim: MatchSim, seq: Array) -> Array:
	var c0: InputController = InputController.new()
	var c1: InputController = InputController.new()
	var hits: Array = []
	for s: Array in seq:
		for i: int in s[1]:
			sim.events.clear()
			sim.step([c0.poll(s[0]), c1.poll(0)])
			for e: Dictionary in sim.events:
				if e.type == "hit":
					hits.append(e)
	return hits


func test_af_header_and_moves() -> void:
	var af: AfFile = _af()
	if af == null:
		print("     (skipped: FIGHTR0.AF not available)")
		return
	assert_eq(af.health, 200, "health")
	assert_eq(af.endurance, 14080, "endurance")
	assert_eq(af.forward_speed, 1280, "fwd")
	assert_eq(af.get_move(11).anim_string, "A3-B2-C2-D2-E3-D2-C2-B2", "idle string")
	assert_eq(af.get_move(42).move_string, "P", "move 42")
	assert_eq(af.get_move(21).move_string, "P41", "move 21")
	assert_eq(af.get_move(38).category, 8, "projectile cat")
	assert_eq(af.get_move(1).sprites[0].y < 0, true, "jump fixup applied")
	var s: AfFile.AfSprite = af.get_move(11).sprites[0]
	assert_eq(s.pixels.size(), s.w * s.h, "decoded size")


func test_move_string_matching() -> void:
	if _af() == null:
		return
	var sim: MatchSim = _sim()
	sim.arena_state = MatchSim.ARENA_FIGHTING
	var h: Har = sim.hars[0]
	# inputs are newest first; facing right: 1 then 4 then punch -> "P41"
	h.inputs = PackedByteArray([52, 49, 53, 53, 53, 53, 53, 53, 53, 53, 0])
	h.punch_valid = 3
	var m: AfFile.AfMove = h.match_move("41555")
	assert_eq(m.id if m != null else -1, 21, "P41 -> concussion cannon")
	h.inputs[0] = 53
	h.punch_valid = 3
	m = h.match_move("5")
	assert_eq(m.id if m != null else -1, 42, "P alone -> move 42")
	h.kick_valid = 3
	m = h.match_move("2")
	assert_eq(m.id if m != null else -1, 19, "K2 crouch kick")
	# facing flips input: absolute 4 seen as forward when facing left
	assert_eq(Har.flip_input(52, ArenaConst.FACE_LEFT), 54, "flip 4->6")


func test_scripted_fight_deals_damage() -> void:
	if _af() == null:
		return
	var sim: MatchSim = _sim()
	var hits: Array = run_script(sim, script_inputs())
	var moves: Array = []
	for e: Dictionary in hits:
		moves.append(e.move)
	print("     hits: ", moves, " p2 health ", sim.hars[1].health, "/", sim.hars[1].health_max)
	assert_eq(moves.has(42), true, "punch landed")
	assert_eq(moves.has(41), true, "kick landed")
	assert_eq(moves.has(19), true, "crouch kick landed")
	assert_eq(moves.has(38), true, "concussion cannon projectile landed")
	assert_eq(sim.hars[1].health < sim.hars[1].health_max, true, "health reduced")


func test_deterministic_replay() -> void:
	if _af() == null:
		return
	var a: MatchSim = _sim(1234)
	var b: MatchSim = _sim(1234)
	run_script(a, script_inputs())
	run_script(b, script_inputs())
	assert_eq(a.state_hash(), b.state_hash(), "same inputs+seed -> same hash")
	assert_eq(a.tick > 300, true, "ran")


static func run_both(sim: MatchSim, seq: Array) -> Array:
	# seq: [[p1_held, p2_held, ticks], ...] -> all events
	var c0: InputController = InputController.new()
	var c1: InputController = InputController.new()
	var evs: Array = []
	for s: Array in seq:
		for i: int in s[2]:
			sim.events.clear()
			sim.step([c0.poll(s[0]), c1.poll(s[1])])
			evs.append_array(sim.events)
	return evs


static func _has(evs: Array, type: String, move: int = -1) -> bool:
	for e: Dictionary in evs:
		if e.type == type and (move < 0 or int(e.get("move", -1)) == move):
			return true
	return false


func test_throw_block_and_jump() -> void:
	if _af() == null:
		return
	var sim: MatchSim = _sim()
	# walk in until pushing, then forward+punch: P6 throw (move 20, CAT_CLOSE)
	var evs: Array = run_both(sim, [[0, 0, 90], [A.ACT_RIGHT, 0, 30], [A.ACT_RIGHT | A.ACT_PUNCH, 0, 1], [0, 0, 120]])
	assert_eq(_has(evs, "hit", 20), true, "throw P6 connected")
	# P2 holds back (right, away from P1) and blocks a punch
	sim = _sim()
	evs = run_both(sim, [[0, 0, 90], [A.ACT_RIGHT, 0, 12], [0, 0, 5], [A.ACT_PUNCH, A.ACT_RIGHT, 1], [0, A.ACT_RIGHT, 30]])
	assert_eq(_has(evs, "blocked"), true, "standing block")
	# jump: leaves the floor and lands back
	sim = _sim()
	var c0: InputController = InputController.new()
	var min_y: int = 999
	for i: int in 180:
		var held: int = A.ACT_UP if i >= 90 and i < 93 else 0
		sim.step([c0.poll(held), 0])
		min_y = mini(min_y, sim.hars[0].py())
	assert_eq(min_y < 120, true, "jump apex above floor (min y %d)" % min_y)
	assert_eq(sim.hars[0].py(), 190, "landed")


func test_cpu_match_completes() -> void:
	if _af() == null:
		return
	var sim: MatchSim = _sim(2)
	var ais: Array = [AiController.new(0, 4, 1, 6), AiController.new(1, 4, 2, 14)]
	ais[0].attach(sim)
	ais[1].attach(sim)
	var c: Array = [InputController.new(), InputController.new()]
	var n: int = 0
	while not sim.finished and n < 40000:
		sim.step([ais[0].poll(sim), ais[1].poll(sim)])
		n += 1
	print("     cpu match: ", n, " ticks, winner P", sim.winner + 1, " rounds ", sim.rounds_won)
	assert_eq(sim.finished, true, "best of 3 finished")
	assert_eq(sim.rounds_won.max(), 2, "winner took 2 rounds")
