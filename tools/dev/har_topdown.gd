## Dev tool: HAR idle pose (frame 0) from above (640x400 newsroom-like shot) and from the front (220x150 px
## view, 4x). Same HarView3D/shader as the fight, only the camera differs. Needs a display (wayland):
##   godot --path . -s tools/dev/har_topdown.gd -- --har=nova --move=11 --colors=0,1,2 --out=/abs/dir
extends SceneTree

var view: HarView3D
var har: String = "nova"
var move: String = "11"
var out_dir: String = ""
var colors: Array = [0, 1, 2]  # ALTPALS ids: blue body, red, teal trim
var top_yaw: float = -90.0
var front_yaw: float = -90.0
var top_pitch: float = 55.0
var front_y: float = 0.5
var front_dist: float = 4.0
var front_pitch: float = 0.0  # --frontpitch=<deg>: camera elevation for the front view (0 = level)
var tag: String = ""
var frame_id: String = "0"
var top_fov: float = 40.0
var top_dist: float = 9.0
var top_y: float = 3.0
var front_fov: float = 40.0
var head_only: bool = false  # --headonly=1: collapse every bone except head/neck (head comparison renders)
var arms_deg: float = 0.0  # >0 with --move=rest: swing arms down by this angle about the shoulder (neutral hanging pose)


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--har="):
			har = a.substr(6)
		elif a.begins_with("--move="):
			move = a.substr(7)
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--topyaw="):
			top_yaw = float(a.substr(9))
		elif a.begins_with("--frontyaw="):
			front_yaw = float(a.substr(11))
		elif a.begins_with("--toppitch="):
			top_pitch = float(a.substr(11))
		elif a.begins_with("--fronty="):
			front_y = float(a.substr(9))
		elif a.begins_with("--frontpitch="):
			front_pitch = float(a.substr(13))
		elif a.begins_with("--frontdist="):
			front_dist = float(a.substr(12))
		elif a.begins_with("--arms="):
			arms_deg = float(a.substr(7))
		elif a.begins_with("--frontfov="):
			front_fov = float(a.substr(11))
		elif a.begins_with("--frame="):
			frame_id = a.substr(8)
		elif a.begins_with("--topfov="):
			top_fov = float(a.substr(9))
		elif a.begins_with("--topdist="):
			top_dist = float(a.substr(10))
		elif a.begins_with("--topy="):
			top_y = float(a.substr(7))
		elif a.begins_with("--headonly="):
			head_only = a.substr(11) == "1"
		elif a.begins_with("--headpitch="):
			top_pitch = float(a.substr(12))
		elif a.begins_with("--headyaw="):
			top_yaw = float(a.substr(10))
		elif a.begins_with("--headdist="):
			top_dist = float(a.substr(11))
		elif a.begins_with("--headfov="):
			top_fov = float(a.substr(10))
		elif a.begins_with("--tag="):
			tag = a.substr(6)
		elif a.begins_with("--colors="):
			colors = []  # replace the default list, do not append to it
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
	if move == "rest":
		# turntable T-pose (rest) with optional arm swing: no library frame involved
		var g: Array = (view._rest[0] as Array).duplicate()
		for side: String in ["l", "r"]:
			var piv: Vector3 = g[sk.find_bone("upperarm_" + side)].origin
			var sgn: float = 1.0 if side == "l" else -1.0
			var rot: Basis = Basis(Vector3(1, 0, 0), deg_to_rad(arms_deg) * sgn)
			for bn: String in ["upperarm_", "forearm_", "hand_"]:
				var bi: int = sk.find_bone(bn + side)
				var t: Transform3D = g[bi]
				g[bi] = Transform3D(rot * t.basis, rot * (t.origin - piv) + piv)
		HarView3D.set_globals(sk, g)
	else:
		var fr: Array = (lib[m] as Dictionary).keys()
		fr.sort_custom(func(a: String, b: String) -> bool: return int(a) < int(b))
		if not (lib[m] as Dictionary).has(frame_id):
			frame_id = fr[0]
		var pg: Array = HarView3D.pose_globals(sk, view._rest[0], lib[m][frame_id])
		if head_only:
			for bi: int in sk.get_bone_count():
				if not (sk.get_bone_name(bi) in ["head", "neck"]):
					var t: Transform3D = pg[bi]
					pg[bi] = Transform3D(Basis().scaled(Vector3.ONE * 0.0001), t.origin)
		HarView3D.set_globals(sk, pg)
	view.models[1].visible = false
	view.models[0].visible = true
	view.models[0].position = Vector3.ZERO
	var bg: Color = Color("#101840")
	var cam: Camera3D = view.camera
	# (a) top-down: perspective, pitch 78 deg, yaw via --topyaw
	view.models[0].basis = Basis(Vector3.UP, deg_to_rad(top_yaw))
	view.viewport.size = Vector2i(640, 400)
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = top_fov
	cam.near = 0.1
	var look: Vector3 = Vector3(0, top_y, 0)
	var pitch: float = deg_to_rad(top_pitch)
	var dist: float = top_dist
	cam.position = look + Vector3(0, sin(pitch), cos(pitch)) * dist
	cam.look_at(look, Vector3.UP)
	(await _grab(bg)).save_png("%s/%s%s_top.png" % [out_dir, har, tag])
	# (b) front: perspective close-up of torso+head, 440x300
	view.models[0].basis = Basis(Vector3.UP, deg_to_rad(front_yaw))
	view.viewport.size = Vector2i(440, 300)
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = front_fov
	if front_pitch != 0.0:
		var fl := Vector3(0, front_y, 0)
		var fp := deg_to_rad(front_pitch)
		cam.position = fl + Vector3(0, sin(fp), cos(fp)) * front_dist
		cam.look_at(fl, Vector3.UP)
	else:
		cam.position = Vector3(0, front_y, front_dist)
		cam.rotation = Vector3.ZERO
	(await _grab(Color.BLACK)).save_png("%s/%s%s_front.png" % [out_dir, har, tag])
	print("done move ", m, " frame ", frame_id)
	quit()
