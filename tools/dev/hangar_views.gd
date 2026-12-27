## Dev tool: renders ONE HAR exactly like the hangar console turntable (MECHLAB anim 15+har, T-pose, 18 deg yaw
## steps) and the repair bay (VS.BK anim 5: front view, arms lowered), through the production HarStage3D
## (set_har / turntable_draw_rect / set_repair_pose), for tools/comparison/hangar_overlay.py. Needs a display:
##   godot --path . --display-driver wayland -s tools/dev/hangar_views.gd -- --har=jaguar \
##       --box=95,7,121,83 --views=0,3,5,10,15 --out=/abs/dir [--sign=1] [--arm=48]
## --box = union of the sprite rects of MECHLAB anim 15+har (what mechlab.gd `_turntable_rect` returns).
## Writes per view: tt<v>_grey.png (grey shade ramp), tt<v>_ch.png (P red / S green / T blue, unlit, for paint-channel
## masks), rep_grey.png / rep_ch.png, and meta.json {tdr: [x,y,w,h] logical draw rect of the 720x720 turntable texture}.
extends SceneTree

var har: String = "jaguar"
var box: Rect2 = Rect2(95, 7, 121, 83)
var views: PackedInt32Array = [0, 3, 5, 10, 15]
var out_dir: String = "/tmp/hangar_views"
var sign_: float = 1.0
var arm: float = 48.0
var fore: bool = false
var fore_out: float = NAN
var blade: float = NAN
var wing: float = NAN
var adj: Dictionary = {}
var arm_len: float = 1.0


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--har="):
			har = a.substr(6)
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--sign="):
			sign_ = float(a.substr(7))
		elif a == "--fore":
			fore = true
		elif a.begins_with("--fout="):
			fore_out = float(a.substr(7))
		elif a.begins_with("--adj="): # JSON {bone: {offset, scale, hide}} overriding HarStage3D.REPAIR_PART_ADJ
			adj = JSON.parse_string(a.substr(6))
		elif a.begins_with("--armlen="):
			arm_len = float(a.substr(9))
		elif a.begins_with("--wing="):
			wing = float(a.substr(7))
		elif a.begins_with("--blade="):
			blade = float(a.substr(8))
		elif a.begins_with("--arm="):
			arm = float(a.substr(6))
		elif a.begins_with("--box="):
			var p: PackedStringArray = a.substr(6).split(",")
			box = Rect2(float(p[0]), float(p[1]), float(p[2]), float(p[3]))
		elif a.begins_with("--views="):
			views = PackedInt32Array(Array(a.substr(8).split(",")).map(func(s: String) -> int: return int(s)))
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


## 48-entry ramp for HarStage3D.set_har: `grey` = neutral shades, else P red / S green / T blue.
static func ramp(grey: bool) -> PackedColorArray:
	var r: PackedColorArray = PackedColorArray()
	for i: int in 48:
		var s: float = 0.15 + 0.85 * float(i % 16) / 15.0
		var ch: int = i / 16
		if grey:
			r.append(Color(s, s, s))
		else:
			r.append(Color(s if ch == 0 else 0.0, s if ch == 1 else 0.0, s if ch == 2 else 0.0))
	return r


func _grab(st: HarStage3D, lit: bool) -> Image:
	for l: Node in st.find_children("*", "DirectionalLight3D", true, false):
		(l as DirectionalLight3D).visible = lit
	for w: Node in st.find_children("*", "WorldEnvironment", true, false):
		var e: Environment = (w as WorldEnvironment).environment
		e.ambient_light_energy = 0.35 if lit else 1.0
	for i: int in 5:
		await process_frame
	var img: Image = st.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


func _make(grey: bool, repair: bool) -> HarStage3D:
	var st: HarStage3D = HarStage3D.new()
	st.spin = not repair
	if repair:
		st.size = Vector2i(1280, 720) # wider than the game's 640x720 so lowered arms are not clipped (same scale)
	root.add_child(st)
	var id: int = MatchSetup.HAR_NAMES.find(har.to_upper())
	if id < 0:
		for k: int in MatchSetup.HAR_NAMES.size():
			if String(MatchSetup.HAR_NAMES[k]).to_lower() == har:
				id = k
	st.set_har(id, [0, 0, 0], false, ramp(grey))
	if repair:
		st.set_repair_pose(arm, fore, fore_out, blade, adj, wing, arm_len)
	else:
		# the hangar spins the model at its library yaw; the MECHLAB frame 0 is the pure FRONT view
		st._model.basis = HarView3D.view_basis(90.0, true)
		st._setup_turntable()
		var m: Dictionary = HarStage3D.turntable_metrics(HarStage3D.rest_points(st._model))
		var ax: Vector2 = m["axis"]
		st._model.position = Vector3(0.0, -float(m["foot"]), 0.0) - st._model.basis * Vector3(ax.x, 0.0, ax.y)
		if st._platform != null:
			st._platform.visible = false
	if st._blob != null:
		st._blob.visible = false
	return st


func _run() -> void:
	var meta: Dictionary = {}
	for grey: bool in [true, false]:
		var tag: String = "grey" if grey else "ch"
		var st: HarStage3D = _make(grey, false)
		var tdr: Rect2 = st.turntable_draw_rect(box)
		meta["tdr"] = [tdr.position.x, tdr.position.y, tdr.size.x, tdr.size.y]
		meta["tt_ext"] = st._tt_ext # viewport ortho size (world units): calibrated rect side = tt_ext / hull_s
		for v: int in views:
			st.view_manual = true
			st._view_yaw = sign_ * float(v) * 18.0
			var img: Image = await _grab(st, grey)
			img.save_png("%s/tt%02d_%s.png" % [out_dir, v, tag])
		st.queue_free()
		await process_frame
		var rs: HarStage3D = _make(grey, true)
		var img2: Image = await _grab(rs, grey)
		img2.save_png("%s/rep_%s.png" % [out_dir, tag])
		meta["rep_size"] = [img2.get_width(), img2.get_height()]
		meta["rep_cam_size"] = rs._cam.size # world units across the 720 px height of the repair render
		rs.queue_free()
		await process_frame
	meta["sign"] = sign_
	meta["arm"] = arm
	var f: FileAccess = FileAccess.open(out_dir + "/meta.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(meta))
	f.close()
	print("hangar_views ", har, " -> ", out_dir)
	quit()
