extends TestBase
## CODEX: page loader (all 11 robots, text limits), unlock logic, view controller (clamps, wrap, reset),
## layout at 4 resolutions, turntable-fit extent at several aspect ratios.

const SIZES: Array[Vector2] = [Vector2(1920, 1080), Vector2(1366, 768), Vector2(1024, 768), Vector2(2400, 1080)]
const HARS: Array = ["jaguar", "shadow", "katana", "gargoyle", "flail", "chronos", "nova", "shredder", "pyros", "thorn", "electra"]


func _robots() -> Array:
	return CodexData.category("robots").get("pages", [])


func test_all_robots_have_story_and_description() -> void:
	var pages: Array = _robots()
	assert_eq(pages.size(), 11, "11 robot pages")
	for p: Dictionary in pages:
		var m: Dictionary = CodexData.robot_page(p)
		assert_eq(m.name, MatchSetup.HAR_NAMES[int(p.har_id)], "name %s" % p.id)
		assert_true(not String(m.role).is_empty(), "role %s" % p.id)
		var sw: int = CodexData.words(m.story)
		var dw: int = CodexData.words(m.description)
		assert_true(sw >= CodexData.STORY_WORDS.x and sw <= CodexData.STORY_WORDS.y, "story length %s (%d)" % [p.id, sw])
		assert_true(dw >= CodexData.DESC_WORDS.x and dw <= CodexData.DESC_WORDS.y, "description length %s (%d)" % [p.id, dw])
		assert_true(HARS.has(String(p.id)) and (m.story as String).length() < 900 and (m.description as String).length() < 600, "char limits %s" % p.id)
	var ids: Array = pages.map(func(p: Dictionary) -> int: return int(p.har_id))
	ids.sort()
	assert_eq(ids, range(11), "every HAR id once")


func test_robots_always_unlocked_and_future_pages_locked() -> void:
	var st: Dictionary = {"pilots_met": [], "events": []}
	assert_eq(CodexData.unlocked_pages(CodexData.category("robots"), st).size(), 11, "robots unlocked from the start")
	assert_true(CodexData.category_unlocked(CodexData.category("robots"), st), "robots category open")
	assert_true(not CodexData.category_unlocked(CodexData.category("pilots"), st), "pilots placeholder")
	assert_true(not CodexData.category_unlocked(CodexData.category("events"), st), "events placeholder")
	var pg: Dictionary = {"id": "x", "unlocked_by": {"type": "pilot_met", "id": "rekku"}}
	assert_true(not CodexData.is_unlocked(pg.unlocked_by, st), "locked until met")
	assert_true(CodexData.is_unlocked(pg.unlocked_by, {"pilots_met": ["rekku"], "events": []}), "pilot_met unlocks")
	assert_true(CodexData.is_unlocked({"type": "event", "id": "e1"}, {"pilots_met": [], "events": ["e1"]}), "event unlocks")
	assert_true(not CodexData.is_unlocked({"type": "bogus", "id": "a"}, st), "unknown type stays locked")
	var cat: Dictionary = {"pages": [pg, {"id": "y"}]}
	assert_eq(CodexData.unlocked_pages(cat, st).size(), 1, "page without unlocked_by is open")


func test_discovery_is_saved() -> void:
	var old: String = CodexData.state_path
	CodexData.state_path = "user://test_codex_state.cfg"
	DirAccess.remove_absolute(CodexData.state_path)
	CodexData.discover("pilot_met", "rekku")
	CodexData.discover("pilot_met", "rekku")
	CodexData.discover("event", "e1")
	var st: Dictionary = CodexData.state()
	assert_eq(st.pilots_met, ["rekku"], "pilot stored once")
	assert_eq(st.events, ["e1"], "event stored")
	DirAccess.remove_absolute(CodexData.state_path)
	CodexData.state_path = old


func test_view_clamps_and_wraps() -> void:
	var v: CodexView = CodexView.new(11)
	for i: int in 200:
		v.hold(0, 1, 1, 0.05)
		v.step(0.05)
	assert_true(v.pitch <= CodexView.PITCH_MAX and v.zoom <= CodexView.ZOOM_MAX + 0.0001, "upper clamps")
	for i: int in 400:
		v.hold(0, -1, -1, 0.05)
		v.step(0.05)
	assert_true(v.pitch >= CodexView.PITCH_MIN and v.zoom >= CodexView.ZOOM_MIN - 0.0001, "lower clamps")
	v.zoom_by(100.0)
	assert_true(v.zoom_target <= CodexView.ZOOM_MAX, "wheel clamps")
	v.drag(0, -100000, 0.016)
	assert_eq(v.pitch, CodexView.PITCH_MAX, "drag pitch clamps")
	v.index = 10
	v.cycle(1)
	assert_eq(v.index, 0, "wrap forward")
	v.cycle(-1)
	assert_eq(v.index, 10, "wrap back")


func test_drag_direction_inverted() -> void:
	var v: CodexView = CodexView.new(11)
	var y0: float = v.yaw
	var p0: float = v.pitch
	v.drag(100, 20, 0.016)
	assert_true(v.yaw < y0 and v.yaw_v < 0.0, "drag right turns yaw the other way")
	assert_true(v.pitch < p0, "drag positive dy lowers pitch")


func test_view_reset_and_inertia() -> void:
	var v: CodexView = CodexView.new(11)
	v.drag(200, 50, 0.016)
	v.zoom_by(3.0)
	v.step(0.5)
	var y1: float = v.yaw
	v.step(0.1)
	assert_true(v.yaw != y1 and absf(v.yaw_v) > 0.0, "keeps spinning after the drag (inertia)")
	for i: int in 200:
		v.step(0.05)
	assert_true(absf(v.yaw_v) < 0.5, "inertia decays")
	v.reset()
	assert_eq([v.yaw, v.pitch, v.zoom, v.zoom_target, v.yaw_v], [CodexView.DEFAULT_YAW, CodexView.DEFAULT_PITCH, 1.0, 1.0, 0.0], "reset")
	v.auto = true
	v.step(CodexView.AUTO_IDLE_S + 0.5)
	var a: float = v.yaw
	v.step(1.0)
	assert_true(absf(v.yaw - a) > 1.0, "auto-rotation runs when idle")
	v.toggle_auto()
	v.step(0.1)
	a = v.yaw
	v.step(1.0)
	assert_eq(v.yaw, a, "auto-rotation off")


func test_layout_fits_every_resolution() -> void:
	for sz: Vector2 in SIZES:
		var l: Dictionary = CodexLayout.compute(sz)
		var screen: Rect2 = Rect2(Vector2.ZERO, sz)
		for k: String in ["tabs", "list", "view", "info", "help", "help_button", "back_button"]:
			var r: Rect2 = l[k]
			assert_true(screen.encloses(r) and r.size.x > 20 and r.size.y > 20, "%s inside %s" % [k, str(sz)])
		assert_true(not (l.list as Rect2).intersects(l.view) and not (l.view as Rect2).intersects(l.info), "panels do not overlap %s" % str(sz))
		assert_true(not (l.back_button as Rect2).intersects(l.help_button), "buttons do not overlap %s" % str(sz))
		assert_true((l.info as Rect2).end.y <= float(l.bottom) + 0.01, "panels end above the hint bar %s" % str(sz))
		assert_true((l.view as Rect2).size.x > sz.x * 0.35, "3D view is the largest area %s" % str(sz))
		# the longest story and description fit the info panel without clipping (TextFit)
		var info: Rect2 = l.info
		var body: Vector2 = Vector2(info.size.x - 32.0 * float(l.s), info.size.y - 76.0 * float(l.s))
		for p: Dictionary in _robots():
			var m: Dictionary = CodexData.robot_page(p)
			var blocks: Dictionary = {"story": CodexData.story_block(m), "stats": CodexData.stats_block(m, p, CodexData.state())}
			for key: String in blocks:
				var fb: Dictionary = TextFit.fit_block(HoloUi.font(), String(blocks[key]), int(15.0 * float(l.s)), body.x, body.y, TextFit.MIN_PX)
				assert_true(fb.ok, "%s %s tab fits at %s" % [p.id, key, str(sz)])


func test_view_extent_holds_every_robot_at_every_aspect() -> void:
	for har: String in HARS:
		var path: String = "res://assets/hars/%s/models/%s.glb" % [har, har]
		if not ResourceLoader.exists(path):
			continue
		var model: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		var m: Dictionary = HarStage3D.turntable_metrics(HarStage3D.rest_points(model))
		model.free()
		var span: float = float(m.top) - float(m.bottom)
		for aspect: float in [0.75, 1.0, 1.33, 1.78, 2.22]:
			var h: float = HarStage3D.view_extent(float(m.radius), span, aspect)
			assert_true(h >= span and h * aspect >= 2.0 * float(m.radius), "%s fits at aspect %.2f" % [har, aspect])


func test_story_tab_merges_story_then_description_without_duplicates() -> void:
	var b: String = CodexData.story_block({"story": "A story.", "description": "A description."})
	assert_eq(b, "A story.\n\nA description.")
	assert_eq(CodexData.story_block({"story": "Same.", "description": "Same."}), "Same.")
	assert_eq(CodexData.story_block({"story": "A story. More.", "description": "More."}), "A story. More.")
	for p: Dictionary in _robots():
		var m: Dictionary = CodexData.robot_page(p)
		var blk: String = CodexData.story_block(m)
		assert_true(blk.begins_with(String(m.story)) and blk.ends_with(String(m.description)), "story then description %s" % p.id)
		assert_eq(blk.count(String(m.description)), 1, "description once %s" % p.id)


func test_stats_tab_has_stats_then_details() -> void:
	var pg: Dictionary = {"role": "Tank", "stats": PackedStringArray(["A: 1", "B: 2"]), "pilots": ["Bob"]}
	var raw: Dictionary = {"details": [{"id": "d1", "title": "Secret", "text": "Hidden text", "unlocked_by": {"type": "event", "id": "x"}}]}
	var t: String = CodexData.stats_block(pg, raw, {"events": []})
	assert_true(t.begins_with("CLASS: TANK\nA: 1\nB: 2"), "class + stats first")
	assert_true(t.find("KNOWN PILOT: Bob") < t.find("DETAILS") and t.find("DETAILS") < t.find("???"), "pilots, then the DETAILS label, then details")
	assert_true(t.contains("??? NOT DISCOVERED") and not t.contains("Hidden text"), "locked detail hidden")
	assert_eq(Array(codex_tabs()), ["STORY", "STATS"])


func codex_tabs() -> PackedStringArray:
	var src: String = FileAccess.get_file_as_string("res://scenes/ui/codex.gd") # not loaded: it needs the autoloads
	var line: String = src.get_slice("const TABS: PackedStringArray = ", 1).get_slice("\n", 0)
	return PackedStringArray(Array(line.get_slice("]", 0).trim_prefix("[").split(",")).map(func(x: String) -> String: return x.strip_edges().trim_prefix('"').trim_suffix('"')))


func test_gargoyle_and_nova_are_mkii() -> void:
	for p: Dictionary in _robots():
		if String(p.id) == "gargoyle":
			var s: String = String(CodexData.robot_page(p).story)
			assert_true(s.contains("MKII") and s.contains("redesigned") and s.contains("audience"), "gargoyle MKII redesign")
		if String(p.id) == "nova":
			var s: String = String(CodexData.robot_page(p).story)
			assert_true(s.contains("MKII") and s.contains("re-adapted"), "nova MKII")


func test_cards_layout_columns_and_no_overlap() -> void:
	var pg: Dictionary = CodexData.robot_page(_robots()[0])
	var raw: Dictionary = _robots()[0]
	var st: Dictionary = {"pilots_met": [], "events": []}
	assert_eq(CodexCards.build(pg, raw, st, 0).size(), 2, "story + description cards")
	var cards: Array = CodexCards.build(pg, raw, st, 1)
	assert_true(cards.size() >= 2 and String(cards[0].kind) == "stats", "stats card first, then details")
	for c: Dictionary in cards.slice(1):
		assert_eq(String(c.status), CodexCards.LOCKED, "details locked at start: %s" % c.id)
		assert_true(String(c.hint) != "", "locked card has a hint line")
	assert_eq(CodexCards.hint_of_rule({"when": {"event": "tournament_won", "har": "jaguar"}}), "WIN A TOURNAMENT WITH THIS HAR", "rule hint")
	assert_eq(CodexCards.parse_row("POWER: 7").num, 7.0, "numeric row gets a bar")
	assert_true(float(CodexCards.parse_row("Jaguar Leap").num) < 0.0, "move rows have no bar")
	for sz: Vector2 in SIZES + [Vector2(720, 1280), Vector2(1280, 720), Vector2(2400, 1080)]:
		var l: Dictionary = CodexLayout.compute(sz)
		var s: float = l.s
		var inner: float = (l.info as Rect2).size.x - 32.0 * s
		var cols: int = CodexCards.columns_for(sz, inner, s)
		assert_eq(cols, 2 if (sz.x / sz.y >= 1.6 and (inner - CodexCards.GAP * s) * 0.5 >= CodexCards.MIN_COL_W * s) else 1, "columns at %s" % sz)
		if sz.x / sz.y >= 1.6:
			assert_eq(cols, 2, "two columns at aspect >= 1.6 (%s)" % sz)
		if sz.x / sz.y < 1.2:
			assert_eq(cols, 1, "one column on narrow/portrait (%s)" % sz)
		var hs: Array = cards.map(func(c: Dictionary) -> float: return CodexCards.card_height(c, (inner - CodexCards.GAP * s * (cols - 1)) / cols, s))
		var pl: Dictionary = CodexCards.place(hs, inner, CodexCards.GAP * s, cols)
		var rs: Array = pl.rects
		for i: int in rs.size():
			assert_true(Rect2(0, 0, inner + 0.01, 1e6).encloses(rs[i]), "card %d inside the panel width at %s" % [i, sz])
			for j: int in range(i + 1, rs.size()):
				assert_true(not (rs[i] as Rect2).intersects(rs[j]), "cards %d/%d do not overlap at %s" % [i, j, sz])
	assert_true((CodexLayout.compute(Vector2(720, 1280)).info as Rect2).size.x > 600.0, "portrait info panel is full width")
