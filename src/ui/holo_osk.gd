## Holo-green on-screen keyboard for the tournament name entry (docs/design/OSK.md).
## Pure policy/navigation functions are static (unit-tested); the node draws a key grid and
## turns d-pad/stick (move), A (type), B (backspace), X (space), Start (confirm) and mouse/touch
## taps into `key_pressed(key)`. The owner of the text (mechlab) applies it through
## NewPilotFlow.apply_key, so the name rules are the keyboard's.
class_name HoloOsk
extends Control

signal key_pressed(key: String)

const MODE_AUTO: int = 0
const MODE_ON: int = 1
const MODE_OFF: int = 2

const GREEN: Color = Color(0.25, 1.0, 0.55)
const PANEL: Color = Color(0.0, 0.06, 0.05, 0.92)
const ROWS: Array = [
	["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"],
	["Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P"],
	["A", "S", "D", "F", "G", "H", "J", "K", "L"],
	["Z", "X", "C", "V", "B", "N", "M", "BACK"],
	["SPACE", "OK"],
]
const WIDE: Dictionary = {"SPACE": 4.0, "OK": 2.0, "BACK": 2.0}

var cursor: Vector2i = Vector2i(0, 1)
var _keys: Array = [] # [Rect2, key]


# ---- pure logic (unit-tested) ---------------------------------------------------------

## platform_flags: {android: bool, steam_deck: bool}. The OSK is wanted on Android and
## Steam Deck, and on any touch device with no physical keyboard; a gamepad alone also
## needs it (nothing else can type a name).
static func needs_osk(platform_flags: Dictionary, has_touch: bool, has_keyboard: bool, joypad: bool) -> bool:
	if bool(platform_flags.get("android", false)) or bool(platform_flags.get("steam_deck", false)):
		return true
	if has_keyboard:
		return false
	return has_touch or joypad


## --osk=on|off|auto -> MODE_*; -1 otherwise.
static func parse_mode(s: String) -> int:
	return {"auto": MODE_AUTO, "on": MODE_ON, "off": MODE_OFF}.get(s.to_lower(), -1)


static func should_show(mode: int, platform_flags: Dictionary, has_touch: bool, has_keyboard: bool, joypad: bool) -> bool:
	if mode == MODE_ON:
		return true
	if mode == MODE_OFF:
		return false
	return needs_osk(platform_flags, has_touch, has_keyboard, joypad)


## Android asks the system keyboard first; the holo grid is the fallback everywhere else.
static func use_native(platform_flags: Dictionary, native_supported: bool) -> bool:
	return bool(platform_flags.get("android", false)) and native_supported


## SteamOS detection (no OS.has_feature('steam_deck')): SteamDeck=1 / SteamOS=1 env or the
## os-release text naming SteamOS.
static func is_steam_deck(env_steamdeck: String, env_steamos: String, os_release: String) -> bool:
	return env_steamdeck == "1" or env_steamos == "1" or os_release.to_lower().contains("steamos")


static func platform_flags() -> Dictionary:
	var rel: String = FileAccess.get_file_as_string("/etc/os-release") if FileAccess.file_exists("/etc/os-release") else ""
	return {"android": OS.has_feature("android"),
		"steam_deck": is_steam_deck(OS.get_environment("SteamDeck"), OS.get_environment("SteamOS"), rel)}


## Cursor step on the key grid; rows differ in width, so the column is clamped (and the
## wide bottom row maps by position).
static func move(c: Vector2i, dir: Vector2i) -> Vector2i:
	var r: int = (c.y + dir.y + ROWS.size()) % ROWS.size()
	var from_n: int = (ROWS[c.y] as Array).size()
	var to_n: int = (ROWS[r] as Array).size()
	var x: int = c.x
	if dir.y != 0:
		x = int(float(c.x) * to_n / from_n)
	else:
		x = (c.x + dir.x + to_n) % to_n
	return Vector2i(clampi(x, 0, to_n - 1), r)


static func key_at(c: Vector2i) -> String:
	return String((ROWS[c.y] as Array)[c.x])


## Key rectangles inside `area` ([Rect2, key, cursor] for every key).
static func layout(area: Rect2) -> Array:
	var out: Array = []
	var gap: float = area.size.y * 0.02
	var kh: float = (area.size.y - gap * (ROWS.size() + 1)) / ROWS.size()
	var unit: float = (area.size.x - gap * 11.0) / 10.0
	for ry: int in ROWS.size():
		var row: Array = ROWS[ry]
		var units: float = 0.0
		for k: String in row:
			units += float(WIDE.get(k, 1.0))
		var w: float = units * unit + gap * (row.size() - 1)
		var x: float = area.position.x + (area.size.x - w) * 0.5
		var y: float = area.position.y + gap + ry * (kh + gap)
		for rx: int in row.size():
			var kw: float = float(WIDE.get(row[rx], 1.0)) * unit + (gap * (float(WIDE.get(row[rx], 1.0)) - 1.0) if WIDE.has(row[rx]) else 0.0)
			out.append([Rect2(x, y, kw, kh), row[rx], Vector2i(rx, ry)])
			x += kw + gap
	return out


## Joypad button -> key (A type, B backspace, X space, Start confirm); "" otherwise.
static func pad_key(button: int, cur: Vector2i) -> String:
	match button:
		JOY_BUTTON_A: return key_at(cur)
		JOY_BUTTON_B: return "BACK"
		JOY_BUTTON_X: return "SPACE"
		JOY_BUTTON_START: return "OK"
	return ""


# ---- node ------------------------------------------------------------------------------

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func open() -> void:
	visible = true
	cursor = Vector2i(0, 1)
	queue_redraw()


func close() -> void:
	visible = false


func area() -> Rect2:
	var s: Vector2 = get_viewport_rect().size
	var w: float = minf(s.x * 0.92, s.y * 1.35)
	var h: float = minf(s.y * 0.40, w * 0.36)
	return Rect2((s.x - w) * 0.5, s.y - h - s.y * 0.03, w, h)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventJoypadMotion:
		return
	var d: Vector2i = Vector2i.ZERO
	if event is InputEventJoypadButton and event.pressed:
		var jb: InputEventJoypadButton = event
		match jb.button_index:
			JOY_BUTTON_DPAD_UP: d = Vector2i(0, -1)
			JOY_BUTTON_DPAD_DOWN: d = Vector2i(0, 1)
			JOY_BUTTON_DPAD_LEFT: d = Vector2i(-1, 0)
			JOY_BUTTON_DPAD_RIGHT: d = Vector2i(1, 0)
			_:
				var k: String = pad_key(jb.button_index, cursor)
				if not k.is_empty():
					key_pressed.emit(k)
					get_viewport().set_input_as_handled()
					queue_redraw()
					return
		if d != Vector2i.ZERO:
			cursor = move(cursor, d)
			get_viewport().set_input_as_handled()
			queue_redraw()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for e: Array in layout(area()):
			if (e[0] as Rect2).has_point(event.position):
				cursor = e[2]
				key_pressed.emit(e[1])
				get_viewport().set_input_as_handled()
				queue_redraw()
				return
	if event is InputEventMouseMotion:
		for e: Array in layout(area()):
			if (e[0] as Rect2).has_point(event.position) and e[2] != cursor:
				cursor = e[2]
				queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var a: Rect2 = area()
	draw_rect(a.grow(a.size.y * 0.03), PANEL)
	draw_rect(a.grow(a.size.y * 0.03), GREEN, false, 2.0)
	var font: Font = ThemeDB.fallback_font
	for e: Array in layout(a):
		var r: Rect2 = e[0]
		var sel: bool = e[2] == cursor
		draw_rect(r, Color(GREEN, 0.38) if sel else Color(0.0, 0.14, 0.1, 0.9))
		draw_rect(r, GREEN if sel else Color(GREEN, 0.45), false, 2.0 if sel else 1.0)
		var label: String = {"BACK": "<-", "SPACE": "SPACE", "OK": "OK"}.get(e[1], e[1])
		var fs: int = int(r.size.y * 0.5)
		var ts: Vector2 = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(font, r.position + Vector2((r.size.x - ts.x) * 0.5, (r.size.y + fs * 0.7) * 0.5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE if sel else GREEN)
