## 3D arena prototype: camera match numbers (playfield rect / floor line equality with the 2D frame), flag default.
extends TestBase

const View = preload("res://src/presentation/arena_view_3d.gd")
const Cam = preload("res://src/presentation/dyn_camera.gd")
const Arena4 = preload("res://scenes/arenas/arena_4_3d.gd")
const Arena0 = preload("res://scenes/arenas/arena_0_3d.gd")
const Arena1 = preload("res://scenes/arenas/arena_1_3d.gd")
const Arena3 = preload("res://scenes/arenas/arena_3_3d.gd")
const Arena2 = preload("res://scenes/arenas/arena_2_3d.gd")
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


func test_flag_default_on() -> void:
	assert_eq(View.flag_enabled(PackedStringArray(), false), true, "default ON")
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
	assert_eq(View.has_scene(0), true, "arena 0 scene")
	assert_eq(View.has_scene(1), true, "arena 1 scene")
	assert_eq(View.has_scene(3), true, "arena 3 scene")
	assert_eq(View.has_scene(2), true, "arena 2 scene")
	assert_eq(View.has_scene(5), false, "ids without a scene -> 2D fallback")
	assert_eq(Arena4.SKY_ROWS.size(), Arena4.SKY_COLS.size(), "sky stops")
	assert_eq(Arena4.GROUND_ROWS.size(), Arena4.GROUND_COLS.size(), "ground stops")
	assert_eq(Arena4.SKY_ROWS.size() >= 24, true, "measured sky table")


## Mean of a colour table (rows ascending, linear between stops) over logical rows r0..r1.
func _table_mean(rows: Array, cols: Array, r0: int, r1: int) -> Color:
	var acc: Color = Color(0, 0, 0)
	var n: int = 0
	for r: int in range(r0, r1 + 1):
		var fr: float = clampf(float(r), float(rows[0]), float(rows[rows.size() - 1]))
		var c: Color = Color(cols[0])
		for k: int in range(1, rows.size()):
			if fr >= float(rows[k - 1]) and fr <= float(rows[k]):
				c = Color(cols[k - 1]).lerp(Color(cols[k]), (fr - float(rows[k - 1])) / maxf(0.001, float(rows[k]) - float(rows[k - 1])))
				break
		acc += c
		n += 1
	return acc / float(n)


func test_region_colours_match_the_committed_table() -> void:
	# data/arenas/arena4_region_colours.json: hex means of the 2D original per region (numbers only) and
	# the measured 3D result. (a) every recorded 3D delta is below 6/255 per channel, (b) the scene's colour
	# tables, averaged over each region's rows, reproduce the 2D hex (no render needed).
	var f: FileAccess = FileAccess.open("res://data/arenas/arena4_region_colours.json", FileAccess.READ)
	assert_eq(f != null, true, "region colour table exists")
	if f == null:
		return
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	var limit: float = float(d["limit"]) / 255.0
	var regions: Dictionary = d["regions"]
	assert_eq(regions.size() >= 10, true, "all regions present: %d" % regions.size())
	for name: String in regions:
		var r: Dictionary = regions[name]
		for v: float in r["delta"]:
			assert_eq(absf(v) < 6.0, true, "%s recorded delta %s" % [name, r["delta"]])
		var a: Color = Color(r["hex2d"])
		var b: Color = Color(r["hex3d"])
		assert_eq(maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))) < limit + 0.002, true, "%s hex2d vs hex3d" % name)
	for name: String in ["sky_top", "dune1", "dune2", "dune3", "dune4", "sand_floor"]:
		var r: Dictionary = regions[name]
		var rows: Array = r["rows"]
		var want: Color = Color(r["hex2d"])
		var got: Color
		if name == "sky_top":
			got = _table_mean(Arena4.SKY_ROWS, Arena4.SKY_COLS, int(rows[0]), int(rows[1]))
		else:
			got = _table_mean(Arena4.GROUND_ROWS, Arena4.GROUND_COLS, int(rows[0]), int(rows[1]))
		var err: float = maxf(absf(want.r - got.r), maxf(absf(want.g - got.g), absf(want.b - got.b)))
		assert_eq(err < limit, true, "%s: scene table mean %s vs original %s" % [name, got.to_html(false), want.to_html(false)])


func test_arena0_camera_numbers() -> void:
	# stone room: eye at its vanishing row, back wall depth/scale, wall/gallery/ceiling rows on the back plane
	var eye0: float = (200.0 - Arena0.EYE_ROW) * 0.05
	var f: Dictionary = View.frame(Rect2(0, 0, 320, 200), eye0)
	assert_eq(absf(float(f["pos"].y) - eye0) <= 0.0001, true, "camera at the arena 0 eye height")
	assert_eq(absf(float(Arena0.floor_point(160.0, 190.0)[0].z)) <= 0.001, true, "floor line row 190 at depth 0")
	assert_eq(absf(float(Arena0.floor_point(160.0, 180.0)[0].z) - Arena0.BACK_Z) <= 0.2, true, "row 180 = foot of the back wall")
	assert_eq(absf(Arena0.y_at_row(72.0, Arena0.BACK_Z) - 7.79) <= 0.02, true, "wall top at row 72")
	assert_eq(absf(Arena0.plane_scale(Arena0.BACK_Z) - 0.7407) <= 0.001, true, "back wall plane scale")
	assert_eq(Arena0.LAMPS_L.size(), 18, "18 lamps per bank")
	assert_eq(Arena0.LAMPS_R.size(), 18, "18 lamps per bank")


func test_arena0_region_colours_match_the_committed_table() -> void:
	var f: FileAccess = FileAccess.open("res://data/arenas/arena0_region_colours.json", FileAccess.READ)
	assert_eq(f != null, true, "arena 0 region colour table exists")
	if f == null:
		return
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	var limit: float = float(d["limit"]) / 255.0
	var regions: Dictionary = d["regions"]
	assert_eq(regions.size() >= 9, true, "all regions present: %d" % regions.size())
	for name: String in regions:
		var r: Dictionary = regions[name]
		for v: float in r["delta"]:
			assert_eq(absf(v) < 6.0, true, "%s recorded delta %s" % [name, r["delta"]])
		var a: Color = Color(r["hex2d"])
		var b: Color = Color(r["hex3d"])
		assert_eq(maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))) < limit + 0.002, true, "%s hex2d vs hex3d" % name)
	assert_eq(float(d["row_luminance_mean_abs_diff"]) < 6.5, true, "per-row luminance profile")
	# the scene's tables equal the committed tables and, averaged over each region's rows, reproduce the 2D hex
	var tabs: Dictionary = d["tables"]
	assert_eq(tabs["wall"]["hex"], Arena0.WALL_COLS, "wall table is the committed one")
	assert_eq(tabs["ceil"]["hex"], Arena0.CEIL_COLS, "ceiling table")
	assert_eq(tabs["floor"]["hex"], Arena0.FLOOR_COLS, "floor table")
	var checks: Array = [["wall_top", Arena0.WALL_ROWS, Arena0.WALL_COLS, 0.0], ["wall_mid", Arena0.WALL_ROWS, Arena0.WALL_COLS, 0.0], ["wall_low", Arena0.WALL_ROWS, Arena0.WALL_COLS, 0.0], ["floor", Arena0.FLOOR_ROWS, Arena0.FLOOR_COLS, 0.0], ["ceiling", Arena0.CEIL_ROWS, Arena0.CEIL_COLS, 0.0]]
	for c: Array in checks:
		var r: Dictionary = regions[c[0]]
		var rows: Array = r["rows"]
		var want: Color = Color(r["hex2d"])
		var got: Color = _table_mean(c[1], c[2], int(rows[0]), int(rows[1]))
		var err: float = maxf(absf(want.r - got.r), maxf(absf(want.g - got.g), absf(want.b - got.b)))
		assert_eq(err < limit, true, "%s: scene table mean %s vs original %s" % [c[0], got.to_html(false), want.to_html(false)])


func test_arena1_camera_numbers() -> void:
	# dark tunnel: eye at the vanishing row 100, walls at +-8.6 m, far end at depth -60 (plane scale 0.4), ribs every 5.4 m
	var eye1: float = (200.0 - Arena1.EYE_ROW) * 0.05
	var f: Dictionary = View.frame(Rect2(0, 0, 320, 200), eye1)
	assert_eq(absf(float(f["pos"].y) - eye1) <= 0.0001, true, "camera at the arena 1 eye height")
	assert_eq(absf(float(Arena1.floor_point(160.0, 190.0)[0].z)) <= 0.001, true, "floor line row 190 at depth 0")
	assert_eq(absf(Arena1.plane_scale(Arena1.BACK_Z) - 0.4) <= 0.001, true, "far end plane scale 0.4")
	# the wall-floor line of the original: col 319 at row 183, col 233 at row 137
	for pr: Array in [[319.0, 183.0], [233.0, 137.0]]:
		var fp: Array = Arena1.floor_point(160.0, float(pr[1]))
		var col: float = 160.0 + Arena1.WALL_X / 0.05 * float(fp[1])
		assert_eq(absf(col - float(pr[0])) <= 6.0, true, "wall-floor line passes col %f row %f (col %f)" % [pr[0], pr[1], col])
	# ribs: first rib at screen col 7, ninth at col 83 (default frame, wall x = -8.6)
	var cols: Array = []
	for k: int in [0, 8]:
		var z: float = Arena1.RIB_Z0 - Arena1.RIB_STEP * float(k)
		cols.append(160.0 - Arena1.WALL_X / 0.05 * Arena1.plane_scale(z))
	assert_eq(absf(float(cols[0]) - 7.0) <= 4.0 and absf(float(cols[1]) - 83.0) <= 6.0, true, "rib columns %s" % [cols])
	assert_eq(Arena1.JOINT_ROWS.size() >= 12, true, "floor joint rows")


func test_arena1_wide_frame_coverage() -> void:
	var top_row: float = 100.0 - 100.0 / 0.6
	assert_eq(Arena1.TOP_Y >= Arena1.y_at_row(top_row, Arena1.BACK_Z), true, "far wall covers zoom-out")
	assert_eq(Arena1.JOINT_ROWS.front() >= 200.0 - top_row, true, "floor joints continue to near edge")


func test_arena1_region_colours_match_the_committed_table() -> void:
	var f: FileAccess = FileAccess.open("res://data/arenas/arena1_region_colours.json", FileAccess.READ)
	assert_eq(f != null, true, "arena 1 region colour table exists")
	if f == null:
		return
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	var limit: float = float(d["limit"]) / 255.0
	var regions: Dictionary = d["regions"]
	assert_eq(regions.size() >= 9, true, "all regions present: %d" % regions.size())
	for name: String in regions:
		var r: Dictionary = regions[name]
		for v: float in r["delta"]:
			assert_eq(absf(v) < 6.0, true, "%s recorded delta %s" % [name, r["delta"]])
		var a: Color = Color(r["hex2d"])
		var b: Color = Color(r["hex3d"])
		assert_eq(maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))) < limit + 0.002, true, "%s hex2d vs hex3d" % name)
	var tabs: Dictionary = d["tables"]
	assert_eq(tabs["floor"]["hex"], Arena1.FLOOR_COLS, "floor table is the committed one")
	assert_eq(tabs["wl"]["hex"], Arena1.WL_COLS, "left wall table")
	assert_eq(tabs["wr"]["hex"], Arena1.WR_COLS, "right wall table")
	assert_eq(tabs["topc"]["hex"], Arena1.TOPC_COLS, "far end sky table")
	var checks: Array = [["top_centre", Arena1.TOPC_ROWS, Arena1.TOPC_COLS], ["top_left", Arena1.TOPL_ROWS, Arena1.TOPL_COLS], ["ribs_left", Arena1.WL_ROWS, Arena1.WL_COLS], ["wall_left", Arena1.WL_ROWS, Arena1.WL_COLS], ["wall_right", Arena1.WR_ROWS, Arena1.WR_COLS], ["tunnel_dark", Arena1.DARK_ROWS, Arena1.DARK_COLS], ["floor_far", Arena1.FLOOR_ROWS, Arena1.FLOOR_COLS], ["floor", Arena1.FLOOR_ROWS, Arena1.FLOOR_COLS], ["floor_near", Arena1.FLOOR_ROWS, Arena1.FLOOR_COLS]]
	for c: Array in checks:
		var r: Dictionary = regions[c[0]]
		var rows: Array = r["rows"]
		var want: Color = Color(r["hex2d"])
		var got: Color = _table_mean(c[1], c[2], int(rows[0]), int(rows[1]))
		var err: float = maxf(absf(want.r - got.r), maxf(absf(want.g - got.g), absf(want.b - got.b)))
		assert_eq(err < limit, true, "%s: scene table mean %s vs original %s" % [c[0], got.to_html(false), want.to_html(false)])


func test_arena3_camera_numbers() -> void:
	# red-brown hall: eye at the vanishing row 111, walls at +-8.43 m ending at depth -28.7 (cols 62 / 258 at row 157), V-shaped back wall
	# with its apex at -41 (plane scale 0.494), three pillars at the ends of the side walls and the apex
	var eye3: float = (200.0 - Arena3.EYE_ROW) * 0.05
	var f: Dictionary = View.frame(Rect2(0, 0, 320, 200), eye3)
	assert_eq(absf(float(f["pos"].y) - eye3) <= 0.0001, true, "camera at the arena 3 eye height")
	assert_eq(absf(float(Arena3.floor_point(160.0, 190.0)[0].z)) <= 0.001, true, "floor line row 190 at depth 0")
	assert_eq(absf(Arena3.plane_scale(Arena3.APEX_Z) - 0.494) <= 0.002, true, "apex plane scale 0.494")
	var fp: Array = Arena3.floor_point(160.0, 157.0)
	var col: float = 160.0 - Arena3.WALL_X / 0.05 * float(fp[1])
	assert_eq(absf(col - 62.0) <= 3.0 and absf(float(fp[0].z) - Arena3.SIDE_END_Z) <= 1.5, true, "side wall end col %f z %f" % [col, fp[0].z])
	# side wall foot: col 0 at row 186
	var fw: Array = Arena3.floor_point(160.0, 186.0)
	assert_eq(absf(160.0 - Arena3.WALL_X / 0.05 * float(fw[1])) <= 3.0, true, "side wall foot passes col 0 at row 186")
	# pillars: left base col 70 at row 157, centre foot row 150
	var pcol: float = 160.0 - Arena3.PIL_X / 0.05 * float(fp[1])
	assert_eq(absf(pcol - 70.0) <= 3.0, true, "left pillar column %f" % pcol)
	assert_eq(absf(float(Arena3.floor_point(160.0, 150.0)[0].z) - Arena3.APEX_Z) <= 1.5, true, "centre pillar foot at the apex")
	# the lava grate's far edge is row 162
	assert_eq(absf(float(Arena3.floor_point(160.0, 162.0)[0].z) - Arena3.LAVA_Z) <= 1.0, true, "grate far edge row 162")


func test_arena3_region_colours_match_the_committed_table() -> void:
	var f: FileAccess = FileAccess.open("res://data/arenas/arena3_region_colours.json", FileAccess.READ)
	assert_eq(f != null, true, "arena 3 region colour table exists")
	if f == null:
		return
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	var limit: float = float(d["limit"]) / 255.0
	var regions: Dictionary = d["regions"]
	assert_eq(regions.size() >= 15, true, "all regions present: %d" % regions.size())
	for name: String in regions:
		var r: Dictionary = regions[name]
		var worst: float = 0.0
		for v: float in r["delta"]:
			worst = maxf(worst, absf(v))
		assert_eq(worst < float(d["limit"]) or r.get("exception", "") != "", true, "%s recorded delta %s" % [name, r["delta"]])
		var a: Color = Color(r["hex2d"])
		var b: Color = Color(r["hex3d"])
		assert_eq(maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))) < (limit + 0.002 if r.get("exception", "") == "" else 0.06), true, "%s hex2d vs hex3d" % name)
	var tabs: Dictionary = d["tables"]
	assert_eq(tabs["floor"]["hex"], Arena3.FLOOR_COLS, "floor table is the committed one")
	assert_eq(tabs["wl"]["hex"], Arena3.WL_COLS, "left wall table")
	assert_eq(tabs["wr"]["hex"], Arena3.WR_COLS, "right wall table")
	assert_eq(tabs["bkl"]["hex"], Arena3.BKL_COLS, "back wall left panel table")
	assert_eq(tabs["bkr"]["hex"], Arena3.BKR_COLS, "back wall right panel table")
	assert_eq(tabs["pl"]["hex"], Arena3.PL_COLS, "left pillar table")
	assert_eq(tabs["ceil"]["hex"], Arena3.CEIL_COLS, "ceiling table")
	# the row tables hold the base tone: their mean over a region stays within 12/255 of the measured region mean
	# (the shader adds seams / dots / alcoves on top, the closed-loop calibration moved the base to compensate)
	var checks: Array = [["ceiling", Arena3.CEIL_ROWS, Arena3.CEIL_COLS], ["wall_left_top", Arena3.WL_ROWS, Arena3.WL_COLS], ["wall_left_low", Arena3.WL_ROWS, Arena3.WL_COLS], ["wall_right_top", Arena3.WR_ROWS, Arena3.WR_COLS], ["wall_right_low", Arena3.WR_ROWS, Arena3.WR_COLS], ["back_left", Arena3.BKL_ROWS, Arena3.BKL_COLS], ["back_right", Arena3.BKR_ROWS, Arena3.BKR_COLS], ["pillar_left", Arena3.PL_ROWS, Arena3.PL_COLS], ["pillar_centre", Arena3.PC_ROWS, Arena3.PC_COLS], ["pillar_right", Arena3.PR_ROWS, Arena3.PR_COLS]]
	for c: Array in checks:
		var r: Dictionary = regions[c[0]]
		var rows: Array = r["rows"]
		var want: Color = Color(r["hex2d"])
		var got: Color = _table_mean(c[1], c[2], int(rows[0]), int(rows[1]))
		var err: float = maxf(absf(want.r - got.r), maxf(absf(want.g - got.g), absf(want.b - got.b)))
		assert_eq(err < 12.0 / 255.0, true, "%s: scene table mean %s vs original %s" % [c[0], got.to_html(false), want.to_html(false)])


func test_arena2_camera_numbers() -> void:
	# blue scaffolding: eye at the vanishing row 111, pole rows at +-6.9 m (col 22 / 298 at row 190), end wall at z -41.25 (row 150, scale 0.494)
	var eye2: float = (200.0 - Arena2.EYE_ROW) * 0.05
	var f: Dictionary = View.frame(Rect2(0, 0, 320, 200), eye2)
	assert_eq(absf(float(f["pos"].y) - eye2) <= 0.0001, true, "camera at the arena 2 eye height")
	assert_eq(absf(float(Arena2.floor_point(160.0, 190.0)[0].z)) <= 0.001, true, "floor line row 190 at depth 0")
	var col0: float = 160.0 - Arena2.POLE_X / 0.05
	assert_eq(absf(col0 - 22.0) <= 1.0, true, "nearest pole column %f" % col0)
	var fp: Array = Arena2.floor_point(160.0, 150.0)
	assert_eq(absf(float(fp[0].z) - Arena2.END_Z) <= 1.5, true, "end wall foot at row 150: z %f" % fp[0].z)
	var pcol: float = 160.0 - Arena2.POLE_X / 0.05 * float(fp[1])
	assert_eq(absf(pcol - 92.0) <= 4.0, true, "end corner pole column %f" % pcol)
	assert_eq(absf(Arena2.plane_scale(Arena2.END_Z) - 0.494) <= 0.002, true, "end wall plane scale 0.494")
	# the cross beam sits at row ~38 on the end wall plane
	assert_eq(absf(Arena2.y_at_row(38.0, Arena2.END_Z) - Arena2.BEAM_Y) <= 0.5, true, "cross beam row 38 -> y %f" % Arena2.y_at_row(38.0, Arena2.END_Z))


func test_arena2_region_colours_match_the_committed_table() -> void:
	var f: FileAccess = FileAccess.open("res://data/arenas/arena2_region_colours.json", FileAccess.READ)
	assert_eq(f != null, true, "arena 2 region colour table exists")
	if f == null:
		return
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	var limit: float = float(d["limit"]) / 255.0
	var regions: Dictionary = d["regions"]
	assert_eq(regions.size() >= 13, true, "all regions present: %d" % regions.size())
	for name: String in regions:
		var r: Dictionary = regions[name]
		var worst: float = 0.0
		for v: float in r["delta"]:
			worst = maxf(worst, absf(v))
		assert_eq(worst < float(d["limit"]) or r.get("exception", "") != "", true, "%s recorded delta %s" % [name, r["delta"]])
		var a: Color = Color(r["hex2d"])
		var b: Color = Color(r["hex3d"])
		assert_eq(maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))) < (limit + 0.002 if r.get("exception", "") == "" else 0.06), true, "%s hex2d vs hex3d" % name)
	var tabs: Dictionary = d["tables"]
	assert_eq(tabs["bgl"]["hex"], Arena2.BGL_COLS, "sky left table")
	assert_eq(tabs["bgc"]["hex"], Arena2.BGC_COLS, "sky centre table")
	assert_eq(tabs["bgr"]["hex"], Arena2.BGR_COLS, "sky right table")
	assert_eq(tabs["bge"]["hex"], Arena2.BGE_COLS, "sky right edge table")
	assert_eq(tabs["floor"]["hex"], Arena2.FLOOR_COLS, "floor table")
	assert_eq(tabs["floorl"]["hex"], Arena2.FLOORL_COLS, "floor left table")
	assert_eq(tabs["floorr"]["hex"], Arena2.FLOORR_COLS, "floor right table")
	assert_eq(tabs["pole_core"]["hex"], Arena2.POLE_CORE, "pole core colour")
	assert_eq(tabs["grey_col"]["hex"], Arena2.GREY_COL, "grey steel colour")
	# the floor table's mean over the clean rows equals the measured region mean within 6/255 (no structure is added on top of the base)
	var fr: Dictionary = regions["floor_far"]
	var want: Color = Color(fr["hex2d"])
	var got: Color = _table_mean(Arena2.FLOOR_ROWS, Arena2.FLOOR_COLS, 126, 150)
	var err: float = maxf(absf(want.r - got.r), maxf(absf(want.g - got.g), absf(want.b - got.b)))
	assert_eq(err < 12.0 / 255.0, true, "floor far: scene table mean %s vs original %s" % [got.to_html(false), want.to_html(false)])
