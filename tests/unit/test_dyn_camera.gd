## Dynamic fight camera framing math + GAMEPLAY settings schema.
extends TestBase

const Cam = preload("res://src/presentation/dyn_camera.gd")
const SettingsScript = preload("res://src/core/settings.gd")
const FLOOR: float = 190.0


func _inside(r: Rect2) -> bool:
	return r.position.x >= -0.001 and r.position.y >= -0.001 and r.end.x <= 320.001 and r.end.y <= 200.001


func test_zoom_decreases_with_distance() -> void:
	var prev: float = 99.0
	for d: int in [20, 50, 80, 120, 160, 200, 260]:
		var z: float = Cam.target_zoom(Vector2(160 - d * 0.5, FLOOR), Vector2(160 + d * 0.5, FLOOR))
		assert_eq(z <= prev + 0.0001, true, "monotonic at %d" % d)
		assert_eq(z >= 1.0 and z <= Cam.ZOOM_MAX, true, "range at %d" % d)
		prev = z
	assert_eq(is_equal_approx(Cam.target_zoom(Vector2(140, FLOOR), Vector2(180, FLOOR)), Cam.ZOOM_MAX) or
		Cam.target_zoom(Vector2(140, FLOOR), Vector2(180, FLOOR)) > 1.25, true, "close = zoomed in")
	assert_eq(Cam.target_zoom(Vector2(40, FLOOR), Vector2(280, FLOOR)), 1.0, "far = full view")


func test_both_hars_stay_visible() -> void:
	for pair: Array in [[100, 150], [20, 90], [250, 310], [60, 200], [140, 175]]:
		var p1: Vector2 = Vector2(pair[0], FLOOR)
		var p2: Vector2 = Vector2(pair[1], FLOOR - 40) # one HAR mid-jump
		var z: float = Cam.target_zoom(p1, p2)
		var r: Rect2 = Cam.visible_rect(Cam.target_center(p1, p2, z), z)
		assert_eq(_inside(r), true, "inside BK %s" % [pair])
		assert_eq(r.position.x <= maxf(p1.x - 20, 0) and r.end.x >= minf(p2.x + 20, 320), true, "HARs in x %s" % [pair])
		assert_eq(r.position.y <= p2.y - Cam.HAR_H + 0.01, true, "jumping head in view %s" % [pair])


func test_clamp_keeps_rect_inside_bk() -> void:
	for c: Vector2 in [Vector2(0, 0), Vector2(320, 200), Vector2(-50, 300), Vector2(160, 100)]:
		for z: float in [1.0, 1.2, 1.6, 2.0]:
			assert_eq(_inside(Cam.visible_rect(Cam.clamp_center(c, z), z)), true, "clamp %s %s" % [c, z])
	assert_eq(Cam.transform_for(Vector2(160, 100), 1.0), Transform2D.IDENTITY, "zoom 1 = identity")


func test_transform_maps_visible_rect_to_full_view() -> void:
	var c: Vector2 = Vector2(200, 130)
	var z: float = 1.5
	var r: Rect2 = Cam.visible_rect(Cam.clamp_center(c, z), z)
	var xf: Transform2D = Cam.transform_for(c, z)
	assert_eq((xf * r.position).is_equal_approx(Vector2.ZERO), true, "top-left -> 0,0")
	assert_eq((xf * r.end).is_equal_approx(Vector2(320, 200)), true, "bottom-right -> 320,200")


func test_win_closeup_and_smoothing() -> void:
	var cam: RefCounted = Cam.new()
	var p1: Vector2 = Vector2(300, FLOOR)
	var p2: Vector2 = Vector2(60, FLOOR)
	cam.step(0.016, p1, p2, -1, true)
	assert_eq(cam.zoom < 1.05, true, "smooth: no jump on the first frame")
	for i: int in 60: # 1 s into the victory ease: still far from the close-up (slow, calm)
		cam.step(0.016, p1, p2, 0, true)
	assert_eq(cam.zoom < 1.0 + (Cam.ZOOM_WIN - 1.0) * 0.6, true, "victory ease is slow")
	for i: int in 1200:
		cam.step(0.016, p1, p2, 0, true)
	assert_eq(is_equal_approx(snappedf(cam.zoom, 0.001), Cam.ZOOM_WIN), true, "winner close-up zoom")
	var r: Rect2 = Cam.visible_rect(cam.center, cam.zoom)
	assert_eq(_inside(r), true, "close-up inside BK at the arena edge")
	assert_eq(r.has_point(Vector2(p1.x - 1, FLOOR - 50)), true, "winner framed")
	for i: int in 1200:
		cam.step(0.016, p1, p2, 0, false)
	assert_eq(absf(cam.zoom - 1.0) < 0.001, true, "OFF eases back to full view")


func test_gameplay_options() -> void:
	var d: Dictionary = SettingsScript.defaults(false)
	assert_eq(d["gameplay/dynamic_camera"], true, "dynamic camera default ON")
	assert_eq(d["gameplay/speed"], 5, "settings.c speed")
	assert_eq(d["gameplay/rounds"], 1, "settings.c rounds")
	assert_eq(d["gameplay/difficulty"], 1, "settings.c difficulty")
	assert_eq(SettingsScript.section_options("gameplay").size(), 10, "gameplay rows")
	var s: Node = SettingsScript.new()
	s.values = d.duplicate()
	s.set_value("gameplay/fight_mode", 1)
	var ms: Dictionary = s.match_settings()
	assert_eq(ms.fight_mode, true, "hyper -> match_settings")
	assert_eq(ms.rounds, 1, "rounds -> match_settings")
	s.free()


func test_calm_motion() -> void:
	var cam: RefCounted = Cam.new()
	var a: Vector2 = Vector2(140, FLOOR)
	var b: Vector2 = Vector2(180, FLOOR)
	var prev: float = cam.zoom
	var max_rate: float = 0.0
	for i: int in 900:
		cam.step(0.016, a, b, -1, true)
		max_rate = maxf(max_rate, absf(cam.zoom - prev) / 0.016)
		assert_eq(cam.zoom <= Cam.ZOOM_MAX + 0.0001, true, "no overshoot")
		prev = cam.zoom
	assert_eq(max_rate <= Cam.MAX_ZOOM_SPEED + 0.001, true, "zoom speed capped")
	var z0: float = cam.zoom
	var c0: Vector2 = cam.center
	for i: int in 120: # small shuffle inside the dead zone and a hop: camera holds still
		var o: float = 8.0 * sin(i * 0.3)
		cam.step(0.016, a + Vector2(o, -20.0 if i % 40 < 20 else 0.0), b, -1, true)
	assert_eq(absf(cam.zoom - z0) < 0.01 and cam.center.distance_to(c0) < 1.0, true, "dead zone + hop ignored")
