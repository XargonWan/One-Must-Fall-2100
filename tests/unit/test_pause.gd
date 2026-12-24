## In-fight pause menu (arena.c game_state_set_paused): a paused SimClock yields no ticks and
## keeps no wall time, so a paused-then-resumed match equals an uninterrupted one.
extends TestBase


func test_paused_clock_freezes_ticks() -> void:
	var c: SimClock = SimClock.new()
	c.ms_per_tick = 10.0
	assert_eq(c.advance(25.0), 2, "running")
	c.paused = true
	for i: int in 100:
		assert_eq(c.advance(16.0), 0, "paused frame runs no tick")
	assert_eq(c.tick, 2, "tick count frozen")
	c.paused = false
	assert_eq(c.advance(5.0), 1, "resumes with the pre-pause remainder")
	assert_eq(c.tick, 3, "tick resumes")


func _new_sim() -> Array:
	var pil: Dictionary = {"power": 10, "agility": 10, "endurance_level": 10}
	var sim: MatchSim = MatchSim.new([OriginalData.load_af(0), OriginalData.load_af(0)], [0, 0], [pil, pil], 3)
	var ais: Array = [AiController.new(0, 4, 1, 3), AiController.new(1, 4, 2, 9)]
	ais[0].attach(sim)
	ais[1].attach(sim)
	return [sim, ais]


func test_pause_keeps_sim_deterministic() -> void:
	if OriginalData.load_af(0) == null:
		return
	var a: Array = _new_sim()
	var sim: MatchSim = a[0]
	var c: SimClock = SimClock.new()
	c.ms_per_tick = float(sim.ms_per_tick())
	for f: int in 600:
		c.paused = f >= 200 and f < 400
		var t0: int = sim.tick
		for i: int in c.advance(16.0):
			sim.events.clear()
			sim.step([a[1][0].poll(sim), a[1][1].poll(sim)])
		if c.paused:
			assert_eq(sim.tick, t0, "sim tick frozen while paused")
	var b: Array = _new_sim()
	var sim2: MatchSim = b[0]
	while sim2.tick < sim.tick:
		sim2.events.clear()
		sim2.step([b[1][0].poll(sim2), b[1][1].poll(sim2)])
	assert_eq(sim2.state_hash(), sim.state_hash(), "paused+resumed match equals an uninterrupted one")
