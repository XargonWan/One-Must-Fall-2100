## Dev helper autoload: `-- --shot=/abs/path.png [--shot-frames=N] [--shot-key=action,...]`
## renders N frames, optionally presses actions, saves the viewport image and quits.
## `--shot-seq=F:action,F:action` presses each action at frame F (scripted menu flows).
## Used for automated art-direction comparison screenshots.
## `--dev-keys=F:action:H,...` holds each action H frames from frame F (walk, crouch, directions+buttons) and works
## without --shot (movie captures: `--write-movie out.avi --fixed-fps 30 --quit-after N`, docs/comparison/RUNNING_ORIGINAL.md).
extends Node

var _path: String = ""
var _frames: int = 30
var _seq: Array = [] # [frame, action]
var _release: PackedStringArray = []
var _n: int = 0
var _hold: Array = [] # [frame, action, frames held]
var _win: Vector2i = Vector2i.ZERO # dev --window-size=WxH


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_path = a.substr(7)
		elif a.begins_with("--shot-frames="):
			_frames = int(a.substr(14))
		elif a.begins_with("--shot-key="):
			for k: String in a.substr(11).split(","):
				_seq.append([5, k])
		elif a.begins_with("--window-size="):
			var wh: PackedStringArray = a.substr(14).split("x")
			if wh.size() == 2:
				_win = Vector2i(int(wh[0]), int(wh[1]))
		elif a.begins_with("--shot-seq="):
			for e: String in a.substr(11).split(","):
				var p: PackedStringArray = e.split(":")
				if p.size() == 2:
					_seq.append([int(p[0]), p[1]])
		elif a.begins_with("--dev-keys="):
			for e2: String in a.substr(11).split(","):
				var q: PackedStringArray = e2.split(":")
				if q.size() >= 2:
					_hold.append([int(q[0]), q[1], int(q[2]) if q.size() > 2 else 2])
	set_process(_path != "" or not _hold.is_empty())


func _send(action: String, pressed: bool) -> void:
	var ev: InputEventAction = InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _process(_d: float) -> void:
	_n += 1
	# the compositor/settings may resize the window after start: keep forcing it for a while
	if _win != Vector2i.ZERO and get_window().size != _win and _n < _frames - 5:
		get_window().mode = Window.MODE_WINDOWED
		get_window().min_size = Vector2i.ONE
		get_window().size = _win
	for k: String in _release:
		_send(k, false)
	_release = []
	for h: Array in _hold:
		if h[0] == _n:
			_send(h[1], true)
		elif h[0] + h[2] == _n:
			_send(h[1], false)
	for e: Array in _seq:
		if e[0] == _n:
			_send(e[1], true)
			_release.append(e[1])
	if _path != "" and _n >= _frames:
		get_viewport().get_texture().get_image().save_png(_path)
		print("shot saved ", _path)
		get_tree().quit()
