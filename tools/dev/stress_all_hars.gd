extends SceneTree
func _init() -> void:
	var pil: Dictionary = {"power": 10, "agility": 10, "endurance_level": 10}
	for a: int in 11:
		var b: int = (a + 3) % 11
		var afs: Array = [OriginalData.load_af(a), OriginalData.load_af(b)]
		var sim: MatchSim = MatchSim.new(afs, [a, b], [pil, pil], 7 + a)
		var ais: Array = [AiController.new(0, 4, 1, 3 + a), AiController.new(1, 4, 2, 9 + a)]
		ais[0].attach(sim)
		ais[1].attach(sim)
		var c: Array = [InputController.new(), InputController.new()]
		var kinds: Dictionary = {}
		var t: int = 0
		while t < 20000 and not sim.finished:
			var acts: Array = [ais[0].poll(sim), ais[1].poll(sim)]
			sim.events.clear()
			sim.step(acts)
			for e: Dictionary in sim.events:
				kinds[e.type] = kinds.get(e.type, 0) + 1
			t += 1
		print("%d vs %d ticks=%d finished=%s hp=%d/%d %s" % [a, b, t, sim.finished, sim.hars[0].health, sim.hars[1].health, kinds])
	quit()
