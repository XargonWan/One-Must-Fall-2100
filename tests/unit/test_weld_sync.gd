## WeldSync: weld bursts are triggered exactly on the first tick of each visible flare run of the
## welder spark animation (VS.BK anim 6), last the run's ticks, and never when no spark exists.
extends TestBase


func _bk() -> BkFile:
	var p: String = OriginalData.find("VS.BK")
	if p.is_empty():
		print("     (skipped: VS.BK not available)")
		return null
	return BkFile.load_path(p)


func test_flare_runs_synthetic() -> void:
	# A, B visible (2 sprites), Z blank gap, then A again
	var a: AnimScript = AnimScript.parse("A3-B4-Z5-A2")
	assert_eq(WeldSync.flare_runs(a, 2), [[0, 7], [12, 2]], "runs split by blank frames")


func test_spark_runs_match_anim() -> void:
	var bk: BkFile = _bk()
	if bk == null:
		return
	var m: AfFile.AfMove = bk.anims[6]
	var runs: Array = WeldSync.flare_runs(AnimScript.parse(m.anim_string), m.sprites.size())
	# C4 B6 A9 B6 C4 | Z10 | C2 B5 A6 B2 C1 | Z18 | C4 B5 C3
	assert_eq(runs, [[0, 29], [39, 16], [73, 12]], "three flares per spark")


func test_sound_ticks_equal_displayed_flare_starts() -> void:
	var bk: BkFile = _bk()
	if bk == null:
		return
	var c: BkAmbient = BkAmbient.new(bk)
	var w: WeldSync = WeldSync.new()
	w.setup(c)
	var shown: Array = [] # [gs_tick, spark tick] where a spark's visible flare begins on screen
	var prev: Dictionary = {}
	c.add(7, Vector2(90, 80), false, 0, true)
	for i: int in 1200:
		c.step()
		var visible_now: Dictionary = {}
		for d: Array in c.draw_list():
			if int(d[0]) == 6:
				visible_now[d] = true
		for o: BkAmbient.Obj in c.objs:
			if o.anim_id != 6:
				continue
			var vis: bool = o.sprite < 3 and o.sprite >= 0
			var key: int = o.get_instance_id()
			if vis and not prev.get(key, false):
				shown.append(c.gs_tick)
			prev[key] = vis
	var heard: Array = w.triggers.map(func(t: Array) -> int: return int(t[0]))
	assert_eq(heard, shown, "one burst per visible flare start, same tick")
	assert_eq(heard.size() >= 9, true, "welder keeps producing flares")
	for t: Array in w.triggers:
		assert_eq(t[6], WeldSync.pan_for(90.0), "pan follows spark x")
	w.free()


func test_silent_without_welder() -> void:
	var bk: BkFile = _bk()
	if bk == null:
		return
	var c: BkAmbient = BkAmbient.new(bk)
	var w: WeldSync = WeldSync.new()
	w.setup(c)
	c.add(8, Vector2(60, 80)) # scientist only: no tool
	for i: int in 2000:
		c.step()
	assert_eq(w.triggers.size(), 0, "no engineer welding -> no sound")
	w.free()


func test_out_of_frame_is_silent() -> void:
	var bk: BkFile = _bk()
	if bk == null:
		return
	var c: BkAmbient = BkAmbient.new(bk)
	var w: WeldSync = WeldSync.new()
	w.setup(c)
	c.add(7, Vector2(-400, 80), false, 0, true)
	for i: int in 800:
		c.step()
	assert_eq(w.triggers.size(), 0, "off-screen welder is silent")
	w.free()
