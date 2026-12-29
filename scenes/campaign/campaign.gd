extends Control
## Campaign cockpit. The providers own prices, validation and all world mutations.
const H = preload("res://src/presentation/holo_ui.gd")
const A = preload("res://src/simulation/arena_const.gd")
const PAGES = ["navigation", "map", "hangar", "ship", "market", "storage", "reputation", "missions"]
const TITLES = ["NAVIGATION", "STAR MAP", "HAR HANGAR", "SHIP UPGRADES", "LOCAL MARKET", "HAR STORAGE", "REPUTATION", "MISSIONS"]
const MINUTES_PER_SECOND := 12.0
const INK := Color("00150feb")
const MUTED := Color("76928a")
const RED := Color("ff7359")
const Chart = preload("res://scenes/campaign/chart.gd")
@onready var chart: Chart = $Chart
var state: Dictionary
var page := 0
var cursor := 0
var rows: Array
var elapsed := 0.0
var fraction := 0.0
var checkpoint := 0.0
var serviced := false
var trading := false
var speed := 1
var unit := 1.0
var notice := ""
var save_failed := false
var leaving := false
var modal := ""
var tabs: Array[Rect2]
var hits: Dictionary
var controls: Dictionary
var dragging := false
var player: Texture2D
var stage: HarStage3D
var lab_room: Array = []
var opponent: Texture2D


func _ready() -> void:
	state = CampaignRun.s
	if not state.is_empty(): CampaignFleet.tick(state)
	chart.follow = not state.get("travel", {}).is_empty()
	if state.is_empty():
		leaving = true
		_return.call_deferred()
		return
	TouchOverlay.set_suppressed(true) # Direct touch targets instead of a D-pad over the options.
	if ResourceLoader.exists(Music.resolve(Music.MENU_THEME)):
		UiKit.play_music(self, Music.MENU_THEME)
	player = PilotPortraits.for_tournament({"photo_id": state.photo}, true)
	_refresh()


func _exit_tree() -> void:
	TouchOverlay.set_suppressed(false)


func _return() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func _save() -> bool:
	save_failed = not CampaignRun.save()
	checkpoint = 0
	return not save_failed


func _available(i: int) -> bool:
	if PAGES[i] == "missions": return false
	if PAGES[i] == "market": return state.travel.is_empty() and int(CampaignNav.cfg.locations[state.location].price) > 0
	if PAGES[i] == "storage":
		return state.travel.is_empty() and serviced
	return true


func _har(h: Dictionary) -> String:
	return CampaignFleet._title(h) if h.id == "starter" else CampaignFleet._title(h) + "   #" + str(h.id)


func _refresh() -> void:
	if state.has("retreat"): modal = "retreat"
	if state.travel.is_empty():
		serviced = CampaignFleet.options(state, "storage").any(func(row: Dictionary) -> bool: return row.action != "")
	chart.data = CampaignNav.map_data(state)
	chart.queue_redraw()
	if state.encounter.has("contact"):
		opponent = CampaignFight.portrait(state.encounter.portrait)
		if trading:
			rows = CampaignFleet.options(state, "trader")
			rows.append({"label":"Back", "action":"return", "detail":"Close market", "enabled":true})
		else:
			var effects := PackedStringArray()
			var changes := CampaignNav.aggression(state)
			for key in changes:
				var faction: Dictionary = CampaignNav.cfg.factions.get(key, CampaignNav.cfg.locations.get(key, {}))
				effects.append("%s %+d" % [faction.name, changes[key]])
			rows = [
				{"label":"Local Market", "action":"trade", "detail":"Buy fuel or trade upgrade kits.", "enabled":true},
				{"label":"Continue", "action":"pass", "detail":"Resume flight without engaging.", "enabled":true},
				{"label":"Attack", "action":"attack", "detail":", ".join(effects), "enabled":state.hars.any(CampaignFleet.ready)}]
	elif not state.encounter.is_empty():
		rows = []
		opponent = CampaignFight.portrait(state.encounter.portrait)
		for h: Dictionary in state.hars:
			if not CampaignFleet.ready(h): continue
			rows.append({"label": _har(h), "action": h.id, "enabled": true, "detail": CampaignFleet._info(h)})
		if rows.is_empty():
			rows = CampaignFleet.options(state, "workshop")
		if rows.is_empty():
			rows.append({"label": "EMERGENCY RETREAT", "action": "", "enabled": true, "detail": "No operational HAR on board. Retreat counts as a defeat."})
	elif page == 0:
		rows = CampaignNav.flights(state)
	elif PAGES[page] == "map":
		rows = _objects()
	elif PAGES[page] == "market":
		var actions := ["credit", "fuel", "work"]
		rows = CampaignNav.options(state, "navigation").filter(func(r): return r.action.get_slice(":", 0) in actions)
		if int(state.fuel) >= CampaignNav.capacity(state):
			rows.push_front({"label": "Fuel  /  Tank full", "action": "", "enabled": false,
				"detail": "Tank full. Local fuel price: $%d/unit" % CampaignNav.cfg.locations[state.location].price})
		if PAGES[page] != "market" or serviced:
			rows.append_array(CampaignFleet.options(state, PAGES[page]))
	elif PAGES[page] == "hangar":
		rows = CampaignFleet.options(state, "hangar")
		for option in CampaignFleet.options(state, "workshop"):
			if option.action != "": rows.append(option)
	elif PAGES[page] == "reputation":
		rows = CampaignNav.options(state, "reputation")
	else:
		rows = CampaignFleet.options(state, PAGES[page])
	cursor = clampi(cursor, 0, maxi(0, rows.size() - 1))


func _process(delta: float) -> void:
	if leaving: return
	elapsed += delta
	if modal.is_empty() and state.encounter.is_empty():
		if not state.travel.is_empty():
			chart.preview_id = ""
			if page == 0: chart.approach(delta, state.travel)
		elif page == 0 and not rows.is_empty():
			chart.preview(delta, rows[cursor].action.get_slice(":", 1))
		else:
			chart.preview(delta, "")
	queue_redraw()
	if page != 0 or modal != "" or not state.encounter.is_empty() or state.travel.is_empty(): return
	checkpoint += delta
	fraction += delta * MINUTES_PER_SECOND * speed
	if fraction < 1: return
	var minutes := int(fraction)
	fraction -= minutes
	CampaignNav.advance(state, minutes) # Includes CampaignFleet.tick once per simulated minute.
	if state.travel.is_empty() or not state.encounter.is_empty():
		fraction = 0
		cursor = 0
		notice = ""
		_save()
	elif checkpoint >= 2.0:
		_save()
	_refresh()


func _select(i: int) -> void:
	if not _available(i) or not state.encounter.is_empty(): return
	page = i
	cursor = 0
	notice = ""
	_refresh()


func _accept() -> void:
	if modal == "retreat":
		state.erase("retreat")
		modal = ""
		_select(PAGES.find("hangar"))
		for i in rows.size():
			if rows[i].enabled and rows[i].action.get_slice(":", 1) in ["repair", "emergency"]:
				cursor = i
				break
		_save()
		return
	if modal == "exit":
		modal = ""
		if _save():
			leaving = true
			_return.call_deferred()
		return
	if rows.is_empty():
		if page == 0 and not state.travel.is_empty(): _speed()
		return
	var row: Dictionary = rows[cursor]
	if not row.enabled: return
	var action: String = row.action
	if state.encounter.has("contact"):
		if action in ["trade", "return"]:
			trading = action == "trade"
		elif action == "pass":
			state.encounter = {}
		elif modal.is_empty():
			modal = "confirm"
			return
		elif action == "attack":
			CampaignNav.attack(state)
		else:
			notice = CampaignFleet.apply(state, action)
		modal = ""
		if not trading or action == "trade": cursor = 0
		_save()
		_refresh()
		return
	if not state.encounter.is_empty():
		if action.begins_with("workshop:"):
			notice = CampaignFleet.apply(state, action)
			_save()
			_refresh()
			return
		if action != "":
			state.active = action
			if _save():
				leaving = true
				CampaignFight.start.call_deferred()
			return
		CampaignNav.resolve(state, false, 0)
		notice = "Retreated."
	elif PAGES[page] == "map":
		var dest := action
		_select(0)
		for i in rows.size():
			if rows[i].destination == dest:
				cursor = i
				break
		return
	elif modal == "":
		modal = "confirm"
		return
	elif page == 0:
		notice = CampaignNav.depart(state, action)
		chart.follow = not state.travel.is_empty()
		cursor = 0
	elif action.get_slice(":", 0) in ["credit", "fuel", "work"]:
		notice = CampaignNav.apply(state, action)
	else:
		notice = CampaignFleet.apply(state, action)
	modal = ""
	CampaignFleet.tick(state)
	_save()
	_refresh()


func _back() -> void:
	if modal == "retreat": return
	if modal != "": modal = ""
	elif trading:
		trading = false
		cursor = 0
		_refresh()
	elif page != 0 and state.encounter.is_empty(): _select(0)
	else: modal = "exit"


func _move(step: int) -> void:
	if not rows.is_empty():
		cursor = posmod(cursor + step, rows.size())
		notice = ""


func _input(event: InputEvent) -> void:
	if leaving or state.is_empty(): return
	if event is InputEventMouseButton or event is InputEventMouseMotion:
		_pointer(event)
		return
	var pair := InputSetup.event_action(event)
	var act: int = 0 if pair.is_empty() else pair[1]
	var button: int = event.button_index if event is InputEventJoypadButton and event.pressed else -1
	var key: int = event.keycode if event is InputEventKey and event.pressed and not event.echo else KEY_NONE
	if key in [KEY_Q, KEY_E, KEY_TAB] or button in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		if modal != "" or not state.encounter.is_empty(): return
		var previous: bool = key == KEY_Q or button == JOY_BUTTON_LEFT_SHOULDER or (key == KEY_TAB and event.shift_pressed)
		_cycle(-1 if previous else 1)
	elif button == JOY_BUTTON_B or event.is_action_pressed("ui_cancel"):
		_back()
	elif button == JOY_BUTTON_A or event.is_action_pressed("ui_accept") or act & A.ACT_PUNCH:
		_accept()
	elif modal != "": return
	elif event.is_action_pressed("ui_down") or act == A.ACT_DOWN: _move(1)
	elif event.is_action_pressed("ui_up") or act == A.ACT_UP: _move(-1)
	elif event.is_action_pressed("ui_left") or act == A.ACT_LEFT: _move(-1)
	elif event.is_action_pressed("ui_right") or act == A.ACT_RIGHT: _move(1)
	elif act & A.ACT_KICK: _speed()
	else: return
	Sfx.play_simple(19)
	get_viewport().set_input_as_handled()


func _speed() -> void:
	if state.travel.is_empty() or page != 0 or not state.encounter.is_empty(): return
	speed = 4 if speed == 1 else 1


func _cycle(step: int) -> void:
	var i := posmod(page + step, PAGES.size())
	while not _available(i): i = posmod(i + step, PAGES.size())
	_select(i)


func _pointer(event: InputEvent) -> void:
	var p := get_local_mouse_position()
	var local := p - chart.position
	if event is InputEventMouseMotion:
		if modal != "": return
		if dragging: chart.adjust(1, local, event.relative)
		else:
			for i: int in hits:
				if hits[i].has_point(p): cursor = i
			if chart.visible and PAGES[page] == "map" and chart.get_rect().has_point(p):
				_focus(chart.pick(local))
		return
	if not event.pressed:
		dragging = false
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		_back()
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		for key: String in controls:
			if not controls[key].has_point(p): continue
			match key:
				"back": _back()
				"accept": _accept()
				"accelerate": _speed()
				"prev": _move(-1)
				"next": _move(1)
			return
	if modal != "": return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var up: bool = event.button_index == MOUSE_BUTTON_WHEEL_UP
		if chart.visible and chart.get_rect().has_point(p): chart.adjust(1.2 if up else 1 / 1.2, local)
		else: _move(-1 if up else 1)
		return
	if event.button_index != MOUSE_BUTTON_LEFT: return
	for i in tabs.size():
		if tabs[i].has_point(p):
			_select(i)
			return
	for i: int in hits:
		if hits[i].has_point(p):
			if cursor == i or (page == 0 and state.encounter.is_empty()):
				cursor = i
				_accept()
			else:
				cursor = i
				notice = ""
			return
	if chart.visible and chart.get_rect().has_point(p) and state.encounter.is_empty():
		dragging = true
		var id: String = chart.pick(local)
		if id == "": return
		if PAGES[page] != "map": _select(PAGES.find("map"))
		_focus(id)


func _focus(id: String) -> void:
	if id.is_empty(): return
	for i in rows.size():
		if rows[i].action == id:
			cursor = i
			return


func _objects() -> Array:
	var result := []
	var flights := CampaignNav.flights(state)
	for body in chart.data.locations:
		var loc: Dictionary = CampaignNav.cfg.locations.get(body.id, {})
		var detail: String = body.get("info", "")
		if not loc.is_empty():
			detail = str(loc.type).capitalize()
			if loc.has("parent"): detail += " of " + CampaignNav.cfg.locations[loc.parent].name
			if int(loc.price) > 0: detail += " | Fuel $%d/unit" % loc.price
		var linked := flights.any(func(r): return r.destination == body.id)
		detail += "\n" + ("Select to view routes" if linked else ("Docked here" if body.id == state.location and state.travel.is_empty() else "No available route"))
		result.append({"label": body.name, "action": body.id, "detail": detail, "enabled": linked})
	result.append({"label": "C-01 Orion", "action": "orion", "detail": chart.data.status, "enabled": false})
	for i in chart.data.npcs.size():
		var ship: Dictionary = chart.data.npcs[i]
		var lane: String = CampaignNav.cfg.routes[state.npcs[i].route].name
		result.append({"label": "%s / %02d" % [CampaignNav.cfg.factions[ship.faction].name, i+1], "action": "npc:%d" % i, "detail": lane + " | " + ship.stance, "enabled": false})
	return result


func _button(box: Rect2, label: String, selected := false, enabled := true, key := "") -> void:
	if key != "": controls[key] = box
	var col := H.GREEN if enabled else MUTED
	if selected:
		H.highlight(self, box, unit, elapsed, col)
	else:
		H.panel(self, box, unit * 0.55, "", Color(col, 0.52), INK)
	H.text(self, box.position + Vector2(6 * unit, box.size.y / 2 + 5 * unit), label,
		int(16 * unit), H.TEXT_DARK if selected else col, HORIZONTAL_ALIGNMENT_CENTER, box.size.x - 12 * unit)


func _draw() -> void:
	if state.is_empty() or leaving or size.x < 320 or size.y < 200: return
	unit = H.scale(size)
	var u := unit
	var side := 400 * u
	var h := size.y - 200 * u
	chart.position = Vector2(side + 20 * u, 70 * u)
	chart.size = Vector2(size.x - side - 30 * u, h)
	chart.unit = u
	var hangar: bool = PAGES[page] == "hangar" and state.encounter.is_empty()
	chart.visible = not hangar
	if state.travel.is_empty() and state.encounter.is_empty():
		var action: String = rows[cursor].action if not rows.is_empty() else ""
		for route in chart.data.routes: route.selected = action == "fly:" + route.id
	chart.set("focus_id", rows[cursor].action if PAGES[page] == "map" and not rows.is_empty() else "")
	chart.queue_redraw()
	var area := chart.get_rect()
	if stage != null: stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS if hangar else SubViewport.UPDATE_DISABLED
	if hangar:
		if stage == null:
			var room := BkFile.load_path(OriginalData.find("MECHLAB.BK"))
			if room != null and not room.palettes.is_empty():
				lab_room.append([room.background_texture(room.palettes[0]), Rect2(0, 0, 320, 200)])
		HoloLayout.new(self, size, UiKit.font_small(), 160, 128).backdrop(size, lab_room)
	else:
		H.panel(self, area, u, "", H.GREEN, Color.TRANSPARENT)
	tabs.clear()
	hits.clear()
	controls.clear()
	H.text(self, Vector2(14, 33) * u, "// ORION C-01", int(20 * u), H.GREEN, HORIZONTAL_ALIGNMENT_LEFT, 147 * u)
	H.text(self, Vector2(16, 51) * u, "ATLAS   /   FLIGHT DECK", int(12 * u), MUTED, HORIZONTAL_ALIGNMENT_LEFT, 147 * u)
	var tw := (size.x - 182 * u) / PAGES.size()
	for i in PAGES.size():
		var tab := Rect2(174 * u + i * tw, 12 * u, tw - 5 * u, 40 * u)
		tabs.append(tab)
		_button(tab, TITLES[i], page == i, _available(i) and state.encounter.is_empty())
	if hangar:
		_draw_hangar(Rect2(10 * u, area.position.y, size.x - 20 * u, h))
		draw_rect(Rect2(0, area.end.y + 4 * u, size.x, size.y - area.end.y), INK)
		_telemetry(area.end.y + 10 * u)
		if modal != "": _dialog()
		return
	var left := Rect2(10 * u, area.position.y, side, h)
	var title: String = TITLES[page] if state.encounter.is_empty() else "SELECT HAR"
	if state.encounter.has("contact"): title = "LOCAL MARKET" if trading else "SHIP CONTACT"
	H.panel(self, left, u, title, H.GREEN, INK)
	var x := 22 * u
	var w := side - 24 * u
	var y := left.position.y + 22 * u
	var footer := left.end.y - 145 * u
	var count := maxi(1, int((footer - y) / (39 * u)))
	var first := clampi(cursor - count / 2, 0, maxi(0, rows.size() - count))
	for i in range(first, mini(rows.size(), first + count)):
		var row: Dictionary = rows[i]
		var box := Rect2(x, y, w, 35 * u)
		hits[i] = box
		_button(box, String(row.label).to_upper(), i == cursor, row.enabled)
		y += 39 * u
	if rows.is_empty() and not state.travel.is_empty() and page == 0:
		_transit(x, y, w)
	elif not rows.is_empty():
		var current: Dictionary = rows[cursor]
		H.paragraph(self, Rect2(x, footer, w, 88 * u), current.detail, int(16 * u), H.AMBER)
		_button(Rect2(x, footer + 96 * u, 48 * u, 36 * u), "<", false, true, "prev")
		_button(Rect2(x + 54 * u, footer + 96 * u, w - 108 * u, 36 * u),
			("SELECT" if current.enabled else "LOCKED") + "    %d / %d" % [cursor + 1, rows.size()], false, current.enabled, "accept")
		_button(Rect2(x + w - 48 * u, footer + 96 * u, 48 * u, 36 * u), ">", false, true, "next")
	var p := area.position + Vector2(14, 12) * u
	var status: String = chart.data.status
	if PAGES[page] == "map" and not rows.is_empty():
		status = rows[cursor].label + "  /  " + rows[cursor].detail.replace("\n", "  /  ")
	elif page == 0 and state.travel.is_empty() and not rows.is_empty() and state.encounter.is_empty():
		status = CampaignNav.cfg.locations[state.location].name + "  >  " + rows[cursor].label
	if page != 0 and not state.travel.is_empty(): status = "PAUSED   /   " + status
	var bar := Rect2(p, Vector2(area.size.x - 28 * u, 50 * u))
	draw_rect(bar, Color(INK, 0.82))
	H.paragraph(self, bar.grow(-5 * u), status, int(16 * u), H.GREEN)
	var portrait := Rect2(area.end - Vector2(139, 164) * u, Vector2(127, 125) * u)
	H.portrait(self, player, portrait, u, true, H.GREEN, elapsed)
	var nameplate := Rect2(portrait.position.x, portrait.end.y + u, portrait.size.x, 26 * u)
	draw_rect(nameplate, INK)
	H.text(self, nameplate.position + Vector2(0, 19) * u, state.name.to_upper(), int(16 * u), H.GREEN, HORIZONTAL_ALIGNMENT_CENTER, nameplate.size.x)
	var legend := Rect2(area.position.x + 14 * u, area.end.y - 42 * u, 332 * u, 30 * u)
	draw_rect(legend, INK)
	for i in 3:
		H.text(self, legend.position + Vector2(12 + i * 108, 21) * u, ["NEUTRAL", "FRIENDLY", "HOSTILE"][i], int(14 * u), [H.P2, H.GREEN, RED][i])
	if not state.encounter.is_empty(): _interception(area)
	_telemetry(area.end.y + 10 * u)
	if modal != "": _dialog()


func _draw_hangar(area: Rect2) -> void:
	if stage == null:
		stage = HarStage3D.new()
		stage.spin = true
		add_child(stage)
	if rows.is_empty(): return
	var u := unit
	var selected: Dictionary = rows[cursor]
	var id: String = selected.action.get_slice(":", 2)
	var console := Rect2(area.position.x, area.end.y - 152*u, area.size.x, 152*u)
	var top := area.position.y
	var height := console.position.y - top - 12*u
	var left := Rect2(area.position.x, top, 244*u, height)
	var right := Rect2(area.end.x - 276*u, top, 276*u, height)
	H.panel(self, left, u, "PILOT", H.GREEN, INK)
	H.panel(self, right, u, "HAR SYSTEMS", H.GREEN, INK)
	var face := Rect2(left.position + Vector2(16, 23)*u, Vector2(212, 184)*u)
	H.portrait(self, player, face, u, false, H.GREEN, elapsed)
	H.text(self, Vector2(left.position.x, face.end.y + 26*u), state.name.to_upper(), int(21*u), H.GREEN, HORIZONTAL_ALIGNMENT_CENTER, left.size.x)
	H.text(self, left.position + Vector2(16, 267)*u, "CREDITS   $%d" % state.money, int(18*u), H.AMBER)
	for har: Dictionary in state.hars:
		if har.id != id: continue
		stage.set_har(int(har.har_id), har.colors)
		var bounds := Rect2(left.end.x + 14*u, top + 36*u, right.position.x - left.end.x - 28*u, height - 48*u)
		H.text(self, Vector2(bounds.position.x, top + 22*u), MatchSetup.HAR_NAMES[int(har.har_id)] + ("   //   ACTIVE" if id == state.active else ""), int(22*u), H.GREEN, HORIZONTAL_ALIGNMENT_CENTER, bounds.size.x)
		draw_texture_rect(stage.get_texture(), stage.turntable_fit_rect(bounds), false)
		var tint := H.AMBER if int(har.integrity) < 100 else H.GREEN
		H.text(self, Vector2(left.position.x + 16*u, left.end.y - 48*u), "INTEGRITY   %d%%" % har.integrity, int(17*u), tint)
		H.bar(self, Rect2(left.position.x + 16*u, left.end.y - 32*u, 212*u, 14*u), har.integrity, 100, tint)
		var pilot := CampaignFleet._pilot(har)
		for k in HarEconomy.UPGRADES.size():
			var field: String = HarEconomy.UPGRADES[k][0]
			var level := HarEconomy.level(pilot, k)
			var cap := HarEconomy.max_level(pilot, k)
			var at := right.position + Vector2(16*u, 37*u + k*(height-20*u)/6)
			var col := H.AMBER if selected.action.contains(":" + field + "-") else H.GREEN
			H.text(self, at, field.replace("_", " ").to_upper(), int(16*u), col)
			H.text(self, at, "%d/%d" % [level, cap], int(16*u), col, HORIZONTAL_ALIGNMENT_RIGHT, 244*u)
			H.bar(self, Rect2(at + Vector2(0, 9*u),  Vector2(244, 13)*u), level+1, cap+1, col, cap+1)
		break
	H.panel(self, console, u, "WORKSHOP", H.GREEN, INK)
	var info: String = selected.detail
	if selected.action.begins_with("hangar:"):
		info = "Current HAR" if id == state.active else "Select this HAR for combat"
		for h in state.hars:
			if h.id == id and (not h.job.is_empty() or h.location != "ship"): info = CampaignFleet._info(h)
	H.text(self, console.position + Vector2(22, 38)*u, info, int(17*u), H.AMBER, HORIZONTAL_ALIGNMENT_LEFT, console.size.x - 340*u)
	var start := cursor / 12 * 12
	for i in range(start, mini(start + 12, rows.size())):
		var row: Dictionary = rows[i]
		var label: String = row.label.to_upper()
		if row.action.begins_with("workshop:"):
			for h in state.hars:
				if h.id == row.action.get_slice(":", 2):
					label = label.replace(CampaignFleet._title(h).to_upper(), "").replace("  ", " ").strip_edges()
		label = label.replace("INSTALL ", "+ ").replace("REMOVE ", "- ").replace("STUN RESISTANCE", "STUN RES.")
		var w := (console.size.x - 24*u) / 6
		var box := Rect2(console.position + Vector2(14*u + (i%6)*w, (55 + (i-start)/6*45)*u), Vector2(w - 5*u, 40*u))
		hits[i] = box
		_button(box, label, i == cursor, row.enabled)
	var nav := Vector2(console.end.x - 295*u, console.position.y + 12*u)
	_button(Rect2(nav, Vector2(45,34)*u), "<", false, true, "prev")
	_button(Rect2(nav + Vector2(50,0)*u, Vector2(180,34)*u), ("SELECT" if selected.enabled else "LOCKED") + "  %d/%d" % [cursor+1, rows.size()], false, selected.enabled, "accept")
	_button(Rect2(nav + Vector2(235,0)*u, Vector2(45,34)*u), ">", false, true, "next")


func _transit(x: float, y: float, w: float) -> void:
	var t: Dictionary = state.travel
	var u := unit
	H.text(self, Vector2(x, y + 22 * u), "IN TRANSIT", int(22 * u), H.GREEN)
	H.bar(self, Rect2(x, y + 42 * u, w, 18 * u), t.elapsed, t.minutes)
	H.paragraph(self, Rect2(x, y + 80 * u, w, 125 * u), "%s\n%d LY total   |   %d fuel paid" % [chart.data.status, int(CampaignNav.cfg.routes[t.route].distance), t.fuel], int(18 * u), H.AMBER)
	H.paragraph(self, Rect2(x, y + 210 * u, w, 105 * u), "Open another panel to pause flight. Return to Navigation to resume.", int(16 * u), H.GREEN)
	_button(Rect2(x, y + 330 * u, w, 43 * u), "TRAVEL SPEED:  %dx" % speed, false, true, "accelerate")


func _telemetry(y: float) -> void:
	var u := unit
	var active := "HAR OFFLINE"
	for h: Dictionary in state.hars:
		if h.id == state.active:
			active = _har(h) + ("   BUSY" if not h.job.is_empty() else "")
	var location: String = CampaignNav.cfg.locations[state.location].name
	if not state.travel.is_empty(): location = "En route to " + CampaignNav.cfg.locations[state.travel.destination].name
	var balance := ("DEBT" if state.money < 0 else "CR") + "  $%d" % absi(state.money)
	var baseline := y + 29 * u
	var width := size.x - 40 * u
	var cap := CampaignNav.capacity(state)
	var percent := 100 * int(state.fuel) / cap
	var tint := H.AMBER if percent <= 20 else H.GREEN
	H.text(self, Vector2(20*u, baseline), "Location: " + location, int(19*u), H.GREEN, HORIZONTAL_ALIGNMENT_LEFT, width * 0.29)
	H.text(self, Vector2(20*u + width * 0.3, baseline), balance, int(19*u), H.AMBER, HORIZONTAL_ALIGNMENT_LEFT, width * 0.15)
	var fuel_x := 20*u + width * 0.46
	H.text(self, Vector2(fuel_x, baseline), "FUEL", int(17*u), tint)
	H.bar(self, Rect2(fuel_x + 57*u, baseline - 15*u, width * 0.18, 15*u), state.fuel, cap, tint)
	H.text(self, Vector2(fuel_x + 69*u + width * 0.18, baseline), "%d%%" % percent, int(18*u), tint)
	H.text(self, Vector2(20*u + width * 0.76, baseline), active, int(19*u), H.GREEN, HORIZONTAL_ALIGNMENT_RIGHT, width * 0.24)
	H.paragraph(self, Rect2(16 * u, y + 59 * u, size.x - 180 * u, 22 * u), "Save failed. Check disk space and try again." if save_failed else notice, int(16 * u), RED if save_failed else H.AMBER)
	H.text(self, Vector2(16 * u, size.y - 15 * u), "TAB   Q / E   L1 / R1   Panels      Arrows   Browse      ENTER / A   Select" + ("      Select to change speed" if page == 0 and not state.travel.is_empty() else "") + ("      Wheel + drag   Map" if chart.visible else ""), int(15 * u), MUTED, HORIZONTAL_ALIGNMENT_LEFT, size.x - 180 * u)
	_button(Rect2(size.x - 150 * u, size.y - 39 * u, 136 * u, 32 * u), "BACK", false, true, "back")


func _interception(area: Rect2) -> void:
	var e: Dictionary = state.encounter
	var u := unit
	var peaceful := e.has("contact")
	var tint := (H.GREEN if e.get("contact") == "Friendly" else H.P2) if peaceful else RED
	var heading: String = str(e.get("contact", "Interception")).to_upper()
	if e.get("aggressor", false): heading = "ATTACK"
	draw_rect(area, Color(0, 0.04, 0.06, 0.8) if peaceful else Color(0.06, 0, 0, 0.73))
	var center := area.get_center()
	var frame := Rect2(center - Vector2(115, 145) * u, Vector2(230, 219) * u)
	H.portrait(self, opponent, frame, u, false, tint, elapsed)
	H.text(self, Vector2(area.position.x, frame.position.y - 20 * u), heading + "   //   " + e.faction.to_upper(), int(28 * u), tint, HORIZONTAL_ALIGNMENT_CENTER, area.size.x)
	H.text(self, Vector2(area.position.x, frame.end.y + 32 * u), "%s   /   %s" % [e.name.to_upper(), MatchSetup.HAR_NAMES[int(e.har_id)]], int(20 * u), H.AMBER, HORIZONTAL_ALIGNMENT_CENTER, area.size.x)


func _dialog() -> void:
	controls.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.78))
	var u := unit
	var box := Rect2(size / 2 - Vector2(280, 110) * u, Vector2(560, 220) * u)
	if modal == "retreat":
		H.panel(self, box, u, "EMERGENCY RETREAT", H.AMBER, INK)
		var port: String = CampaignNav.cfg.locations[state.location].name
		var reason := "No operational HAR left aboard. Orion was forced to divert to %s, the nearest repair port. Restore at least one HAR before departure." % port
		H.paragraph(self, Rect2(box.position + Vector2(25, 30) * u, Vector2(510, 113) * u), reason, int(20 * u), H.GREEN)
		_button(Rect2(box.position + Vector2(25, 155) * u, Vector2(510, 42) * u), "OPEN HAR HANGAR", true, true, "accept")
		return
	H.panel(self, box, u, "CONFIRM", H.AMBER, INK)
	var msg := "Save campaign and return to the main menu?"
	if modal == "confirm": msg = rows[cursor].label + "\n" + rows[cursor].detail
	H.paragraph(self, Rect2(box.position + Vector2(25, 30) * u, Vector2(510, 113) * u), msg, int(21 * u), H.GREEN)
	_button(Rect2(box.position + Vector2(25, 155) * u, Vector2(245, 42) * u), "CONFIRM", true, true, "accept")
	_button(Rect2(box.position + Vector2(290, 155) * u, Vector2(245, 42) * u), "CANCEL", false, true, "back")
