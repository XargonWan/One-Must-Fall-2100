## Dev helper autoload: `-- --shot=/abs/path.png [--shot-frames=N] [--shot-key=action,...]`
## renders N frames, optionally presses actions, saves the viewport image and quits.
## `--shot-seq=F:action,F:action` presses each action at frame F (scripted menu flows).
## Used for automated art-direction comparison screenshots.
extends Node

var _path: String = ""
var _frames: int = 30
var _seq: Array = [] # [frame, action]
var _release: PackedStringArray = []
var _n: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_path = a.substr(7)
		elif a.begins_with("--shot-frames="):
			_frames = int(a.substr(14))
		elif a.begins_with("--shot-key="):
			for k: String in a.substr(11).split(","):
				_seq.append([5, k])
		elif a.begins_with("--shot-seq="):
			for e: String in a.substr(11).split(","):
				var p: PackedStringArray = e.split(":")
				if p.size() == 2:
					_seq.append([int(p[0]), p[1]])
	set_process(_path != "")


func _send(action: String, pressed: bool) -> void:
	var ev: InputEventAction = InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _process(_d: float) -> void:
	_n += 1
	for k: String in _release:
		_send(k, false)
	_release = []
	for e: Array in _seq:
		if e[0] == _n:
			_send(e[1], true)
			_release.append(e[1])
	if _n >= _frames:
		get_viewport().get_texture().get_image().save_png(_path)
		print("shot saved ", _path)
		get_tree().quit()
