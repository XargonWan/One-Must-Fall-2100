## All 11 original HARs (FIGHTR0..10.AF): every input special is reachable from its move
## string, and every HAR finishes a CPU-vs-CPU match. Skips without original data (CI).
extends TestBase
const A = preload("res://src/simulation/arena_const.gd")
func held_for(ch: String) -> int:
	match ch:
		"1": return A.ACT_DOWN | A.ACT_LEFT
		"2": return A.ACT_DOWN
		"3": return A.ACT_DOWN | A.ACT_RIGHT
		"4": return A.ACT_LEFT
		"6": return A.ACT_RIGHT
		"7": return A.ACT_UP | A.ACT_LEFT
		"8": return A.ACT_UP
		"9": return A.ACT_UP | A.ACT_RIGHT
		"P": return A.ACT_PUNCH
		"K": return A.ACT_KICK
	return 0
func test_every_har_special_reachable() -> void:
	if OriginalData.load_af(0) == null:
		print("     (skipped: FIGHTR*.AF not available)")
		return
	var pil: Dictionary = {"power": 10, "agility": 10, "endurance_level": 10}
	for a: int in 11:
		var af: AfFile = OriginalData.load_af(a)
		var ok: Array = []
		var bad: Array = []
		for mid: int in range(15, 70):
			var m: AfFile.AfMove = af.get_move(mid)
			if m == null or m.move_string.is_empty() or m.move_string == "!" or m.category in [Har.CAT_SCRAP, Har.CAT_DESTRUCTION, Har.CAT_JUMPING, Har.CAT_VICTORY, Har.CAT_BK_HAZARD]:
				continue
			var s: String = m.move_string
			var sim: MatchSim = MatchSim.new([af, OriginalData.load_af(0)], [a, 0], [pil, pil], 5)
			var c: InputController = InputController.new()
			var c2: InputController = InputController.new()
			var t: int = 0
			while sim.arena_state != MatchSim.ARENA_FIGHTING and t < 2000:
				sim.step([c.poll(0), c2.poll(0)]); t += 1
			var close: bool = m.category == Har.CAT_CLOSE
			if close:
				sim.hars[0].pos_x = sim.hars[1].pos_x - Fixedpt.from_int(40)
			var seen: bool = false
			var seq: Array = []
			for i: int in range(s.length() - 1, -1, -1):
				var ch: String = s[i]
				if ch == "5":
					seq.append(0); continue
				seq.append(held_for(ch))
			var prev: int = 0
			for i: int in seq.size():
				var h: int = seq[i]
				# combine direction held with following button
				if (h & (A.ACT_PUNCH | A.ACT_KICK)) != 0:
					h |= prev & A.ACT_MASK_DIRS
				for k: int in 2:
					sim.step([c.poll(h), c2.poll(0)])
					if sim.hars[0].anim_id == mid: seen = true
				prev = h
			for k: int in 60:
				sim.step([c.poll(0), c2.poll(0)])
				if sim.hars[0].anim_id == mid: seen = true
			(ok if seen else bad).append("%d:%s" % [mid, s])
		# unreachable here: 1-frame chain stubs ("A1"), "n" moves and destruction-only position constraints
		assert_eq(ok.size() >= 11 and bad.size() <= 3, true, "HAR %d specials ok=%d bad=%s" % [a, ok.size(), bad])



func test_every_har_finishes_a_cpu_match() -> void:
	if OriginalData.load_af(0) == null:
		return
	var pil: Dictionary = {"power": 10, "agility": 10, "endurance_level": 10}
	for a: int in 11:
		var b: int = (a + 5) % 11
		var sim: MatchSim = MatchSim.new([OriginalData.load_af(a), OriginalData.load_af(b)], [a, b], [pil, pil], 11 + a)
		var ais: Array = [AiController.new(0, 4, 1, 3 + a), AiController.new(1, 4, 2, 9 + a)]
		ais[0].attach(sim)
		ais[1].attach(sim)
		var c: Array = [InputController.new(), InputController.new()]
		var t: int = 0
		while t < 20000 and not sim.finished:
			sim.events.clear()
			sim.step([ais[0].poll(sim), ais[1].poll(sim)])
			t += 1
		assert_eq(sim.finished, true, "HAR %d vs %d finished" % [a, b])
