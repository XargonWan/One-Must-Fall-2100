## Dev tool: HAR T-pose (rest) front view with a flat ramp per GAME paint channel: PRIMARY red, SECONDARY green,
## TERTIARY blue (or --pal=owner: dark grey / gold / grey-white). Prints pixels per channel colour as JSON.
## Needs a display:  godot --path . -s tools/dev/har_chan_render.gd -- --har=jaguar [--pal=rgb|owner] --out=/abs/file.png
## Note: the sprite/authoring letters P/S/T are palette index ranges 0x00/0x10/0x20 = game TERTIARY/SECONDARY/PRIMARY.
extends SceneTree

var har: String = "jaguar"
var pal_mode: String = "rgb"
var out: String = ""


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--har="):
			har = a.substr(6)
		elif a.begins_with("--pal="):
			pal_mode = a.substr(6)
		elif a.begins_with("--out="):
			out = a.substr(6)
	var pal: PackedColorArray = PackedColorArray()
	pal.resize(256)
	for i: int in 256:
		pal[i] = Color8(i, i, i)
	# dst 0 tertiary, 1 secondary, 2 primary
	var cols: Array = [Color(0, 0, 1), Color(0, 1, 0), Color(1, 0, 0)]
	if pal_mode == "owner":
		cols = [Color("#c8c8dc"), Color("#d8b030"), Color("#30303c")]
	for p: int in 2:
		for dst: int in 3:
			for k: int in 16:
				var f: float = 0.35 + 0.65 * float(k) / 15.0
				pal[p * 48 + dst * 16 + k] = Color(cols[dst].r * f, cols[dst].g * f, cols[dst].b * f)
	var view: HarView3D = HarView3D.new()
	view.setup(root, [har, har], pal, "")
	view.blend_enabled = false
	_run.call_deferred(view)


func _run(view: HarView3D) -> void:
	var sk: Skeleton3D = view.skeletons[0]
	HarView3D.set_globals(sk, view._rest[0])
	view.models[1].visible = false
	view.models[0].visible = true
	view.models[0].position = Vector3.ZERO
	view.models[0].basis = Basis(Vector3.UP, deg_to_rad(-90.0))
	view.viewport.size = Vector2i(440, 300)
	var cam: Camera3D = view.camera
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 60.0
	cam.near = 0.1
	cam.position = Vector3(0, 1.5, 5.5)
	cam.rotation = Vector3.ZERO
	for i: int in 6:
		await process_frame
	var img: Image = view.viewport.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var n: Array = [0, 0, 0]
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var m: float = maxf(c.r, maxf(c.g, c.b))
			if m < 0.2:
				continue
			if c.r >= 0.8 * m and c.g < 0.5 * m and c.b < 0.5 * m:
				n[0] += 1
			elif c.g >= 0.8 * m and c.r < 0.5 * m and c.b < 0.5 * m:
				n[1] += 1
			elif c.b >= 0.8 * m and c.r < 0.5 * m and c.g < 0.5 * m:
				n[2] += 1
	var bg: Image = Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	bg.fill(Color("#202020"))
	bg.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
	if out != "":
		bg.save_png(out)
	print("CHANPX ", JSON.stringify({"har": har, "primary": n[0], "secondary": n[1], "tertiary": n[2]}))
	quit()
