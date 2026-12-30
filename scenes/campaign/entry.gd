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
	UiKit.play_music(self, MUSIC)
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


func _ask_delete() -> void:
	if _playing or saves.is_empty(): return
	_playing = true
	var profile: Dictionary = saves[save_idx]
	var dialog := ConfirmationDialog.new()
	dialog.title = "DELETE CAMPAIGN"
	dialog.dialog_text = "Permanently delete the campaign of %s?\nThis cannot be undone." % profile.name
	dialog.ok_button_text = "Delete"
	add_child(dialog)
	dialog.canceled.connect(func():
		_playing = false
		dialog.queue_free())
	dialog.confirmed.connect(func():
		_playing = false
		dialog.queue_free()
		if not CampaignRun.delete_profile(profile):
			popup = "SAVE CHANGED OR COULD NOT BE DELETED"
			queue_redraw()
			return
		saves = CampaignRun.list_saves()
		if saves.is_empty():
			view = {}
			queue_redraw()
		else:
			save_idx = mini(save_idx, saves.size() - 1)
			_show_save())
	dialog.popup_centered(Vector2i(430, 160))
	dialog.get_cancel_button().grab_focus()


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
	elif not CampaignRun.s.get("cheshire_done", false):
		StoryPlayer.play(self, "cheshire", _finish_contact)
	else:
		get_tree().change_scene_to_file.call_deferred(COCKPIT)


func _finish_intro() -> void:
	if CampaignRun.complete_intro(): _enter.call_deferred()
	else: _save_error()


func _finish_contact() -> void:
	CampaignRun.s.cheshire_done = true
	if CampaignRun.save():
		get_tree().change_scene_to_file.call_deferred(COCKPIT)
	else:
		CampaignRun.s.cheshire_done = false
		_save_error()


func _save_error() -> void:
	TouchOverlay.set_suppressed(false)
	_playing = false
	popup = "COULD NOT SAVE  //  LOAD CAMPAIGN TO RETRY"


func _input(event: InputEvent) -> void:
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
	if not popup.is_empty():
		var msg := Rect2(center - Vector2(300, 40) * scale_ui, Vector2(600, 80) * scale_ui)
		HoloUi.panel(self, msg, scale_ui, "", HoloUi.AMBER, Color.BLACK)
		HoloUi.text(self, msg.position + Vector2(0, 48) * scale_ui, popup, int(21 * scale_ui), HoloUi.AMBER, HORIZONTAL_ALIGNMENT_CENTER, msg.size.x)
