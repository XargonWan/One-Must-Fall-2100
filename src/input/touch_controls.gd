## On-screen touch controls: one overlay (autoload "TouchOverlay", scenes/ui/touch_controls.tscn)
## for every scene. It feeds the SAME InputMap actions as keyboard/pad (P1 p1_up..p1_kick from
## InputSetup, plus ui_up/ui_down/ui_left/ui_right/ui_accept/ui_cancel for the menus), so no scene
## has its own touch code. Fight: 8-way D-PAD left, PUNCH/KICK right, PAUSE (= ui_cancel) at the
## side. Menus and the pause menu: D-PAD plus OK / BACK. Multi-touch: every finger owns one
## control until it lifts or the touch is cancelled. Shown only without a gamepad on a touch
## device (see should_show); `--touch-controls=on|off|auto` forces it. docs/design/TOUCH_CONTROLS.md
class_name TouchControls
extends CanvasLayer

const MODE_AUTO: int = 0
const MODE_ON: int = 1
const MODE_OFF: int = 2

const DIR_UP: int = 1
const DIR_DOWN: int = 2
const DIR_LEFT: int = 4
const DIR_RIGHT: int = 8
const DIR_NAMES: Dictionary = {DIR_UP: "up", DIR_DOWN: "down", DIR_LEFT: "left", DIR_RIGHT: "right"}
## Fraction of the stick radius that must be moved before a direction registers.
const DEAD: float = 0.28
## sin(22.5 deg): a component counts as a direction when it is over this share of the offset.
const AXIS_SHARE: float = 0.38

const GREEN: Color = Color(0.25, 1.0, 0.55)

var mode_override: int = -1 # --touch-controls=
var _hidden_by_input: bool = false
var _touch_available: bool = false
var _canvas: Control
var _vp_size: Vector2 = Vector2(1280, 720)
var _targets: Dictionary = {} # finger index -> "dpad" | "a" | "b" | "pause"
var _held: Dictionary = {} # target -> {action: true}
var _dpad_mask: int = 0
var _was_shown: bool = false
var _emulate_default: bool = true


# ---- pure logic (unit-tested) ---------------------------------------------------------

## Overlay visibility: ON always, OFF never; AUTO only on a touch device with no gamepad
## connected and no keyboard/gamepad input seen since the last touch.
static func should_show(joypads_connected: int, touch_available: bool, mode: int, hidden_by_input: bool = false) -> bool:
	if mode == MODE_ON:
		return true
	if mode == MODE_OFF:
		return false
	return touch_available and joypads_connected == 0 and not hidden_by_input


## "on" / "off" / "auto" -> MODE_*; -1 for anything else.
static func parse_mode(s: String) -> int:
	return {"auto": MODE_AUTO, "on": MODE_ON, "off": MODE_OFF}.get(s.to_lower(), -1)


## 8-way stick: offset from the stick centre -> DIR_* bitmask (diagonals when both axes
## carry more than AXIS_SHARE of the offset).
static func dpad_mask(offset: Vector2, radius: float) -> int:
	var len: float = offset.length()
	if len < radius * DEAD:
		return 0
	var m: int = 0
	if absf(offset.x) / len > AXIS_SHARE:
		m |= DIR_RIGHT if offset.x > 0.0 else DIR_LEFT
	if absf(offset.y) / len > AXIS_SHARE:
		m |= DIR_DOWN if offset.y > 0.0 else DIR_UP
	return m


## Control geometry for a viewport. size_pct/left_handed come from Settings.
## Returns {u, dpad: [centre, radius], a: [centre, radius], b: [...], pause: Rect2}.
static func layout(vp: Vector2, size_pct: int = 100, left_handed: bool = false, dpi: float = 0.0, menu: bool = false, jump: bool = false) -> Dictionary:
	var u: float = minf(vp.x, vp.y) * 0.115 * size_pct / 100.0
	if dpi > 0.0: # roughly 9 mm per unit: never finger-sized buttons below 7 mm
		u = maxf(u, dpi / 25.4 * 7.0 * size_pct / 100.0 * 0.9)
	u = clampf(u, 36.0, minf(vp.x, vp.y) * 0.22)
	var m: float = u * 0.45
	var sx: float = -1.0 if left_handed else 1.0 # left-handed: pad on the right, buttons on the left
	var xl: float = m + 1.5 * u if not left_handed else vp.x - m - 1.5 * u
	var dpad_c: Vector2 = Vector2(xl, vp.y - m - 1.5 * u)
	var bx: float = vp.x - m if not left_handed else m
	var a_c: Vector2 = Vector2(bx - sx * 2.6 * u, vp.y - m - 0.95 * u) # lower, inner button (PUNCH / OK)
	var b_c: Vector2 = Vector2(bx - sx * 0.95 * u, vp.y - m - 2.45 * u) # upper, outer button (KICK / BACK)
	if menu: # OK / BACK: smaller, stacked in the corner so they cover as little of the menu as possible
		a_c = Vector2(bx - sx * 0.75 * u, vp.y - m - 0.75 * u)
		b_c = Vector2(bx - sx * 0.75 * u, vp.y - m - 2.15 * u)
	var pw: Vector2 = Vector2(1.5 * u, 0.62 * u)
	var px: float = vp.x - m - pw.x if not left_handed else m
	var pause_r: Rect2 = Rect2(Vector2(px, vp.y * 0.30), pw)
	var out: Dictionary = {"u": u, "dpad": [dpad_c, 1.5 * u], "a": [a_c, (0.7 if menu else 0.9) * u], "b": [b_c, (0.7 if menu else 0.9) * u], "pause": pause_r}
	if jump and not menu: # ASSAULT: up/down walk the depth lanes, so jumping gets its own button
		out["j"] = [Vector2(bx - sx * 3.5 * u, vp.y - m - 2.5 * u), 0.75 * u]
	return out


# ---- node ------------------------------------------------------------------------------

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputSetup.ensure()
	_touch_available = DisplayServer.is_touchscreen_available() or OS.has_feature("android") or OS.has_feature("mobile")
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--touch-controls="):
			mode_override = parse_mode(a.get_slice("=", 1))
	_emulate_default = Input.emulate_mouse_from_touch
	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_overlay)
	add_child(_canvas)
	Input.joy_connection_changed.connect(func(_d: int, _c: bool) -> void: _refresh())
	var st: Node = SettingsRef.node()
	if st != null:
		st.changed.connect(_refresh)
	get_tree().root.size_changed.connect(_refresh)
	_refresh()


func mode() -> int:
	if mode_override >= 0:
		return mode_override
	var st: Node = SettingsRef.node()
	return int(st.get_value("touch/mode")) if st != null else MODE_AUTO


## A full-screen viewer that handles raw touch gestures itself (CODEX) hides the overlay while open.
var suppressed: bool = false


func set_suppressed(on: bool) -> void:
	suppressed = on
	_refresh()


func shown() -> bool:
	return not suppressed and should_show(Input.get_connected_joypads().size(), _touch_available, mode(), _hidden_by_input)


func _refresh() -> void:
	var on: bool = shown()
	if not on and _was_shown:
		release_all()
	if on != _was_shown:
		# the overlay owns touches while visible: no emulated mouse clicks under its buttons
		Input.emulate_mouse_from_touch = false if on else _emulate_default
	_was_shown = on
	if _canvas != null:
		_canvas.visible = on
		_canvas.queue_redraw()
	if is_inside_tree():
		_vp_size = get_viewport().get_visible_rect().size


var _last_fight: bool = false


## ASSAULT (the scene exposes uses_jump) adds a JUMP button next to PUNCH/KICK.
func wants_jump() -> bool:
	var sc: Node = get_tree().current_scene if is_inside_tree() else null
	return sc != null and sc.has_method("uses_jump") and in_fight()


## True when a finger at pos would grab an overlay control (scenes skip those taps).
func covers(pos: Vector2) -> bool:
	if not shown():
		return false
	var lay: Dictionary = _layout()
	var fight: bool = in_fight()
	for k: String in ["dpad", "a", "b", "j"]:
		if lay.has(k) and pos.distance_to((lay[k] as Array)[0]) <= (lay[k] as Array)[1] * 1.3:
			return true
	return fight and (lay["pause"] as Rect2).grow(lay["u"] * 0.25).has_point(pos)


func _process(_dt: float) -> void:
	if _was_shown and in_fight() != _last_fight:
		_last_fight = in_fight()
		_canvas.queue_redraw()


func _layout() -> Dictionary:
	var st: Node = SettingsRef.node()
	var size_pct: int = int(st.get_value("touch/size")) if st != null else 100
	var left: bool = bool(st.get_value("touch/left_handed")) if st != null else false
	var dpi: float = float(DisplayServer.screen_get_dpi()) if DisplayServer.get_name() != "headless" and _touch_available else 0.0
	return layout(_vp_size, size_pct, left, dpi, not in_fight(), wants_jump())


## Fight (not paused) -> true: D-PAD + PUNCH/KICK/PAUSE. Menus and pause menu: D-PAD + OK/BACK.
func in_fight() -> bool:
	var sc: Node = get_tree().current_scene if is_inside_tree() else null
	return sc != null and sc.has_method("is_paused") and not bool(sc.call("is_paused"))


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventJoypadButton \
			or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_NONE and (event as InputEventKey).keycode == KEY_NONE:
			return
		if not _hidden_by_input and mode() == MODE_AUTO:
			_hidden_by_input = true
			_refresh()
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if _hidden_by_input:
			_hidden_by_input = false
			_refresh()
		if not shown():
			return
		_vp_size = get_viewport().get_visible_rect().size
		if event is InputEventScreenTouch:
			var t: InputEventScreenTouch = event
			if t.canceled or not t.pressed:
				touch_up(t.index)
			else:
				touch_down(t.index, t.position, in_fight())
		else:
			var d: InputEventScreenDrag = event
			touch_move(d.index, d.position)
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release_all()


## A finger went down at pos: it grabs the control under it (or none).
func touch_down(index: int, pos: Vector2, fight: bool, vp: Vector2 = Vector2.ZERO) -> void:
	if vp != Vector2.ZERO:
		_vp_size = vp
	var lay: Dictionary = _layout()
	var target: String = ""
	var dp: Array = lay["dpad"]
	if pos.distance_to(dp[0]) <= dp[1] * 1.3:
		target = "dpad"
	else:
		for k: String in ["a", "b", "j"]:
			if not lay.has(k): continue
			var c: Array = lay[k]
			if pos.distance_to(c[0]) <= c[1] * 1.25:
				target = k
		if target == "" and fight and (lay["pause"] as Rect2).grow(lay["u"] * 0.25).has_point(pos):
			target = "pause"
	if target == "":
		return
	_targets[index] = target
	if target == "dpad":
		_set_dpad(dpad_mask(pos - (dp[0] as Vector2), dp[1]))
	else:
		_press(target, _actions_for(target, fight))
	if _canvas != null:
		_canvas.queue_redraw()


func touch_move(index: int, pos: Vector2) -> void:
	if _targets.get(index, "") == "dpad":
		var dp: Array = _layout()["dpad"]
		_set_dpad(dpad_mask(pos - (dp[0] as Vector2), dp[1]))


## Finger lifted or the touch was cancelled: release everything it held.
func touch_up(index: int) -> void:
	var target: String = _targets.get(index, "")
	_targets.erase(index)
	if target == "dpad":
		_set_dpad(0)
	elif target != "":
		_press(target, [])
	if _canvas != null:
		_canvas.queue_redraw()


func release_all() -> void:
	_targets.clear()
	_set_dpad(0)
	for t: String in _held.keys():
		_press(t, [])


func _actions_for(target: String, fight: bool) -> Array[String]:
	if fight:
		match target:
			"a": return ["p1_punch"]
			"b": return ["p1_kick"]
			"j": return ["p1_jump"]
			"pause": return ["ui_cancel"]
	match target:
		"a": return ["ui_accept", "p1_punch"]
		"b": return ["ui_cancel"]
	return []


func _set_dpad(mask: int) -> void:
	_dpad_mask = mask
	var want: Array[String] = []
	for bit: int in DIR_NAMES:
		if (mask & bit) != 0:
			want.append("p1_" + DIR_NAMES[bit])
			want.append("ui_" + DIR_NAMES[bit])
	_press("dpad", want)


## Make `target` hold exactly `actions`: press the new ones, release the dropped ones.
func _press(target: String, actions: Array) -> void:
	var cur: Dictionary = _held.get(target, {})
	for a: String in cur.keys():
		if not actions.has(a):
			_send(a, false)
			cur.erase(a)
	for a: String in actions:
		if not cur.has(a):
			_send(a, true)
			cur[a] = true
	if cur.is_empty():
		_held.erase(target)
	else:
		_held[target] = cur
	if _canvas != null:
		_canvas.queue_redraw()


func _send(action: String, down: bool) -> void:
	var ev: InputEventAction = InputEventAction.new()
	ev.action = action
	ev.pressed = down
	ev.strength = 1.0 if down else 0.0
	Input.parse_input_event(ev)


# ---- drawing (holographic green, semi-transparent, text always fitted) ----------------

func _is_down(target: String) -> bool:
	return _held.has(target)


func _draw_overlay() -> void:
	if not shown():
		return
	var st: Node = SettingsRef.node()
	var alpha: float = (float(st.get_value("touch/opacity")) if st != null else 45.0) / 100.0
	var lay: Dictionary = _layout()
	var u: float = lay["u"]
	var lw: float = maxf(1.5, u * 0.04)
	var fight: bool = in_fight()
	var dp: Array = lay["dpad"]
	var c: Vector2 = dp[0]
	var r: float = dp[1]
	_canvas.draw_circle(c, r, Color(0.0, 0.05, 0.02, alpha * 0.55))
	_canvas.draw_arc(c, r, 0.0, TAU, 48, Color(GREEN, alpha), lw, true)
	_canvas.draw_arc(c, r * 0.28, 0.0, TAU, 24, Color(GREEN, alpha * 0.6), lw * 0.7, true)
	for bit: int in DIR_NAMES:
		var v: Vector2 = {DIR_UP: Vector2.UP, DIR_DOWN: Vector2.DOWN, DIR_LEFT: Vector2.LEFT, DIR_RIGHT: Vector2.RIGHT}[bit]
		var on: bool = (_dpad_mask & bit) != 0
		var tip: Vector2 = c + v * r * 0.72
		var side: Vector2 = v.orthogonal() * u * 0.26
		var tri: PackedVector2Array = PackedVector2Array([tip + v * u * 0.2, tip - v * u * 0.18 + side, tip - v * u * 0.18 - side])
		_canvas.draw_colored_polygon(tri, Color(GREEN, minf(1.0, alpha * (1.9 if on else 0.9))))
	if _dpad_mask != 0: # stick nub follows the active direction
		var nub: Vector2 = Vector2.ZERO
		for bit: int in DIR_NAMES:
			if (_dpad_mask & bit) != 0:
				nub += {DIR_UP: Vector2.UP, DIR_DOWN: Vector2.DOWN, DIR_LEFT: Vector2.LEFT, DIR_RIGHT: Vector2.RIGHT}[bit]
		_canvas.draw_circle(c + nub.normalized() * r * 0.55, u * 0.32, Color(GREEN, alpha * 1.2))
	var labels: Dictionary = {"a": "PUNCH" if fight else "OK", "b": "KICK" if fight else "BACK", "j": "JUMP"}
	for k: String in ["a", "b", "j"]:
		if not lay.has(k): continue
		var cc: Array = lay[k]
		var down: bool = _is_down(k)
		_canvas.draw_circle(cc[0], cc[1], Color(GREEN, alpha * 0.9) if down else Color(0.0, 0.05, 0.02, alpha * 0.55))
		_canvas.draw_arc(cc[0], cc[1], 0.0, TAU, 48, Color(GREEN, minf(1.0, alpha * 1.3)), lw, true)
		var w: float = cc[1] * 1.6
		var px: int = TextFit.fit_px(HoloUi.font(), labels[k], int(u * 0.42), w)
		HoloUi.text(_canvas, (cc[0] as Vector2) + Vector2(-w * 0.5, px * 0.36), labels[k], px,
				MenuHud.TEXT_DARK if down else Color(GREEN, minf(1.0, alpha * 1.8)), HORIZONTAL_ALIGNMENT_CENTER, w)
	if fight:
		var pr: Rect2 = lay["pause"]
		var down: bool = _is_down("pause")
		var poly: PackedVector2Array = MenuHud.cut_rect(pr, pr.size.y * 0.3)
		_canvas.draw_colored_polygon(poly, Color(GREEN, alpha * 0.9) if down else Color(0.0, 0.05, 0.02, alpha * 0.55))
		_canvas.draw_polyline(poly, Color(GREEN, minf(1.0, alpha * 1.3)), lw, true)
		var px2: int = TextFit.fit_px(HoloUi.font(), "PAUSE", int(u * 0.34), pr.size.x * 0.84)
		HoloUi.text(_canvas, pr.position + Vector2(pr.size.x * 0.08, pr.size.y * 0.5 + px2 * 0.36), "PAUSE", px2,
				MenuHud.TEXT_DARK if down else Color(GREEN, minf(1.0, alpha * 1.8)), HORIZONTAL_ALIGNMENT_CENTER, pr.size.x * 0.84)
