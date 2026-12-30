## Dev tool: lowest opaque pixel of every pose frame (sprite px below the ground point, same camera as the fight)
## to check the ground contact of a HAR. Writes <out>/ground_<har>.json {move: {frame: bottom_px}}.
##   godot --path . --display-driver wayland -s tools/dev/pose_ground.gd -- --har=pyros --out=/abs/dir [--moves=11,10] [--left]
extends SceneTree

var view: HarView3D
var har: String = "pyros"
var moves: PackedStringArray = []
var out_dir: String = ""
var dump: bool = false
var facing_right: bool = true


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--har="):
			har = a.substr(6)
		elif a.begins_with("--moves="):
			moves = a.substr(8).split(",")
		elif a == "--dump":
			dump = true
		elif a == "--left":
			facing_right = false
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
	var sc: SpriteCache = SpriteCache.new()
	sc.setup(PackedColorArray(), SpriteCache.load_altpal(), [[16, 16, 16], [16, 16, 16]])
	view = HarView3D.new()
	view.setup(root, [har, har], sc.base_palette, "")
	view.blend_enabled = false
	_run.call_deferred()


func _run() -> void:
	var lib: Dictionary = view.poses[0]
	var sk: Skeleton3D = view.skeletons[0]
	var rest: Array = view._rest[0]
	var m: Node3D = view.models[0]
	view.models[1].visible = false
	var res: Dictionary = {}
	var keys: Array = lib.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(a) < int(b))
	for mv: String in keys:
		if not moves.is_empty() and not moves.has(mv):
			continue
		res[mv] = {}
		for f: String in (lib[mv] as Dictionary).keys():
			m.visible = true
			m.position = Vector3(0.0, (200.0 - 150.0) * HarView3D.PX, 0.0)
			m.basis = HarView3D.view_basis(view.yaws[0], facing_right)
			HarView3D.set_globals(sk, HarView3D.pose_globals(sk, rest, lib[mv][f]))
			await process_frame
			await process_frame
			var img: Image = view.viewport.get_texture().get_image()
			var s: int = img.get_width() / 320
			if dump:
				img.get_region(Rect2i(int((160.0 - 55.0) * s), 50 * s, 110 * s, 120 * s)).save_png("%s/m%s_f%s.png" % [out_dir, mv, f])
			var bottom: int = lowest_row(img)
			res[mv][f] = snappedf(float(bottom + 1) / s - 150.0, 0.01)
	var fa: FileAccess = FileAccess.open("%s/ground_%s.json" % [out_dir, har], FileAccess.WRITE)
	fa.store_string(JSON.stringify(res))
	fa.close()
	quit()


static func lowest_row(img: Image) -> int:
	for y: int in range(img.get_height() - 1, -1, -1):
		for x: int in range(img.get_width()):
			if img.get_pixel(x, y).a > 0.5:
				return y
	return -1
