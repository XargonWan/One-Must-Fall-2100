## Dev tool: Jaguar (or any HAR) idle pose with HAR materials off/on, same renderer/camera as the fight, over a dark
## and a light arena-like background. Needs a display:
##   godot --path . --display-driver wayland -s tools/dev/materials_shot.gd -- --har=jaguar --pilots=2,5,8 --out=/abs/dir
## Writes <out>/mat_<har>_p<pilot>_<dark|light>_<off|on>.png (full body) and ..._close_... (8x arm/shoulder joints).
extends SceneTree

const BG: Dictionary = {"dark": Color(0.07, 0.07, 0.09), "light": Color(0.58, 0.60, 0.63)}
var har: String = "jaguar"
var pilots: PackedStringArray = ["2"]
var out_dir: String = ""
var close_rect: Rect2i = Rect2i(132, 70, 56, 30)  # logical 320x200 units; --close=x,y,w,h
var view: HarView3D


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--har="):
			har = a.substr(6)
		elif a.begins_with("--pilots="):
			pilots = a.substr(9).split(",")
		elif a.begins_with("--close="):
			var c: PackedStringArray = a.substr(8).split(",")
			close_rect = Rect2i(int(c[0]), int(c[1]), int(c[2]), int(c[3]))
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
	_run.call_deferred()


func _render(pilot: int, on: int, bg: String) -> Image:
	HarMaterials.set_override(on)
	var cols: Array = MatchSetup.pilot_info(pilot)
	var sc: SpriteCache = SpriteCache.new()
	var cc: Array = [int(cols[3]) % 16, int(cols[4]) % 16, int(cols[5]) % 16]
	sc.setup(PackedColorArray(), SpriteCache.load_altpal(), [cc, cc])
	if view != null:
		view.viewport.get_parent().remove_child(view.viewport)
	view = HarView3D.new()
	view.setup(root, [har, har], sc.base_palette, "")
	view.blend_enabled = false
	var lib: Dictionary = view.poses[0]
	var fr: Array = (lib["11"] as Dictionary).keys()
	fr.sort_custom(func(a: String, b: String) -> bool: return int(a) < int(b))
	var g: Array = HarView3D.pose_globals(view.skeletons[0], view._rest[0], lib["11"][fr[0]])
	view.models[0].visible = true
	view.models[1].visible = false
	view.models[0].position = Vector3(0.0, 2.5, 0.0)
	view.models[0].basis = HarView3D.view_basis(view.yaws[0], true)
	HarView3D.set_globals(view.skeletons[0], g)
	for i: int in 4:
		await process_frame
	var img: Image = view.viewport.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var base: Image = Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	base.fill(BG[bg])
	base.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
	return base


func _run() -> void:
	for p: String in pilots:
		for bg: String in BG:
			for on: int in 2:
				var img: Image = await _render(int(p), on, bg)
				var s: int = img.get_width() / 320
				var tag: String = "%s_p%s_%s_%s" % [har, p, bg, "on" if on == 1 else "off"]
				img.get_region(Rect2i(int(160 - 55) * s, 50 * s, 110 * s, 120 * s)).save_png("%s/mat_%s.png" % [out_dir, tag])
				var cl: Image = img.get_region(Rect2i(close_rect.position * s, close_rect.size * s))
				cl.resize(cl.get_width() * 2, cl.get_height() * 2, Image.INTERPOLATE_NEAREST)
				cl.save_png("%s/mat_close_%s.png" % [out_dir, tag])
	quit()
