## Green cyberpunk HUD for the 3D main menu (own design, Cyberpunk-2077-like but green):
## dark translucent panels, thin glowing cut-corner outlines, title bar, item rows with a
## highlight bar, dimmed disabled rows, bottom key-hint bar, version + prototype labels.
## Pure CanvasItem drawing in screen pixels; item_at() hit-tests the rows of the last draw.
class_name MenuHud
extends RefCounted

static var LOGO: Texture2D = load("res://assets/ui/logo/omf2100_logo.png") if ResourceLoader.exists("res://assets/ui/logo/omf2100_logo.png") else null
const GREEN: Color = Color(0.25, 1.0, 0.55)
const GREEN_DIM: Color = Color(0.12, 0.45, 0.25)
const PANEL: Color = Color(0.0, 0.04, 0.02, 0.84)
const TEXT_DARK: Color = Color(0.0, 0.08, 0.03)
const NOTE: String = "OMF:2100 PROTOTYPE - NOT FINAL"

var font: Font
var rows: Array[Rect2] = []


func _init() -> void:
	var sf: SystemFont = SystemFont.new()
	sf.font_names = ["JetBrains Mono", "DejaVu Sans Mono", "Liberation Mono", "Noto Sans Mono", "monospace"]
	sf.font_weight = 600
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	font = sf


## Cut-corner rectangle outline points (top-left and bottom-right corners cut by c).
static func cut_rect(r: Rect2, c: float) -> PackedVector2Array:
	var a: Vector2 = r.position
	var b: Vector2 = r.end
	return PackedVector2Array([Vector2(a.x + c, a.y), Vector2(b.x, a.y), Vector2(b.x, b.y - c),
		Vector2(b.x - c, b.y), Vector2(a.x, b.y), Vector2(a.x, a.y + c), Vector2(a.x + c, a.y)])


static func glow_line(ci: CanvasItem, pts: PackedVector2Array, col: Color, w: float) -> void:
	for k: int in 3:
		var g: Color = col
		g.a = 0.10 - k * 0.025
		ci.draw_polyline(pts, g, w * (7.0 - k * 2.0), true)
	ci.draw_polyline(pts, col, w, true)


func _text(ci: CanvasItem, pos: Vector2, s: String, px: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1) -> void:
	TextFit.draw(ci, font, pos, s, px, col, align, width)


func item_at(p: Vector2) -> int:
	for i: int in rows.size():
		if rows[i].has_point(p):
			return i
	return -1


func draw(ci: CanvasItem, size: Vector2, title: String, items: Array, selected: int, t: float, top_level: bool) -> void:
	var s: float = maxf(size.y / 720.0, 0.5)
	var lw: float = maxf(1.0, 1.4 * s)
	# vignette strip behind the panel side for legibility
	var w: float = minf(size.x * 0.36, 540.0 * s)
	var x0: float = size.x - w - 48.0 * s
	var row_h: float = 34.0 * s
	var title_h: float = 46.0 * s
	var y0: float = 92.0 * s
	var h: float = title_h + 14.0 * s + items.size() * row_h + 40.0 * s
	var panel: Rect2 = Rect2(x0, y0, w, h)
	var cut: float = 18.0 * s
	ci.draw_colored_polygon(cut_rect(panel, cut), PANEL)
	# scanlines
	var sl: Color = Color(GREEN.r, GREEN.g, GREEN.b, 0.03)
	var y: float = y0 + 2.0
	while y < y0 + h - 2.0:
		ci.draw_line(Vector2(x0 + 4, y), Vector2(x0 + w - 4, y), sl, 1.0)
		y += 3.0 * s
	glow_line(ci, cut_rect(panel, cut), GREEN, lw)
	# title bar
	var tb: Rect2 = Rect2(x0 + 10 * s, y0 + 10 * s, w - 20 * s, title_h - 14 * s)
	ci.draw_colored_polygon(cut_rect(tb, 8 * s), Color(GREEN.r, GREEN.g, GREEN.b, 0.16))
	ci.draw_rect(Rect2(tb.position, Vector2(4 * s, tb.size.y)), GREEN)
	var tpx: int = int(20 * s)
	_text(ci, Vector2(tb.position.x + 16 * s, tb.position.y + tb.size.y * 0.5 + tpx * 0.36), title, tpx, GREEN, HORIZONTAL_ALIGNMENT_LEFT, tb.size.x - 16 * s - 110 * s)
	_text(ci, Vector2(tb.position.x, tb.position.y + tb.size.y * 0.5 + 5 * s), "OMF:2100 //", int(12 * s),
			GREEN_DIM, HORIZONTAL_ALIGNMENT_RIGHT, tb.size.x - 12 * s)
	# corner ticks + header decoration
	ci.draw_line(Vector2(x0 + w - 70 * s, y0 - 8 * s), Vector2(x0 + w, y0 - 8 * s), GREEN, lw)
	_text(ci, Vector2(x0, y0 - 14 * s), "SYS//ONLINE  NODE 2100", int(11 * s), GREEN_DIM)
	# rows
	rows.clear()
	var ry: float = y0 + title_h + 8 * s
	var ipx: int = int(17 * s)
	for i: int in items.size():
		var label: String = items[i][0]
		var enabled: bool = items[i][1]
		var rr: Rect2 = Rect2(x0 + 10 * s, ry + i * row_h, w - 20 * s, row_h - 4 * s)
		rows.append(rr)
		var base_y: float = rr.position.y + rr.size.y * 0.5 + ipx * 0.36
		var col: Color = GREEN if enabled else Color(GREEN_DIM.r, GREEN_DIM.g, GREEN_DIM.b, 0.75)
		if i == selected and enabled:
			var pulse: float = 0.85 + 0.15 * sin(t * 6.0)
			var hl: Color = GREEN
			hl.a = pulse
			ci.draw_colored_polygon(cut_rect(rr, 7 * s), hl)
			glow_line(ci, cut_rect(rr.grow(2 * s), 9 * s), GREEN, lw)
			col = TEXT_DARK
			_text(ci, Vector2(rr.position.x + 12 * s, base_y), "▶", ipx, TEXT_DARK)
		_text(ci, Vector2(rr.position.x + 40 * s, base_y), "%02d" % (i + 1), int(12 * s),
				TEXT_DARK if (i == selected and enabled) else GREEN_DIM)
		_text(ci, Vector2(rr.position.x + 70 * s, base_y), label, ipx, col, HORIZONTAL_ALIGNMENT_LEFT, rr.size.x - 70 * s - 96 * s)
		var val: String = "" if enabled else "LOCKED"
		if enabled and i == selected:
			val = "[ENTER]"
		if not val.is_empty():
			_text(ci, Vector2(rr.position.x, base_y), val, int(12 * s), col, HORIZONTAL_ALIGNMENT_RIGHT, rr.size.x - 12 * s)
		if i < items.size() - 1 and not (i == selected or i + 1 == selected):
			ci.draw_line(Vector2(rr.position.x + 70 * s, rr.end.y + 2 * s), Vector2(rr.end.x - 12 * s, rr.end.y + 2 * s),
					Color(GREEN.r, GREEN.g, GREEN.b, 0.12), 1.0)
	# panel footer status
	_text(ci, Vector2(x0 + 22 * s, y0 + h - 14 * s), "%d/%d AVAILABLE" % [items.filter(func(e: Array) -> bool: return e[1]).size(), items.size()],
			int(11 * s), GREEN_DIM)
	# bottom hint bar
	var bar: Rect2 = Rect2(24 * s, size.y - 56 * s, size.x - 48 * s, 34 * s)
	ci.draw_colored_polygon(cut_rect(bar, 10 * s), PANEL)
	glow_line(ci, cut_rect(bar, 10 * s), GREEN, lw)
	var hints: Array = [["ENTER", "SELECT"], ["ESC", "BACK" if not top_level else "—"], ["↑↓", "MOVE"]]
	if OS.is_debug_build():
		hints.append(["F4", "2D MENU"]) # dev only
	var hx: float = bar.end.x - 16 * s
	var hpx: int = int(13 * s)
	hpx = TextFit.hint_px(font, hints, hpx, bar.size.x - 34 * s - TextFit.text_w(font, NOTE, hpx) - 24 * s, 48 * s)
	for k: int in range(hints.size() - 1, -1, -1):
		var key: String = hints[k][0]
		var act: String = hints[k][1]
		var aw: float = font.get_string_size(act, HORIZONTAL_ALIGNMENT_LEFT, -1, hpx).x
		var kw: float = font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, hpx).x + 14 * s
		hx -= aw
		var by: float = bar.position.y + bar.size.y * 0.5 + hpx * 0.36
		_text(ci, Vector2(hx, by), act, hpx, GREEN)
		hx -= kw + 8 * s
		var kr: Rect2 = Rect2(hx, bar.position.y + 7 * s, kw, bar.size.y - 14 * s)
		ci.draw_rect(kr, GREEN)
		_text(ci, Vector2(hx + 7 * s, by), key, hpx, TEXT_DARK)
		hx -= 26 * s
	_text(ci, Vector2(bar.position.x + 18 * s, bar.position.y + bar.size.y * 0.5 + hpx * 0.36), NOTE, hpx,
			Color(1.0, 0.8, 0.3), HORIZONTAL_ALIGNMENT_LEFT, hx - (bar.position.x + 18 * s))
	# version label
	_text(ci, Vector2(0, size.y - 8 * s), "v" + str(ProjectSettings.get_setting("application/config/version", "?")),
			int(11 * s), GREEN_DIM, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 28 * s)
	# logo
	if LOGO != null:
		var lh: float = 120.0 * s # owner's OMF:2100 logo, top-left
		var lwid: float = lh * LOGO.get_width() / LOGO.get_height()
		var lr: Rect2 = Rect2(Vector2(16 * s, 12 * s), Vector2(lwid, lh))
		ci.draw_texture_rect(LOGO, lr, false)
		_logo_lightning(ci, lr, t, s)
	else:
		_text(ci, Vector2(48 * s, 64 * s), "ONE MUST FALL", int(30 * s), GREEN)
		_text(ci, Vector2(48 * s, 96 * s), "2100", int(30 * s), Color(1.0, 1.0, 1.0, 0.9))
		ci.draw_line(Vector2(48 * s, 108 * s), Vector2(300 * s, 108 * s), GREEN, lw)


# Occasional subtle lightning on the menu logo (echo of the intro strike): every ~6-11 s a short
# flicker with a small bolt across the logo and a brief overbright flash. Presentation-only RNG.
var _bolt_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _next_bolt: float = 4.0
var _bolt_t0: float = -10.0
var _bolt: Dictionary = {}


func _logo_lightning(ci: CanvasItem, lr: Rect2, t: float, s: float) -> void:
	if t >= _next_bolt:
		_bolt_t0 = t
		_next_bolt = t + _bolt_rng.randf_range(6.0, 11.0)
		var y0: float = lr.position.y + lr.size.y * _bolt_rng.randf_range(0.2, 0.8)
		var y1: float = lr.position.y + lr.size.y * _bolt_rng.randf_range(0.2, 0.8)
		_bolt = LightningFx.make_bolt(_bolt_rng, Vector2(lr.position.x + lr.size.x * 0.05, y0),
				Vector2(lr.end.x - lr.size.x * 0.05, y1), 0.12, 6, 0.4)
	var f: float = LightningFx.flicker(t - _bolt_t0, 0.35)
	if f <= 0.0 or _bolt.is_empty():
		return
	ci.draw_texture_rect(LOGO, lr, false, Color(3, 3, 3, 0.35 * f))
	LightningFx.draw_bolt(ci, _bolt, 0.8 * f, 1.3 * s)
