## Shared OMF-style GUI drawing for the ported menus (dialogs, vertical menus, grid backgrounds).
## Mirrors OpenOMF game/gui (dialog.c: FONT_BIG title + YES/NO row in a frame at x,y of width
## 320 - 2x and height 60; menu_background.c grid; text colours TEXT_MEDIUM_GREEN 0xFE,
## TEXT_BRIGHT_GREEN 0xFD, disabled 0xC0 from the MAIN.BK palette, see menu_colors.json).
class_name UiKit
extends RefCounted

const LOCAL_UI: String = "res://assets/ui/unlicensed/"

static var _colors: Dictionary = {}
static var _font_big: OmfBitmapFont
static var _font_small: OmfBitmapFont


static func color(idx: String) -> Color:
	if _colors.is_empty():
		_colors = {"0xC0": Color("#796945"), "0xFD": Color("#5cfc5c"), "0xFE": Color("#00a800"), "0xFF": Color("#a8fca8")}
		var p: String = LOCAL_UI + "main/menu_colors.json"
		if FileAccess.file_exists(p):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
			if d is Dictionary:
				for k: String in d:
					_colors[k] = Color(String(d[k]))
	return _colors.get(idx, Color.WHITE)


static func font_big() -> OmfBitmapFont:
	if _font_big == null:
		_font_big = OmfBitmapFont.load_font(LOCAL_UI + "fonts/graphchr.png", 8)
	return _font_big


static func font_small() -> OmfBitmapFont:
	if _font_small == null:
		_font_small = OmfBitmapFont.load_font(LOCAL_UI + "fonts/charsmal.png", 6)
	return _font_small


## menu_background_create(): dark box with a 5 px grid and a double border.
static func draw_box(c: CanvasItem, r: Rect2, alpha: float = 0.75) -> void:
	c.draw_rect(r, Color(0, 0, 0, alpha))
	var grid: Color = Color(0.0, 0.25, 0.0, 0.8)
	for x: int in range(5, int(r.size.x), 5):
		c.draw_rect(Rect2(r.position.x + x, r.position.y, 1, r.size.y), grid)
	for y: int in range(4, int(r.size.y), 5):
		c.draw_rect(Rect2(r.position.x, r.position.y + y, r.size.x, 1), grid)
	c.draw_rect(Rect2(r.position + Vector2(0.5, 0.5), r.size - Vector2(1, 1)), color("0xFE"), false, 1.0)
	c.draw_rect(Rect2(r.position + Vector2(2.5, 2.5), r.size - Vector2(5, 5)), Color(0, 0.4, 0, 1), false, 1.0)


static func text_line(c: CanvasItem, f: OmfBitmapFont, pos: Vector2, s: String, col: Color, shadow: bool = true) -> void:
	if f == null:
		c.draw_string(ThemeDB.fallback_font, pos + Vector2(0, 7), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, col)
		return
	if shadow:
		f.draw(c, pos + Vector2(1, 1), s, Color(0, 0, 0, 0.8))
	f.draw(c, pos, s, col)


static func text_width(f: OmfBitmapFont, s: String) -> int:
	return f.text_width(s) if f != null else s.length() * 8


static func text_center(c: CanvasItem, f: OmfBitmapFont, y: float, x0: float, w: float, s: String, col: Color) -> void:
	text_line(c, f, Vector2(x0 + floorf((w - text_width(f, s)) / 2.0), y), s, col)


## dialog_create(DIALOG_STYLE_YES_NO, text, x, y)
static func draw_dialog(c: CanvasItem, f: OmfBitmapFont, _pal: PackedColorArray, at: Vector2, text: String, yes: bool,
		style_ok: bool = false) -> void:
	var w: float = 320 - 2 * at.x
	var r: Rect2 = Rect2(at, Vector2(w, 60))
	draw_box(c, r, 0.9)
	PalTex.draw_text(c, f if f != null else font_big(), Rect2(at.x + 2, at.y + 4, w - 4, 36), text, color("0xFE"))
	if style_ok:
		text_center(c, f, at.y + 44, at.x, w, "OK", color("0xFD"))
		return
	text_center(c, f, at.y + 44, at.x, w / 2, "YES", color("0xFD") if yes else color("0xFE"))
	text_center(c, f, at.y + 44, at.x + w / 2, w / 2, "NO", color("0xFD") if not yes else color("0xFE"))


## Vertical text menu: items [[label, enabled], ...], selected index.
static func draw_menu(c: CanvasItem, f: OmfBitmapFont, r: Rect2, items: Array, selected: int, line_h: int = 11,
		center: bool = true) -> void:
	var y: float = r.position.y
	for i: int in items.size():
		var it: Array = items[i]
		var col: Color = color("0xC0")
		if it[1]:
			col = color("0xFF") if i == selected else color("0xFE")
		elif i == selected:
			col = color("0xC0").lightened(0.3)
		if center:
			text_center(c, f, y, r.position.x, r.size.x, String(it[0]), col)
		else:
			text_line(c, f, Vector2(r.position.x + 2, y), String(it[0]), col)
		y += line_h


## Looping music player child (menu/end tracks are PSM converted to ogg by extract_local.py).
static func play_music(parent: Node, path: String, volume_db: float = -6.0) -> void:
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	parent.add_child(p)
	p.play()
