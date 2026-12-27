## CONFIGURATION menu (OMF:2100): green holo settings pages VIDEO / GRAPHICS / AUDIO / GAMEPLAY in the
## MenuHud style. Row 0 = section tabs, then the section's options, then APPLY and BACK.
## Up/down move the highlight, left/right change the value (live preview), ENTER steps the value
## or activates APPLY/BACK, ESC = BACK (reverts every unapplied change). Mouse/touch: hover or tap
## a row; tap the left/right half of the value box to step down/up. Options come from
## Settings.OPTIONS; inactive ones are greyed out as COMING SOON.
class_name ConfigMenu
extends Control

signal closed

const SECTIONS: Array[String] = ["video", "graphics", "audio", "gameplay", "touch"]
const ROW_APPLY: String = "__apply"
const ROW_BACK: String = "__back"

var section: int = 0
var selected: int = 1
var hud: MenuHud = MenuHud.new()
var _snapshot: Dictionary = {}
var _t: float = 0.0
var _rows: Array[Rect2] = []
var _value_rects: Array[Rect2] = []
var _tab_rects: Array[Rect2] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_snapshot = Settings.values.duplicate()
	_fix_selection(1)


func open_section(name: String) -> void:
	section = maxi(0, SECTIONS.find(name))
	selected = 1
	_fix_selection(1)


## Row keys of the current page: "" (tabs), option keys..., APPLY, BACK.
func row_keys() -> Array[String]:
	var out: Array[String] = [""]
	for o: Dictionary in Settings.section_options(SECTIONS[section]):
		out.append(o.key)
	out.append(ROW_APPLY)
	out.append(ROW_BACK)
	return out


func _selectable(key: String) -> bool:
	return key == "" or key == ROW_APPLY or key == ROW_BACK or Settings.is_editable(key)


func _fix_selection(dir: int) -> void:
	var keys: Array[String] = row_keys()
	selected = clampi(selected, 0, keys.size() - 1)
	for i: int in keys.size():
		if _selectable(keys[selected]):
			return
		selected = posmod(selected + dir, keys.size())


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _move(dir: int) -> void:
	var n: int = row_keys().size()
	selected = posmod(selected + dir, n)
	_fix_selection(dir)
	Sfx.play_simple(19)


func _change(dir: int) -> void:
	var key: String = row_keys()[selected]
	if key == "":
		section = posmod(section + dir, SECTIONS.size())
		Sfx.play_simple(19)
		return
	if key == ROW_APPLY or key == ROW_BACK or not Settings.is_editable(key):
		return
	Settings.step(key, dir)
	Settings.apply() # live preview; BACK restores the snapshot
	Sfx.play_simple(19)


func _accept() -> void:
	var key: String = row_keys()[selected]
	if key == ROW_APPLY:
		Sfx.play_simple(20)
		Settings.save_to()
		_snapshot = Settings.values.duplicate()
		_close()
	elif key == ROW_BACK:
		back()
	elif key == "gameplay/update_check":
		Sfx.play_simple(20)
		var mm: Node = get_parent()
		if mm != null and mm.has_method("open_update_screen"):
			mm.open_update_screen(false, true) # same screen as the launch prompt; starts the manual check
		else:
			var u: Node = get_tree().root.find_child("Updater", true, false)
			if u != null:
				u.check_now()
	else:
		_change(1)


## Reverts unapplied changes and closes.
func back() -> void:
	Sfx.play_simple(20)
	if Settings.values != _snapshot:
		Settings.values = _snapshot.duplicate()
		Settings.apply()
	_close()


func _close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var h: int = _row_at(event.position)
		if h >= 1 and h != selected and _selectable(row_keys()[h]):
			selected = h
		return
	var handled: bool = true
	if event.is_action_pressed("ui_down"):
		_move(1)
	elif event.is_action_pressed("ui_up"):
		_move(-1)
	elif event.is_action_pressed("ui_left"):
		_change(-1)
	elif event.is_action_pressed("ui_right"):
		_change(1)
	elif event.is_action_pressed("ui_accept"):
		_accept()
	elif event.is_action_pressed("ui_cancel"):
		back()
	elif (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventScreenTouch and event.pressed):
		_click(event.position)
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


func _click(p: Vector2) -> void:
	for k: int in _tab_rects.size():
		if _tab_rects[k].has_point(p):
			section = k
			selected = 0
			Sfx.play_simple(19)
			return
	var i: int = _row_at(p)
	if i < 1 or not _selectable(row_keys()[i]):
		return
	selected = i
	var key: String = row_keys()[i]
	if key == ROW_APPLY or key == ROW_BACK:
		_accept()
		return
	var vr: Rect2 = _value_rects[i] if i < _value_rects.size() else Rect2()
	_change(-1 if vr.has_area() and p.x < vr.get_center().x else 1)


func _row_at(p: Vector2) -> int:
	for i: int in _rows.size():
		if _rows[i].has_point(p):
			return i
	return -1


func _text(pos: Vector2, s: String, px: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1) -> void:
	TextFit.draw(self, hud.font, pos, s, px, col, align, width)


func _draw() -> void:
	var G: Color = MenuHud.GREEN
	var GD: Color = MenuHud.GREEN_DIM
	var s: float = maxf(size.y / 720.0, 0.5)
	var lw: float = maxf(1.0, 1.4 * s)
	var keys: Array[String] = row_keys()
	var w: float = minf(size.x - 96.0 * s, 520.0 * s) # owner: compact panel, not stretched
	var x0: float = size.x - w - 48.0 * s
	var y0: float = 70.0 * s
	var title_h: float = 46.0 * s
	var tab_h: float = 36.0 * s
	var row_h: float = minf(30.0 * s, (size.y - y0 - 80.0 * s - title_h - tab_h - 40.0 * s) / maxf(keys.size() - 1, 1))
	var h: float = title_h + tab_h + 18.0 * s + (keys.size() - 1) * row_h + 26.0 * s
	var panel: Rect2 = Rect2(x0, y0, w, h)
	var cut: float = 18.0 * s
	draw_colored_polygon(MenuHud.cut_rect(panel, cut), MenuHud.PANEL)
	var sl: Color = Color(G.r, G.g, G.b, 0.03)
	var yy: float = y0 + 2.0
	while yy < y0 + h - 2.0:
		draw_line(Vector2(x0 + 4, yy), Vector2(x0 + w - 4, yy), sl, 1.0)
		yy += 3.0 * s
	MenuHud.glow_line(self, MenuHud.cut_rect(panel, cut), G, lw)
	# title
	var tb: Rect2 = Rect2(x0 + 10 * s, y0 + 10 * s, w - 20 * s, title_h - 14 * s)
	draw_colored_polygon(MenuHud.cut_rect(tb, 8 * s), Color(G.r, G.g, G.b, 0.16))
	draw_rect(Rect2(tb.position, Vector2(4 * s, tb.size.y)), G)
	var tpx: int = int(20 * s)
	_text(Vector2(tb.position.x + 16 * s, tb.position.y + tb.size.y * 0.5 + tpx * 0.36), "CONFIGURATION", tpx, G, HORIZONTAL_ALIGNMENT_LEFT, tb.size.x * 0.5)
	var dirty: bool = Settings.values != _snapshot
	_text(Vector2(tb.position.x, tb.position.y + tb.size.y * 0.5 + 5 * s), "UNAPPLIED CHANGES //" if dirty else "OMF:2100 //",
			int(12 * s), Color(1.0, 0.8, 0.3) if dirty else GD, HORIZONTAL_ALIGNMENT_RIGHT, tb.size.x - 12 * s)
	_text(Vector2(x0, y0 - 14 * s), "SYS//CONFIG  NODE 2100", int(11 * s), GD)
	# tabs (row 0)
	_rows.clear()
	_value_rects.clear()
	_tab_rects.clear()
	var tab_y: float = y0 + title_h + 4 * s
	var tab_row: Rect2 = Rect2(x0 + 10 * s, tab_y, w - 20 * s, tab_h - 6 * s)
	_rows.append(tab_row)
	_value_rects.append(Rect2())
	var tw: float = (tab_row.size.x - (SECTIONS.size() - 1) * 8 * s) / SECTIONS.size()
	var tpx2: int = int(15 * s)
	for k: int in SECTIONS.size():
		var r: Rect2 = Rect2(tab_row.position.x + k * (tw + 8 * s), tab_y, tw, tab_row.size.y)
		_tab_rects.append(r)
		var on: bool = k == section
		if on:
			draw_colored_polygon(MenuHud.cut_rect(r, 7 * s), Color(G.r, G.g, G.b, 0.85 if selected == 0 else 0.35))
		MenuHud.glow_line(self, MenuHud.cut_rect(r, 7 * s), G if on else GD, lw * (1.0 if on else 0.6))
		_text(Vector2(r.position.x, r.position.y + r.size.y * 0.5 + tpx2 * 0.36), SECTIONS[k].to_upper(), tpx2,
				MenuHud.TEXT_DARK if on and selected == 0 else (G if on else GD), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if selected == 0:
		MenuHud.glow_line(self, MenuHud.cut_rect(_tab_rects[section].grow(2 * s), 9 * s), G, lw)
	# option rows
	var ry: float = tab_y + tab_h + 10 * s
	var ipx: int = int(clampf(row_h * 0.52, 9.0, 17.0 * s))
	var vw: float = 260.0 * s
	for i: int in range(1, keys.size()):
		var key: String = keys[i]
		var rr: Rect2 = Rect2(x0 + 10 * s, ry + (i - 1) * row_h, w - 20 * s, row_h - 3 * s)
		_rows.append(rr)
		var base_y: float = rr.position.y + rr.size.y * 0.5 + ipx * 0.36
		var editable: bool = _selectable(key)
		var sel: bool = i == selected
		var col: Color = G if editable else Color(GD.r, GD.g, GD.b, 0.75)
		if key == ROW_APPLY:
			ry += 6 * s
			rr.position.y += 6 * s
			_rows[i] = rr
			base_y += 6 * s
		if sel:
			var hl: Color = G
			hl.a = 0.85 + 0.15 * sin(_t * 6.0)
			draw_colored_polygon(MenuHud.cut_rect(rr, 7 * s), hl)
			MenuHud.glow_line(self, MenuHud.cut_rect(rr.grow(2 * s), 9 * s), G, lw)
			col = MenuHud.TEXT_DARK
			_text(Vector2(rr.position.x + 10 * s, base_y), "▶", ipx, col)
		var label: String
		var value: String = ""
		if key == ROW_APPLY:
			label = "APPLY"
			value = "[SAVE]" if dirty else ""
		elif key == ROW_BACK:
			label = "BACK"
			value = "[REVERT]" if dirty else ""
		else:
			var o: Dictionary = Settings.option(key)
			label = o.label
			if not o.active:
				value = "COMING SOON"
			elif not Settings.is_editable(key):
				value = "WINDOWED ONLY" if key == "video/resolution" else "OFF"
			else:
				value = Settings.label_for(key, Settings.get_value(key))
		_text(Vector2(rr.position.x + 34 * s, base_y), label, ipx, col, HORIZONTAL_ALIGNMENT_LEFT, rr.end.x - vw - 10 * s - (rr.position.x + 34 * s) - 8 * s)
		var vr: Rect2 = Rect2(rr.end.x - vw - 10 * s, rr.position.y, vw, rr.size.y)
		_value_rects.append(vr if editable and not key.begins_with("__") else Rect2())
		if not value.is_empty():
			var arrows: bool = editable and not key.begins_with("__")
			var vcol: Color = col if editable else Color(1.0, 0.8, 0.3, 0.55)
			if arrows:
				_text(Vector2(vr.position.x, base_y), "◀", ipx, col)
				_text(Vector2(vr.position.x, base_y), "▶", ipx, col, HORIZONTAL_ALIGNMENT_RIGHT, vr.size.x)
				if key.begins_with("audio/") and Settings.option(key).values.is_empty():
					_volume_bar(Rect2(vr.position.x + 22 * s, rr.position.y + rr.size.y * 0.32, vr.size.x - 100 * s,
							rr.size.y * 0.36), int(Settings.get_value(key)), col)
					_text(Vector2(vr.position.x, base_y), value, ipx, col, HORIZONTAL_ALIGNMENT_RIGHT, vr.size.x - 24 * s)
				else:
					_text(Vector2(vr.position.x + 22 * s, base_y), value, ipx, vcol, HORIZONTAL_ALIGNMENT_CENTER, vr.size.x - 44 * s)
			else:
				_text(Vector2(vr.position.x, base_y), value, int(ipx * 0.8), vcol, HORIZONTAL_ALIGNMENT_RIGHT, vr.size.x)
		if i < keys.size() - 1 and not (sel or i + 1 == selected):
			draw_line(Vector2(rr.position.x + 34 * s, rr.end.y + 1.5 * s), Vector2(rr.end.x - 12 * s, rr.end.y + 1.5 * s),
					Color(G.r, G.g, G.b, 0.12), 1.0)
	# hint bar
	var bar: Rect2 = Rect2(24 * s, size.y - 56 * s, size.x - 48 * s, 34 * s)
	draw_colored_polygon(MenuHud.cut_rect(bar, 10 * s), MenuHud.PANEL)
	MenuHud.glow_line(self, MenuHud.cut_rect(bar, 10 * s), G, lw)
	var hints: Array = [["↑↓", "MOVE"], ["←→", "CHANGE"], ["ENTER", "SELECT"], ["ESC", "BACK"]]
	var hx: float = bar.end.x - 16 * s
	var hpx: int = int(13 * s)
	var hint_txt: String = _hint_text(keys[selected])
	hpx = TextFit.hint_px(hud.font, hints, hpx, bar.size.x - 34 * s - TextFit.text_w(hud.font, hint_txt, hpx) - 24 * s, 48 * s)
	for k: int in range(hints.size() - 1, -1, -1):
		var act: String = hints[k][1]
		var kk: String = hints[k][0]
		var aw: float = hud.font.get_string_size(act, HORIZONTAL_ALIGNMENT_LEFT, -1, hpx).x
		var kw: float = hud.font.get_string_size(kk, HORIZONTAL_ALIGNMENT_LEFT, -1, hpx).x + 14 * s
		hx -= aw
		var by: float = bar.position.y + bar.size.y * 0.5 + hpx * 0.36
		_text(Vector2(hx, by), act, hpx, G)
		hx -= kw + 8 * s
		draw_rect(Rect2(hx, bar.position.y + 7 * s, kw, bar.size.y - 14 * s), G)
		_text(Vector2(hx + 7 * s, by), kk, hpx, MenuHud.TEXT_DARK)
		hx -= 26 * s
	_text(Vector2(bar.position.x + 18 * s, bar.position.y + bar.size.y * 0.5 + hpx * 0.36), hint_txt, hpx,
			Color(1.0, 0.8, 0.3), HORIZONTAL_ALIGNMENT_LEFT, hx - (bar.position.x + 18 * s))


func _volume_bar(r: Rect2, v: int, col: Color) -> void:
	var n: int = 10
	var gw: float = r.size.x / n
	for k: int in n:
		var c: Rect2 = Rect2(r.position.x + k * gw + 1, r.position.y, gw - 2, r.size.y)
		if k < v / 10:
			draw_rect(c, col)
		else:
			draw_rect(c, Color(col.r, col.g, col.b, 0.35), false, 1.0)


func _hint_text(key: String) -> String:
	match key:
		"": return "LEFT/RIGHT: SWITCH PAGE"
		"video/render_scale": return "LOWER = FASTER 3D ON HANDHELDS"
		"graphics/preset": return "LOW IS TUNED FOR ANDROID / STEAM DECK"
		"graphics/screen_shake", "audio/stereo_reversed": return "ORIGINAL OMF:2097 OPTION"
		"graphics/fighters_3d": return "F2 STILL CYCLES IN THE FIGHT"
		"gameplay/updates": return "AUTO DOWNLOADS, ASK PROMPTS, OFF NEVER CHECKS"
		"gameplay/update_check": return "LOOK FOR A NEWER ROLLING BUILD NOW"
		"gameplay/speed": return "OVERALL GAME SPEED (ORIGINAL OMF:2097)"
		"gameplay/fight_mode": return "HYPER ENHANCES SPECIAL MOVES"
		"gameplay/power1", "gameplay/power2": return "HIT POWER, VERSUS MODE ONLY"
		"gameplay/hazards": return "NO ARENA HAZARDS IMPLEMENTED YET"
		"gameplay/difficulty": return "CPU SKILL IN ARCADE MODE"
		"gameplay/rounds": return "ROUNDS PER MATCH (NOT IN TOURNAMENT)"
		"gameplay/dynamic_camera": return "FIGHT CAMERA ZOOMS WITH THE DISTANCE"
		"gameplay/crowd_cheering": return "ARENA CROWD REACTS TO THE FIGHT"
		"gameplay/camera_speed": return "HOW FAST THE FIGHT CAMERA FOLLOWS"
		ROW_APPLY: return "SAVE TO SETTINGS.CFG"
		ROW_BACK: return "DISCARD UNAPPLIED CHANGES"
	return MenuHud.NOTE
