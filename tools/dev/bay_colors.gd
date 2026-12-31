extends SceneTree
## Dev probe: dumps the VS.BK bay background (git-ignored, scratch) and prints mean colours per region (docs/design/BAY_3D.md).
## godot --headless --path . -s tools/dev/bay_colors.gd -- --out=/abs/dir
func _initialize() -> void:
	var out: String = "/tmp"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	var bk: BkFile = BkFile.load_path(OriginalData.find("VS.BK"))
	var img: Image = bk.background_image(bk.palettes[0])
	img.save_png(out + "/bay_bg.png")
	print("SIZE ", img.get_width(), "x", img.get_height())
	var regions: Dictionary = {
		"wall_top (y 0-40)": Rect2i(0, 0, 320, 40), "wall_mid (y 40-80)": Rect2i(0, 40, 320, 40),
		"upper rail band (y 85-100)": Rect2i(0, 85, 320, 15), "mid wall (y 100-120)": Rect2i(0, 100, 320, 20),
		"lower rail band (y 125-140)": Rect2i(0, 125, 320, 15), "floor near (y 150-200)": Rect2i(0, 150, 320, 50),
		"floor far (y 140-150)": Rect2i(0, 140, 320, 10), "left edge column (x 0-20)": Rect2i(0, 0, 20, 200),
	}
	for k: String in regions:
		var r: Rect2i = regions[k]
		var s: Vector3 = Vector3.ZERO
		var lo: Color = Color.WHITE
		var hi: Color = Color.BLACK
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var c: Color = img.get_pixel(x, y)
				s += Vector3(c.r, c.g, c.b)
				if c.get_luminance() < lo.get_luminance(): lo = c
				if c.get_luminance() > hi.get_luminance(): hi = c
		s /= float(r.get_area())
		print("REGION ", k, " mean=", Color(s.x, s.y, s.z).to_html(false), " dark=", lo.to_html(false), " light=", hi.to_html(false))
	quit()
