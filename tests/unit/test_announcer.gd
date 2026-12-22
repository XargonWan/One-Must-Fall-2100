## Arena BK announcer (arena.c): ROUND + number / READY on the crossfade tick, FIGHT 10 ticks
## after the round animation finishes, YOU WIN / YOU LOSE after a KO, all voiced through the
## BK sound translation table (patched per round). Skips without original data (CI).
extends TestBase


func _run(rounds_setting: int, ai: Array[bool]) -> Array:
	var pil: Dictionary = {"power": 10, "agility": 10, "endurance_level": 10}
	var bk: BkFile = BkFile.load_path(OriginalData.find("ARENA0.BK"))
	var sim: MatchSim = MatchSim.new([OriginalData.load_af(0), OriginalData.load_af(5)], [0, 5], [pil, pil], 7, {"rounds": rounds_setting})
	sim.attach_bk(bk.anims, bk.sound_table)
	sim.player_is_ai = ai
	var ais: Array = [AiController.new(0, 4, 1, 3), AiController.new(1, 4, 2, 9)]
	ais[0].attach(sim)
	ais[1].attach(sim)
	var log: Array = []
	var t: int = 0
	while t < 30000 and not sim.finished:
		sim.events.clear()
		var rt: int = sim.round_ticks()
		sim.step([ais[0].poll(sim), ais[1].poll(sim)])
		for e: Dictionary in sim.events:
			if e.type == "announce":
				log.append(["a", e.kind, sim.round_no, rt])
			elif e.type == "sound":
				log.append(["s", e.id, sim.round_no, rt])
		t += 1
	assert_eq(sim.finished, true, "match finished")
	print("     announcer log: ", log.filter(func(x: Array) -> bool: return x[0] == "a" or x[1] >= 9 and x[1] <= 30))
	return log


func test_announcement_sequence() -> void:
	if OriginalData.load_af(0) == null or OriginalData.find("ARENA0.BK").is_empty():
		print("     (skipped: FIGHTR*.AF / ARENA0.BK not available)")
		return
	var bk: BkFile = BkFile.load_path(OriginalData.find("ARENA0.BK"))
	assert_eq(bk.sound_table.size(), 30, "BK sound table")
	for id: int in [6, 7, 8, 9, 10, 11]:
		assert_eq(bk.anims.has(id), true, "BK announcement anim %d" % id)
	# best of 3, demo (both AI): ROUND n + number, FIGHT, YOU LOSE
	var log: Array = _run(1, [true, true])
	var kinds: Array = log.filter(func(x: Array) -> bool: return x[0] == "a").map(func(x: Array) -> int: return x[1])
	assert_eq(kinds.slice(0, 3), [Announcement.KIND_ROUND, Announcement.KIND_NUMBER, Announcement.KIND_FIGHT], "round 1 order")
	assert_eq(kinds.has(Announcement.KIND_YOULOSE), true, "demo shows YOU LOSE")
	assert_eq(kinds.has(Announcement.KIND_YOUWIN), false, "demo never shows YOU WIN")
	assert_eq(kinds.has(Announcement.KIND_READY), false, "no READY in a 3-round match")
	var first: Array = log.filter(func(x: Array) -> bool: return x[0] == "a")[0]
	assert_eq(first[3], A_CROSSFADE - 1, "ROUND created on state tick 30")
	# voice: ROUND sample 15 (stl[15]=16) and number sample 22 + round (stl[3]=23+round)
	var voices: Array = log.filter(func(x: Array) -> bool: return x[0] == "s").map(func(x: Array) -> int: return x[1])
	assert_eq(voices.has(15), true, "ROUND voice (sound 15)")
	assert_eq(voices.has(22), true, "ONE voice (sound 22)")
	# single round, 1P vs CPU: READY then FIGHT
	var log1: Array = _run(0, [false, true])
	var k1: Array = log1.filter(func(x: Array) -> bool: return x[0] == "a").map(func(x: Array) -> int: return x[1])
	assert_eq(k1.slice(0, 2), [Announcement.KIND_READY, Announcement.KIND_FIGHT], "single round order")
	var v1: Array = log1.filter(func(x: Array) -> bool: return x[0] == "s").map(func(x: Array) -> int: return x[1])
	assert_eq(v1.has(9), true, "READY voice (sound 9)")


const A_CROSSFADE: int = 30
