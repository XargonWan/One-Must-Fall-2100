## In-fight pause menu (arena.c game_menu): ESC / gamepad Start during a fight.
## Items follow the original (RETURN TO GAME, SOUND, MUSIC, SPEED, VIDEO OPTIONS, HELP, QUIT/FORFEIT)
## with OMF:2100 names: VIDEO OPTIONS opens the CONFIGURATION overlay, QUIT asks YES/NO first.
## HD: green holo panel centred over the dimmed fight; 2D fallback: original frame (60,5,181,117).
## The owner (versus_proto) freezes sim/clock/camera/crowd while `visible`.
extends Control

signal resumed
signal quit_confirmed
signal speed_changed(v: int)

enum { ROW_RESUME, ROW_SOUND, ROW_MUSIC, ROW_SPEED, ROW_CONFIG, ROW_HELP, ROW_QUIT }
const KEYS: Dictionary = {ROW_SOUND: "audio/sfx", ROW_MUSIC: "audio/music", ROW_SPEED: "gameplay/speed"}
const HINTS: Dictionary = {
	ROW_RESUME: "Continue fighting.",
	ROW_SOUND: "Raise or lower the volume of all sound effects. Press left or right to change.",
	ROW_MUSIC: "Raise or lower the volume of music. Press right or left to change.",
	ROW_SPEED: "Change the speed of the game when in the arena. Press left or right to change.",
	ROW_CONFIG: "Video, graphics, audio and gameplay options.",
	ROW_HELP: "Moves of your HAR.",
	ROW_QUIT: "Leave the fight and return to the menu.",
}
enum { PAGE_MAIN, PAGE_CONFIRM, PAGE_HELP }
const BASE: Vector2 = Vector2(320, 200)

var selected: int = ROW_RESUME
var page: int = PAGE_MAIN
var confirm_yes: bool = false
var forfeit: bool = false # tournament: QUIT is FORFEIT (arena.c, lang 323)
var har_name: String = ""
var help_lines: Array = [] # move list lines; empty = COMING SOON
var font2d: OmfBitmapFont
var _t: float = 0.0
var _rows: Array[Rect2] = []
var _yes_no: Array[Rect2] = []
var _config: Control = null


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS


func open() -> void:
	selected = ROW_RESUME
	page = PAGE_MAIN
	visible = true
	Sfx.play_simple(20)


func close() -> void:
	if _config != null:
		_config.queue_free()
		_config = null
	visible = false
	SettingsRef.node().save_to()
	resumed.emit()


func labels() -> Array:
	var s: Node = SettingsRef.node()
	return [
		["RETURN TO GAME", ""],
		["SOUND", s.label_for("audio/sfx", s.get_value("audio/sfx"))],
		["MUSIC", s.label_for("audio/music", s.get_value("audio/music"))],
		["SPEED", "%d" % int(s.get_value("gameplay/speed"))],
		["CONFIGURATION", ""],
		["HELP", ""],
		["FORFEIT" if forfeit else "QUIT TO MENU", ""],
	]


func _process(delta: float) -> void:
	if visible:
		_t += delta
		if get_parent() is Control and size != (get_parent() as Control).size:
			position = Vector2.ZERO
			size = (get_parent() as Control).size
		queue_redraw()


func change(row: int, dir: int) -> void:
	if not KEYS.has(row):
		return
	var s: Node = SettingsRef.node()
	var key: String = KEYS[row]
	if row == ROW_SPEED: # textslider without wrap, 0..10
		s.set_value(key, clampi(int(s.get_value(key)) + dir, 0, 10))
		speed_changed.emit(int(s.get_value(key)))
	else:
		var vals: Array = s.values_for(key)
		var i: int = clampi(vals.find(s.get_value(key)) + dir, 0, vals.size() - 1)
		s.set_value(key, vals[i])
		s.apply()
	Sfx.play_simple(19)


func accept(row: int) -> void:
	selected = row
	match row:
		ROW_RESUME:
			close()
		ROW_CONFIG:
			_open_config()
		ROW_HELP:
			page = PAGE_HELP
		ROW_QUIT:
			page = PAGE_CONFIRM
			confirm_yes = false
		_:
			return
	Sfx.play_simple(20)


func _open_config() -> void:
	_config = ConfigMenu.new()
	_config.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_config)
	_config.open_section("audio")
	_config.closed.connect(func() -> void:
		_config = null
		speed_changed.emit(int(SettingsRef.node().get_value("gameplay/speed"))))


func _confirm(yes: bool) -> void:
	if yes:
		visible = false
		SettingsRef.node().save_to()
		quit_confirmed.emit()
	else:
		page = PAGE_MAIN
	Sfx.play_simple(20)


static func is_toggle(event: InputEvent) -> bool:
	return event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed
			and (event as InputEventJoypadButton).button_index == JOY_BUTTON_START)


func _gui_input(event: InputEvent) -> void:
	_input_event(event)


func _unhandled_input(event: InputEvent) -> void:
	if visible and _config == null and not (event is InputEventMouse or event is InputEventScreenTouch):
		_input_event(event)


func _input_event(event: InputEvent) -> void:
	if not visible or _config != null:
		return
	var handled: bool = true
	var tap: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventScreenTouch and event.pressed)
	if event is InputEventMouseMotion and page == PAGE_MAIN:
		for i: int in _rows.size():
			if _rows[i].has_point(event.position):
				selected = i
		handled = false
	elif page == PAGE_CONFIRM:
		if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
			confirm_yes = not confirm_yes
		elif event.is_action_pressed("ui_accept"):
			_confirm(confirm_yes)
		elif is_toggle(event):
			_confirm(false)
		elif tap:
			for k: int in _yes_no.size():
				if _yes_no[k].has_point(event.position):
					_confirm(k == 0)
		else:
			handled = false
	elif page == PAGE_HELP:
		if is_toggle(event) or event.is_action_pressed("ui_accept") or tap:
			page = PAGE_MAIN
		else:
			handled = false
	elif is_toggle(event):
		close()
	elif event.is_action_pressed("ui_down"):
		selected = (selected + 1) % _n()
		Sfx.play_simple(19)
	elif event.is_action_pressed("ui_up"):
		selected = (selected + _n() - 1) % _n()
		Sfx.play_simple(19)
	elif event.is_action_pressed("ui_left"):
		change(selected, -1)
	elif event.is_action_pressed("ui_right"):
		change(selected, 1)
	elif event.is_action_pressed("ui_accept"):
		accept(selected)
	elif tap:
		for i: int in _rows.size():
			if _rows[i].has_point(event.position):
				if KEYS.has(i): # tap left/right half of a slider row
					change(i, 1 if event.position.x > _rows[i].get_center().x else -1)
					selected = i
				else:
					accept(i)
	else:
		handled = false
	if handled and is_inside_tree():
		get_viewport().set_input_as_handled() # QUIT may already have left the scene


func _n() -> int:
	return ROW_QUIT + 1


# ---- drawing ---------------------------------------------------------------------

func _draw() -> void:
	if _config != null:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
		return
	if HoloUi.is_hd():
		_draw_hd()
	else:
		_draw_2d()


func _draw_hd() -> void:
	var s: float = HoloUi.scale(size)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0.01, 0.005, 0.55))
	var f: Font = HoloUi.font()
	var items: Array = labels()
	var w: float = 520.0 * s
	var row_h: float = 38.0 * s
	var h: float = 70.0 * s + items.size() * row_h + 70.0 * s
	var panel: Rect2 = Rect2((size.x - w) * 0.5, (size.y - h) * 0.5 - 10 * s, w, h)
	HoloUi.panel(self, panel, s, "PAUSED")
	var sl: Color = HoloUi.dim(HoloUi.GREEN, 0.03)
	var y: float = panel.position.y + 4
	while y < panel.end.y - 4:
		draw_line(Vector2(panel.position.x + 6, y), Vector2(panel.end.x - 6, y), sl, 1.0)
		y += 3.0 * s
	HoloUi.text(self, Vector2(panel.position.x + 24 * s, panel.position.y + 42 * s), "OMF:2100 // ARENA LINK HOLD",
			int(12 * s), HoloUi.GREEN_DIM)
	_rows.clear()
	var ipx: int = int(18 * s)
	var ry: float = panel.position.y + 58 * s
	for i: int in items.size():
		var rr: Rect2 = Rect2(panel.position.x + 16 * s, ry + i * row_h, w - 32 * s, row_h - 6 * s)
		_rows.append(rr)
		var sel: bool = i == selected and page == PAGE_MAIN
		var col: Color = HoloUi.TEXT_DARK if sel else (HoloUi.AMBER if i == ROW_QUIT and forfeit else HoloUi.GREEN)
		if sel:
			HoloUi.highlight(self, rr, s, _t, HoloUi.AMBER if i == ROW_QUIT and forfeit else HoloUi.GREEN)
		var by: float = rr.position.y + rr.size.y * 0.5 + ipx * 0.36
		HoloUi.text(self, Vector2(rr.position.x + 16 * s, by), items[i][0], ipx, col)
		if KEYS.has(i):
			var br: Rect2 = Rect2(rr.end.x - 200 * s, rr.position.y + rr.size.y * 0.3, 140 * s, rr.size.y * 0.4)
			var sv: Node = SettingsRef.node()
			var v: float = float(sv.get_value(KEYS[i]))
			HoloUi.bar(self, br, v, 10.0 if i == ROW_SPEED else 100.0, col if sel else HoloUi.GREEN, 10)
			HoloUi.text(self, Vector2(rr.position.x, by), items[i][1], ipx, col, HORIZONTAL_ALIGNMENT_RIGHT, rr.size.x - 14 * s)
			if sel:
				HoloUi.text(self, Vector2(br.position.x - 22 * s, by), "<", ipx, col)
		elif i == ROW_CONFIG or i == ROW_HELP:
			HoloUi.text(self, Vector2(rr.position.x, by), ">", ipx, col, HORIZONTAL_ALIGNMENT_RIGHT, rr.size.x - 14 * s)
	# description line (the original shows the button's help text)
	var desc: Rect2 = Rect2(panel.position.x + 24 * s, panel.end.y - 56 * s, w - 48 * s, 44 * s)
	HoloUi.paragraph(self, desc, HINTS.get(selected, ""), int(12 * s), HoloUi.GREEN_DIM)
	if page == PAGE_CONFIRM:
		_draw_confirm_hd(s, f)
	elif page == PAGE_HELP:
		_draw_help_hd(s)
	var hints: Array = [["ESC", "RESUME"], ["UP/DOWN", "SELECT"], ["LEFT/RIGHT", "CHANGE"], ["ENTER", "OK"]]
	if page == PAGE_CONFIRM:
		hints = [["LEFT/RIGHT", "YES/NO"], ["ENTER", "OK"], ["ESC", "CANCEL"]]
	elif page == PAGE_HELP:
		hints = [["ESC", "BACK"]]
	HoloUi.hint_bar(self, size, s, hints)


func _draw_confirm_hd(s: float, f: Font) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))
	var r: Rect2 = Rect2((size.x - 440 * s) * 0.5, (size.y - 170 * s) * 0.5, 440 * s, 170 * s)
	var col: Color = HoloUi.AMBER if forfeit else HoloUi.GREEN
	HoloUi.panel(self, r, s, "FORFEIT" if forfeit else "QUIT", col)
	var q: String = "Forfeit this match?" if forfeit else "Quit the fight and return to the menu?"
	HoloUi.text(self, Vector2(r.position.x, r.position.y + 62 * s), q, int(17 * s), col, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	_yes_no.clear()
	for k: int in 2:
		var b: Rect2 = Rect2(r.position.x + 70 * s + k * 170 * s, r.position.y + 100 * s, 130 * s, 40 * s)
		_yes_no.append(b)
		var on: bool = (k == 0) == confirm_yes
		if on:
			HoloUi.highlight(self, b, s, _t, col)
		else:
			MenuHud.glow_line(self, MenuHud.cut_rect(b, 7 * s), HoloUi.dim(col, 0.6), maxf(1.0, s))
		HoloUi.text(self, Vector2(b.position.x, b.position.y + 27 * s), "YES" if k == 0 else "NO", int(18 * s),
				HoloUi.TEXT_DARK if on else col, HORIZONTAL_ALIGNMENT_CENTER, b.size.x)


func _draw_help_hd(s: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))
	var r: Rect2 = Rect2((size.x - 560 * s) * 0.5, (size.y - 360 * s) * 0.5, 560 * s, 360 * s)
	HoloUi.panel(self, r, s, "HELP // " + har_name)
	if help_lines.is_empty():
		HoloUi.text(self, Vector2(r.position.x, r.get_center().y), "MOVE LIST: COMING SOON", int(20 * s), HoloUi.GREEN,
				HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		return
	for i: int in mini(help_lines.size(), 14):
		HoloUi.text(self, Vector2(r.position.x + 28 * s, r.position.y + 50 * s + i * 22 * s), str(help_lines[i]),
				int(15 * s), HoloUi.GREEN)


## Original look: dark frame (60,5,181,117) in the 320x200 space, title, items, help text.
func _draw_2d() -> void:
	var sc: float = minf(size.x / BASE.x, size.y / BASE.y)
	var org: Vector2 = (size - BASE * sc) * 0.5
	draw_set_transform(org, 0.0, Vector2(sc, sc))
	var fr: Rect2 = Rect2(60, 5, 181, 117)
	draw_rect(fr, Color(0, 0, 0, 0.75))
	draw_rect(fr, Color(0.0, 0.62, 0.2), false, 1.0)
	_rows.clear()
	var items: Array = labels()
	_t2d(Vector2(150, 12), "OMF:2100", Color(0.0, 0.5, 0.15))
	if page == PAGE_CONFIRM:
		_t2d(Vector2(150, 50), "FORFEIT?" if forfeit else "QUIT?", Color(0.6, 1.0, 0.6))
		_t2d(Vector2(130, 70), "YES", Color(1, 1, 1) if confirm_yes else Color(0.0, 0.62, 0.2))
		_t2d(Vector2(170, 70), "NO", Color(1, 1, 1) if not confirm_yes else Color(0.0, 0.62, 0.2))
		_yes_no = [Rect2(org + Vector2(115, 66) * sc, Vector2(30, 12) * sc), Rect2(org + Vector2(155, 66) * sc, Vector2(30, 12) * sc)]
	elif page == PAGE_HELP:
		_t2d(Vector2(150, 50), "COMING SOON" if help_lines.is_empty() else har_name, Color(0.6, 1.0, 0.6))
		for i: int in mini(help_lines.size(), 8):
			_t2d(Vector2(150, 62 + i * 9), str(help_lines[i]), Color(0.0, 0.62, 0.2))
	else:
		for i: int in items.size():
			var label: String = items[i][0]
			if KEYS.has(i):
				label += " " + str(items[i][1])
			var y: float = 30 + i * 10
			_rows.append(Rect2(org + Vector2(62, y - 1) * sc, Vector2(177, 10) * sc))
			_t2d(Vector2(150, y), label, Color(1, 1, 1) if i == selected else Color(0.0, 0.62, 0.2))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_set_transform(org, 0.0, Vector2(sc, sc))
	var hint: String = HINTS.get(selected, "") if page == PAGE_MAIN else ""
	_t2d(Vector2(150, 130), hint.substr(0, 44), Color(0.0, 0.62, 0.2))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _t2d(pos: Vector2, s: String, c: Color) -> void:
	if font2d != null:
		font2d.draw(self, pos - Vector2(font2d.text_width(s) / 2.0, 0), s, c)
	else:
		var df: Font = ThemeDB.fallback_font
		draw_string(df, pos + Vector2(-df.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x / 2.0, 7), s,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 8, c)
