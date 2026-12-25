## Shared text-fit helper for custom-drawn (draw_string) UI text: measure, then shrink the
## font / wrap / ellipsize so a string fits its rect with padding, never below a readable size.
## Pure and Font-based, so it is unit-testable headless. Also hosts the dev overflow audit:
## `--text-audit` (or TextFit.audit = true) collects every string that still does not fit
## after fitting (clipped) and, optionally, every string that touches its frame.
## See docs/design/UI_TEXT_FIT.md.
class_name TextFit
extends RefCounted

## Smallest font size (screen px) any fitted text may shrink to.
const MIN_PX: int = 9
## Share of the available width a line may use before it counts as "touching the frame".
const TOUCH: float = 0.985

## Fitted text uses at most this share of the width (padding to the frame).
const PAD_FRAC: float = 0.96

static var audit: bool = false
static var audit_ctx: String = ""
static var reports: Array[String] = []
static var _seen: Dictionary = {}


static func _init_audit() -> void:
	if audit:
		return
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--text-audit"):
			audit = true
			audit_ctx = a.get_slice("=", 1) if "=" in a else ""


## Width of s at px.
static func text_w(f: Font, s: String, px: int) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## Largest size <= px (>= min_px) at which s fits `avail` wide; min_px if it never does.
static func fit_px(f: Font, s: String, px: int, avail: float, min_px: int = MIN_PX) -> int:
	var cur: int = maxi(px, min_px)
	if avail <= 0.0:
		return cur
	var w: float = text_w(f, s, cur)
	if w <= avail:
		return cur
	# widths are ~linear in px: jump close, then correct
	cur = maxi(min_px, int(floorf(cur * avail / w)))
	while cur > min_px and text_w(f, s, cur) > avail:
		cur -= 1
	return cur


## s cut with an ellipsis so it fits `avail` at px.
static func ellipsize(f: Font, s: String, px: int, avail: float) -> String:
	if text_w(f, s, px) <= avail:
		return s
	var lo: int = 0
	var hi: int = s.length()
	while lo < hi:
		var mid: int = (lo + hi + 1) / 2
		if text_w(f, s.substr(0, mid).strip_edges(false, true) + "…", px) <= avail:
			lo = mid
		else:
			hi = mid - 1
	return s.substr(0, lo).strip_edges(false, true) + "…"


## Word-wrap s (explicit \n kept) into lines no wider than `avail` at px. A single word wider
## than avail stays on its own line (callers then shrink).
static func wrap_lines(f: Font, s: String, px: int, avail: float) -> PackedStringArray:
	var lines: PackedStringArray = []
	for para: String in s.replace("\r", "").split("\n"):
		var line: String = ""
		for word: String in para.split(" ", false):
			if line.is_empty():
				line = word
			elif text_w(f, line + " " + word, px) <= avail:
				line += " " + word
			else:
				lines.append(line)
				line = word
		if not line.is_empty(): # empty paragraphs add no row (same as HoloLayout.text_box)
			lines.append(line)
	return lines


## Fit a wrapped block in w x h. Returns {px, lines, line_h, ok}: the largest size in
## [min_px, px] whose wrap fits the height (and no word wider than w); if even min_px does
## not fit, ok = false and the lines are cut to the rows that fit with an ellipsis on the last.
static func fit_block(f: Font, s: String, px: int, w: float, h: float, min_px: int = MIN_PX, lh: float = 1.25) -> Dictionary:
	var cur: int = maxi(px, min_px)
	while true:
		var lines: PackedStringArray = wrap_lines(f, s, cur, w)
		var widest: float = 0.0
		for l: String in lines:
			widest = maxf(widest, text_w(f, l, cur))
		var need: float = lines.size() * cur * lh
		if need <= h and widest <= w:
			return {"px": cur, "lines": lines, "line_h": cur * lh, "ok": true}
		if cur <= min_px:
			var rows: int = maxi(1, int(h / (cur * lh)))
			var out: PackedStringArray = lines.slice(0, rows)
			if lines.size() > rows or widest > w:
				out[out.size() - 1] = ellipsize(f, " ".join(lines.slice(rows - 1)), cur, w)
			return {"px": cur, "lines": out, "line_h": cur * lh, "ok": false}
		cur -= 1
	return {}


## draw_string that never runs past `width`: shrinks (padding PAD_FRAC) down to a readable
## size, then ellipsizes and reports. width <= 0 draws as is. Returns the size used.
static func draw(ci: CanvasItem, f: Font, pos: Vector2, s: String, px: int, col: Color,
		align: int = HORIZONTAL_ALIGNMENT_LEFT, w: float = -1.0) -> int:
	var fpx: int = maxi(px, 6)
	if w > 0.0 and text_w(f, s, fpx) > w * PAD_FRAC:
		fpx = fit_px(f, s, fpx, w * PAD_FRAC, mini(MIN_PX, fpx))
		if text_w(f, s, fpx) > w:
			report("clip", s, text_w(f, s, fpx), w)
			s = ellipsize(f, s, fpx, w)
	if audit or "--text-audit" in OS.get_cmdline_user_args():
		_check_bounds(ci, f, pos, s, fpx, align, w)
	ci.draw_string(f, pos, s, align, w, fpx, col)
	return fpx


## Audit: text running past the screen edge (also for strings drawn without a width limit).
static func _check_bounds(ci: CanvasItem, f: Font, pos: Vector2, s: String, px: int, align: int, w: float) -> void:
	var tw: float = text_w(f, s, px)
	var x0: float = pos.x
	if w > 0.0:
		if align == HORIZONTAL_ALIGNMENT_CENTER:
			x0 += (w - tw) * 0.5
		elif align == HORIZONTAL_ALIGNMENT_RIGHT:
			x0 += w - tw
	elif align == HORIZONTAL_ALIGNMENT_CENTER:
		x0 -= tw * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x0 -= tw
	var vp: Rect2 = ci.get_viewport_rect()
	if x0 < vp.position.x - 0.5 or x0 + tw > vp.end.x + 0.5 or pos.y - px < vp.position.y - 0.5 or pos.y > vp.end.y + px * 0.5:
		report("offscreen", s, x0 + tw, vp.end.x)


## Font size for a row of [key, action] hint chips so the whole row (+ `extra` px of chrome per
## chip) fits in `room` px.
static func hint_px(f: Font, hints: Array, px: int, room: float, extra: float) -> int:
	var cur: int = px
	while cur > MIN_PX:
		var tot: float = 0.0
		for h: Array in hints:
			tot += text_w(f, String(h[1]), cur) + text_w(f, String(h[0]), cur) + extra
		if tot <= room:
			break
		cur -= 1
	return cur


## Bitmap-font strings (fixed advance): cut to the characters that fit `max_w`, ending with "."
static func clamp_chars(s: String, max_w: float, adv: float) -> String:
	var n: int = maxi(1, int(max_w / adv))
	if s.length() <= n:
		return s
	report("clip", s, s.length() * adv, max_w)
	return s.left(n - 1) + "."


## Audit hook: called by the drawing helpers with what they needed vs had. kind = "clip"
## (did not fit even after fitting) or "tight" (fits but touches the frame).
static func report(kind: String, s: String, need: float, have: float) -> void:
	_init_audit()
	if not audit:
		return
	var key: String = "%s|%s|%s" % [audit_ctx, kind, s]
	if _seen.has(key):
		return
	_seen[key] = true
	var msg: String = "[%s] %s: '%s' needs %.0f of %.0f px" % [audit_ctx, kind, s.left(60), need, have]
	reports.append(msg)
	print("text-fit: ", msg)


static func audit_reset() -> void:
	reports.clear()
	_seen.clear()
