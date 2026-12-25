## Dev tool: in-game renderer views of a HAR (same HarView3D + shader + palette path as the fight): one pose-library
## frame seen from several yaws. Not headless (needs wayland):
##   godot --path . --display-driver wayland -s tools/dev/har_views.gd -- --har=pyros --move=11 --frame=0 \
##       [--yaws=90,45,0,180] [--pilot=N] [--out=/abs/file.png]
## yaw 0 = side profile, 45 = the fight's three-quarter view, 90 = front, 180 = back.
extends SceneTree

var har: String = "pyros"
var move: String = "11"
var frame: String = "0"
var yaws: PackedFloat32Array = [90.0, 45.0, 0.0, 180.0]
var pilot: int = 0
var out_file: String = "/tmp/har_views.png"
var view: HarView3D


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--har="):
			har = a.substr(6)
		elif a.begins_with("--move="):
			move = a.substr(7)
		elif a.begins_with("--frame="):
			frame = a.substr(8)
		elif a.begins_with("--pilot="):
			pilot = int(a.substr(8))
		elif a.begins_with("--out="):
			out_file = a.substr(6)
		elif a.begins_with("--yaws="):
			yaws = PackedFloat32Array(Array(a.substr(7).split(",")).map(func(s: String) -> float: return float(s)))
	var info: Array = MatchSetup.PILOT_INFO[pilot]
	var cols: Array = [info[3], info[4], info[5]].map(func(c: Variant) -> int: return int(c) if int(c) > 16 else posmod(int(c), 16))
	var sc: SpriteCache = SpriteCache.new()
	sc.setup(PackedColorArray(), SpriteCache.load_altpal(), [cols, cols])
	view = HarView3D.new()
	view.setup(root, [har, har], sc.base_palette, "")
	view.blend_enabled = false
	_run.call_deferred()


func _run() -> void:
	var lib: Dictionary = view.poses[0]
	var sk: Skeleton3D = view.skeletons[0]
	var g: Array = HarView3D.pose_globals(sk, view._rest[0], lib[move][frame])
	view.models[1].visible = false
	view.models[0].visible = true
	var tiles: Array[Image] = []
	for y: float in yaws:
		view.models[0].position = Vector3(0.0, (200.0 - 150.0) * HarView3D.PX, 0.0)
		view.models[0].basis = HarView3D.view_basis(y, true)
		HarView3D.set_globals(sk, g)
		for i: int in 4:
			await process_frame
		var img: Image = view.viewport.get_texture().get_image()
		var s: int = img.get_width() / 320
		tiles.append(img.get_region(Rect2i(int((160 - 55) * s), 20 * s, 110 * s, 130 * s)))
	var tw: int = tiles[0].get_width()
	var sheet: Image = Image.create(tw * tiles.size(), tiles[0].get_height(), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.14, 0.14, 0.16))
	for k: int in tiles.size():
		var t: Image = tiles[k]
		t.convert(Image.FORMAT_RGBA8)
		sheet.blend_rect(t, Rect2i(Vector2i.ZERO, t.get_size()), Vector2i(k * tw, 0))
	sheet.save_png(out_file)
	print("views ", out_file)
	quit()
