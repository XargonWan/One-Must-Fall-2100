extends TestBase
## On-screen touch controls: scene loads, touch -> InputMap action presses/releases,
## auto-hide logic (pure). Runs under -s, so the node is driven through touch_down/move/up.

const TC = preload("res://src/input/touch_controls.gd")
const VP: Vector2 = Vector2(1280, 720)


func _make() -> TouchControls:
	InputSetup.ensure()
	var t: TouchControls = TC.new()
	t._vp_size = VP
	return t


func _down(t: TouchControls, i: int, p: Vector2, fight: bool) -> void:
	t.touch_down(i, p, fight)
	Input.flush_buffered_events()


func _move(t: TouchControls, i: int, p: Vector2) -> void:
	t.touch_move(i, p)
	Input.flush_buffered_events()


func _up(t: TouchControls, i: int) -> void:
	t.touch_up(i)
	Input.flush_buffered_events()


func _pad_at(t: TouchControls, dir: Vector2) -> Vector2:
	var dp: Array = t._layout()["dpad"]
	return (dp[0] as Vector2) + dir.normalized() * (dp[1] as float) * 0.8


func _centre(t: TouchControls, k: String) -> Vector2:
	return (t._layout()[k] as Array)[0]


func test_scene_loads() -> void:
	var ps: PackedScene = load("res://scenes/ui/touch_controls.tscn")
	assert_true(ps != null, "scene resource")
	var n: Node = ps.instantiate()
	assert_true(n is CanvasLayer and n.get_script() == TC, "root is the TouchControls canvas layer")
	n.free()


func test_should_show() -> void:
	var A: int = TC.MODE_AUTO
	assert_eq(TC.should_show(0, true, A), true, "touch device, no pad")
	assert_eq(TC.should_show(1, true, A), false, "pad connected")
	assert_eq(TC.should_show(0, false, A), false, "desktop without touch")
	assert_eq(TC.should_show(0, true, A, true), false, "keyboard/pad input seen")
	assert_eq(TC.should_show(2, true, TC.MODE_ON), true, "forced on")
	assert_eq(TC.should_show(0, true, TC.MODE_OFF), false, "forced off")
	assert_eq(TC.should_show(0, false, TC.MODE_ON), true, "forced on desktop")
	assert_eq(TC.parse_mode("ON"), TC.MODE_ON, "parse on")
	assert_eq(TC.parse_mode("zzz"), -1, "parse junk")


func test_dpad_mask() -> void:
	var r: float = 100.0
	assert_eq(TC.dpad_mask(Vector2(5, 5), r), 0, "dead zone")
	assert_eq(TC.dpad_mask(Vector2(80, 0), r), TC.DIR_RIGHT, "right")
	assert_eq(TC.dpad_mask(Vector2(-80, 0), r), TC.DIR_LEFT, "left")
	assert_eq(TC.dpad_mask(Vector2(0, -80), r), TC.DIR_UP, "up")
	assert_eq(TC.dpad_mask(Vector2(0, 80), r), TC.DIR_DOWN, "down")
	assert_eq(TC.dpad_mask(Vector2(60, -60), r), TC.DIR_RIGHT | TC.DIR_UP, "up-right")
	assert_eq(TC.dpad_mask(Vector2(-60, -60), r), TC.DIR_LEFT | TC.DIR_UP, "up-left")
	assert_eq(TC.dpad_mask(Vector2(60, 60), r), TC.DIR_RIGHT | TC.DIR_DOWN, "down-right")
	assert_eq(TC.dpad_mask(Vector2(-60, 60), r), TC.DIR_LEFT | TC.DIR_DOWN, "down-left")
	assert_eq(TC.dpad_mask(Vector2(80, 20), r), TC.DIR_RIGHT, "shallow angle stays right")


func test_dpad_actions_and_release() -> void:
	var t: TouchControls = _make()
	_down(t, 0, _pad_at(t, Vector2.RIGHT), true)
	assert_true(Input.is_action_pressed("p1_right"), "p1_right held")
	assert_true(not Input.is_action_pressed("p1_left"), "left not held")
	_move(t, 0, _pad_at(t, Vector2(1, -1)))
	assert_true(Input.is_action_pressed("p1_right") and Input.is_action_pressed("p1_up"), "diagonal up-right (jump forward)")
	_move(t, 0, _pad_at(t, Vector2.UP))
	assert_true(not Input.is_action_pressed("p1_right") and Input.is_action_pressed("p1_up"), "slid to up: right released")
	_up(t, 0)
	assert_true(not Input.is_action_pressed("p1_up") and not Input.is_action_pressed("ui_up"), "released on lift")
	t.free()


func test_multitouch_punch_while_holding_right() -> void:
	var t: TouchControls = _make()
	_down(t, 0, _pad_at(t, Vector2.RIGHT), true)
	_down(t, 1, _centre(t, "a"), true)
	assert_true(Input.is_action_pressed("p1_right") and Input.is_action_pressed("p1_punch"), "right + punch")
	_down(t, 2, _centre(t, "b"), true)
	assert_true(Input.is_action_pressed("p1_kick"), "kick as a third finger")
	_up(t, 1)
	assert_true(not Input.is_action_pressed("p1_punch") and Input.is_action_pressed("p1_right")
			and Input.is_action_pressed("p1_kick"), "punch lifted, right and kick still held")
	_up(t, 2)
	_up(t, 0)
	assert_true(not Input.is_action_pressed("p1_right") and not Input.is_action_pressed("p1_kick"), "all released")
	t.free()


func test_release_on_cancel_and_release_all() -> void:
	var t: TouchControls = _make()
	_down(t, 0, _pad_at(t, Vector2(-1, 1)), true)
	_down(t, 1, _centre(t, "b"), true)
	assert_true(Input.is_action_pressed("p1_left") and Input.is_action_pressed("p1_down") and Input.is_action_pressed("p1_kick"), "held")
	t.release_all()
	Input.flush_buffered_events() # cancel / focus loss / pad connected
	for a: String in ["p1_left", "p1_down", "p1_kick", "ui_left", "ui_down"]:
		assert_true(not Input.is_action_pressed(a), a + " released")
	t.free()


func test_pause_and_menu_actions() -> void:
	var t: TouchControls = _make()
	var pr: Rect2 = t._layout()["pause"]
	_down(t, 0, pr.get_center(), true)
	assert_true(Input.is_action_pressed("ui_cancel"), "pause button = ui_cancel in fight")
	_up(t, 0)
	assert_true(not Input.is_action_pressed("ui_cancel"), "pause released")
	_down(t, 0, pr.get_center(), false)
	assert_true(not Input.is_action_pressed("ui_cancel"), "no pause button in menus")
	_down(t, 1, _centre(t, "a"), false)
	assert_true(Input.is_action_pressed("ui_accept"), "OK = ui_accept in menus")
	_down(t, 2, _centre(t, "b"), false)
	assert_true(Input.is_action_pressed("ui_cancel"), "BACK = ui_cancel in menus")
	_down(t, 3, _pad_at(t, Vector2.DOWN), false)
	assert_true(Input.is_action_pressed("ui_down"), "menu down")
	t.release_all()
	Input.flush_buffered_events()
	t.free()


func test_jump_button_only_in_assault_fight() -> void:
	for sz: Vector2 in [Vector2(1366, 768), Vector2(2400, 1080), Vector2(800, 360)]:
		for lh: bool in [false, true]:
			var l: Dictionary = TC.layout(sz, 140, lh, 0.0, false, true)
			var j: Array = l["j"]
			assert_true(Rect2(Vector2.ZERO, sz).encloses(Rect2((j[0] as Vector2) - Vector2.ONE * j[1], Vector2.ONE * j[1] * 2.0)), "jump inside %s" % sz)
			for k: String in ["a", "b"]:
				var o: Array = l[k]
				assert_true((j[0] as Vector2).distance_to(o[0]) >= j[1] + o[1], "jump clear of " + k)
			assert_true(not (l["pause"] as Rect2).grow(j[1]).has_point(j[0]), "jump clear of pause")
	assert_true(not TC.layout(VP, 100, false, 0.0, true, true).has("j"), "no jump in menus")
	assert_true(not TC.layout(VP).has("j"), "no jump elsewhere")
	var t: TouchControls = _make()
	assert_eq(t._actions_for("j", true), ["p1_jump"])


func test_layout_fits_and_left_handed() -> void:
	for sz: Vector2 in [Vector2(1366, 768), Vector2(2400, 1080), Vector2(1024, 768), Vector2(800, 360)]:
		for lh: bool in [false, true]:
			var l: Dictionary = TC.layout(sz, 140, lh)
			var rect: Rect2 = Rect2(Vector2.ZERO, sz)
			for k: String in ["dpad", "a", "b"]:
				var c: Array = l[k]
				var box: Rect2 = Rect2((c[0] as Vector2) - Vector2.ONE * c[1], Vector2.ONE * c[1] * 2.0)
				assert_true(rect.encloses(box), "%s %s inside %s lh=%s" % [k, box, sz, lh])
			assert_true(rect.encloses(l["pause"]), "pause inside")
	var a: Dictionary = TC.layout(VP, 100, false)
	var b: Dictionary = TC.layout(VP, 100, true)
	assert_true((a["dpad"][0] as Vector2).x < VP.x * 0.5 and (b["dpad"][0] as Vector2).x > VP.x * 0.5, "left-handed swaps sides")
