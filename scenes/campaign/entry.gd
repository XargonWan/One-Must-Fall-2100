## Use the mechlab's photo/name flow, keyboard, controller and touch handlers,
## but never enter the tournament hub or load a CHR. No BK assets required.
extends "res://scenes/tournament/mechlab.gd"

const COCKPIT := "res://scenes/campaign/campaign.tscn"
var _playing: bool = false


func _ready() -> void:
	# The selector handles its own hit boxes in _unhandled_input.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	InputSetup.ensure()
	UiKit.play_music(self, CampaignRun.THEME)
	if not CampaignRun.loading:
		_open_new_player()
		return
	dash = DASH_LOAD
	saves = CampaignRun.list_saves()
	if saves.is_empty():
		return
	_show_save()
	_set_menu(_select_menu("DELETE CAMPAIGN" if CampaignRun.deleting else "LOAD CAMPAIGN", _ask_delete if CampaignRun.deleting else _load_profile, _prev_save, _next_save, _open_main))
	if CampaignRun.resuming:
		CampaignRun.resuming = false
		_load_profile()


var _deleting: Dictionary = {}
var _confirm_delete := false

func _ask_delete() -> void:
	if _playing or saves.is_empty(): return
	_deleting = saves[save_idx]
	_confirm_delete = false
	_playing = true
	queue_redraw()

func _close_delete(remove: bool) -> void:
	var profile := _deleting
	_deleting = {}
	_playing = false
	queue_redraw()
	if not remove: return
	if not CampaignRun.delete_profile(profile):
		popup = "SAVE CHANGED OR COULD NOT BE DELETED"
		return
	saves = CampaignRun.list_saves()
	if saves.is_empty(): view = {}
	else:
		save_idx = mini(save_idx, saves.size() - 1)
		_show_save()

func _delete_rect(remove: bool) -> Rect2:
	var u := HoloUi.scale(size)
	return Rect2(size/2 + Vector2(-254 if remove else 10, 40)*u, Vector2(244,46)*u)

func _delete_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo(): return
	if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION: return
	if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B):
		_close_delete(false)
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") or event.is_action_pressed("ui_focus_next"):
		_confirm_delete = not _confirm_delete
		queue_redraw()
	elif event.is_action_pressed("ui_accept") or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A):
		_close_delete(_confirm_delete)
	elif event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		for remove in [false, true]:
			if _delete_rect(remove).has_point(event.position):
				_close_delete(remove)
				return


func _use_hd_controls() -> bool:
	return true


func _update_palette() -> void:
	# Only the photo is shown; the original HAR palette isn't used here.
	queue_redraw()


func _open_main() -> void:
	get_tree().change_scene_to_file.call_deferred(MENU_SCENE)


func _show_save() -> void:
	var profile: Dictionary = saves[save_idx]
	view = {"name": profile.name, "photo_id": profile.photo}
	queue_redraw()


func _name_confirmed() -> void:
	if FileAccess.file_exists(CampaignRun.path_for(new_pilot.name)):
		popup = "NAME IN USE  //  CHOOSE ANOTHER"
	elif not CampaignRun.create(new_pilot.name, photo_sel):
		popup = "COULD NOT SAVE CAMPAIGN"
	else:
		_enter()


func _load_profile() -> void:
	CampaignRun.s = saves[save_idx]
	_enter()


func _exit_tree() -> void:
	TouchOverlay.set_suppressed(false)


func _enter() -> void:
	TouchOverlay.set_suppressed(true)
	_playing = true
	if not CampaignRun.s.intro:
		StoryPlayer.play(self, "campaign", _finish_intro)
	else:
		get_tree().change_scene_to_file.call_deferred(COCKPIT)


func _finish_intro() -> void:
	if CampaignRun.complete_intro(): _enter.call_deferred()
	else: _save_error()


func _save_error() -> void:
	TouchOverlay.set_suppressed(false)
	_playing = false
	popup = "COULD NOT SAVE  //  LOAD CAMPAIGN TO RETRY"


func _input(event: InputEvent) -> void:
	if not _deleting.is_empty():
		get_viewport().set_input_as_handled()
		_delete_input(event)
		return
	if _playing or not popup.is_empty() or dash not in [DASH_SELECT_PIC, DASH_LOAD]: return
	if event is InputEventScreenTouch and event.pressed and not view.is_empty():
		if _hd_mouse(event): get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION: return
	if _playing or (event is InputEventKey and event.keycode == KEY_F4):
		return
	if dash == DASH_LOAD and saves.is_empty():
		if event.is_pressed() and not event.is_echo():
			_open_main()
		return
	var reopen: bool = dash == DASH_NEW_PLAYER and not popup.is_empty()
	super(event)
	if reopen and popup.is_empty():
		_osk_open()


func _draw() -> void:
	var scale_ui: float = HoloUi.scale(size)
	var t: float = _ticks * TICK_MS / 1000.0
	var center: Vector2 = size * 0.5
	var title: String = menu.labels[0][1] if dash == DASH_LOAD and not saves.is_empty() else ("CAMPAIGN SAVES" if dash == DASH_LOAD else "NEW CAMPAIGN")
	_rows.clear()
	HoloUi.backdrop(self, size, t)
	HoloUi.header(self, size, scale_ui, "CAMPAIGN MODE", title)
	HoloUi.hint_bar(self, size, scale_ui, [["ENTER", "SELECT"], ["ESC", "BACK"]])
	if view.is_empty():
		HoloUi.text(self, center * Vector2(0, 1), "NO CAMPAIGNS FOUND  //  PRESS TO RETURN", int(22 * scale_ui), HoloUi.GREEN, HORIZONTAL_ALIGNMENT_CENTER, size.x)
		return
	var naming: bool = dash == DASH_NEW_PLAYER
	var anchor: Vector2 = center if not naming else Vector2(center.x, size.y * 0.28)
	var panel := Rect2(anchor - Vector2(280, 90 if naming else 245) * scale_ui, Vector2(560, 180 if naming else 490) * scale_ui)
	var label: String = "ENTER YOUR NAME" if naming else menu.labels[0][1]
	HoloUi.panel(self, panel, scale_ui, label)
	if naming:
		var px := int(32 * scale_ui)
		var baseline := Vector2(panel.position.x, anchor.y + 14 * scale_ui)
		HoloUi.text(self, baseline, name_input, px, HoloUi.GREEN, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x)
		if (_ticks / 30) % 2 == 0:
			var x := anchor.x + TextFit.text_w(HoloUi.font(), name_input, px) * 0.5
			HoloUi.text(self, Vector2(x, baseline.y), "_", px, HoloUi.GREEN)
	else:
		var frame := Rect2(anchor - Vector2(152, 187) * scale_ui, Vector2(304, 266) * scale_ui)
		HoloUi.portrait(self, PilotPortraits.for_tournament(view, true), frame, scale_ui, false)
		if dash == DASH_LOAD:
			var profile: Dictionary = saves[save_idx]
			var detail := "%s    //    %s    //    $%d" % [profile.name, CampaignNav.cfg.locations[profile.location].name.to_upper(), profile.money]
			HoloUi.text(self, Vector2(panel.position.x, anchor.y + 124 * scale_ui), detail, int(22 * scale_ui), HoloUi.GREEN, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x)
		for i: int in 3:
			var rect := Rect2(anchor + Vector2([-110, -230, 130][i], 154) * scale_ui, Vector2(220 if i == 0 else 100, 58) * scale_ui)
			_rows.append([rect, i])
			HoloUi.panel(self, rect, scale_ui)
			if i == menu.selected:
				HoloUi.highlight(self, rect, scale_ui, t, HoloUi.GREEN, false)
			HoloUi.text(self, rect.position + Vector2(0, 37) * scale_ui, ["DELETE" if CampaignRun.deleting else "SELECT", "<", ">"][i], int(23 * scale_ui), HoloUi.GREEN, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
	if not _deleting.is_empty():
		draw_rect(Rect2(Vector2.ZERO, size), Color(0,0,0,0.8))
		var box := Rect2(center - Vector2(280,110)*scale_ui, Vector2(560,220)*scale_ui)
		HoloUi.panel(self, box, scale_ui, "DELETE CAMPAIGN", HoloUi.AMBER, Color("001510"))
		HoloUi.paragraph(self, Rect2(box.position + Vector2(26,34)*scale_ui, Vector2(508,103)*scale_ui), "Permanently delete the campaign of %s?\nThis cannot be undone." % _deleting.name, int(21*scale_ui), HoloUi.GREEN)
		for remove in [false, true]:
			var button := _delete_rect(remove)
			var color := HoloUi.AMBER if remove else HoloUi.GREEN
			HoloUi.panel(self, button, scale_ui, "", color)
			if remove == _confirm_delete: HoloUi.highlight(self, button, scale_ui, t, color)
			HoloUi.text(self, button.position + Vector2(0,30)*scale_ui, "DELETE" if remove else "CANCEL", int(20*scale_ui), HoloUi.TEXT_DARK if remove == _confirm_delete else color, HORIZONTAL_ALIGNMENT_CENTER, button.size.x)
	if not popup.is_empty():
		var msg := Rect2(center - Vector2(300, 40) * scale_ui, Vector2(600, 80) * scale_ui)
		HoloUi.panel(self, msg, scale_ui, "", HoloUi.AMBER, Color.BLACK)
		HoloUi.text(self, msg.position + Vector2(0, 48) * scale_ui, popup, int(21 * scale_ui), HoloUi.AMBER, HORIZONTAL_ALIGNMENT_CENTER, msg.size.x)
