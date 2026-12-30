extends Control

signal finished
const H = preload("res://src/presentation/holo_ui.gd")
var lines: Array
var index := 0
var face: Texture2D

func start(pages: Array) -> void:
	lines = pages
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_display()

func _display() -> void:
	var path := "res://assets/pilots/portraits/%s_vs.png" % lines[index].portrait
	face = load(path) if ResourceLoader.exists(path) else null
	queue_redraw()

func handle(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo(): return
	if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION: return
	if not (event.is_action_pressed("ui_accept") or event is InputEventScreenTouch
		or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)
		or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A)): return
	index += 1
	if index == lines.size(): finished.emit()
	else: _display()

func _draw() -> void:
	var u := H.scale(size)
	var line: Dictionary = lines[index]
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0.02, 0.03, 0.48))
	var box := Rect2(18*u, size.y - 218*u, size.x - 36*u, 198*u)
	H.panel(self, box, u, "COMMS  /  " + str(line.title).to_upper(), H.GREEN, Color("001510"))
	var x := box.position.x + 22*u
	if face:
		H.portrait(self, face, Rect2(x, box.position.y + 24*u, 176*u, 154*u), u, false, H.GREEN)
		x += 198*u
	var width := box.end.x - x - 24*u
	H.text(self, Vector2(x, box.position.y + 46*u), str(line.speaker).to_upper(), int(23*u), H.GREEN)
	H.paragraph(self, Rect2(x, box.position.y + 62*u, width, 100*u), line.text, int(21*u), Color("e2fff4"))
	H.text(self, Vector2(x, box.end.y - 16*u), "%d / %d    NEXT  >" % [index + 1, lines.size()], int(16*u), H.P2, HORIZONTAL_ALIGNMENT_RIGHT, width)
