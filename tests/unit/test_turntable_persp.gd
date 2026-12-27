extends TestBase

## The original MECHLAB turntable has slight perspective (docs/comparison/KATANA_DETAILS.md, "Turntable perspective"):
## the comparison tools default to the fitted pinhole (D=500 px, principal row 30) and keep --ortho.

func _txt(path: String) -> String:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	assert_true(f != null, path + " readable")
	return "" if f == null else f.get_as_text()


func test_tools_default_to_perspective_and_keep_ortho() -> void:
	for p: String in ["res://tools/blender/mechlab_render.py", "res://tools/comparison/parts_overlay.py",
			"res://tools/comparison/har_chan_metric.py"]:
		var t: String = _txt(p)
		assert_true(t.find("PERSP_D, PERSP_Y = 500.0, 30.0") >= 0, p + " fitted default 500/30")
		assert_true(t.find("--ortho") >= 0, p + " keeps --ortho")
	assert_true(_txt("res://tools/blender/mechlab_render.py").find("--persp") >= 0, "mechlab_render has --persp")
	assert_true(_txt("res://tools/comparison/parts_overlay.py").find("--persp") >= 0, "parts_overlay has --persp")
