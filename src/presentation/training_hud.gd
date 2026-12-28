## TRAINING MODE overlays in the green holo style, edge-anchored: INPUT DISPLAY (left: live pad +
## scrolling history of the last 20 inputs with frame counts) and HIT INFO (right: combo, hits,
## last/total damage, dummy and P1 state, distance). Pure drawing; state lives in TrainingSession.
class_name TrainingHud
extends RefCounted

const A = preload("res://src/simulation/arena_const.gd")
## Darker backing for the side panels: they now sit over the lateral 3D arena (any wall brightness) instead of black bars.
const BACKING: Color = Color(0.02, 0.07, 0.05, 0.82)


## numpad direction (1-9, 5 = none) of a held bitmask.
static func numpad(mask: int) -> int:
	var x: int = (1 if (mask & A.ACT_RIGHT) != 0 else 0) - (1 if (mask & A.ACT_LEFT) != 0 else 0)
	var y: int = (1 if (mask & A.ACT_UP) != 0 else 0) - (1 if (mask & A.ACT_DOWN) != 0 else 0)
	return 5 + x + 3 * y


static func dir_vec(n: int) -> Vector2:
	return Vector2(((n - 1) % 3) - 1, -((n - 1) / 3 - 1)) # numpad: 7 8 9 / 4 5 6 / 1 2 3, screen y down


## Arrow glyph pointing in numpad direction n (5 = a small dot), centred at c, radius r.
static func arrow(ci: CanvasItem, c: Vector2, n: int, r: float, col: Color) -> void:
	if n == 5:
		ci.draw_circle(c, r * 0.22, col)
		return
	var d: Vector2 = dir_vec(n).normalized()
	var side: Vector2 = Vector2(-d.y, d.x)
	var tip: Vector2 = c + d * r
	ci.draw_line(c - d * r * 0.8, c + d * r * 0.2, col, maxf(1.5, r * 0.28))
	ci.draw_colored_polygon(PackedVector2Array([tip, tip - d * r * 0.7 + side * r * 0.55, tip - d * r * 0.7 - side * r * 0.55]), col)


## Button chip: filled when pressed. label P/K (PUNCH/KICK).
static func chip(ci: CanvasItem, c: Vector2, label: String, r: float, on: bool, col: Color) -> void:
	var rc: Rect2 = Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0)
	if on:
		ci.draw_rect(rc, col)
	else:
		ci.draw_rect(rc, HoloUi.dim(col, 0.45), false, 1.0)
	HoloUi.text(ci, Vector2(rc.position.x, c.y + r * 0.55), label, int(r * 1.5), HoloUi.TEXT_DARK if on else HoloUi.dim(col, 0.6),
			HORIZONTAL_ALIGNMENT_CENTER, rc.size.x)


static func draw(ci: CanvasItem, size: Vector2, t: TrainingSession, sim: MatchSim) -> void:
	var s: float = HoloUi.scale(size)
	var e: float = HoloUi.edge(size)
	# below the fight-HUD header (bars, name + HAR name lines, round pips: versus_proto _draw_hud in its
	# 320x200 space scaled by hs, ending ~46 units under the group top) plus a margin
	var hs: float = minf(size.x / 320.0, size.y / 200.0)
	var top: float = maxf(e, 0.0) - 2.0 * hs + 48.0 * hs + 8.0 * s
	var bottom: float = size.y - e - 44.0 * s # footer text / dummy label live below this line
	var banner_h: float = 122.0 * s
	var left_y: float = top
	var right_y: float = top
	if t.input_display:
		var fit: int = int((bottom - banner_h - top - 82.0 * s) / (19.0 * s)) # rows that leave room for the banner
		left_y = _draw_inputs(ci, Rect2(e, top, 200.0 * s, 0.0), s, t, sim.tick, clampi(fit, 3, TrainingSession.HISTORY_MAX))
	if t.info_display:
		right_y = _draw_info(ci, Vector2(size.x - e - 232.0 * s, top), s, t, sim)
	_draw_banner(ci, Rect2(e, left_y + 10.0 * s, 232.0 * s, 0.0), s, t, 0, sim.tick, HoloUi.GREEN)
	_draw_banner(ci, Rect2(size.x - e - 232.0 * s, right_y + 10.0 * s, 232.0 * s, 0.0), s, t, 1, sim.tick, HoloUi.P2)
	var msg: String = ""
	if t.recording:
		msg = "RECORDING %d  //  F6 STOP" % t.sequence.size()
	elif t.notice_ticks > 0:
		msg = t.notice
	var ft: String = "F6 RECORD   F7 RESET   ESC MENU"
	HoloUi.text(ci, Vector2(0, size.y - e - 6.0 * s), ft, int(12.0 * s), HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if msg != "":
		HoloUi.text(ci, Vector2(0, size.y * 0.62), msg, int(22.0 * s), HoloUi.AMBER if t.recording else HoloUi.GREEN,
				HORIZONTAL_ALIGNMENT_CENTER, size.x)
	HoloUi.text(ci, Vector2(0, size.y - e - 28.0 * s), "DUMMY: " + TrainingSession.DUMMY_NAMES[t.dummy], int(13.0 * s),
			HoloUi.GREEN, HORIZONTAL_ALIGNMENT_CENTER, size.x)


static func _draw_inputs(ci: CanvasItem, r: Rect2, s: float, t: TrainingSession, tick: int = 0, max_rows: int = 99) -> float:
	var row_h: float = 19.0 * s
	var head_h: float = 72.0 * s
	var rows: int = mini(t.history.size(), max_rows)
	r.size.y = head_h + row_h * rows + 10.0 * s
	HoloUi.panel(ci, r, s, "INPUT", HoloUi.GREEN, BACKING)
	# live pad: arrow + P/K chips
	var c: Vector2 = Vector2(r.position.x + 44.0 * s, r.position.y + 50.0 * s)
	var held: int = t.held_now
	arrow(ci, c, numpad(held), 15.0 * s, HoloUi.GREEN)
	chip(ci, c + Vector2(62.0 * s, 0), "P", 13.0 * s, (held & A.ACT_PUNCH) != 0, HoloUi.GREEN)
	chip(ci, c + Vector2(98.0 * s, 0), "K", 13.0 * s, (held & A.ACT_KICK) != 0, HoloUi.P2)
	var y0: float = r.position.y + head_h
	ci.draw_line(Vector2(r.position.x + 10.0 * s, y0 - 8.0 * s), Vector2(r.end.x - 10.0 * s, y0 - 8.0 * s), HoloUi.dim(HoloUi.GREEN, 0.3), 1.0)
	for i: int in rows:
		var m: int = int(t.history[i][0])
		var fr: int = int(t.history[i][1])
		var a: float = 1.0 - 0.6 * float(i) / float(maxi(1, TrainingSession.HISTORY_MAX))
		var cy: float = y0 + row_h * i + row_h * 0.5
		var hl: bool = (t.history[i] as Array).size() > 2 and bool(t.history[i][2]) and t.banner_alive(0, tick)
		var col: Color = HoloUi.dim(HoloUi.GREEN, a)
		if hl: # row belongs to the special move just performed
			ci.draw_rect(Rect2(r.position.x + 4.0 * s, cy - row_h * 0.5, r.size.x - 8.0 * s, row_h), HoloUi.dim(HoloUi.AMBER, 0.28))
			ci.draw_rect(Rect2(r.position.x + 4.0 * s, cy - row_h * 0.5, 3.0 * s, row_h), HoloUi.AMBER)
			col = HoloUi.AMBER
		arrow(ci, Vector2(r.position.x + 24.0 * s, cy), numpad(m), 7.0 * s, col)
		chip(ci, Vector2(r.position.x + 62.0 * s, cy), "P", 7.0 * s, (m & A.ACT_PUNCH) != 0, col)
		chip(ci, Vector2(r.position.x + 86.0 * s, cy), "K", 7.0 * s, (m & A.ACT_KICK) != 0, HoloUi.dim(HoloUi.P2, a))
		HoloUi.text(ci, Vector2(r.position.x, cy + 5.0 * s), "%d" % fr, int(13.0 * s), col, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 14.0 * s)
	return r.end.y


static func _draw_info(ci: CanvasItem, pos: Vector2, s: float, t: TrainingSession, sim: MatchSim) -> float:
	var lines: Array = [
		["COMBO", "%d" % t.combo_shown(sim.tick)], ["HITS", "%d" % t.hits], ["LAST HIT", "%d" % t.last_damage],
		["TOTAL DAMAGE", "%d" % t.total_damage], ["BEST COMBO", "%d" % t.best_combo],
		["DUMMY HP", "%d / %d" % [maxi(sim.hars[1].health, 0), sim.hars[1].health_max]],
		["DUMMY STATE", sim.hars[1].st_name()], ["P1 STATE", sim.hars[0].st_name()],
		["P1 ANIM", "%d  F%d" % [sim.hars[0].anim_id, sim.hars[0].sprite_timer]],
		["DISTANCE", "%d" % absi(sim.hars[0].px() - sim.hars[1].px())],
	]
	var row_h: float = 24.0 * s
	var r: Rect2 = Rect2(pos, Vector2(232.0 * s, 56.0 * s + row_h * lines.size()))
	HoloUi.panel(ci, r, s, "HIT INFO", HoloUi.P2, BACKING)
	for i: int in lines.size():
		var y: float = r.position.y + 52.0 * s + row_h * i
		var big: bool = i == 0
		HoloUi.text(ci, Vector2(r.position.x + 14.0 * s, y), lines[i][0], int(12.0 * s), HoloUi.GREEN_DIM)
		HoloUi.text(ci, Vector2(r.position.x, y), lines[i][1], int((18.0 if big else 14.0) * s),
				HoloUi.AMBER if big and t.combo_shown(sim.tick) > 1 else HoloUi.GREEN, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 14.0 * s)
	return r.end.y


## Holographic SPECIAL MOVE popup (group + name, input notation, damage), ~1.5 s, fades out.
static func _draw_banner(ci: CanvasItem, r: Rect2, s: float, t: TrainingSession, p: int, tick: int, col: Color) -> void:
	if not t.banner_alive(p, tick):
		return
	var b: Dictionary = t.move_banner[p]
	var left: float = float(int(b.until) - tick) / float(maxi(1, t.show_ticks))
	var fade: float = clampf(left * 4.0, 0.0, 1.0)
	var pulse: float = 0.75 + 0.25 * sin(float(tick) * 0.5)
	r.size.y = 112.0 * s
	var tag: String = ("P1 " if p == 0 else "DUMMY ") + String(b.group)
	HoloUi.panel(ci, r, s, tag, HoloUi.dim(HoloUi.AMBER, fade * pulse), Color(0.02, 0.07, 0.05, 0.8 * fade))
	HoloUi.text(ci, Vector2(r.position.x + 14.0 * s, r.position.y + 50.0 * s), String(b.name), int(22.0 * s), HoloUi.dim(HoloUi.AMBER, fade))
	if int(b.damage) > 0:
		HoloUi.text(ci, Vector2(r.position.x, r.position.y + 50.0 * s), "DMG %d" % int(b.damage), int(16.0 * s), HoloUi.dim(HoloUi.GREEN, fade),
				HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 14.0 * s)
	# notation: arrows + button chip, centred
	var dirs: Array = b.dirs
	var step: float = 24.0 * s
	var total: float = step * (dirs.size() + 1)
	var c: Vector2 = Vector2(r.position.x + (r.size.x - total) * 0.5 + step * 0.5, r.position.y + 72.0 * s)
	for d: int in dirs:
		arrow(ci, c, d, 8.0 * s, HoloUi.dim(col, fade))
		c.x += step
	chip(ci, c, String(b.button), 8.0 * s, true, HoloUi.dim(col, fade))
	var px: int = int(11.0 * s)
	var note: String = String(b.notation)
	while px > 6 and HoloUi.font().get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > r.size.x - 16.0 * s:
		px -= 1
	HoloUi.text(ci, Vector2(r.position.x, r.position.y + 100.0 * s), note, px, HoloUi.dim(HoloUi.GREEN_DIM, fade),
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	# scanlines
	var y: float = r.position.y + 4.0 * s
	while y < r.end.y - 2.0:
		ci.draw_line(Vector2(r.position.x + 2.0, y), Vector2(r.end.x - 2.0, y), Color(col.r, col.g, col.b, 0.05 * fade), 1.0)
		y += 4.0 * s
