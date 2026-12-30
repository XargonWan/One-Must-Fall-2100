## Minimal headless test runner (no external addon):
##   godot --headless --path . -s tests/unit/test_runner.gd
extends SceneTree

var _failures: int = 0
var _count: int = 0


func _init() -> void:
	TournamentRun.save_dir = "user://test_runner_saves/" # tests never touch the player's real saves
	var dir: DirAccess = DirAccess.open("res://tests/unit")
	var files: PackedStringArray = []
	for f: String in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd") and f != "test_runner.gd":
			files.append(f)
	files.sort()
	for a: String in OS.get_cmdline_user_args(): # `-- --only=test_touch_controls` runs one file (CI gate)
		if a.begins_with("--only="):
			var only: String = a.get_slice("=", 1) + ".gd"
			files = PackedStringArray(Array(files).filter(func(f: String) -> bool: return f == only))
			if files.is_empty():
				printerr("no test file ", only)
				quit(1)
				return
	for f: String in files:
		var script: GDScript = load("res://tests/unit/" + f)
		var t: RefCounted = script.new()
		for m: Dictionary in script.get_script_method_list():
			var name: String = m["name"]
			if name.begins_with("test_"):
				_count += 1
				t.set("failed", false)
				_reset_static_state()
				t.call(name)
				if t.get("failed"):
					_failures += 1
					printerr("FAIL ", f, "::", name, " ", t.get("message"))
				else:
					print("ok   ", f, "::", name)
	print("%d tests, %d failures" % [_count, _failures])
	quit(1 if _failures > 0 else 0)


## Tests must not leak static state: back to the 2D-arena camera defaults before every test.
func _reset_static_state() -> void:
	var cam: GDScript = load("res://src/presentation/dyn_camera.gd")
	cam.extra_x = 0.0
	cam.min_zoom = 1.0
	cam.win_half_x = 160.0
	cam.hard_framing = true
