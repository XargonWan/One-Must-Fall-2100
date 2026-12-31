## BkAmbient on VS.BK: welder (anim 7) spark spawns at the upstream script ticks, sparks glow and
## expire, the welder loops via 'd1', the scientist (anim 8) slides by x=. Skips without VS.BK.
extends TestBase

const Arena2Fx = preload("res://src/presentation/arena2_fx.gd")


func test_arena2_cosmetic_schedule() -> void:
	var seen: Array[int] = []
	for tick: int in 960:
		var at: Vector2i = Arena2Fx.cue(tick, 2, true, true)
		if at.x != 0 and at.y == 0:
			seen.append(at.x)
	assert_eq(seen, [3, 12, 4, 1, 5, 2], "only zero-damage tracks")
	assert_eq(Arena2Fx.cue(83, 2, true, true), Vector2i(3, 3), "paused tick stays put")
	assert_eq(Arena2Fx.cue(0, 2, true, true), Vector2i.ZERO, "new round starts clear")
	assert_eq(Arena2Fx.cue(83, 0, true, true), Vector2i.ZERO, "particles off")
	assert_eq(Arena2Fx.cue(83, 2, false, true), Vector2i.ZERO, "hazards off")
	assert_eq(Arena2Fx.cue(241, 2, true, false), Vector2i.ZERO, "glow off")
	assert_eq(Arena2Fx.cue(241, 1, true, true), Vector2i.ZERO, "low density")
	assert_eq(Arena2Fx.cue(401, 1, true, true), Vector2i(12, 1), "low next cue")


func test_arena2_cached_playback() -> void:
	var bk: BkFile = BkFile.load_path(OriginalData.find("ARENA2.BK"))
	if bk == null:
		return
	var fx := Arena2Fx.new(bk)
	var bolt: Dictionary = fx.sample(Vector2i(3, 3))
	assert_eq(bolt.position, Vector2(54, 36), "seek directly to middle frame")
	assert_eq(fx.sample(Vector2i(3, 3)).texture == bolt.texture, true, "frozen tick reuses texture")
	assert_eq(fx.sample(Vector2i(12, 0)).is_empty(), true, "blank glow lead-in")
	assert_eq(fx.sample(Vector2i(12, 1)).texture != fx.sample(Vector2i(12, 4)).texture, true, "distinct tint phases")
	assert_eq(fx.sample(Vector2i(20, 1)).is_empty(), true, "no wall damage track")


func test_arena2_forced_tracks() -> void:
	var bk: BkFile = BkFile.load_path(OriginalData.find("ARENA2.BK"))
	if bk == null:
		print("     (skipped: ARENA2.BK not available)")
		return
	for id: int in [0, 1, 2, 3, 4, 5, 12]:
		var player: BkAmbient = BkAmbient.new(bk)
		var obj: BkAmbient.Obj = player.add(id, Vector2.ZERO)
		var expected: Array = [0, 0, 0, 1, 1, 1, 2, 2]
		if id == 0:
			expected = [0, 0, 1, 1]
		elif id == 12:
			expected = [-1, 0, 0, 0, 0, 0]
		var base: PackedColorArray = bk.palettes[0].duplicate()
		for tick: int in expected.size():
			var draws: Array = player.draw_list()
			assert_eq(-1 if draws.is_empty() else draws[0][1], expected[tick], "sprite %d:%d" % [id, tick])
			var pal: PackedColorArray = player.frame_palette(obj)
			var flash: bool = tick >= 1 and tick < 4 if id == 12 else id != 0 and tick >= 3 and tick < 6
			assert_eq(pal != base, flash, "palette %d:%d" % [id, tick])
			assert_eq(pal[231], base[231], "reference stays outside tint range")
			player.step()
		assert_eq(player.objs.size(), 0, "track expires")
		assert_eq(bk.palettes[0], base, "shared palette unchanged")


func _bk() -> BkFile:
	var p: String = OriginalData.find("VS.BK")
	if p.is_empty():
		print("     (skipped: VS.BK not available)")
		return null
	return BkFile.load_path(p)


func test_welder_spark_ticks() -> void:
	var bk: BkFile = _bk()
	if bk == null:
		return
	var c: BkAmbient = BkAmbient.new(bk)
	var ticks: Array = []
	c.on_spawn = func(_p: BkAmbient.Obj, _f: AnimScript.Frame, ch: BkAmbient.Obj) -> void:
		if ch != null and ch.anim_id == 6:
			ticks.append(c.gs_tick)
	c.add(7, Vector2(90, 80), false, 0, true)
	var glow_seen: bool = false
	for i: int in 3200:
		c.step()
		for d: Array in c.draw_list():
			if int(d[0]) == 6 and bool(d[4]):
				glow_seen = true
	# "mn10A70-B60-m6mp100A10-A100-B40-m6mp100A30-..." -> spawns at 130, 280, ...
	assert_eq(ticks.slice(0, 2), [130, 280], "spark spawn ticks")
	assert_eq(glow_seen, true, "spark frames glow (br)")
	assert_eq(c.objs.filter(func(o: BkAmbient.Obj) -> bool: return o.anim_id == 7).size(), 1, "welder loops")
	assert_eq(ticks.size() > 8, true, "welder keeps welding after the d1 loop")


func test_scientist_slides() -> void:
	var bk: BkFile = _bk()
	if bk == null:
		return
	var c: BkAmbient = BkAmbient.new(bk)
	var o: BkAmbient.Obj = c.add(8, Vector2(40, 80))
	assert_eq(int(o.pos.x), 110, "x=70 from start")
	for i: int in 40:
		c.step()
	# "x=70B40-A120-B60-x=70C45-..." stays at 70 until the next x= frame, then moves
	assert_eq(int(o.pos.x), 110, "holds x")
