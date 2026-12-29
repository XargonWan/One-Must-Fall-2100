## Reuse the Tournament mechlab, including the tuning sheet, navigation and paint editor.
extends "res://scenes/tournament/mechlab.gd"

signal closed
var ship: Dictionary
var robot: Dictionary
var profile: Dictionary
var offers: Dictionary


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process_unhandled_input(false) # Cockpit forwards local events below its tabs.
	font = UiKit.font_small()
	big_font = UiKit.font_big()
	bk = BkFile.load_path(OriginalData.find("MECHLAB.BK"))
	altpal = SpriteCache.load_altpal()
	base_pal = bk.palettes[0].duplicate() if bk != null and not bk.palettes.is_empty() else PackedColorArray()
	base_pal.resize(256)
	_set_hd(true)
	bind_har(ship.active)


func _draw() -> void:
	_draw_hd()


func _use_hd_controls() -> bool:
	return true


func _lab_pilot() -> Dictionary:
	return profile


func _lab_save() -> void:
	robot.colors = PaintJob.colors(profile)
	for key in ["paint_owned", "paint_unlocked", "paint_presets"]:
		if profile.has(key): robot[key] = profile[key].duplicate(true)
	ship.money = profile.money
	if not CampaignRun.save(): popup = "COULD NOT SAVE CAMPAIGN"


func _after_change() -> void:
	_lab_save()
	view = profile
	_update_palette()


func bind_har(id: String) -> void:
	for h: Dictionary in ship.hars:
		if h.id == id and h.location == "ship": robot = h
	if robot.is_empty(): return
	profile = TournamentRun.new_pilot(ship.name, int(ship.photo), 0)
	profile.merge(robot.upgrades, true)
	profile.har_id = robot.har_id
	profile.money = ship.money
	for i in 3: profile["color_%d" % (i+1)] = int(robot.colors[i])
	for key in ["paint_owned", "paint_unlocked", "paint_presets"]:
		if robot.has(key): profile[key] = robot[key].duplicate(true)
	view = profile
	_update_palette()
	stack.clear()
	menu = {}
	dash = DASH_STATS
	offers = {}
	for row in CampaignFleet.options(ship, "workshop"):
		if row.action.get_slice(":", 2) != robot.id: continue
		var field: String = row.action.get_slice(":", 3).get_slice("-", 0)
		offers[row.action.get_slice(":", 1) + field] = row
	_open_tuning()
	menu.on_finish = func(): closed.emit()
	for b in menu.buttons:
		if b.idx == 9:
			b.focus = func():
				header_text = ""
				details_text = ""
				hint = "REMOVE A LEVEL TO RECOVER ITS KIT." if selling else "INSTALL A KIT AND PAY THE WORKSHOP FEE."
			b.action = func():
				selling = not selling
				menu.buttons[menu.selected].label = "MODE: REMOVE" if selling else "MODE: INSTALL"
				_focus()
			b.label = "MODE: INSTALL"
	if not robot.job.is_empty() and ship.travel.is_empty():
		menu.buttons.append(_hangar_button(Rect2(220, 57, 88, 13), "FINISH JOB", _finish_job, Callable(), func(): hint = "ADVANCE TIME UNTIL THIS JOB IS COMPLETE."))
	var i := 0
	for h: Dictionary in ship.hars:
		if h.location != "ship": continue
		var target: String = h.id
		var label := ("* " if target == ship.active else "") + CampaignFleet._title(h)
		menu.buttons.append(_hangar_button(Rect2(10, 64 + i*10, 88, 10), label, func():
			if CampaignFleet.ready(h):
				CampaignFleet.apply(ship, "hangar:select:" + target)
				if not CampaignRun.save(): popup = "COULD NOT SAVE CAMPAIGN"
			bind_har(target), Callable(), func(): hint = CampaignFleet._info(h)))
		i += 1
	var paint: Rect2 = menu.buttons[0].rect
	var repair := Rect2(paint.position, Vector2(paint.size.x, floorf(paint.size.y / 2)))
	if offers.has("repair"):
		menu.buttons[0].rect = repair
		repair.position.y = paint.end.y - repair.size.y
	for kind in ["repair", "emergency"]:
		if not offers.has(kind): continue
		var row: Dictionary = offers[kind]
		var label: String = row.label.replace(CampaignFleet._title(robot), "").strip_edges()
		var rect := repair if kind == "repair" else Rect2(220, 71, 88, 13)
		var btn := _hangar_button(rect, "REPAIR" if kind == "repair" else label, func(): _order(row), func(): return row.enabled, func():
			header_text = ""
			details_text = ""
			hint = label + "  |  " + row.detail)
		menu.buttons.append(btn)
		if row.enabled and int(robot.integrity) == 0: menu.selected = menu.buttons.size()-1
	_focus()


func _finish_job() -> void:
	if robot.job.is_empty() or not ship.travel.is_empty(): return
	CampaignNav.advance(ship, int(robot.job.end) - int(ship.time))
	if not CampaignRun.save(): popup = "COULD NOT SAVE CAMPAIGN"
	bind_har(robot.id)


func _order(row: Dictionary) -> void:
	var result := CampaignFleet.apply(ship, row.action)
	if not CampaignRun.save(): popup = "COULD NOT SAVE CAMPAIGN"
	bind_har(robot.id)
	hint = result


func _bind_upgrade(button: Dictionary, upgrade: int) -> void:
	var title: String = button.label
	var field: String = HarEconomy.UPGRADES[upgrade][0]
	var offer := func() -> Dictionary: return offers.get(("remove" if selling else "install") + field, {})
	button.enabled = func(): return offer.call().get("enabled", false)
	button.action = func(): _order(offer.call())
	button.focus = func():
		var row: Dictionary = offer.call()
		header_text = title + "  /  UNAVAILABLE"
		details_text = ""
		if not row.is_empty():
			var level := int(row.action.get_slice(":", 3).get_slice("-", 1))
			var fee: String = row.label.get_slice("$", 1) if "$" in row.label else "0"
			header_text = "%s  /  Lv %d\nWORKSHOP FEE: $%s" % [title, level - int(selling), fee]
		hint = row.get("detail", "No level available.")
		if not robot.job.is_empty(): hint = CampaignFleet._info(robot)


func _hd_dashboard(layout: HoloLayout, p: Dictionary) -> void:
	layout.portrait(PilotPortraits.for_tournament(p, true), Rect2(12, 1, 64, 56))
	layout.text_line(Vector2(12, 58), p.name, HoloUi.GREEN)
	layout.text_center(2, 220, 100, _har_name(p.har_id), HoloUi.GREEN)
	layout.text_line(Vector2(220, 18), "CREDITS: $%s" % _fmt(ship.money), HoloUi.AMBER)
	layout.text_line(Vector2(220, 28), "INTEGRITY: %d%%" % robot.integrity, HoloUi.GREEN)
	if not robot.job.is_empty():
		layout.text_line(Vector2(220, 40), "%s: %d MIN" % [robot.job.kind.to_upper(), robot.job.end - ship.time], HoloUi.AMBER)
	_hd_gauges(layout, p)


func forward(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_F4: return
	if event is InputEventMouse or event is InputEventScreenTouch:
		event = make_input_local(event)
	_unhandled_input(event)
