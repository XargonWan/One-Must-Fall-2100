extends Control
## Campaign cockpit. The providers own prices, validation and all world mutations.
const H = preload("res://src/presentation/holo_ui.gd")
const A = preload("res://src/simulation/arena_const.gd")
const PAGES = ["navigation", "map", "hangar", "ship", "market", "storage", "reputation", "missions"]
const TITLES = ["NAVIGATION", "STAR MAP", "HAR HANGAR", "SHIP STATUS", "TRADE", "HAR STORAGE", "REPUTATION", "MISSIONS"]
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
const Workshop = preload("res://scenes/campaign/workshop.gd")
var workshop: Workshop
var opponent: Texture2D


var comms: Control
var wait_minutes := 5
var wait_for_job := false

func _ready() -> void:
	state = CampaignRun.s
	if not state.is_empty(): CampaignFleet.tick(state)
	chart.follow = not state.get("travel", {}).is_empty()
	if state.is_empty():
		leaving = true
		_return.call_deferred()
		return
	UiKit.play_music(self, CampaignRun.THEME)
	player = PilotPortraits.for_tournament({"photo_id": state.photo}, true)
	_refresh()


	show_dialogue("cheshire", "cheshire_done")


# Pass an empty flag for repeatable transmissions.
func show_dialogue(id: String, flag := "") -> void:
	if comms != null or (flag != "" and state.get(flag, false)): return
	var pages: Array = StoryPlayer.load_story(id).pages
	if pages.is_empty(): return
	comms = preload("res://scenes/campaign/comms.gd").new()
	add_child(comms)
	comms.finished.connect(func():
		comms.queue_free()
		comms = null
		if flag != "":
			state[flag] = true
			if not _save(): state.erase(flag))
	comms.start(pages)


func _return() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func _save() -> bool:
	save_failed = not CampaignRun.save()
	checkpoint = 0
	return not save_failed


func _available(i: int) -> bool:
	if PAGES[i] == "market": return state.travel.is_empty() and serviced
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
			rows.append({"label":"Back", "action":"return", "detail":"Close trade", "enabled":true})
		else:
			var effects := PackedStringArray()
			var changes := CampaignNav.aggression(state)
			for key in changes:
				var faction: Dictionary = CampaignNav.cfg.factions.get(key, CampaignNav.cfg.locations.get(key, {}))
				effects.append("%s %+d" % [faction.name, changes[key]])
			var faction_id: String = state.encounter.faction
			rows = [
				{"label":"Trade", "action":"trade", "detail":"Trade upgrade kits.", "enabled":true},
				{"label":"Continue", "action":"pass", "detail":"Resume flight without engaging.", "enabled":true},
				{"label":"Challenge", "action":"challenge", "detail":"Friendly duel. Win $%d. No reputation changes or plunder." % CampaignNav.reward(faction_id), "enabled":state.hars.any(CampaignFleet.ready)},
				{"label":"Attack", "action":"attack", "detail":"Win $%d incl. plunder.\n" % CampaignNav.reward(faction_id, true) + ", ".join(effects), "enabled":state.hars.any(CampaignFleet.ready)}]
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
		if state.travel.is_empty():
			rows.append({"label":"Wait...", "action":"wait", "destination":"", "enabled":true, "detail":"Advance time while docked."})
	elif PAGES[page] == "map":
		rows = _objects()
	elif PAGES[page] == "hangar":
		rows = []
	elif PAGES[page] == "reputation":
		rows = CampaignNav.options(state, "reputation")
	elif PAGES[page] == "missions":
		rows = AssaultRun.rows(state)
	else:
		rows = CampaignFleet.options(state, PAGES[page])
	cursor = clampi(cursor, 0, maxi(0, rows.size() - 1))


func _process(delta: float) -> void:
	if leaving or comms != null: return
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
	if workshop != null:
		workshop.hide()
		workshop.queue_free()
		workshop = null
	page = i
	if PAGES[i] == "hangar":
		workshop = Workshop.new()
		workshop.ship = state
		workshop.position = Vector2(0, 62 * unit)
		workshop.size = size - Vector2(0, 166 * unit)
		workshop.closed.connect(_select.bind(0))
		add_child(workshop)
	cursor = 0
	notice = ""
	_refresh()


func _accept() -> void:
	if modal == "wait":
		if wait_minutes <= 0: return
		CampaignNav.advance(state, wait_minutes)
		modal = ""
		notice = "Waited %d min." % wait_minutes
		_save()
		_refresh()
		return
	if modal == "retreat":
		state.erase("retreat")
		modal = ""
		_select(PAGES.find("hangar"))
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
		elif action == "challenge":
			CampaignNav.challenge(state)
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
	elif action.begins_with("mission:"):
		# Missions: accept plots their route (nothing starts yet), BEGIN is offered once docked at the place.
		var verb := action.get_slice(":", 1)
		var id := action.get_slice(":", 2)
		if verb == "start":
			if _save():
				leaving = true
				AssaultRun.start_campaign(state, id)
			return
		var msg := "" if verb == "show" else AssaultRun.apply(state, verb, id)
		if verb != "show": _save()
		if verb in ["accept", "show"]:
			_select(0)
			var place := CampaignNav.mission_location(state)
			for i in rows.size():
				if rows[i].get("destination", "") == place and place != "":
					cursor = i
					break
		else:
			_refresh()
		notice = msg
		return
	elif action == "wait":
		wait_minutes = 5
		modal = "wait"
		return
	elif modal == "":
		wait_for_job = not row.get("optional_wait", false)
		modal = "confirm"
		return
	elif page == 0:
		notice = CampaignNav.depart(state, action, wait_for_job)
		chart.follow = not state.travel.is_empty()
		cursor = 0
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
	if modal == "wait":
		wait_minutes = clampi(wait_minutes + step * 5, 0, 1440)
		return
	if modal == "confirm" and rows[cursor].get("optional_wait", false):
		wait_for_job = not wait_for_job
		return
	if not rows.is_empty():
		cursor = posmod(cursor + step, rows.size())
		notice = ""


func _input(event: InputEvent) -> void:
	if leaving or state.is_empty(): return
	if comms != null:
		comms.handle(event)
		get_viewport().set_input_as_handled()
		return
	if workshop != null and (event is InputEventMouse or event is InputEventScreenTouch):
		if workshop.get_rect().has_point(event.position):
			workshop.forward(event)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventScreenTouch:
		# The overlay turns off emulated mouse clicks: taps outside its controls act as left clicks.
		if event.pressed and not TouchOverlay.covers(event.position):
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			click.device = InputEvent.DEVICE_ID_EMULATION
			click.position = event.position
			_pointer(click)
		return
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
	elif workshop != null:
		workshop.forward(event)
		get_viewport().set_input_as_handled()
		return
	elif button == JOY_BUTTON_B or event.is_action_pressed("ui_cancel"):
		_back()
	elif button == JOY_BUTTON_A or event.is_action_pressed("ui_accept") or act & A.ACT_PUNCH:
		_accept()
	elif modal == "wait" or (modal == "confirm" and rows[cursor].get("optional_wait", false)):
		if event.is_action_pressed("ui_left", true) or act == A.ACT_LEFT: _move(-1)
		elif event.is_action_pressed("ui_right", true) or act == A.ACT_RIGHT: _move(1)
		else: return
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
	var p: Vector2 = event.position if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION else get_local_mouse_position()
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
			if loc.has("parent"): detail += " of " + CampaignNav.cfg.locations.get(loc.parent, CampaignNav.cfg.background.get(loc.parent, {})).name
			if loc.has("info"): detail += " | " + loc.info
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
	var ship_status: bool = PAGES[page] == "ship" and state.encounter.is_empty()
	chart.visible = not hangar and not ship_status
	if state.travel.is_empty() and state.encounter.is_empty():
		var action: String = rows[cursor].action if not rows.is_empty() else ""
		for route in chart.data.routes: route.selected = action == "fly:" + route.id
	chart.set("focus_id", rows[cursor].action if PAGES[page] == "map" and not rows.is_empty() else "")
	chart.queue_redraw()
	var area := chart.get_rect()
	if workshop != null:
		workshop.position = Vector2(0, 62*u)
		workshop.size = size - Vector2(0, 166*u)
	else:
		H.panel(self, area, u, "", H.GREEN, Color.TRANSPARENT)
	tabs.clear()
	hits.clear()
	controls.clear()
	H.text(self, Vector2(14, 33) * u, "// ORION C-01", int(20 * u), H.GREEN, HORIZONTAL_ALIGNMENT_LEFT, 147 * u)
	var tw := (size.x - 182 * u) / PAGES.size()
	for i in PAGES.size():
		var tab := Rect2(174 * u + i * tw, 12 * u, tw - 5 * u, 40 * u)
		tabs.append(tab)
		_button(tab, TITLES[i], page == i, _available(i) and state.encounter.is_empty())
	if hangar:
		_telemetry(size.y - 101 * u)
		return
	var left := Rect2(10 * u, area.position.y, side, h)
	var title: String = TITLES[page] if state.encounter.is_empty() else "SELECT HAR"
	if state.encounter.has("contact"): title = "TRADE" if trading else "SHIP CONTACT"
	H.panel(self, left, u, "UPGRADES" if ship_status else title, H.GREEN, INK)
	var x := 22 * u
	var w := side - 24 * u
	var y := left.position.y + 22 * u
	var footer := left.end.y - 145 * u
	var pinned: bool = page == 0 and state.travel.is_empty() and state.encounter.is_empty()
	var total := rows.size()
	if pinned:
		total -= 1
		footer -= 42 * u
		var wait_box := Rect2(x, footer + 138 * u, w, 36 * u)
		hits[total] = wait_box
		_button(wait_box, "WAIT...", cursor == total)
	var count := maxi(1, int((footer - y) / (39 * u)))
	var first := clampi(cursor - count / 2, 0, maxi(0, total - count))
	for i in range(first, mini(total, first + count)):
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
	if ship_status:
		_draw_crew(area, u)
		_telemetry(area.end.y + 10 * u)
		if modal != "": _dialog()
		return
	var p := area.position + Vector2(14, 12) * u
	var status: String = chart.data.status
	if PAGES[page] == "map" and not rows.is_empty():
		status = rows[cursor].label + "  /  " + rows[cursor].detail.replace("\n", "  /  ")
	elif page == 0 and state.travel.is_empty() and not rows.is_empty() and state.encounter.is_empty():
		status = CampaignNav.cfg.locations[state.location].name
		if rows[cursor].action != "wait": status += "  >  " + rows[cursor].label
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


const CREW := [
	{"name":"LYNN", "portrait":preload("res://assets/pilots/portraits/lynn_neutral_vs.png"),
	"role":"Mission coordination and intelligence. Her team services Orion and its HARs."}
]

func _draw_crew(area: Rect2, u: float) -> void:
	H.panel(self, area, u, "CREW", H.GREEN, INK)
	var step := minf(105*u, (area.size.y - 36*u) / 5.0)
	for i in CREW.size():
		var member: Dictionary = CREW[i]
		var pos := area.position + Vector2(18*u, 23*u + i*step)
		var h := step - 14*u
		var portrait := Rect2(pos, Vector2(h * 8/7, h))
		H.portrait(self, member.portrait, portrait, u, false, H.GREEN, elapsed)
		var x := portrait.end.x + 16*u
		H.text(self, Vector2(x, pos.y + 22*u), member.name, int(20*u), H.GREEN)
		H.paragraph(self, Rect2(x, pos.y + 30*u, area.end.x - x - 18*u, h - 26*u), member.role, int(16*u), H.P2)
		var y := portrait.end.y + 7*u
		draw_line(Vector2(pos.x, y), Vector2(area.end.x - 18*u, y), H.GREEN_DIM, u)


func _transit(x: float, y: float, w: float) -> void:
	var t: Dictionary = state.travel
	var u := unit
	H.text(self, Vector2(x, y + 22 * u), "IN TRANSIT", int(22 * u), H.GREEN)
	H.bar(self, Rect2(x, y + 42 * u, w, 18 * u), t.elapsed, t.minutes)
	H.paragraph(self, Rect2(x, y + 80 * u, w, 125 * u), "%s\n%d LY total   |   $%d paid" % [chart.data.status, int(CampaignNav.cfg.routes[t.route].distance), t.cost], int(18 * u), H.AMBER)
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
	H.text(self, Vector2(20*u, baseline), "Location: " + location, int(19*u), H.GREEN, HORIZONTAL_ALIGNMENT_LEFT, width * 0.29)
	H.text(self, Vector2(20*u + width * 0.3, baseline), balance, int(19*u), H.AMBER, HORIZONTAL_ALIGNMENT_LEFT, width * 0.15)
	H.text(self, Vector2(20*u + width * 0.49, baseline), "Engine Lv %d  |  %d LY" % [state.ship.power, CampaignNav.reach(state)], int(18*u), H.GREEN)
	H.text(self, Vector2(20*u + width * 0.76, baseline), active, int(19*u), H.GREEN, HORIZONTAL_ALIGNMENT_RIGHT, width * 0.24)
	H.paragraph(self, Rect2(16 * u, y + 59 * u, size.x - 180 * u, 22 * u), "Save failed. Check disk space and try again." if save_failed else notice, int(16 * u), RED if save_failed else H.AMBER)
	H.text(self, Vector2(16 * u, size.y - 15 * u), "TAB   Q / E   L1 / R1   Panels      Arrows   Browse      ENTER / A   Select" + ("      Select to change speed" if page == 0 and not state.travel.is_empty() else "") + ("      Wheel + drag   Map" if chart.visible else ""), int(15 * u), MUTED, HORIZONTAL_ALIGNMENT_LEFT, size.x - 180 * u)
	_button(Rect2(size.x - 150 * u, size.y - 39 * u, 136 * u, 32 * u), "BACK", false, true, "back")


func _interception(area: Rect2) -> void:
	var e: Dictionary = state.encounter
	var u := unit
	var peaceful := e.has("contact") or e.has("challenge")
	var tint := (H.GREEN if e.get("contact") == "Friendly" else H.P2) if peaceful else RED
	var heading: String = str(e.get("contact", "Interception")).to_upper()
	if e.get("aggressor", false): heading = "ATTACK"
	if e.has("challenge"): heading = "CHALLENGE"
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
	var picker: bool = modal == "wait" or (modal == "confirm" and rows[cursor].get("optional_wait", false))
	if modal == "wait": msg = "Wait at %s?" % CampaignNav.cfg.locations[state.location].name
	if picker:
		var label := "WAIT & DEPART" if wait_for_job else "DEPART NOW"
		if modal == "wait": label = "%02d H  %02d MIN" % [wait_minutes / 60, wait_minutes % 60]
		else: msg = rows[cursor].detail.get_slice("\n", 0)
		_button(Rect2(box.position + Vector2(25, 90) * u, Vector2(50, 42) * u), "<", false, true, "prev")
		_button(Rect2(box.position + Vector2(85, 90) * u, Vector2(390, 42) * u), label, true)
		_button(Rect2(box.position + Vector2(485, 90) * u, Vector2(50, 42) * u), ">", false, true, "next")
	H.paragraph(self, Rect2(box.position + Vector2(25, 30) * u, Vector2(510, 58 if picker else 113) * u), msg, int(20 * u), H.GREEN)
	_button(Rect2(box.position + Vector2(25, 155) * u, Vector2(245, 42) * u), "CONFIRM", true, modal != "wait" or wait_minutes > 0, "accept")
	_button(Rect2(box.position + Vector2(290, 155) * u, Vector2(245, 42) * u), "CANCEL", false, true, "back")
