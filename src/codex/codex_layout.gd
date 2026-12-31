## CODEX screen rectangles for a given size (HoloUi scale s): header, category tabs, robot list (left),
## 3D view (centre), text panel (right), hint bar. Pure function so tests can check every size.
class_name CodexLayout
extends RefCounted


static func compute(size: Vector2) -> Dictionary:
	var s: float = HoloUi.scale(size)
	if size.x / maxf(size.y, 1.0) < 0.9:
		s = maxf(size.x / 720.0 * 0.85, 0.5) # portrait: scale by the width so the text stays readable
	var e: float = HoloUi.edge(size)
	var top: float = 84.0 * s
	var bottom: float = size.y - e - 32.0 * s - 10.0 * s # above the hint bar
	var tabs: Rect2 = Rect2(e, top, size.x - 2.0 * e, 28.0 * s)
	var body_y: float = tabs.end.y + 10.0 * s
	var body_h: float = bottom - body_y
	var list_w: float = clampf(size.x * 0.15, 150.0 * s, 230.0 * s)
	var wide: bool = size.x / maxf(size.y, 1.0) >= CodexCards.WIDE_ASPECT # wide: a broader info panel for two columns of cards
	var info_w: float = clampf(size.x * (0.36 if wide else 0.30), 280.0 * s, (760.0 if wide else 560.0) * s)
	var gap: float = 10.0 * s
	var list: Rect2 = Rect2(e, body_y, list_w, body_h)
	var info: Rect2 = Rect2(size.x - e - info_w, body_y, info_w, body_h)
	var view: Rect2 = Rect2(list.end.x + gap, body_y, info.position.x - gap - list.end.x - gap, body_h)
	if size.x / maxf(size.y, 1.0) < 0.9: # portrait phone: no side list (the < > arrows cycle), 3D view above, info panel full width below
		var vh: float = body_h * 0.36
		list = Rect2(e, body_y, 0.0, 0.0)
		view = Rect2(e, body_y, size.x - 2.0 * e, vh)
		info = Rect2(e, body_y + vh + gap, size.x - 2.0 * e, body_h - vh - gap)
	var help_w: float = clampf(size.x * 0.62, 460.0 * s, 1100.0 * s)
	var help: Rect2 = Rect2((size.x - help_w) * 0.5, top, help_w, bottom - top)
	return {"s": s, "tabs": tabs, "list": list, "view": view, "info": info, "help": help,
		"help_button": Rect2(tabs.end.x - 110.0 * s, tabs.position.y, 110.0 * s, tabs.size.y),
		"back_button": Rect2(tabs.end.x - 220.0 * s, tabs.position.y, 104.0 * s, tabs.size.y), "bottom": bottom}
