## Dev tool: HAR idle pose (frame 0) from above (640x400 newsroom-like shot) and from the front (220x150 px
## view, 4x). Same HarView3D/shader as the fight, only the camera differs. Needs a display (wayland):
##   godot --path . -s tools/dev/har_topdown.gd -- --har=nova --move=11 --colors=2 --out=/abs/dir
extends SceneTree

var view: HarView3D
var har: String = "nova"
var move: String = "11"
var out_dir: String = ""
var colors: Array = []


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--har="):
			har = a.substr(6)
		elif a.begins_with("--move="):
			move = a.substr(7)
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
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


func _grab(bg: Color) -> Image:
	for i: int in 4:
		await process_frame
	var img: Image = view.viewport.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var out: Image = Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	out.fill(bg)
	out.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
	return out


func _run() -> void:
	var lib: Dictionary = view.poses[0]
	var sk: Skeleton3D = view.skeletons[0]
	var m: String = move if lib.has(move) else str((lib.keys() as Array)[0])
	var fr: Array = (lib[m] as Dictionary).keys()
	fr.sort_custom(func(a: String, b: String) -> bool: return int(a) < int(b))
	HarView3D.set_globals(sk, HarView3D.pose_globals(sk, view._rest[0], lib[m][fr[0]]))
	view.models[1].visible = false
	view.models[0].visible = true
	view.models[0].position = Vector3.ZERO
	var bg: Color = Color("#101840")
	var cam: Camera3D = view.camera
	# (a) top-down: perspective, pitch 78 deg, body faces right (as in the fight)
	view.models[0].basis = HarView3D.view_basis(view.yaws[0], true)
	view.viewport.size = Vector2i(640, 400)
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 40.0
	cam.near = 0.1
	var look: Vector3 = Vector3(0, 3.0, 0)
	var pitch: float = deg_to_rad(78.0)
	var dist: float = 9.0
	cam.position = look + Vector3(0, sin(pitch), cos(pitch)) * dist
	cam.look_at(look, Vector3.UP)
	(await _grab(bg)).save_png("%s/%s_top.png" % [out_dir, har])
	# (b) front: ortho, yaw 0 pitch 0, 220x150 sprite px at 4x
	view.models[0].basis = HarView3D.view_basis(view.yaws[0], true).rotated(Vector3.UP, deg_to_rad(-90.0))
	view.viewport.size = Vector2i(880, 600)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 150 * HarView3D.PX
	cam.position = Vector3(0, 75 * HarView3D.PX, 40)
	cam.rotation = Vector3.ZERO
	(await _grab(Color.BLACK)).save_png("%s/%s_front.png" % [out_dir, har])
	print("done move ", m, " frame ", fr[0])
	quit()
