## Full-window 3D arena: visible width per aspect, playfield invariance across aspects, HAR / arena
## alignment, pixel budget, camera clamp with lateral content (docs/design/ARENAS_3D.md "Viewport model").
extends TestBase

const View = preload("res://src/presentation/arena_view_3d.gd")
const Cam = preload("res://src/presentation/dyn_camera.gd")
const ARENAS: Array[String] = [
	"res://scenes/arenas/arena_0_3d.gd", "res://scenes/arenas/arena_1_3d.gd", "res://scenes/arenas/arena_2_3d.gd",
	"res://scenes/arenas/arena_3_3d.gd", "res://scenes/arenas/arena_4_3d.gd",
]
## name, window px
const WINDOWS: Array = [
	["16:10", Vector2(1280, 800)], ["16:9", Vector2(1920, 1080)], ["20:9", Vector2(2400, 1080)],
	["21:9", Vector2(2560, 1080)], ["32:9", Vector2(3840, 1080)],
]
const EYE: float = (200.0 - 100.0) * 0.05


## Arena camera: normalised screen position (0..1) of a play-plane point for the window rect `vis`.
func _arena_u(p: Vector2, vis: Rect2) -> Vector2:
	var f: Dictionary = View.frame(vis, EYE)
	var cam: Vector3 = f["pos"]
	var aspect: float = vis.size.x / vis.size.y
	var nx: float = ((p.x - 160.0) * View.PX - cam.x) * View.NEAR / View.DIST
	var ny: float = ((200.0 - p.y) * View.PX - cam.y) * View.NEAR / View.DIST
	return Vector2(nx / (f["size"] * aspect) + 0.5, 0.5 - (ny - f["offset"].y) / f["size"])


## HAR camera (har_view_3d.gd set_view: ortho, KEEP_HEIGHT, size = vis height) for the same rect.
func _har_u(p: Vector2, vis: Rect2) -> Vector2:
	var size: float = vis.size.y * View.PX
	var c: Vector2 = vis.get_center()
	var aspect: float = vis.size.x / vis.size.y
	return Vector2(((p.x - 160.0) * View.PX - (c.x - 160.0) * View.PX) / (size * aspect) + 0.5,
			0.5 - ((200.0 - p.y) * View.PX - (200.0 - c.y) * View.PX) / size)


func test_hit_shake_keeps_the_whole_window_covered() -> void:
	for w: Array in WINDOWS:
		var win: Vector2 = w[1]
		var scale: float = View.fit_scale(win)
		for zoom: float in [0.7, 1.0, 1.25]:
			var xf := Transform2D(0.0, Vector2.ONE * zoom, 0.0, Vector2(17, -8))
			for shake: Vector2 in [Vector2(3, -5), Vector2(-4, 2)]:
				var vis: Rect2 = View.window_rect(win, xf, shake)
				var origin := (win - Vector2(320, 200) * scale) * 0.5 + shake * scale
				var screen := Transform2D(0.0, Vector2.ONE * scale, 0.0, origin) * xf * vis
				assert_eq(screen.position.length() < 0.01 and screen.end.distance_to(win) < 0.01,
					true, "%s: shake %s exposes a border: %s" % [w[0], shake, screen])


func test_visible_width_follows_the_aspect() -> void:
	for w: Array in WINDOWS:
		var win: Vector2 = w[1]
		var r: Rect2 = View.window_rect(win)
		assert_eq(is_equal_approx(r.size.y, 200.0), true, "%s: height stays 200 logical px (%s)" % [w[0], r])
		assert_eq(absf(r.size.x - 200.0 * win.x / win.y) < 0.001, true, "%s: visible width = 200 * aspect" % w[0])
		assert_eq(absf(r.get_center().x - 160.0) < 0.001, true, "%s: playfield centred" % w[0])
	assert_eq(absf(View.window_rect(Vector2(3840, 1080)).size.x - 711.1) < 0.1, true, "32:9 shows ~711 logical px")
	assert_eq(absf(View.window_rect(Vector2(1280, 800)).size.x - 320.0) < 0.001, true, "16:10 is exactly the BK frame")


func test_playfield_is_invariant_across_aspects() -> void:
	for w: Array in WINDOWS:
		var win: Vector2 = w[1]
		var vis: Rect2 = View.window_rect(win)
		var s: float = View.fit_scale(win)
		var org: Vector2 = (win - Vector2(320, 200) * s) * 0.5
		for p: Vector2 in [Vector2(20, 190), Vector2(300, 190), Vector2(20, 10), Vector2(300, 10), Vector2(160, 100)]:
			var px: Vector2 = _arena_u(p, vis) * win
			var want: Vector2 = org + p * s
			assert_eq(px.distance_to(want) < 0.01, true, "%s arena %s -> %s want %s" % [w[0], p, px, want])
		# height-defined scale: the floor line and the wall height are the same FRACTION of the window height
		assert_eq(absf(_arena_u(Vector2(160, 190), vis).y - 0.95) < 0.0001, true, "%s floor line at 95%% of the height" % w[0])
		assert_eq(absf((_arena_u(Vector2(20, 190), vis).y - _arena_u(Vector2(20, 10), vis).y) - 0.9) < 0.0001, true, "%s wall height 0.9 H" % w[0])


func test_narrow_windows_keep_the_playfield_centred() -> void:
	# 4:3 and portrait-ish: scale = width / 320 (the playfield must fit), extra rows above and below
	for win: Vector2 in [Vector2(1024, 768), Vector2(800, 800), Vector2(600, 900)]:
		var vis: Rect2 = View.window_rect(win)
		var s: float = View.fit_scale(win)
		assert_eq(is_equal_approx(s, win.x / 320.0), true, "%s scale by width" % win)
		assert_eq(absf(vis.size.x - 320.0) < 0.001, true, "%s shows exactly 320 columns" % win)
		assert_eq(absf(vis.get_center().y - 100.0) < 0.001, true, "%s playfield vertically centred" % win)
		var px: Vector2 = _arena_u(Vector2(160, 100), vis) * win
		assert_eq(px.distance_to(win * 0.5) < 0.01, true, "%s centre" % win)


func test_har_camera_matches_the_arena_camera() -> void:
	# the HAR ortho camera and the arena frustum put every play-plane point on the same screen position,
	# at every aspect, with and without the dynamic camera's zoom and pan
	for w: Array in WINDOWS:
		for z: float in [1.0, 1.25, 0.72]:
			var xf: Transform2D = Cam.transform_for(Vector2(200, 100), z) if z >= 1.0 else Transform2D(0.0, Vector2(z, z), 0.0, Vector2(160, 100) * (1.0 - z))
			var vis: Rect2 = View.window_rect(w[1], xf)
			for p: Vector2 in [Vector2(20, 190), Vector2(300, 190), Vector2(160, 120), Vector2(vis.position.x + 5, vis.end.y - 12), Vector2(vis.end.x - 5, 40)]:
				var d: Vector2 = (_arena_u(p, vis) - _har_u(p, vis)) * w[1]
				assert_eq(absf(d.x) < 0.01 and absf(d.y) < 0.01, true, "%s z %s p %s HAR/arena offset %s px" % [w[0], z, p, d])
	# and the transform's world rect: the window corners map back onto the screen corners
	var xf2: Transform2D = Cam.transform_for(Vector2(200, 100), 1.25)
	var vis2: Rect2 = View.window_rect(Vector2(2400, 1080), xf2)
	var s: float = View.fit_scale(Vector2(2400, 1080))
	var back: Vector2 = xf2 * vis2.position * s + (Vector2(2400, 1080) - Vector2(320, 200) * s) * 0.5
	assert_eq(back.distance_to(Vector2.ZERO) < 0.01, true, "zoomed window rect starts at the window's top-left")


func test_pixel_budget_on_phones() -> void:
	var base: float = 1280.0 * 800.0
	assert_eq(View.viewport_size(Vector2(1280, 800)), Vector2i(1280, 800), "16:10 desktop unchanged")
	assert_eq(View.viewport_size(Vector2(3840, 1080)), Vector2i(3840, 1080), "desktop: native window size, no budget")
	assert_eq(View.viewport_size(Vector2(1600, 900), 0.75, true), Vector2i(1600, 900), "below 1.5x the old pixel count: untouched")
	for rs: float in [1.0, 0.75]:
		var v: Vector2i = View.viewport_size(Vector2(2400, 1080), rs, true)
		var eff: float = float(v.x) * float(v.y) * rs * rs
		assert_eq(eff <= base * 1.2 * 1.003, true, "2400x1080 phone, render scale %s: %s px effective <= 1.2x the old frame" % [rs, eff])
		assert_eq(absf(float(v.x) / float(v.y) - 2400.0 / 1080.0) < 0.01, true, "aspect kept %s" % v)
	var big: Vector2i = View.viewport_size(Vector2(3840, 1080), 0.75, true)
	assert_eq(float(big.x) * float(big.y) * 0.5625 <= base * 1.2 * 1.003, true, "32:9 phone budget")


func test_camera_clamp_with_lateral_content() -> void:
	Cam.extra_x = 400.0
	Cam.min_zoom = 0.6
	for hw: float in [160.0, 267.0, 355.0]: # 16:10, 21:9, 32:9 half visible width at zoom 1
		Cam.win_half_x = hw
		for z: float in [1.0, 1.25, 0.72]:
			for cx: float in [-900.0, 20.0, 160.0, 300.0, 900.0]:
				var c: Vector2 = Cam.clamp_center(Vector2(cx, 100), z)
				var half: float = hw / maxf(z, Cam.min_zoom)
				assert_eq(c.x - half >= -400.001 and c.x + half <= 720.001, true, "hw %s z %s cx %s -> window %s..%s inside the arena's +-400 px" % [hw, z, cx, c.x - half, c.x + half])
		# the fighters' walls stay reachable: a centre on a wall is allowed at zoom >= 1 for every aspect
		var cw: Vector2 = Cam.clamp_center(Vector2(300, 100), 1.0)
		assert_eq(absf(cw.x - minf(300.0, 720.0 - hw)) < 0.001, true, "hw %s: camera may travel to the wall (x=%s)" % [hw, cw.x])
	Cam.extra_x = 0.0
	Cam.min_zoom = 1.0
	Cam.win_half_x = 160.0
	# 2D BK path: unchanged, the window width is ignored without extra_x
	Cam.win_half_x = 355.0
	assert_eq(Cam.clamp_center(Vector2(-50, 100), 1.0).x, 160.0, "2D: BK-only framing regardless of the window")
	Cam.win_half_x = 160.0


func test_every_arena_declares_its_lateral_content() -> void:
	for path: String in ARENAS:
		var scr: Script = load(path)
		var consts: Dictionary = scr.get_script_constant_map()
		assert_eq(consts.has("LATERAL_PX"), true, "%s declares LATERAL_PX" % path)
		assert_eq(float(consts.get("LATERAL_PX", 0.0)) >= 400.0, true, "%s: lateral content >= 400 logical px per side" % path)
