## CODEX (main menu): browse every robot in 3D (rotate / tilt / zoom with keys, mouse, pad or touch)
## with its story, description and special moves. Pages come from CodexData (data/codex), the 3D
## view is HarStage3D's turntable driven by CodexView. Pilots and events tabs show NOT DISCOVERED
## YET until pages unlock. Holographic style via HoloUi; every string goes through TextFit.
## Dev: `-- --codex-har=<name> [--codex-help]` on the main menu scene.
class_name Codex
extends Control

signal closed

const TABS: PackedStringArray = ["STORY", "DESCRIPTION", "STATS", "DETAILS"]
const NOTE: String = "CODEX: robots only for now. Pilots and events will be added as you progress"
const HINTS: Array = [["←→", "ROTATE"], ["↑↓", "TILT"], ["WHEEL", "ZOOM"], ["Q/E", "ROBOT"], ["R", "RESET"],
	["SPACE", "AUTO"], ["TAB", "PAGE"], ["H", "HELP"], ["ESC", "BACK"]]
const HELP: Array = [
	["KEYBOARD", [["LEFT RIGHT / A D", "Rotate"], ["UP DOWN / W S", "Tilt"], ["+ - / PAGE UP DOWN", "Zoom"],
		["Q E / [ ]", "Previous / next robot"], ["R / HOME", "Reset view"], ["SPACE", "Auto-rotation on / off"],
		["TAB", "Next page"], ["H / ?", "Show / hide this help"], ["ESC", "Back to the menu"]]],
	["MOUSE", [["DRAG (LEFT)", "Rotate and tilt"], ["WHEEL", "Zoom"], ["DOUBLE CLICK", "Reset view"],
		["CLICK A NAME", "Select the robot"], ["CLICK A TAB", "Switch page"]]],
	["GAMEPAD", [["STICKS", "Rotate and tilt"], ["LT / RT", "Zoom out / in"], ["D-PAD ← → / LB RB", "Previous / next robot"],
		["A", "Next page"], ["Y", "Reset view"], ["X", "Auto-rotation"], ["START", "Help"], ["B", "Back"]]],
	["TOUCH", [["ONE FINGER DRAG", "Rotate and tilt"], ["PINCH", "Zoom"], ["DOUBLE TAP", "Reset view"],
		["TAP A NAME OR TAB", "Select"], ["BACK BUTTON (TOP RIGHT)", "Back to the menu"]]],
]

var view: CodexView
var stage: HarStage3D
var cat: int = 0
var tab: int = 0
var help_open: bool = false
var _pages: Array = []
var _t: float = 0.0
var _drag: bool = false
var _touches: Dictionary = {}
var _pinch_d: float = 0.0
var _hits: Array = [] # [Rect2, Callable] rebuilt each draw
var _px: Vector2i = Vector2i(640, 640)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	stage = HarStage3D.new()
	stage.spin = true
	add_child(stage)
	_set_category(0)
	var tc: Node = get_node_or_null("/root/TouchOverlay") # this screen handles raw touch gestures itself
	if tc != null:
		tc.call("set_suppressed", true)


func _exit_tree() -> void:
	var tc: Node = get_node_or_null("/root/TouchOverlay") if is_inside_tree() else null
	if tc != null:
		tc.call("set_suppressed", false)


## Dev/open helper: select a robot by name (case-insensitive) and optionally show the help.
func open(har_name: String = "", with_help: bool = false) -> void:
	if not har_name.is_empty():
		for i: int in _pages.size():
			if String(_pages[i].id) == har_name.to_lower():
				view.select(i)
				view.auto = false # deterministic frame for screenshots
				_load_robot()
	help_open = with_help


func _set_category(i: int) -> void:
	cat = clampi(i, 0, CodexData.categories().size() - 1)
	_pages = CodexData.unlocked_pages(CodexData.categories()[cat], CodexData.state())
	view = CodexView.new(maxi(_pages.size(), 1)) if cat == 0 or view == null else view
	if cat == 0:
		_load_robot()


func _page() -> Dictionary:
	return CodexData.robot_page(_pages[view.index]) if cat == 0 and not _pages.is_empty() else {}


func _raw_page() -> Dictionary:
	return _pages[view.index] if cat == 0 and not _pages.is_empty() else {}


func _load_robot() -> void:
	if _pages.is_empty():
		return
	var hid: int = int(_pages[view.index].har_id)
	var info: Array = MatchSetup.pilot_info(hid) # neutral default scheme: the original pilot row of the same index
	stage.set_har(hid, [info[3], info[4], info[5]], false)


func _cycle(dir: int) -> void:
	if cat != 0 or _pages.size() < 2:
		return
	view.cycle(dir)
	_load_robot()
	Sfx.play_simple(19)


func _close() -> void:
	closed.emit()
	queue_free()


func _process(delta: float) -> void:
	_t += delta
	if cat == 0 and not help_open:
		var yd: float = 0.0
		var pd: float = 0.0
		var zd: float = 0.0
		if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D): yd += 1.0
		if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A): yd -= 1.0
		if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W): pd += 1.0
		if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S): pd -= 1.0
		if Input.is_key_pressed(KEY_EQUAL) or Input.is_key_pressed(KEY_KP_ADD) or Input.is_key_pressed(KEY_PAGEUP): zd += 1.0
		if Input.is_key_pressed(KEY_MINUS) or Input.is_key_pressed(KEY_KP_SUBTRACT) or Input.is_key_pressed(KEY_PAGEDOWN): zd -= 1.0
		for dev: int in Input.get_connected_joypads():
			var jx: float = Input.get_joy_axis(dev, JOY_AXIS_LEFT_X) + Input.get_joy_axis(dev, JOY_AXIS_RIGHT_X)
			var jy: float = Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y) + Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y)
			yd += jx if absf(jx) > 0.25 else 0.0
			pd -= jy if absf(jy) > 0.25 else 0.0
			zd += Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT)
		view.hold(clampf(yd, -1.0, 1.0), clampf(pd, -1.0, 1.0), clampf(zd, -1.0, 1.0), delta)
		view.step(delta)
		stage.set_view(view.yaw, view.pitch, view.zoom, _px)
	queue_redraw()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled() # modal: the menu underneath never sees anything


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventMouseMotion:
		if (event as InputEventMouse).device == InputEvent.DEVICE_ID_EMULATION:
			return # touch-emulated mouse: the screen touch/drag events below already did it
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		var l: Dictionary = CodexLayout.compute(size)
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_drag = (l.view as Rect2).has_point(mb.position) and not help_open
				if mb.double_click and _drag:
					view.reset()
				elif not _drag:
					_click(mb.position)
			else:
				_drag = false
		elif mb.pressed and (l.view as Rect2).has_point(mb.position) and not help_open:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				view.zoom_by(1.0)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				view.zoom_by(-1.0)
	elif event is InputEventMouseMotion and _drag:
		var mm: InputEventMouseMotion = event
		view.drag(mm.relative.x, -mm.relative.y, maxf(get_process_delta_time(), 0.001))
	elif event is InputEventMagnifyGesture:
		view.zoom_by(log((event as InputEventMagnifyGesture).factor) / log(CodexView.ZOOM_STEP))
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed:
			_touches[st.index] = st.position
			_pinch_d = _touch_dist()
			if _touches.size() == 1 and not (CodexLayout.compute(size).view as Rect2).has_point(st.position):
				_click(st.position)
			elif st.double_tap:
				view.reset()
		else:
			_touches.erase(st.index)
			_pinch_d = _touch_dist()
	elif event is InputEventScreenDrag and not help_open:
		var sd: InputEventScreenDrag = event
		_touches[sd.index] = sd.position
		if _touches.size() == 2:
			var d: float = _touch_dist()
			if _pinch_d > 1.0 and d > 1.0:
				view.zoom_by(log(d / _pinch_d) / log(CodexView.ZOOM_STEP))
			_pinch_d = d
		elif _touches.size() == 1:
			view.drag(sd.relative.x, -sd.relative.y, maxf(get_process_delta_time(), 0.001))


func _touch_dist() -> float:
	var pts: Array = _touches.values()
	return (pts[0] as Vector2).distance_to(pts[1]) if pts.size() == 2 else 0.0


func _click(p: Vector2) -> void:
	if help_open:
		help_open = false
		return
	for h: Array in _hits:
		if (h[0] as Rect2).has_point(p):
			(h[1] as Callable).call()
			Sfx.play_simple(20)
			return


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		var k: InputEventKey = event
		var code: int = k.keycode
		if code == KEY_ESCAPE and not k.echo:
			if help_open: help_open = false
			else: _close()
		elif code in [KEY_PAGEUP, KEY_EQUAL, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT, KEY_PAGEDOWN]:
			pass # held zoom is polled in _process
		elif k.echo:
			pass
		elif code == KEY_H or code == KEY_F1 or code == KEY_QUESTION or k.unicode == 63:
			help_open = not help_open
		elif help_open:
			pass
		elif code == KEY_Q or code == KEY_BRACKETLEFT: _cycle(-1)
		elif code == KEY_E or code == KEY_BRACKETRIGHT: _cycle(1)
		elif code == KEY_R or code == KEY_HOME: view.reset()
		elif code == KEY_SPACE: view.toggle_auto()
		elif code == KEY_TAB: tab = posmod(tab + (-1 if k.shift_pressed else 1), TABS.size())
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER: _cycle(-1)
			JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER: _cycle(1)
			JOY_BUTTON_A: tab = (tab + 1) % TABS.size()
			JOY_BUTTON_Y: view.reset()
			JOY_BUTTON_X: view.toggle_auto()
			JOY_BUTTON_START: help_open = not help_open
			JOY_BUTTON_B:
				if help_open: help_open = false
				else: _close()
		get_viewport().set_input_as_handled()


# ---- drawing ----

func _chip(r: Rect2, label: String, s: float, on: bool, cb: Callable, col: Color = HoloUi.GREEN) -> void:
	_hits.append([r, cb])
	if on:
		draw_colored_polygon(MenuHud.cut_rect(r, 6 * s), HoloUi.dim(col, 0.9))
	else:
		MenuHud.glow_line(self, MenuHud.cut_rect(r, 6 * s), HoloUi.dim(col, 0.6), maxf(1.0, s))
	HoloUi.text(self, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 5 * s), label, int(13 * s),
			HoloUi.TEXT_DARK if on else col, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8 * s)


func _draw() -> void:
	var l: Dictionary = CodexLayout.compute(size)
	var s: float = l.s
	_hits.clear()
	HoloUi.backdrop(self, size, _t)
	var cats: Array = CodexData.categories()
	var st: Dictionary = CodexData.state()
	HoloUi.header(self, size, s, "CODEX", ("ROBOT %d / %d" % [view.index + 1, _pages.size()]) if cat == 0 else String(cats[cat].title))
	var tr: Rect2 = l.tabs
	var cw: float = 130.0 * s
	for i: int in cats.size():
		var unlocked: bool = CodexData.category_unlocked(cats[i], st)
		_chip(Rect2(tr.position.x + i * (cw + 8 * s), tr.position.y, cw, tr.size.y), String(cats[i].title), s, i == cat,
				_set_category.bind(i), HoloUi.GREEN if unlocked else HoloUi.GREEN_DIM)
	_chip(l.back_button, "ESC BACK", s, false, _close)
	_chip(l.help_button, "H  HELP", s, help_open, func() -> void: help_open = not help_open)
	if cat != 0:
		_draw_locked(l, s, cats[cat], st)
	else:
		_draw_list(l.list, s)
		_draw_view(l.view, s)
		_draw_info(l.info, s)
	HoloUi.hint_bar(self, size, s, HINTS)
	if help_open:
		_draw_help(l.help, s)


func _draw_locked(l: Dictionary, s: float, c: Dictionary, st: Dictionary) -> void:
	var r: Rect2 = Rect2(l.list.position.x, l.list.position.y, size.x - 2 * l.list.position.x, l.list.size.y)
	HoloUi.panel(self, r, s, String(c.title), HoloUi.GREEN_DIM)
	var cy: float = r.get_center().y
	HoloUi.text(self, Vector2(r.position.x, cy - 6 * s), "NOT DISCOVERED YET", int(34 * s), HoloUi.dim(HoloUi.GREEN_DIM, 0.9), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 40 * s)
	HoloUi.text(self, Vector2(r.position.x, cy + 30 * s), NOTE, int(13 * s), HoloUi.dim(HoloUi.GREEN_DIM, 0.8), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 40 * s)


func _draw_list(r: Rect2, s: float) -> void:
	HoloUi.panel(self, r, s, "ROBOTS")
	var top: float = r.position.y + 22 * s
	var rh: float = minf(34.0 * s, (r.end.y - top - 8 * s) / maxf(_pages.size(), 1))
	for i: int in _pages.size():
		var row: Rect2 = Rect2(r.position.x + 8 * s, top + i * rh, r.size.x - 16 * s, rh - 2 * s)
		_hits.append([row, func() -> void: view.select(i); _load_robot()])
		var on: bool = i == view.index
		if on:
			HoloUi.highlight(self, row, s, _t)
		HoloUi.text(self, Vector2(row.position.x + 10 * s, row.position.y + row.size.y * 0.5 + 5 * s), "%02d  %s" % [i + 1, MatchSetup.HAR_NAMES[int(_pages[i].har_id)]],
				int(14 * s), HoloUi.GREEN if on else HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 14 * s)


func _draw_view(r: Rect2, s: float) -> void:
	HoloUi.panel(self, r, s)
	var vr: Rect2 = r.grow(-4.0 * s)
	var k: float = minf(1.0, 1600.0 / vr.size.x)
	_px = Vector2i(maxi(int(vr.size.x * k), 64), maxi(int(vr.size.y * k), 64))
	draw_texture_rect(stage.get_texture(), vr, false)
	var pg: Dictionary = _page()
	HoloUi.text(self, Vector2(vr.position.x + 16 * s, vr.position.y + 34 * s), String(pg.get("name", "")), int(30 * s), HoloUi.GREEN, HORIZONTAL_ALIGNMENT_LEFT, vr.size.x * 0.6)
	HoloUi.text(self, Vector2(vr.position.x + 16 * s, vr.position.y + 56 * s), String(pg.get("role", "")).to_upper(), int(13 * s), HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_LEFT, vr.size.x * 0.6)
	var status: String = "ZOOM %d%%   %s" % [roundi(view.zoom * 100.0), "AUTO ROTATION" if view.auto else "MANUAL"]
	HoloUi.text(self, Vector2(vr.position.x, vr.end.y - 14 * s), status, int(12 * s), HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_RIGHT, vr.size.x - 16 * s)
	HoloUi.text(self, Vector2(vr.position.x + 16 * s, vr.end.y - 14 * s), "DRAG TO ROTATE   WHEEL TO ZOOM   H FOR HELP", int(12 * s), HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_LEFT, vr.size.x * 0.55)
	# prev / next arrows for mouse and touch
	for d: int in [-1, 1]:
		var b: Rect2 = Rect2(vr.position.x + 8 * s if d < 0 else vr.end.x - 8 * s - 36 * s, vr.get_center().y - 24 * s, 36 * s, 48 * s)
		_chip(b, "<" if d < 0 else ">", s, false, _cycle.bind(d))


func _draw_info(r: Rect2, s: float) -> void:
	var pg: Dictionary = _page()
	HoloUi.panel(self, r, s, String(pg.get("name", "")))
	var tw: float = (r.size.x - 24 * s - 2 * 6 * s) / TABS.size()
	for i: int in TABS.size():
		_chip(Rect2(r.position.x + 12 * s + i * (tw + 6 * s), r.position.y + 20 * s, tw, 26 * s), TABS[i], s, i == tab, func() -> void: tab = i)
	var body: Rect2 = Rect2(r.position.x + 16 * s, r.position.y + 60 * s, r.size.x - 32 * s, r.size.y - 76 * s)
	var txt: String = ""
	match tab:
		0: txt = String(pg.get("story", ""))
		1: txt = String(pg.get("description", ""))
		3:
			for d: Dictionary in CodexData.details(_raw_page(), CodexData.state()):
				txt += "%s\n%s\n\n" % [String(d.title) if not d.locked else "???", "??? NOT DISCOVERED" if d.locked else String(d.text)]
		2:
			var lines: PackedStringArray = pg.get("stats", PackedStringArray())
			txt = "CLASS: %s\n" % String(pg.get("role", "")).to_upper()
			txt += "\n".join(lines) if not lines.is_empty() else "Move data not available in this build."
			var pil: Array = pg.get("pilots", [])
			if not pil.is_empty():
				txt += "\n\nKNOWN PILOT: " + ", ".join(PackedStringArray(pil))
	HoloUi.paragraph(self, body, txt, int(15 * s), HoloUi.GREEN)


func _draw_help(r: Rect2, s: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0.02, 0.015, 0.78))
	HoloUi.panel(self, r, s, "CODEX CONTROLS")
	var colw: float = (r.size.x - 48 * s) * 0.5
	var rows_left: int = (HELP[0][1] as Array).size() + (HELP[1][1] as Array).size() + 2
	var rh: float = minf(26.0 * s, (r.size.y - 70 * s) / rows_left)
	var px: int = int(13 * minf(1.0, rh / (22.0 * s)) * s)
	for ci: int in 2:
		var x: float = r.position.x + 24 * s + ci * (colw + 0.0)
		var y: float = r.position.y + 40 * s
		for gi: int in [ci * 2, ci * 2 + 1]:
			HoloUi.text(self, Vector2(x, y + rh * 0.7), String(HELP[gi][0]), int(15 * s), HoloUi.AMBER, HORIZONTAL_ALIGNMENT_LEFT, colw - 16 * s)
			y += rh
			for row: Array in HELP[gi][1]:
				var kw: float = colw * 0.46
				HoloUi.text(self, Vector2(x, y + rh * 0.65), String(row[0]), px, HoloUi.GREEN, HORIZONTAL_ALIGNMENT_LEFT, kw - 8 * s)
				HoloUi.text(self, Vector2(x + kw, y + rh * 0.65), String(row[1]), px, HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_LEFT, colw - kw - 16 * s)
				y += rh
	HoloUi.text(self, Vector2(r.position.x, r.end.y - 12 * s), "H / ESC / CLICK: CLOSE", int(12 * s), HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
