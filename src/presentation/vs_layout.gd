class_name VsLayout
extends RefCounted

## HD layout (pure, unit-tested): robots close to the centre facing each other (no frames),
## portraits/details on the outer sides, VS + FIGHT between them, dialogue column at the centre.
static func hd_layout(size: Vector2, s: float) -> Dictionary:
	var top: float = 96.0 * s
	var th: float = minf(size.y * 0.60, size.x * 0.46 * 720.0 / 640.0)
	var tw: float = th * 640.0 / 720.0
	var y0: float = size.y * 0.15
	var robot: Array = []
	var portrait: Array = []
	var pw: float = minf(170.0 * s, size.x * 0.15)
	var ph: float = pw * 56.0 / 64.0
	for p: int in 2:
		var cx: float = size.x * (0.30 if p == 0 else 0.70)
		robot.append(Rect2(cx - tw * 0.5, y0, tw, th))
		var px: float = HoloUi.edge(size) + 8.0 * s if p == 0 else size.x - HoloUi.edge(size) - 8.0 * s - pw
		portrait.append(Rect2(px, y0 + 10.0 * s, pw, ph))
	var dh: float = 150.0 * s
	var dw: float = minf(size.x * 0.54, size.x - 2.0 * (HoloUi.edge(size) + 120.0 * s))
	var dbottom: float = size.y - HoloUi.edge(size) - 40.0 * s
	return {
		"top": top, "robot": robot, "portrait": portrait,
		"mid": Rect2(size.x * 0.40, top, size.x * 0.20, th),
		"vs_y": y0 + th * 0.30,
		"fight": Rect2(size.x * 0.5 - 100.0 * s, y0 + th * 0.30 + 70.0 * s, 200.0 * s, 44.0 * s),
		"dialog": Rect2((size.x - dw) * 0.5, dbottom - dh, dw, dh),
	}
