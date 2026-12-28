## 3D arena prototype: camera match numbers (playfield rect / floor line equality with the 2D frame), flag default.
extends TestBase

const View = preload("res://src/presentation/arena_view_3d.gd")
const Cam = preload("res://src/presentation/dyn_camera.gd")
const Arena4 = preload("res://scenes/arenas/arena_4_3d.gd")
const EYE: float = (200.0 - 92.0) * 0.05


## Pure-math projection of a play-plane point (z = 0) through the frustum camera parameters,
## independent of View.plane_to_screen: x/y -> normalised screen position (0..1, y down).
func _project(p: Vector2, vis: Rect2) -> Vector2:
	var f: Dictionary = View.frame(vis, EYE)
	var cam: Vector3 = f["pos"]
	var world: Vector2 = Vector2((p.x - 160.0) * View.PX, (200.0 - p.y) * View.PX)
	var near_h: float = f["size"]
	var off: Vector2 = f["offset"]
	# similar triangles: point at distance DIST maps to the near plane by NEAR / DIST
	var nx: float = (world.x - cam.x) * View.NEAR / View.DIST
	var ny: float = (world.y - cam.y) * View.NEAR / View.DIST
	var aspect: float = vis.size.x / vis.size.y
	var u: float = (nx - (-near_h * aspect * 0.5)) / (near_h * aspect)
	var v: float = 1.0 - (ny - (-near_h * 0.5 + off.y)) / near_h
	return Vector2(u, v)


func test_flag_default_off() -> void:
	assert_eq(View.flag_enabled(PackedStringArray(), false), false, "default OFF")
	var found: bool = false
	for o: Dictionary in Settings.OPTIONS:
		if o["key"] == "graphics/arena3d":
			found = true
	assert_true(found, "ARENA 3D settings row exists")
	assert_eq(View.flag_enabled(PackedStringArray(["--arena3d=off"]), false), false, "off")
	assert_eq(View.flag_enabled(PackedStringArray(["--arena3d=on"]), false), true, "on")
	assert_eq(View.flag_enabled(PackedStringArray(["--arena3d"]), false), true, "bare = on")
	assert_eq(View.flag_enabled(PackedStringArray(["--arena3d=on", "--arena3d=off"]), false), false, "last wins")


func test_default_frame_matches_2d_playfield() -> void:
	var vis: Rect2 = Rect2(0, 0, 320, 200)
	# every playfield landmark must land on the same 1280x800 pixel (=> same logical px) as in the 2D frame
	for p: Vector2 in [Vector2(20, 190), Vector2(300, 190), Vector2(20, 10), Vector2(300, 10), Vector2(160, 100), Vector2(0, 0), Vector2(320, 200)]:
		var s3: Vector2 = _project(p, vis)
		var s2: Vector2 = View.plane_to_screen(p, vis)
		var err: Vector2 = (s3 - s2) * Vector2(320, 200) # logical px
		assert_eq(absf(err.x) <= 0.05 and absf(err.y) <= 0.05, true, "landmark %s off by %s px" % [p, err])
	var floor_y: float = _project(Vector2(160, ArenaConst.FLOOR), vis).y * 200.0
	assert_eq(absf(floor_y - ArenaConst.FLOOR) <= 0.05, true, "floor line row 190 (got %f)" % floor_y)
	var wl: float = _project(Vector2(ArenaConst.LEFT_WALL, 190), vis).x * 320.0
	var wr: float = _project(Vector2(ArenaConst.RIGHT_WALL, 190), vis).x * 320.0
	assert_eq(absf(wl - 20.0) <= 0.05 and absf(wr - 300.0) <= 0.05, true, "playfield width 20..300")


func test_zoomed_frames_keep_the_plane_aligned() -> void:
	# dynamic camera frames (zoom in, pan, wide): the plane must still map 1:1 onto vis
	for vis: Rect2 in [Rect2(40, 30, 256, 160), Rect2(10, 40, 200, 125), Rect2(-53.3, -33.3, 426.6, 266.6), Rect2(-20, 0, 360, 225)]:
		for p: Vector2 in [Vector2(vis.position.x + 3, vis.position.y + 5), vis.get_center(), vis.end - Vector2(7, 2)]:
			var err: Vector2 = (_project(p, vis) - View.plane_to_screen(p, vis)) * vis.size
			assert_eq(absf(err.x) <= 0.05 and absf(err.y) <= 0.05, true, "vis %s p %s err %s" % [vis, p, err])


func test_horizon_row_matches_original() -> void:
	# the eye sits at the original's horizon row (92): points at eye height at any depth project to that row at the default frame
	var f: Dictionary = View.frame(Rect2(0, 0, 320, 200), EYE)
	assert_eq(absf(float(f["pos"].y) - EYE) <= 0.0001, true, "camera at eye height")
	var floor_pt: Array = Arena4.floor_point(160.0, 190.0)
	assert_eq(absf(float(floor_pt[0].z)) <= 0.001, true, "floor line row 190 is at depth 0")
	assert_eq(absf(float(floor_pt[1]) - 1.0) <= 0.001, true, "plane scale 1 at z=0")
	var far_pt: Array = Arena4.floor_point(160.0, 120.0)
	assert_eq(float(far_pt[0].z) < -20.0, true, "rows above the floor line are deeper")


func test_extension_pan_limits() -> void:
	# defaults: BK-only framing exactly as before; 3D extension widens only the lateral limit / min zoom
	assert_eq(Cam.extra_x, 0.0, "extra_x default")
	assert_eq(Cam.min_zoom, 1.0, "min_zoom default")
	var r: Rect2 = Cam.visible_rect(Cam.clamp_center(Vector2(-100, 100), 1.25), 1.25)
	assert_eq(r.position.x >= -0.001, true, "2D: no lateral overshoot")
	Cam.extra_x = 80.0
	Cam.min_zoom = 0.7
	var rw: Rect2 = Cam.visible_rect(Cam.clamp_center(Vector2(160, 100), 0.7), 0.7)
	assert_eq(rw.position.x < -50.0 and rw.end.x > 370.0, true, "wide frame extends past the field: %s" % rw)
	assert_eq(is_equal_approx(rw.get_center().x, 160.0), true, "wide frame centred")
	var rp: Rect2 = Cam.visible_rect(Cam.clamp_center(Vector2(-500, 100), 1.25), 1.25)
	assert_eq(rp.position.x >= -80.001, true, "pan limited to extra_x")
	Cam.extra_x = 0.0
	Cam.min_zoom = 1.0


func test_scene_exists_and_palette_numbers() -> void:
	assert_eq(View.has_scene(4), true, "arena 4 scene")
	assert_eq(View.has_scene(0), false, "other arenas not built yet -> 2D fallback")
	assert_eq(Arena4.SKY_ROWS.size(), Arena4.SKY_COLS.size(), "sky stops")
	assert_eq(Arena4.SKY_ROWS.size(), 9, "shader expects 9 stops")
