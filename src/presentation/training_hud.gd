## TRAINING MODE overlays in the green holo style, edge-anchored: INPUT DISPLAY (left: live pad +
## scrolling history of the last 20 inputs with frame counts) and HIT INFO (right: combo, hits,
## last/total damage, dummy and P1 state, distance). Pure drawing; state lives in TrainingSession.
class_name TrainingHud
extends RefCounted

const A = preload("res://src/simulation/arena_const.gd")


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
	var top: float = maxf(e, 0.0) + 136.0 * s
	if t.input_display:
		_draw_inputs(ci, Rect2(e, top, 200.0 * s, 0.0), s, t)
	if t.info_display:
		_draw_info(ci, Vector2(size.x - e - 232.0 * s, top), s, t, sim)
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


static func _draw_inputs(ci: CanvasItem, r: Rect2, s: float, t: TrainingSession) -> void:
	var row_h: float = 19.0 * s
	var head_h: float = 72.0 * s
	var rows: int = t.history.size()
	r.size.y = head_h + row_h * rows + 10.0 * s
	HoloUi.panel(ci, r, s, "INPUT")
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
		var col: Color = HoloUi.dim(HoloUi.GREEN, a)
		arrow(ci, Vector2(r.position.x + 24.0 * s, cy), numpad(m), 7.0 * s, col)
		chip(ci, Vector2(r.position.x + 62.0 * s, cy), "P", 7.0 * s, (m & A.ACT_PUNCH) != 0, col)
		chip(ci, Vector2(r.position.x + 86.0 * s, cy), "K", 7.0 * s, (m & A.ACT_KICK) != 0, HoloUi.dim(HoloUi.P2, a))
		HoloUi.text(ci, Vector2(r.position.x, cy + 5.0 * s), "%d" % fr, int(13.0 * s), col, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 14.0 * s)


static func _draw_info(ci: CanvasItem, pos: Vector2, s: float, t: TrainingSession, sim: MatchSim) -> void:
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
	HoloUi.panel(ci, r, s, "HIT INFO", HoloUi.P2)
	for i: int in lines.size():
		var y: float = r.position.y + 52.0 * s + row_h * i
		var big: bool = i == 0
		HoloUi.text(ci, Vector2(r.position.x + 14.0 * s, y), lines[i][0], int(12.0 * s), HoloUi.GREEN_DIM)
		HoloUi.text(ci, Vector2(r.position.x, y), lines[i][1], int((18.0 if big else 14.0) * s),
				HoloUi.AMBER if big and t.combo_shown(sim.tick) > 1 else HoloUi.GREEN, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 14.0 * s)
