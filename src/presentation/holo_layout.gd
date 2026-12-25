## Green holo redraw of an original 320x200 OMF:2097 screen at HD: every element keeps its
## logical position/size (rects come from the BK sprites / upstream coordinates) and is drawn
## as a vector holo element (HoloUi/MenuHud style) in screen pixels. Text keeps the original
## line breaks (wrapped by the original font's character count) but uses the HD font.
class_name HoloLayout
extends RefCounted

const BASE: Vector2 = Vector2(320, 200)

var ci: CanvasItem
var sc: float = 1.0
var off: Vector2 = Vector2.ZERO
var adv: float = 6.0
var cell_h: float = 6.0
var t: float = 0.0
## Accent for the next button() calls (GREEN by default; mechlab TUNING sell mode uses orange).
var tint: Color = HoloUi.GREEN
## Logical px of padding each side inside text_box rects.
const TEXT_PAD: float = 1.5
const ORANGE: Color = Color(1.0, 0.55, 0.12)


## Responsive HD layout (owner: "a modern game"): content scales uniformly (sc) to fit the
## screen minus a small edge margin, and the leftover space is inserted at the split lines
## instead of letterboxing: elements left of split_x anchor to the left edge, right of it to
## the right edge (same for split_y: top / bottom). Rects straddling a split stretch (panels,
## consoles); textures use rk() to keep their aspect. The mapping is monotonic, so the original
## arrangement never overlaps. off = the left/top anchor origin (kept for old callers).
var size_px: Vector2 = Vector2.ZERO
var edge: float = 8.0
var extra: Vector2 = Vector2.ZERO
var split_x: float = 160.0
var split_y: float = 100.0


## Edge margin in screen px: ~10 px at 1080p, scaled with the screen height.
static func edge_margin(size: Vector2) -> float:
	return maxf(4.0, roundf(10.0 * minf(size.x, size.y) / 1080.0))


func _init(canvas: CanvasItem, size: Vector2, font: OmfBitmapFont, sx: float = 160.0, sy: float = 100.0) -> void:
	ci = canvas
	size_px = size
	split_x = sx
	split_y = sy
	edge = edge_margin(size)
	sc = minf((size.x - 2.0 * edge) / BASE.x, (size.y - 2.0 * edge) / BASE.y)
	off = Vector2(edge, edge).floor()
	extra = (size - 2.0 * edge * Vector2.ONE - BASE * sc).max(Vector2.ZERO).floor()
	if font != null:
		adv = font.advance
		cell_h = font.cell_h
	t = Time.get_ticks_msec() / 1000.0


## Screen x of logical x; an end edge exactly on the split stays with the left side.
func hx(lx: float, is_end: bool = false) -> float:
	return off.x + lx * sc + (extra.x if (lx > split_x if is_end else lx >= split_x) else 0.0)


func hy(ly: float, is_end: bool = false) -> float:
	return off.y + ly * sc + (extra.y if (ly > split_y if is_end else ly >= split_y) else 0.0)


## Logical rect -> screen rect; each edge follows its own anchor (straddling rects stretch).
func r(lr: Rect2) -> Rect2:
	var a: Vector2 = Vector2(hx(lr.position.x), hy(lr.position.y))
	var b: Vector2 = Vector2(hx(lr.end.x, true), hy(lr.end.y, true))
	return Rect2(a, b - a)


## Aspect-kept rect (textures, 3D views, icons): uniform size, centre anchored like the
## rect's centre (so it stays inside its stretched parent).
func rk(lr: Rect2) -> Rect2:
	var c: Vector2 = r(lr).get_center()
	return Rect2(c - lr.size * sc * 0.5, lr.size * sc)


func p(lp: Vector2) -> Vector2:
	return Vector2(hx(lp.x), hy(lp.y))


## Screen width of a logical span starting at lx (stretches when it crosses split_x).
func hw(lx: float, lw: float) -> float:
	return r(Rect2(lx, 0, lw, 1)).size.x


## Full-screen "cover" rect of the 320x200 room (BK background fills the screen, no bands).
func cover() -> Rect2:
	var cs: float = maxf(size_px.x / BASE.x, size_px.y / BASE.y)
	return Rect2((size_px - BASE * cs) * 0.5, BASE * cs)


## Logical rect in the cover-mapped room (sprites that belong to the BK background).
func rc(lr: Rect2) -> Rect2:
	var c: Rect2 = cover()
	var cs: float = c.size.x / BASE.x
	return Rect2(c.position + lr.position * cs, lr.size * cs)


## HD font size whose monospace advance (~0.6 em) fits the original glyph advance.
func px() -> int:
	return int(minf(adv / 0.6, cell_h * 1.0) * sc) # 1.0 (was 1.12): rows keep a gap, glyphs never touch the row below


## Screen backdrop + the original room image (BK background) as a dim green hologram.
func backdrop(size: Vector2, room: Array) -> void:
	HoloUi.backdrop(ci, size, t)
	for tex: Variant in room:
		if tex is Array and (tex as Array)[0] != null:
			ci.draw_texture_rect(tex[0], rc(tex[1]), false, Color(0.25, 0.75, 0.5, 0.42))
	var sl: Color = HoloUi.dim(HoloUi.GREEN, 0.03)
	var yy: float = 0.0
	while yy < size.y:
		ci.draw_line(Vector2(0, yy), Vector2(size.x, yy), sl, 1.0)
		yy += 3.0


## Holo panel of the same rect as an original bitmap panel.
func panel(lr: Rect2, col: Color = HoloUi.GREEN, fill: Color = HoloUi.PANEL, cut: float = 3.0, glow: bool = true) -> void:
	var rr: Rect2 = r(lr)
	var pts: PackedVector2Array = MenuHud.cut_rect(rr, cut * sc)
	ci.draw_colored_polygon(pts, fill)
	if glow:
		MenuHud.glow_line(ci, pts, col, maxf(1.0, 0.35 * sc))
	else:
		ci.draw_polyline(pts, col, maxf(1.0, 0.3 * sc), true)


## Holo button: dark translucent cut-corner rect, glowing outline; focused = bright pulsing fill.
## icon: optional original sprite texture drawn as a green hologram inside (or true colours).
func button(lr: Rect2, label: String, selected: bool, enabled: bool, margin: Array = [0, 0, 0, 0],
		top: bool = false, vertical: bool = false, icon: Texture2D = null, icon_rect: Rect2 = Rect2(), true_colors: bool = false) -> void:
	var rr: Rect2 = r(lr).grow(-0.5 * sc)
	var cut: float = minf(3.0, minf(lr.size.x, lr.size.y) * 0.25) * sc
	var pts: PackedVector2Array = MenuHud.cut_rect(rr, cut)
	var base: Color = tint if enabled else HoloUi.dim(tint, 0.3)
	var pulse: float = 0.8 + 0.2 * sin(t * 6.0)
	ci.draw_colored_polygon(pts, HoloUi.dim(tint, 0.85 * pulse) if selected and enabled else Color(0.0, 0.07, 0.05, 0.78))
	if icon != null:
		var mod: Color = Color(1, 1, 1, 1) if true_colors else (Color(0.0, 0.12, 0.06, 0.85) if selected and enabled else Color(tint.r, tint.g, tint.b, 0.75 if enabled else 0.3))
		ci.draw_texture_rect(icon, rk(icon_rect), false, mod)
	if selected:
		MenuHud.glow_line(ci, MenuHud.cut_rect(rr.grow(1.0 * sc), cut + 1.0 * sc), HoloUi.dim(base, pulse), maxf(1.0, 0.45 * sc))
	else:
		ci.draw_polyline(pts, HoloUi.dim(base, 0.75), maxf(1.0, 0.3 * sc), true)
	if label.is_empty():
		return
	var col: Color = HoloUi.TEXT_DARK if selected and enabled else base
	var tr: Rect2 = Rect2(lr.position.x + margin[0], lr.position.y + margin[2], lr.size.x - margin[0] - margin[1], lr.size.y - margin[2] - margin[3])
	if vertical:
		var y: float = tr.position.y + floorf((tr.size.y - label.length() * 7) / 2.0)
		for ch: String in label:
			text_line(Vector2(tr.position.x, y), ch, col, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)
			y += 7
	else:
		# a wrapped two-line label crowds the frame: prefer ONE line shrunk by <= 20% (then wrap)
		var up: String = label.to_upper()
		var f: Font = HoloUi.font()
		var avail: float = r(tr).size.x - 2.0 * TEXT_PAD * sc
		var bpx: int = px()
		if " " in up and TextFit.text_w(f, up, bpx) > avail and TextFit.text_w(f, up, int(bpx * 0.8)) <= avail * TextFit.PAD_FRAC:
			var one: Rect2 = Rect2(tr.position.x, tr.position.y, tr.size.x, tr.size.y)
			var fpx: int = TextFit.fit_px(f, up, bpx, avail * TextFit.PAD_FRAC, int(bpx * 0.8))
			var ty: float = tr.position.y if top else tr.position.y + floorf((tr.size.y - cell_h) / 2.0)
			text_line(Vector2(one.position.x + TEXT_PAD, ty), up, col, HORIZONTAL_ALIGNMENT_CENTER, one.size.x - 2.0 * TEXT_PAD, fpx, true)
		else:
			text_box(tr, label, col, 1, 0 if top else 1, -1, false, TEXT_PAD)


## UiKit.text_line equivalent: top-left logical pos.
func text_line(lp: Vector2, s: String, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, lw: float = -1.0, size_px: int = 0, keep_case: bool = false) -> void:
	if not keep_case:
		s = s.to_upper() # labels/titles/buttons stay uppercase; prose (text_box) keeps the original case
	var f: Font = HoloUi.font()
	var fpx: int = size_px if size_px > 0 else px()
	var sw: float = hw(lp.x, lw) if lw > 0 else -1.0
	if sw > 0:
		# shrink-to-fit with ~4% padding (text never touches its frame), ellipsis below the minimum size
		var avail: float = sw * TextFit.PAD_FRAC
		var natural: float = TextFit.text_w(f, s, fpx)
		if natural > avail:
			fpx = TextFit.fit_px(f, s, fpx, avail, mini(TextFit.MIN_PX, fpx))
			if TextFit.text_w(f, s, fpx) > sw:
				TextFit.report("clip", s, TextFit.text_w(f, s, fpx), sw)
				s = TextFit.ellipsize(f, s, fpx, sw)
			elif TextFit.audit and fpx < int(4.5 * sc):
				TextFit.report("tiny", s, fpx, 0)
	var pos: Vector2 = p(lp) + Vector2(0, cell_h * sc * 0.5 + fpx * 0.36)
	ci.draw_string(f, pos, s, align, sw, fpx, col)


## UiKit.text_center equivalent.
func text_center(y: float, x0: float, w: float, s: String, col: Color) -> void:
	text_line(Vector2(x0, y), s, col, HORIZONTAL_ALIGNMENT_CENTER, w)


## Greedy word wrap of s (paragraphs split on \n) to at most max_chars per line.
static func wrap_lines(s: String, max_chars: int) -> PackedStringArray:
	var lines: PackedStringArray = []
	for para: String in s.replace("\r", "").split("\n"):
		var line: String = ""
		for word: String in para.split(" ", false):
			if line.is_empty():
				line = word
			elif line.length() + 1 + word.length() <= max_chars:
				line += " " + word
			else:
				lines.append(line)
				line = word
		if not line.is_empty():
			lines.append(line)
	return lines


## Narrowest column count (<= max_cols) that keeps the line count the text needs at max_cols,
## so the box re-flows to the text instead of keeping its maximum width. Returns the width of
## the longest wrapped line (>= min_cols), i.e. the real text width in characters.
static func fit_cols(s: String, max_cols: int, min_cols: int = 1) -> int:
	max_cols = maxi(max_cols, 1)
	var rows: int = wrap_lines(s, max_cols).size()
	var c: int = max_cols
	while c > 1 and wrap_lines(s, c - 1).size() == rows:
		c -= 1
	var widest: int = 0
	for l: String in wrap_lines(s, c):
		widest = maxi(widest, l.length())
	return clampi(maxi(widest, min_cols), 1, max_cols)


## Dialogue box sized to its text (logical units): width = wrapped text width + 2 pad.x, never
## wider than max_w; height = rows * line height + 2 pad.y. Returns {size, cols, rows}.
static func dialogue_size(s: String, adv_w: float, cell_height: float, max_w: float, pad: Vector2 = Vector2(5, 4), min_cols: int = 13) -> Dictionary:
	var max_cols: int = maxi(1, int((max_w - 2.0 * pad.x) / adv_w))
	var cols: int = fit_cols(s, max_cols, mini(min_cols, max_cols))
	var rows: int = maxi(1, wrap_lines(s, cols).size())
	return {"size": Vector2(cols * adv_w + 2.0 * pad.x, rows * (cell_height + 1.0) - 1.0 + 2.0 * pad.y), "cols": cols, "rows": rows}


## PalTex.draw_text equivalent: same wrapping (original char count), halign 0/1/2, valign 0 top / 1 centre.
## `reveal` >= 0 draws only the first `reveal` characters of `s`, laid out like the whole text
## (typewriter reveal without words jumping between lines).
## `pad` > 0 keeps that many logical px free at each side and ~0.75 px above/below (buttons, bars
## whose frame is the rect itself); 0 = rect is already the padded inner box (dialogue boxes).
func text_box(lr: Rect2, s: String, col: Color, halign: int = 1, valign: int = 1, reveal: int = -1, keep_case: bool = true, pad: float = 0.0) -> void:
	if s.is_empty():
		return
	var f: Font = HoloUi.font()
	var base: int = px()
	var iw: float = maxf(1.0, lr.size.x - 2.0 * pad)
	var sr: Rect2 = r(lr)
	var avail_w: float = maxf(1.0, sr.size.x - 2.0 * pad * sc)
	var avail_h: float = maxf(1.0, sr.size.y - 1.5 * sc) if pad > 0.0 else sr.size.y + 0.5 * sc
	var max_chars: int = maxi(1, int(iw / adv))
	var lines: PackedStringArray = []
	for para: String in s.replace("\r", "").split("\n"):
		var line: String = ""
		for word: String in para.split(" ", false):
			if line.is_empty():
				line = word
			elif line.length() + 1 + word.length() <= max_chars:
				line += " " + word
			else:
				lines.append(line)
				line = word
		if not line.is_empty():
			lines.append(line)
	var lh: float = cell_h + 1
	var fpx: int = base
	# measure: original char-count lines must fit the rect width and height at the HD font, else
	# re-wrap by measured width and shrink the font until the block fits (min readable size)
	var shown: String = s.replace("\r", "") if keep_case else s.replace("\r", "").to_upper()
	var widest: float = 0.0
	for l: String in lines:
		widest = maxf(widest, TextFit.text_w(f, l if keep_case else l.to_upper(), base))
	if widest > avail_w or (lines.size() * lh - 1.0) * sc > avail_h:
		var fb: Dictionary = TextFit.fit_block(f, shown, base, avail_w, avail_h, mini(TextFit.MIN_PX, base), (lh * sc) / maxf(1.0, base))
		fpx = fb["px"]
		lines = fb["lines"]
		lh = fb["line_h"] / sc
		if not fb["ok"]:
			TextFit.report("clip", s, lines.size() * fb["line_h"], avail_h)
		keep_case = true # already case-converted above
	var total: float = lines.size() * lh - 1
	var y: float = lr.position.y
	if valign == 1:
		y += floorf((lr.size.y - total) / 2.0)
	var al: int = [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_RIGHT][clampi(halign, 0, 2)]
	var left: int = reveal
	for line: String in lines:
		var part: String = line
		if reveal >= 0:
			part = line.substr(0, maxi(left, 0))
			left -= line.length() + 1
			if part.is_empty():
				break
			if al != HORIZONTAL_ALIGNMENT_LEFT and part.length() < line.length():
				part = part + " ".repeat(line.length() - part.length()) # keep the full line's alignment
		text_line(Vector2(lr.position.x + pad, y), part, col, al, iw, fpx, keep_case)
		y += lh


## gauge.c at the same logical spot: count blocks of w x 3 (3 small / 8 big), lit first.
func gauge(at: Vector2, count: int, lit: int, big: bool, col: Color = HoloUi.GREEN) -> void:
	# one rigid piece anchored at its start (never split by the responsive gap)
	var o: Vector2 = p(at)
	var w: float = 8.0 if big else 3.0
	var g: Callable = func(lr: Rect2) -> Rect2: return Rect2(o + (lr.position - at) * sc, lr.size * sc)
	var bg: Rect2 = g.call(Rect2(at, Vector2(count * w, 3)))
	ci.draw_rect(bg.grow(0.4 * sc), Color(0, 0.06, 0.03, 0.85))
	for i: int in count:
		var on: bool = i < lit
		var br: Rect2 = g.call(Rect2(at.x + i * w + 0.25, at.y + 0.25, w - 0.9, 2.5))
		ci.draw_rect(br, col if on else HoloUi.dim(col, 0.13))
	if lit > 0:
		var lr: Rect2 = g.call(Rect2(at, Vector2(mini(lit, count) * w, 3)))
		ci.draw_rect(lr.grow(0.8 * sc), HoloUi.dim(col, 0.12))


## Portrait in a holo frame at the original photo rect.
func portrait(tex: Texture2D, lr: Rect2, col: Color = HoloUi.GREEN, mirror: bool = false) -> void:
	HoloUi.portrait(ci, tex, rk(lr), sc / 3.6, mirror, col, t)
