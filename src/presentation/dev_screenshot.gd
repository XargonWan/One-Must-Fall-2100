## Dev helper autoload: `-- --shot=/abs/path.png [--shot-frames=N] [--shot-key=action,...]`
## renders N frames, optionally presses actions, saves the viewport image and quits.
## Used for automated art-direction comparison screenshots.
extends Node

var _path: String = ""
var _frames: int = 30
var _keys: PackedStringArray = []
var _n: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_path = a.substr(7)
		elif a.begins_with("--shot-frames="):
			_frames = int(a.substr(14))
		elif a.begins_with("--shot-key="):
			_keys = a.substr(11).split(",")
	set_process(_path != "")


func _process(_d: float) -> void:
	_n += 1
	if _n == 5:
		for k: String in _keys:
			var ev: InputEventAction = InputEventAction.new()
			ev.action = k
			ev.pressed = true
			Input.parse_input_event(ev)
	if _n >= _frames:
		get_viewport().get_texture().get_image().save_png(_path)
		print("shot saved ", _path)
		get_tree().quit()
