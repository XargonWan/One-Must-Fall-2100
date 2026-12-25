## WorkshopAmbience: every clip exists, the scheduler never repeats a clip back to back, intervals stay in range.
extends TestBase


func test_clips_exist() -> void:
	for c: String in WorkshopAmbience.SINGLES:
		assert_true(ResourceLoader.exists(WorkshopAmbience.DIR + c + ".ogg"), "clip " + c)


func test_pools_are_subsets() -> void:
	for c: String in WorkshopAmbience.HAMMERS + WorkshopAmbience.DRILLS:
		assert_true(c in WorkshopAmbience.SINGLES, "pool clip " + c)


func test_never_repeats_and_intervals() -> void:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = 1234
	var last: String = ""
	var clusters: int = 0
	for i: int in 3000:
		var ev: Dictionary = WorkshopAmbience.plan_event(r, last, i == 0)
		var d: float = ev["delay"]
		if i == 0:
			assert_true(d >= WorkshopAmbience.FIRST_MIN and d <= WorkshopAmbience.FIRST_MAX, "first delay")
		else:
			assert_true(d >= WorkshopAmbience.MIN_INTERVAL and d <= WorkshopAmbience.MAX_INTERVAL, "interval %f" % d)
		var clips: Array = ev["clips"]
		if clips.size() > 1:
			clusters += 1
		for c: Array in clips:
			assert_true(String(c[0]) != last, "no back-to-back repeat of " + last)
			last = String(c[0])
	assert_true(clusters > 100 and clusters < 1000, "clusters happen sometimes (%d)" % clusters)


func test_step_plays_clips() -> void:
	var w: WorkshopAmbience = WorkshopAmbience.new()
	w.rng.seed = 7
	w._plan(true)
	for i: int in 3000:
		w.step(0.1)
	assert_true(w.events_log.size() > 20, "plays over 300 s")
	for i: int in range(1, w.events_log.size()):
		assert_true(w.events_log[i][1] != w.events_log[i - 1][1], "log no repeat")
		var pitch: float = w.events_log[i][3]
		assert_true(pitch >= 0.95 and pitch <= 1.05, "pitch")
	w.free()
