extends SceneTree
func _init() -> void:
	var pil: Dictionary = {"power": 10, "agility": 10, "endurance_level": 10}
	for a: int in 11:
		var b: int = (a + 3) % 11
		var afs: Array = [OriginalData.load_af(a), OriginalData.load_af(b)]
		var sim: MatchSim = MatchSim.new(afs, [a, b], [pil, pil], 7 + a)
		var ais: Array = [BasicAi.new(0, 3 + a), BasicAi.new(1, 9 + a)]
		var c: Array = [InputController.new(), InputController.new()]
		var kinds: Dictionary = {}
		var t: int = 0
		while t < 20000 and not sim.finished:
			var acts: Array = [c[0].poll(ais[0].think(sim)), c[1].poll(ais[1].think(sim))]
			sim.events.clear()
			sim.step(acts)
			for e: Dictionary in sim.events:
				kinds[e.type] = kinds.get(e.type, 0) + 1
			t += 1
		print("%d vs %d ticks=%d finished=%s hp=%d/%d %s" % [a, b, t, sim.finished, sim.hars[0].health, sim.hars[1].health, kinds])
	quit()
