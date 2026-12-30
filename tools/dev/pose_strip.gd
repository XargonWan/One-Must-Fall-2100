## Dev tool: in-game renderer frame strips of a HAR's pose library (same HarView3D, shader, camera, yaw and
## mirroring as the fight). Per move: row 1 = every frame facing right (P1), row 2 = the 50% blend from each
## frame to the next (what the in-game pose blending shows between sprites: catches flips/popping),
## row 3 = facing left (P2, mirrored). Needs a display (wayland), not headless:
##   godot --path . --display-driver wayland -s tools/dev/pose_strip.gd -- --har=jaguar --moves=11,10 --out=/abs/dir [--yaw-add=180]
extends SceneTree

const CROP: Vector2i = Vector2i(110, 120) # sprite px around the ground point (x centre, feet at 100)

var view: HarView3D
var har: String = "jaguar"
var moves: PackedStringArray = []
var out_dir: String = ""
var colors: Array = []  # --colors=a,b,c: ALTPALS ids (primary, secondary, tertiary); empty = grey ramps like before
var yaw_add: float = 0.0  # --yaw-add=deg: extra model yaw (e.g. 180 = 3/4 back view) to check limbs hidden by the fight camera


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--har="):
			har = a.substr(6)
		elif a.begins_with("--moves="):
			moves = a.substr(8).split(",")
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--yaw-add="):
			yaw_add = float(a.substr(10))
		elif a.begins_with("--colors="):
			for c: String in a.substr(9).split(","):
				colors.append(int(c))
	var pal: PackedColorArray = PackedColorArray()
	if colors.size() == 3:
		var sc: SpriteCache = SpriteCache.new()
		sc.setup(PackedColorArray(), SpriteCache.load_altpal(), [colors, colors])
		pal = sc.base_palette
	view = HarView3D.new()
	view.setup(root, [har, har], pal, "")
	view.blend_enabled = false
	_run.call_deferred()


func _shot(i: int, x: float, face_right: bool, g: Array) -> Image:
	view.models[i].visible = true
	view.models[1 - i].visible = false
	view.models[i].position = Vector3((x - 160.0) * HarView3D.PX, (200.0 - 150.0) * HarView3D.PX, 0.0)
	view.models[i].basis = HarView3D.view_basis(view.yaws[i] + yaw_add, face_right)
	HarView3D.set_globals(view.skeletons[i], g)
	await process_frame
	await process_frame
	await process_frame
	var img: Image = view.viewport.get_texture().get_image()
	var s: int = img.get_width() / 320
	return img.get_region(Rect2i(int((x - CROP.x / 2.0) * s), (150 - 100) * s, CROP.x * s, CROP.y * s))


func _run() -> void:
	var lib: Dictionary = view.poses[0]
	var sk: Skeleton3D = view.skeletons[0]
	var rest: Array = view._rest[0]
	for m: String in moves:
		if not lib.has(m):
			continue
		var fr: Array = (lib[m] as Dictionary).keys()
		fr.sort_custom(func(a: String, b: String) -> bool: return int(a) < int(b))
		var g: Array = []
		for f: String in fr:
			g.append(HarView3D.pose_globals(sk, rest, lib[m][f]))
		var rows: Array = [[], [], []]
		for k: int in fr.size():
			rows[0].append(await _shot(0, 160.0, true, g[k]))
			var nxt: Array = g[(k + 1) % fr.size()]
			rows[1].append(await _shot(0, 160.0, true, HarView3D.blend_globals(g[k], nxt, 0.5, sk)))
			rows[2].append(await _shot(0, 160.0, false, g[k]))
		var tw: int = (rows[0][0] as Image).get_width()
		var th: int = (rows[0][0] as Image).get_height()
		var sheet: Image = Image.create(tw * fr.size(), th * 3, false, Image.FORMAT_RGBA8)
		sheet.fill(Color(0.14, 0.14, 0.16))
		for r: int in 3:
			for k: int in fr.size():
				var t: Image = rows[r][k]
				t.convert(Image.FORMAT_RGBA8)
				sheet.blend_rect(t, Rect2i(Vector2i.ZERO, t.get_size()), Vector2i(k * tw, r * th))
		sheet.save_png("%s/strip_%s_m%s.png" % [out_dir, har, m])
		print("strip m", m, " frames ", fr)
	quit()
