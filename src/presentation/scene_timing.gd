## Dev autoload: `-- --log-transitions` prints ms from the last key/button press (menu activation)
## to the first drawn frame of the next scene: "transition <from> -> <to> ms=<n>".
extends Node

var _enabled: bool = false
var _press_us: int = 0
var _scene: String = ""


func _ready() -> void:
	_enabled = "--log-transitions" in OS.get_cmdline_user_args()
	if not _enabled:
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().scene_changed.connect(_on_scene_changed)
	_scene = _scene_name()


func _input(event: InputEvent) -> void:
	if _enabled and event.is_pressed() and not event.is_echo():
		_press_us = Time.get_ticks_usec()


func _scene_name() -> String:
	var s: Node = get_tree().current_scene
	return s.scene_file_path.get_file().get_basename() if s != null else "?"


func _on_scene_changed() -> void:
	var from: String = _scene
	_scene = _scene_name()
	var t0: int = _press_us
	await RenderingServer.frame_post_draw
	if t0 > 0:
		print("transition %s -> %s ms=%d" % [from, _scene, (Time.get_ticks_usec() - t0) / 1000])
