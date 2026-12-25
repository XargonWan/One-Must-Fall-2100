## HD green holo cyberpunk drawing kit for the selection / tournament screens, same visual
## language as MenuHud (GREEN/GREEN_DIM/PANEL, cut_rect, glow_line). Screens draw in real
## screen pixels with s = size.y / 720. `HoloUi.hd` is the session switch: `--menu-2d`,
## headless runs or F4 fall back to the original 320x200 2D screens.
class_name HoloUi
extends RefCounted

const GREEN: Color = MenuHud.GREEN
const GREEN_DIM: Color = MenuHud.GREEN_DIM
const PANEL: Color = MenuHud.PANEL
const TEXT_DARK: Color = MenuHud.TEXT_DARK
const P1: Color = Color(0.25, 1.0, 0.55)
const P2: Color = Color(0.3, 0.8, 1.0)
const AMBER: Color = Color(1.0, 0.8, 0.3)

static var hd: bool = true
static var _hd_init: bool = false
static var _font: Font


static func is_hd() -> bool:
	if not _hd_init:
		_hd_init = true
		hd = not ("--menu-2d" in OS.get_cmdline_user_args()) and DisplayServer.get_name() != "headless"
	return hd


## True when the event is the F4 2D/HD toggle (handled; caller redraws / rebuilds).
static func toggle_event(event: InputEvent) -> bool:
	# F4 2D fallback is a dev tool only (owner: OMF:2100 exposes no 2D option)
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F4:
		is_hd()
		hd = not hd
		return true
	return false


static func font() -> Font:
	if _font == null:
		var sf: SystemFont = SystemFont.new()
		sf.font_names = ["JetBrains Mono", "DejaVu Sans Mono", "Liberation Mono", "Noto Sans Mono", "monospace"]
		sf.font_weight = 600
		sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_font = sf
	return _font


static func scale(size: Vector2) -> float:
	return maxf(minf(size.y / 720.0, size.x / 1280.0), 0.4)


static func dim(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)


## Dark backdrop: vertical gradient, faint perspective grid floor, scanlines, vignette band.
static func backdrop(ci: CanvasItem, size: Vector2, t: float) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0.004, 0.012, 0.02))
	var steps: int = 24
	for i: int in steps:
		var y0: float = size.y * i / steps
		var k: float = float(i) / steps
		ci.draw_rect(Rect2(0, y0, size.x, size.y / steps + 1), Color(0.0, 0.05 + 0.05 * k, 0.04 + 0.03 * k, 0.6))
	var hz: float = size.y * 0.62
	var g: Color = dim(GREEN, 0.07)
	for i: int in range(-24, 25):
		var x: float = size.x * 0.5 + i * size.x * 0.05
		ci.draw_line(Vector2(size.x * 0.5 + i * size.x * 0.012, hz), Vector2(x + (x - size.x * 0.5) * 1.5, size.y), g, 1.0)
	var off: float = fmod(t * 0.15, 1.0)
	for j: int in 12:
		var f: float = pow((j + off) / 12.0, 2.0)
		var y: float = hz + (size.y - hz) * f
		ci.draw_line(Vector2(0, y), Vector2(size.x, y), dim(GREEN, 0.03 + 0.07 * f), 1.0)
	ci.draw_line(Vector2(0, hz), Vector2(size.x, hz), dim(GREEN, 0.18), 1.0)
	var sl: Color = dim(GREEN, 0.018)
	var yy: float = 0.0
	while yy < size.y:
		ci.draw_line(Vector2(0, yy), Vector2(size.x, yy), sl, 1.0)
		yy += 3.0


## Translucent cut-corner panel with glowing outline and optional title tab.
static func panel(ci: CanvasItem, r: Rect2, s: float, title: String = "", col: Color = GREEN, fill: Color = PANEL) -> void:
	var cut: float = 14.0 * s
	ci.draw_colored_polygon(MenuHud.cut_rect(r, cut), fill)
	MenuHud.glow_line(ci, MenuHud.cut_rect(r, cut), col, maxf(1.0, 1.3 * s))
	if not title.is_empty():
		var px: int = int(14 * s)
		var tw: float = font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var tb: Rect2 = Rect2(r.position.x + cut + 4 * s, r.position.y - 11 * s, tw + 22 * s, 22 * s)
		ci.draw_colored_polygon(MenuHud.cut_rect(tb, 6 * s), col)
		text(ci, Vector2(tb.position.x + 11 * s, tb.position.y + 16 * s), title, px, TEXT_DARK)


static func text(ci: CanvasItem, pos: Vector2, s: String, px: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1) -> void:
	TextFit.draw(ci, font(), pos, s, px, col, align, width)


## Word-wrapped text block inside r (top-left baseline handled); shrinks (down to a readable
## minimum) so the wrapped block fits the rect height, ellipsis on the last row beyond that.
static func paragraph(ci: CanvasItem, r: Rect2, s: String, px: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, reveal: int = -1) -> void:
	var txt: String = s.replace("\r", "")
	var fb: Dictionary = TextFit.fit_block(font(), txt, maxi(px, 6), r.size.x, r.size.y, mini(TextFit.MIN_PX, maxi(px, 6)), 1.25)
	if not fb["ok"]:
		TextFit.report("clip", s, fb["lines"].size() * fb["line_h"], r.size.y)
	var fpx: int = fb["px"]
	var y: float = r.position.y + fpx
	var left: int = reveal # typewriter: the layout/size come from the FULL text, only the prefix is drawn
	for line: String in fb["lines"]:
		var part: String = line
		if reveal >= 0:
			part = line.substr(0, maxi(left, 0))
			left -= line.length() + 1
			if part.is_empty():
				break
		ci.draw_string(font(), Vector2(r.position.x, y), part, align, r.size.x, fpx, col)
		y += fb["line_h"]


## Segmented stat bar (value 0..max).
static func bar(ci: CanvasItem, r: Rect2, value: float, max_v: float, col: Color = GREEN, segs: int = 20) -> void:
	ci.draw_rect(r, Color(0, 0.06, 0.03, 0.9))
	var gap: float = clampf(r.size.x / segs * 0.18, 1.0, maxf(1.0, r.size.y * 0.2))
	var sw: float = (r.size.x - gap * (segs + 1)) / segs
	var lit: int = int(round(clampf(value / maxf(max_v, 0.001), 0.0, 1.0) * segs))
	for i: int in segs:
		var on: bool = i < lit
		ci.draw_rect(Rect2(r.position.x + gap + i * (sw + gap), r.position.y + gap, sw, r.size.y - 2 * gap),
				col if on else dim(col, 0.12))
	ci.draw_rect(r, dim(col, 0.6), false, 1.0)


## Glowing selection highlight: filled cut bar + outer glow (focused item). pulse 0..1.
static func highlight(ci: CanvasItem, r: Rect2, s: float, t: float, col: Color = GREEN, filled: bool = true) -> void:
	var pulse: float = 0.8 + 0.2 * sin(t * 6.0)
	if filled:
		ci.draw_colored_polygon(MenuHud.cut_rect(r, 7 * s), dim(col, pulse))
	MenuHud.glow_line(ci, MenuHud.cut_rect(r.grow(2 * s), 9 * s), dim(col, pulse), maxf(1.0, 1.6 * s))


## Portrait in an oblique-cut frame with scanlines (mirror = facing left, P2 side).
static var _content_cache: Dictionary = {}


## Opaque content rect of a portrait texture (alpha > 0.1), cached; full rect if unknown.
static func content_rect(tex: Texture2D) -> Rect2:
	if tex == null:
		return Rect2()
	var key: int = tex.get_instance_id()
	if _content_cache.has(key):
		return _content_cache[key]
	var base: Texture2D = (tex as CanvasTexture).diffuse_texture if tex is CanvasTexture else tex
	var r: Rect2 = Rect2(Vector2.ZERO, tex.get_size())
	if base != null:
		var img: Image = base.get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			var u: Rect2i = img.get_used_rect()
			if u.size.x > 0 and u.size.y > 0:
				r = Rect2(u)
	_content_cache[key] = r
	return r


## Frame size that hugs the portrait content at height h (plus pad on the sides).
static func portrait_width_for(tex: Texture2D, h: float, pad: float) -> float:
	var c: Rect2 = content_rect(tex)
	if c.size.y <= 0:
		return h * 4.0 / 3.0
	return c.size.x * h / c.size.y + 2.0 * pad


static func portrait(ci: CanvasItem, tex: Texture2D, r: Rect2, s: float, mirror: bool, col: Color = GREEN, t: float = 0.0) -> void:
	var cut: float = r.size.x * 0.14
	var pts: PackedVector2Array
	if mirror:
		pts = PackedVector2Array([r.position, Vector2(r.end.x - cut, r.position.y), Vector2(r.end.x, r.position.y + cut),
			r.end, Vector2(r.position.x + cut, r.end.y), Vector2(r.position.x, r.end.y - cut), r.position])
	else:
		pts = PackedVector2Array([Vector2(r.position.x + cut, r.position.y), Vector2(r.end.x, r.position.y),
			Vector2(r.end.x, r.end.y - cut), Vector2(r.end.x - cut, r.end.y), Vector2(r.position.x, r.end.y),
			Vector2(r.position.x, r.position.y + cut), Vector2(r.position.x + cut, r.position.y)])
	ci.draw_colored_polygon(pts, Color(0, 0.05, 0.03, 0.95))
	if tex != null:
		PilotPortraits.draw_fill(ci, tex, r, pts, mirror)
		var y: float = r.position.y
		while y < r.end.y:
			ci.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(0, 0.1, 0.05, 0.18), 1.0)
			y += 3.0 * maxf(s, 0.7)
		# mask cut corners
		var c1: PackedVector2Array
		var c2: PackedVector2Array
		if mirror:
			c1 = PackedVector2Array([Vector2(r.end.x - cut, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.position.y + cut)])
			c2 = PackedVector2Array([Vector2(r.position.x, r.end.y - cut), Vector2(r.position.x + cut, r.end.y), Vector2(r.position.x, r.end.y)])
		else:
			c1 = PackedVector2Array([r.position, Vector2(r.position.x + cut, r.position.y), Vector2(r.position.x, r.position.y + cut)])
			c2 = PackedVector2Array([Vector2(r.end.x, r.end.y - cut), r.end, Vector2(r.end.x - cut, r.end.y)])
		ci.draw_colored_polygon(c1, Color(0.004, 0.03, 0.03))
		ci.draw_colored_polygon(c2, Color(0.004, 0.05, 0.04))
	var pulse: float = 0.85 + 0.15 * sin(t * 3.0)
	MenuHud.glow_line(ci, pts, dim(col, pulse), maxf(1.0, 1.5 * s))


## Bottom key-hint bar ([[key, action], ...]) with the prototype note on the left.
## Responsive edge margin (a few px from the screen edges, scaled; see HoloLayout).
static func edge(size: Vector2) -> float:
	return HoloLayout.edge_margin(size)


static func hint_bar(ci: CanvasItem, size: Vector2, s: float, hints: Array) -> void:
	var bar: Rect2 = Rect2(edge(size), size.y - edge(size) - 32 * s, size.x - 2.0 * edge(size), 32 * s)
	ci.draw_colored_polygon(MenuHud.cut_rect(bar, 10 * s), PANEL)
	MenuHud.glow_line(ci, MenuHud.cut_rect(bar, 10 * s), GREEN, maxf(1.0, 1.3 * s))
	var hx: float = bar.end.x - 16 * s
	var hpx: int = int(13 * s)
	var f: Font = font()
	# fit: the hint row (right-aligned) must not run into the NOTE text on the left
	hpx = TextFit.hint_px(f, hints, hpx, bar.size.x - 34 * s - TextFit.text_w(f, MenuHud.NOTE, hpx) - 24 * s, 48 * s)
	for k: int in range(hints.size() - 1, -1, -1):
		var key: String = hints[k][0]
		var act: String = hints[k][1]
		var aw: float = f.get_string_size(act, HORIZONTAL_ALIGNMENT_LEFT, -1, hpx).x
		var kw: float = f.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, hpx).x + 14 * s
		hx -= aw
		var by: float = bar.position.y + bar.size.y * 0.5 + hpx * 0.36
		text(ci, Vector2(hx, by), act, hpx, GREEN)
		hx -= kw + 8 * s
		ci.draw_rect(Rect2(hx, bar.position.y + 7 * s, kw, bar.size.y - 14 * s), GREEN)
		text(ci, Vector2(hx + 7 * s, by), key, hpx, TEXT_DARK)
		hx -= 26 * s
	text(ci, Vector2(bar.position.x + 18 * s, bar.position.y + bar.size.y * 0.5 + hpx * 0.36), MenuHud.NOTE, hpx, AMBER, HORIZONTAL_ALIGNMENT_LEFT, hx - (bar.position.x + 18 * s))


## Screen title top-left ("OMF:2100 // TITLE") with an underline.
static func header(ci: CanvasItem, size: Vector2, s: float, title: String, sub: String = "") -> void:
	var e: float = edge(size) + 4 * s
	text(ci, Vector2(e, 34 * s), "OMF:2100 //", int(12 * s), GREEN_DIM)
	text(ci, Vector2(e, 62 * s), title, int(26 * s), GREEN, HORIZONTAL_ALIGNMENT_LEFT, size.x - 2.0 * e - (TextFit.text_w(font(), sub, int(14 * s)) + 20 * s if not sub.is_empty() else 0.0))
	ci.draw_line(Vector2(e, 72 * s), Vector2(size.x - e, 72 * s), dim(GREEN, 0.35), 1.0)
	ci.draw_line(Vector2(e, 72 * s), Vector2(e + 320 * s, 72 * s), GREEN, maxf(1.0, 1.5 * s))
	if not sub.is_empty():
		text(ci, Vector2(0, 62 * s), sub, int(14 * s), GREEN_DIM, HORIZONTAL_ALIGNMENT_RIGHT, size.x - e)


## ---- pre-fight quote fields (VS screen: ARCADE, VERSUS, TRAINING, TOURNAMENT share these) ----
const QUOTE_TYPE_CPS: float = 45.0 # typing speed (chars/s), like the newsroom


## Two stacked fields inside r: [P1 box, P2 box]. The name tag is the panel tab drawn ABOVE
## each box (tab_h), so the speaker label never overlaps the text. P1 hugs the left, P2 the right.
static func quote_layout(r: Rect2, s: float) -> Array:
	var tab_h: float = 11.5 * s # the name tab hangs 11 s into the box: text starts below it
	var unit: float = r.size.y * 0.5
	var bh: float = maxf(unit - tab_h - 2.0 * s, 10.0 * s)
	var bw: float = r.size.x * 0.88
	return [
		Rect2(r.position.x, r.position.y + tab_h, bw, bh),
		Rect2(r.end.x - bw, r.position.y + unit + tab_h, bw, bh),
	]


## Characters revealed per side after `elapsed` seconds: P1 types first, P2 replies after.
static func quote_reveal(lines: Array, elapsed: float) -> Array:
	var l0: int = String(lines[0]).length()
	var l1: int = String(lines[1]).length()
	var n: float = elapsed * QUOTE_TYPE_CPS
	return [clampi(int(n), 0, l0), clampi(int(n - l0 - QUOTE_TYPE_CPS * 0.4), 0, l1)]


## Draws both quote fields (boxed, name tag above, typed out). `names` are the speaker labels
## (already resolved: pilot name, tournament name). P2's box appears when its first char types.
static func quote_fields(ci: CanvasItem, r: Rect2, s: float, lines: Array, names: Array, elapsed: float) -> void:
	var boxes: Array = quote_layout(r, s)
	var shown: Array = quote_reveal(lines, elapsed)
	var px: int = int(14 * s)
	for k: int in 2:
		if k == 1 and int(shown[1]) <= 0 and int(shown[0]) < String(lines[0]).length():
			continue
		var b: Rect2 = boxes[k]
		var col: Color = P1 if k == 0 else P2
		panel(ci, b, s, String(names[k]).to_upper(), col)
		var inner: Rect2 = Rect2(b.position.x + 22 * s, b.position.y + 11.5 * s, b.size.x - 44 * s, b.size.y - 12 * s)
		paragraph(ci, inner, String(lines[k]), px, col, HORIZONTAL_ALIGNMENT_LEFT if k == 0 else HORIZONTAL_ALIGNMENT_RIGHT, int(shown[k]))
