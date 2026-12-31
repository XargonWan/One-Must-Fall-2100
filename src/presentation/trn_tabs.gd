class_name TrnTabs
extends RefCounted
## Tournament selection (mechlab TRNSELECT, HD): one tab per tournament over a single content
## panel (art left, details right). Pure layout in screen px so it is unit-testable and works at
## 16:9, 16:10, 20:9 and 4:3. `u` is the HD unit (one logical pixel of the 320x200 room).

const SHORT: Array = [
	["NARA", "NARA OPEN"], ["DESERT STORM", "DESERT STORM"], ["LAS VEGAS", "LAS VEGAS"],
	["KATUSHAI", "KATUSHAI"], ["WAR INVIT", "WAR INVITATION"], ["WORLD CHAMP", "WORLD CHAMP."],
	["NO TOURNAMENT", "NO TRN"],
]


## Tab label from the full tournament name (the full name stays the panel title).
static func short_name(title: String) -> String:
	var up: String = title.to_upper()
	for e: Array in SHORT:
		if up.begins_with(String(e[0])):
			return String(e[1])
	return up


## Label/value rows of the info block (circuit data; the NO TOURNAMENT entry has none).
static func info_rows(t: Dictionary) -> Array:
	var c: Dictionary = t.get("circuit", {})
	if c.is_empty():
		return [["ENTRY", "FREE - NO REGISTRATION FEE"]]
	var fee: int = int(c.fee)
	return [["FEE", "FREE" if fee == 0 else "%sK" % TournamentRun._fmt_k(fee)],
		["WINNINGS", String(c.winnings).to_upper()],
		["COMPETITORS", str(int(c.competitors))],
		["DIFFICULTY", "%s (%d/6)" % [String(c.difficulty_label).to_upper(), int(c.difficulty)]]]


## area: the screen rect of the whole selection panel. Returns tab rects, the content panel
## (its top edge = the tabs' bottom edge) and the content rects.
static func layout(area: Rect2, n: int, u: float) -> Dictionary:
	var pad: float = maxf(6.0, 2.0 * u)
	var gap: float = maxf(3.0, 0.8 * u)
	var th: float = clampf(10.0 * u, 26.0, 64.0)
	var x0: float = area.position.x + pad
	var w: float = area.size.x - 2.0 * pad
	var ty: float = area.position.y + pad
	var tw: float = floorf((w - gap * maxf(n - 1, 0)) / maxf(n, 1))
	var tabs: Array[Rect2] = []
	for i: int in n:
		tabs.append(Rect2(x0 + i * (tw + gap), ty, tw, th))
	var panel: Rect2 = Rect2(x0, ty + th, w, area.end.y - pad - (ty + th))
	var ip: float = maxf(12.0, 3.0 * u)
	var inner: Rect2 = panel.grow(-ip)
	var share: float = 0.46 if panel.size.x / panel.size.y > 2.2 else 0.40
	var art: Rect2 = Rect2(inner.position, Vector2(floorf((inner.size.x - ip) * share), inner.size.y))
	var det: Rect2 = Rect2(art.end.x + ip, inner.position.y, inner.end.x - art.end.x - ip, inner.size.y)
	var bh: float = clampf(8.0 * u, 28.0, 56.0)
	var btn: Rect2 = Rect2(det.end.x - minf(det.size.x, 48.0 * u), det.end.y - bh, minf(det.size.x, 48.0 * u), bh)
	var rh: float = clampf(6.4 * u, 18.0, 40.0)
	var rows_h: float = rh * 4.0
	var rows: Rect2 = Rect2(det.position.x, btn.position.y - ip - rows_h, det.size.x, rows_h)
	var title: Rect2 = Rect2(det.position.x, det.position.y, det.size.x, clampf(9.0 * u, 24.0, 56.0))
	var desc: Rect2 = Rect2(det.position.x, title.end.y + ip * 0.5, det.size.x, maxf(0.0, rows.position.y - ip - (title.end.y + ip * 0.5)))
	return {"tabs": tabs, "panel": panel, "art": art, "det": det, "title": title, "desc": desc,
		"rows": rows, "row_h": rh, "btn": btn, "pad": ip}
