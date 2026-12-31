## Mechlab (MECHLAB.BK): the OMF:2097 Tournament Mode hub. Logical port of OpenOMF
## src/game/scenes/mechlab.c and mechlab/* (lab_menu_main, lab_menu_training, lab_menu_customize,
## lab_menu_trade, lab_menu_confirm, lab_menu_select, lab_menu_difficultyselect, lab_dash_main,
## lab_dash_newplayer, lab_dash_trnselect) and game/gui/trn_menu.c + spritebutton.c + gauge.c
## (MIT, (C) OpenOMF Project). Sprite-button menus use the BK sheets/buttons (anims 1-13), the
## dashboard draws pilot stats + gauges, the HAR turntable is anim 15 + har_id.
## All rules live in TournamentRun / HarEconomy so the future OMF:2100 career mode can swap screens.
## Not ported: the "hand of doom" pointer animation (anim 29), HAR spin-on-focus, SIM vs other CHRs,
## the cutscene replay cheat; the pilot name is typed on the keyboard and confirmed with Enter.
extends Control

const A = preload("res://src/simulation/arena_const.gd")
const BASE: Vector2 = Vector2(320, 200)
const MENU_SCENE: String = "res://scenes/ui/main_menu.tscn"
const VS_SCENE: String = "res://scenes/modes/vs_screen.tscn"
const MUSIC: String = "res://assets/audio/unlicensed/menu_theme.ogg"
const TEXT_TRN_BLUE: int = 0xAB
## OMF:2100 tournament info line (fee, winnings, competitors, difficulty) under the select panel.
const INFO_RECT: Rect2 = Rect2(34, 131, 252, 14)
const MECHLAB_DARK_GREEN: int = 165
const MECHLAB_BRIGHT_GREEN: int = 167
const MECHLAB_YELLOW: int = 207
const TEXT_MEDIUM_GREEN: int = 0xFE
const TICK_MS: float = 10.0

enum { DASH_STATS, DASH_NEW_PLAYER, DASH_SELECT_PIC, DASH_DIFFICULTY, DASH_TRNSELECT, DASH_LOAD, DASH_DELETE, DASH_SIM, DASH_HANGAR, DASH_PAINT }

var bk: BkFile
var base_pal: PackedColorArray
var pal: PackedColorArray
var altpal: PackedColorArray
var font: OmfBitmapFont
var big_font: OmfBitmapFont
var tex_cache: Dictionary = {}
var menu: Dictionary = {}
var stack: Array = []
var dash: int = DASH_STATS
var hint: String = ""
var popup: String = ""
var selling: bool = false
## Pilot shown on the dashboard (the CHR pilot, a save being browsed, a new pilot being made).
var view: Dictionary = {}
var new_pilot: Dictionary = {}
var name_input: String = ""
var photo_sel: int = 0
var saves: Array = []
var save_idx: int = 0
var trns: Array = []
var trn_idx: int = 0
var sim_rank: int = 2
## OMF:2100 hangar: highlighted owned entry / shop HAR, shop page on.
var hangar_sel: int = 0
var hangar_shop: bool = false
## TRADE IN: owned hangar index being exchanged (-1 = plain shop) and the confirmation summary.
var shop_sel: int = 0
var trade_idx: int = -1
var trade_ctx: Dictionary = {}
var header_text: String = ""
var details_text: String = ""
var mech_frame: int = 0
var _acc: float = 0.0
var _ticks: int = 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	InputSetup.ensure()
	CodexToast.show_pending(self) # discoveries from the last match, never during a fight
	font = UiKit.font_small()
	big_font = UiKit.font_big()
	bk = BkFile.load_path(OriginalData.find("MECHLAB.BK"))
	altpal = SpriteCache.load_altpal()
	if bk != null and not bk.palettes.is_empty():
		base_pal = bk.palettes[0].duplicate()
	else:
		base_pal = PackedColorArray()
		base_pal.resize(256)
		base_pal.fill(Color(0.1, 0.15, 0.1))
		for i: int in [MECHLAB_DARK_GREEN, MECHLAB_BRIGHT_GREEN, TEXT_TRN_BLUE, MECHLAB_YELLOW, TEXT_MEDIUM_GREEN, 0xA5, 0xA7]:
			base_pal[i] = Color(0.4, 1, 0.4)
	UiKit.play_music(self, MUSIC)
	if TournamentRun.load_last():
		view = TournamentRun.pilot()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	# dev: --mechlab-dev-pilot starts the first circuit tournament for screenshots (--dev-trn=N forces tournament N); --mechlab-menu=buy|train|trnselect|new
	var dev_trn: int = -1
	for a: String in args:
		if a.begins_with("--dev-trn="):
			dev_trn = a.trim_prefix("--dev-trn=").to_int()
	if ("--mechlab-dev-pilot" in args and not TournamentRun.active) or dev_trn >= 0:
		var t: Array = TournamentRun.list_tournaments()
		if not t.is_empty():
			TournamentRun.start_tournament(TournamentRun.new_pilot("DEV PILOT", 0, 0), t[clampi(dev_trn, 0, t.size() - 1)])
			for a: String in args:
				if a.begins_with("--dev-har="): # dev: DEV PILOT's HAR (screenshots of wide HARs)
					TournamentRun.pilot().har_id = a.trim_prefix("--dev-har=").to_int()
	_update_palette()
	_open_main()
	_set_hd(HoloUi.is_hd())
	for a: String in args:
		match a:
			"--mechlab-menu=buy": _open_customize(false)
			"--mechlab-menu=train": _open_training()
			"--mechlab-menu=sell": _open_customize(true)
			"--mechlab-menu=trade": _open_trade()
			"--mechlab-menu=tuning": _open_tuning()
			"--mechlab-menu=tuning-sell": _open_customize(true, true)
			"--mechlab-menu=paint":
				_open_tuning()
				_open_paint()
				_dev_paint_presets()
			"--mechlab-menu=hangar": _open_hangar()
			"--mechlab-menu=shop": _open_hangar_shop()
			"--mechlab-menu=trade-in", "--mechlab-menu=trade-in-confirm":
				# dev (DEV PILOT/TEST copies only): hangar_sel 0 traded in for Shadow
				hangar_sel = 0
				_open_trade_in_shop(1)
				if a == "--mechlab-menu=trade-in-confirm":
					shop_sel = 1
					_trade_in_confirm(1)
			"--dev-hangar":
				# dev: give the DEV PILOT money and two extra HARs for hangar screenshots
				var dp: Dictionary = TournamentRun.pilot()
				if String(dp.get("name", "")) == "DEV PILOT":
					dp.money = int(dp.money) + 200000
					HarEconomy.buy_har(dp, 4)
					HarEconomy.buy_har(dp, 7)
					dp.arm_power = 2
					_open_main()
			"--mechlab-menu=load": _open_load()
			"--mechlab-menu=delete": _open_delete()
			"--mechlab-menu=sim": _open_sim()
			"--mechlab-menu=difficulty":
				new_pilot = TournamentRun.new_pilot("XARGON", 0, 1)
				view = new_pilot
				_open_difficulty()
			"--mechlab-menu=trnselect": _open_trnselect()
			"--mechlab-menu=tournament": # dev: the new-pilot TOURNAMENT step (NO TOURNAMENT selected)
				new_pilot = TournamentRun.new_pilot("XARGON", 0, 1)
				view = new_pilot
				_open_trnselect_for(new_pilot, true)
			_ when a.begins_with("--trn-index=") and dash == DASH_TRNSELECT:
				trn_idx = clampi(a.trim_prefix("--trn-index=").to_int(), 0, trns.size() - 1)
			"--mechlab-menu=new": _open_new_player()
			"--mechlab-menu=photo":
				new_pilot = TournamentRun.new_pilot("", 0, 1)
				view = new_pilot
				_open_photo_select()
			"--mechlab-menu=name":
				new_pilot = TournamentRun.new_pilot("", 0, 1)
				name_input = "XARGON"
				_open_name_entry()
			"--mechlab-menu=arena": _go_arena.call_deferred()
			"--mechlab-menu=autofight": _dev_autofight.call_deferred()


# ---- palette ---------------------------------------------------------------------

## palette_load_player_colors(&pilot->palette, 0): photo palette for colour 16, ALTPALS otherwise.
func _update_palette() -> void:
	pal = base_pal.duplicate()
	if view.is_empty():
		tex_cache.clear()
		return
	var ph: Dictionary = TournamentRun.photo_for(view, true) if not view.has("trn_index") else {}
	var cols: Array = [int(view.color_3), int(view.color_2), int(view.color_1)]
	for dst: int in 3:
		var c: int = cols[dst]
		if c == PaintJob.PHOTO and ph.is_empty():
			continue # enemies: colour 16 keeps the BK palette (as before)
		var rr: PackedColorArray = PaintJob.ramp(c, dst, altpal, ph.pal if not ph.is_empty() else PackedColorArray())
		for k: int in 16:
			pal[dst * 16 + k] = rr[k]
	tex_cache.clear()


# ---- trn_menu -----------------------------------------------------------------------

func _sprite(anim: int, idx: int) -> AfFile.AfSprite:
	if bk == null:
		return null
	var m: AfFile.AfMove = bk.anims.get(anim)
	if m == null or idx < 0 or idx >= m.sprites.size():
		return null
	return m.sprites[idx]


## button: [anim, idx, label, action, enabled, focus, vertical]
func _button(anim: int, idx: int, label: String, action: Callable, enabled: Callable = Callable(),
		focus: Callable = Callable(), vertical: bool = false, offset: Vector2 = Vector2.ZERO, always: bool = false) -> Dictionary:
	var s: AfFile.AfSprite = _sprite(anim, idx)
	var r: Rect2 = Rect2(Vector2(s.x, s.y) + offset, Vector2(s.w, s.h)) if s != null else Rect2(40 + idx * 30, 150, 28, 14)
	return {"anim": anim, "idx": idx, "rect": r, "label": label, "action": action, "enabled": enabled,
		"focus": focus, "vertical": vertical, "always": always}


## button_details valign / text_margin {left, right, top, bottom}
static func _layout(buttons: Array, table: Dictionary) -> void:
	for i: int in table:
		if i < buttons.size():
			buttons[i].top = table[i][0]
			buttons[i].margin = table[i][1]


func _set_menu(m: Dictionary, push: bool = false) -> void:
	if push and not menu.is_empty():
		stack.append(menu)
	menu = m
	if not menu.has("selected"):
		menu.selected = 0
	if not _selectable(menu.buttons[menu.selected]):
		for i: int in menu.buttons.size():
			if _selectable(menu.buttons[i]):
				menu.selected = i
				break
	_focus()


func _finish_menu() -> void:
	if menu.has("on_finish"):
		var f: Callable = menu.on_finish
		if not stack.is_empty():
			menu = stack.pop_back()
		f.call()
		_focus()
		return
	if not stack.is_empty():
		menu = stack.pop_back()
		_focus()
	else:
		get_tree().change_scene_to_file(MENU_SCENE)


func _enabled(b: Dictionary) -> bool:
	return not (b.enabled as Callable).is_valid() or bool((b.enabled as Callable).call())


func _selectable(b: Dictionary) -> bool:
	return b.get("selectable", true) and (_enabled(b) or b.get("select_disabled", false))


func _focus() -> void:
	if menu.is_empty() or menu.buttons.is_empty():
		return
	var b: Dictionary = menu.buttons[menu.selected]
	if (b.focus as Callable).is_valid():
		b.focus.call()
	queue_redraw()


## find_next_button(): nearest selectable button in the pressed direction (component centres).
func _find_next(act: int) -> int:
	var cur: Rect2 = menu.buttons[menu.selected].rect
	var best: float = INF
	var best_i: int = -1
	for i: int in menu.buttons.size():
		var b: Dictionary = menu.buttons[i]
		if not _selectable(b):
			continue
		var t: Rect2 = b.rect
		var d: float = INF
		match act:
			A.ACT_LEFT:
				if t.position.x < cur.position.x:
					d = Vector2(t.end.x, t.get_center().y).distance_to(Vector2(cur.position.x, cur.get_center().y))
			A.ACT_RIGHT:
				if t.position.x > cur.position.x:
					d = Vector2(t.position.x, t.get_center().y).distance_to(Vector2(cur.end.x, cur.get_center().y))
			A.ACT_UP:
				if t.position.y < cur.position.y:
					d = t.get_center().distance_to(cur.get_center())
			A.ACT_DOWN:
				if t.position.y > cur.position.y:
					d = t.get_center().distance_to(cur.get_center())
		if d < best:
			best = d
			best_i = i
	return best_i


# ---- menus -------------------------------------------------------------------------

func _in_tournament() -> bool:
	return TournamentRun.active and int(TournamentRun.pilot().get("rank", 0)) != 0


## TRAINING / TUNING / HANGAR: a pilot in a tournament, or a NO TOURNAMENT pilot (hangar only).
func _can_tune() -> bool:
	return _in_tournament() or (TournamentRun.active and not TournamentRun.has_tournament() and not TournamentRun.pilot().is_empty())


func _chr_loaded() -> bool:
	return TournamentRun.active


func _hint(id: int) -> Callable:
	return func() -> void: hint = OmfLanguage.get_text(id)


## lab_menu_main_create(): sheet 1#2, buttons anim 8.
const NO_TRN_HINT: String = "NO ACTIVE TOURNAMENT: CHOOSE ONE IN THE TOURNAMENT MENU (ENTER TOURNAMENT)"


func _open_main() -> void:
	dash = DASH_STATS
	view = TournamentRun.pilot() if TournamentRun.active else {}
	_update_palette()
	stack.clear()
	var arena_focus: Callable = func() -> void:
		var i: int = TournamentRun.next_opponent()
		if i >= 0:
			hint = OmfLanguage.get_text(537).replace("%s", String(TournamentRun.enemies()[i].name))
	var b: Array = [
		_button(8, 0, "ARENA", _go_arena, func() -> bool: return TournamentRun.active and int(TournamentRun.pilot().rank) > 1, arena_focus),
		_button(8, 1, "TRAINING COURSES", _open_training, _can_tune, _hint(538)),
		_button(8, 2, "BUY", func() -> void: _open_customize(false), _can_tune, _hint(539)),
		_button(8, 3, "SELL", func() -> void: _open_customize(true), _can_tune, _hint(540)),
		_button(8, 4, "LOAD", _open_load, Callable(), _hint(541)),
		_button(8, 5, "NEW", _open_new_player, Callable(), _hint(542)),
		_button(8, 6, "DELETE", _open_delete, Callable(), _hint(543)),
		_button(8, 7, "SIM", _open_sim, _in_tournament, _hint(544)),
		_button(8, 8, "QUIT", func() -> void: get_tree().change_scene_to_file(MENU_SCENE), Callable(), _hint(545), true),
		_button(8, 9, "NEW TOURNAMENT" if TournamentRun.has_tournament() or not TournamentRun.active else "ENTER TOURNAMENT", _open_trnselect, _chr_loaded, _hint(546)),
	]
	_layout(b, {0: [true, [0, 0, 2, 0]], 1: [false, [22, 0, 0, 0]], 2: [true, [0, 0, 2, 0]], 3: [true, [0, 0, 2, 0]],
		4: [false, [12, 0, 0, 0]], 5: [false, [12, 0, 0, 0]], 6: [false, [12, 0, 0, 0]], 7: [true, [0, 0, 2, 0]],
		8: [false, [1, 0, 0, 0]]})
	if HoloUi.hd:
		# OMF:2100 (docs/design/HANGAR.md): BUY -> TUNING (buy/sell levels), SELL -> HANGAR, same slots
		b[2].label = "TUNING"
		b[2].action = _open_tuning
		b[2].focus = func() -> void: hint = "BUY OR SELL UPGRADE LEVELS FOR YOUR ACTIVE ROBOT."
		b[2].text_only = true
		b[3].label = "HANGAR"
		b[3].action = _open_hangar
		b[3].focus = func() -> void: hint = "YOUR ROBOTS: SWITCH, SELL OR BUY A NEW ONE."
		b[3].text_only = true
	menu = {}
	if TournamentRun.active and not TournamentRun.has_tournament() and not TournamentRun.pilot().is_empty():
		hint = NO_TRN_HINT
	_set_menu({"sheet": [1, 2], "buttons": b, "esc": func() -> void: get_tree().change_scene_to_file(MENU_SCENE)})


## dev: CPU vs CPU tournament fight straight from the mechlab (headless flow smoke test).
func _dev_autofight() -> void:
	var i: int = TournamentRun.next_opponent()
	if i < 0:
		return
	TournamentRun.sim_fight = false
	TournamentRun.prepare_fight(i)
	MatchSetup.mode = MatchSetup.MODE_DEMO
	MatchSetup.start_fight = true
	get_tree().change_scene_to_file("res://scenes/modes/versus_proto.tscn")


func _go_arena() -> void:
	var i: int = TournamentRun.next_opponent()
	if i < 0:
		return
	TournamentRun.sim_fight = false
	TournamentRun.prepare_fight(i)
	get_tree().change_scene_to_file(VS_SCENE)


func _open_training() -> void:
	var p: Dictionary = TournamentRun.pilot()
	var stats: Array = [["power", "POWER", 512, 533], ["agility", "AGILITY", 513, 534], ["endurance_level", "ENDUR.", 514, 535]]
	var b: Array = []
	for i: int in 3:
		var st: Array = stats[i]
		var key: String = st[0]
		var focus: Callable = func() -> void:
			header_text = OmfLanguage.get_text(st[2])
			details_text = "UNAVAILABLE" if int(p[key]) > 23 else "$ %sK" % _fmt(HarEconomy.training_price(p, key))
			hint = OmfLanguage.get_text(st[3])
		b.append(_button(9, i, st[1], func() -> void:
			HarEconomy.train(p, key)
			_after_change()
			focus.call(), func() -> bool: return HarEconomy.can_train(p, key), focus))
	b.append(_button(9, 3, "DONE", _finish_menu, Callable(), func() -> void:
		header_text = ""
		details_text = ""
		hint = OmfLanguage.get_text(536), true))
	for x: Dictionary in b:
		x.select_disabled = true
	_layout(b, {0: [true, [0, 0, 2, 0]], 1: [true, [0, 0, 2, 0]], 2: [true, [0, 0, 2, 0]], 3: [false, [1, 0, 0, 0]]})
	_set_menu({"sheet": [1, 1], "buttons": b, "labels": [[Rect2(200, 148, 90, 110), "h", 0xA5], [Rect2(200, 186, 90, 110), "d", 0xA7]],
		"on_finish": func() -> void: header_text = ""}, true)


## OMF:2100 TUNING: the customize grid where every upgrade level can be bought or sold; the
## TRADE ROBOT slot becomes the BUY/SELL mode switch (trading lives in the HANGAR).
func _open_tuning() -> void:
	_open_customize(false, true)


## lab_menu_customize_create(): sheet 1#0, buttons anim 3, HAR picture anim 5.
func _lab_pilot() -> Dictionary:
	return TournamentRun.pilot()


func _lab_save() -> void:
	TournamentRun.save()


func _bind_upgrade(_button_data: Dictionary, _upgrade: int) -> void:
	pass


func _open_customize(sell: bool, tuning: bool = false) -> void:
	selling = sell
	var p: Dictionary = _lab_pilot()
	var names: Array = [["ARM POWER", HarEconomy.ARM_POWER, "arm"], ["LEG POWER", HarEconomy.LEG_POWER, "leg"],
		["ARM SPEED", HarEconomy.ARM_SPEED, "arm"], ["LEG SPEED", HarEconomy.LEG_SPEED, "leg"],
		["ARMOR", HarEconomy.ARMOR, ""], ["STUN RES.", HarEconomy.STUN_RES, ""]]
	var hint_ids: Dictionary = {HarEconomy.ARMOR: [557, 558], HarEconomy.STUN_RES: [559, 560]}
	var b: Array = []
	var color_hint: Array = [[547, 548], [551, 552], [549, 550]]
	var color_keys: Array = ["color_1", "color_3", "color_2"]
	var paint_job: bool = tuning and _use_hd_controls() # 2D fallback keeps the three colour wheels
	if paint_job:
		# OMF:2100 PAINT JOB: one holo button over the three colour-wheel segments opens the paint menu
		var pr: Rect2 = _sprite_rect(3, 0).merge(_sprite_rect(3, 1)).merge(_sprite_rect(3, 2))
		if pr.size == Vector2.ZERO:
			pr = Rect2(8, 8, 60, 50)
		var pj: Dictionary = _hangar_button(pr, "PAINT JOB", _open_paint, Callable(), func() -> void:
			hint = "REPAINT YOUR ROBOT: COLOURS, SIGNATURE PAINTS AND PRESETS."
			header_text = ""
			details_text = "")
		b.append(pj)
	for i: int in (0 if paint_job else 3):
		var ck: String = color_keys[i]
		var ch: Array = color_hint[i]
		b.append(_button(3, i, "", func() -> void:
			p[ck] = (int(p[ck]) + 1) % 17
			_after_change(), Callable(), func() -> void:
			hint = OmfLanguage.get_text(ch[0] if selling else ch[1])
			header_text = ""
			details_text = ""))
	for n: Array in names:
		var upg: int = n[1]
		var title: String = n[0]
		var limb: String = n[2]
		var focus: Callable = func() -> void:
			if selling:
				header_text = "%s:\n\nSALES PRICE:" % title
				var pr: int = HarEconomy.current_level_price(p, upg)
				details_text = "Unavailable\n\nUnavailable" if pr < 1 else "Level %d\n\n$ %sK" % [HarEconomy.level(p, upg), _fmt((pr * 70) / 100)]
			else:
				header_text = "%s:\n\nUPGRADE COST:" % title
				details_text = "Unavailable\n\nUnavailable" if HarEconomy.level(p, upg) >= HarEconomy.max_level(p, upg) else \
					"Level %d\n\n$ %sK" % [HarEconomy.level(p, upg) + 1, _fmt(HarEconomy.upgrade_price(p, upg))]
			if limb.is_empty():
				hint = OmfLanguage.get_text(hint_ids[upg][0] if selling else hint_ids[upg][1])
			else:
				hint = OmfLanguage.get_text(553 if selling else 554).replace("%s", limb)
		var en: Callable = func() -> bool:
			return HarEconomy.current_level_price(p, upg) >= 1 if selling else HarEconomy.can_buy(p, upg)
		var ub: Dictionary = _button(3, 3 + names.find(n), title, func() -> void:
			if selling:
				HarEconomy.sell(p, upg)
			else:
				HarEconomy.buy(p, upg)
			_after_change()
			focus.call(), en, focus)
		ub.sell_tint = tuning # owner: upgrade buttons turn orange in MODE: SELL
		_bind_upgrade(ub, upg)
		b.append(ub)
	if tuning:
		var mode_label: Callable = func() -> String: return "MODE: SELL" if selling else "MODE: BUY"
		var tb: Dictionary = _button(3, 9, mode_label.call(), Callable(), Callable(), func() -> void:
			header_text = ""
			details_text = ""
			hint = "SELLING LEVELS REFUNDS 70% OF THEIR PRICE." if selling else "SWITCH TO SELL MODE TO DOWNGRADE AND GET MONEY BACK.")
		tb.text_only = true
		tb.sell_tint = true
		tb.action = func() -> void:
			selling = not selling
			tb.label = mode_label.call()
			_focus()
		b.append(tb)
	else:
		b.append(_button(3, 9, "TRADE ROBOT", _open_trade, func() -> bool:
			for h: int in 11:
				if HarEconomy.can_trade_for(p, h):
					return true
			return false, func() -> void:
				header_text = ""
				details_text = ""
				hint = OmfLanguage.get_text(561)))
	b.append(_button(3, 10, "DONE", _finish_menu, Callable(), func() -> void:
		header_text = ""
		details_text = ""
		hint = OmfLanguage.get_text(562), true))
	for x: Dictionary in b:
		x.select_disabled = true
	var sh: int = 2 if paint_job else 0 # tuning: 1 PAINT JOB button instead of 3 colour buttons
	_layout(b, {3 - sh: [false, [1, 0, 0, 0]], 4 - sh: [false, [1, 0, 0, 0]], 5 - sh: [false, [1, 0, 0, 0]], 6 - sh: [false, [1, 0, 0, 0]],
		7 - sh: [false, [1, 0, 0, 0]], 10 - sh: [false, [1, 0, 0, 0]]})
	_set_menu({"sheet": [1, 0], "buttons": b, "har_picture": true,
		"labels": [[Rect2(210, 150, 90, 80), "h", 0xA5], [Rect2(210, 158, 90, 80), "d", 0xA7]],
		"on_finish": func() -> void: header_text = "", "tuning": tuning}, true)


## lab_menu_trade_create(): anim 13 HAR buttons for the allowed trades, preview pilot without upgrades.
func _open_trade() -> void:
	var p: Dictionary = TournamentRun.pilot()
	var preview: Dictionary = p.duplicate(true)
	for u: Array in HarEconomy.UPGRADES:
		preview[u[0]] = 0
	var b: Array = []
	var x: int = 24
	for i: int in 11:
		if i == int(p.har_id) or ((int(p.har_trades) >> i) & 1) == 0:
			continue
		var har: int = i
		var s: AfFile.AfSprite = _sprite(13, i)
		var btn: Dictionary = _button(13, i, "", func() -> void: _confirm_trade(har), Callable(), func() -> void:
			preview.har_id = har
			view = preview
			mech_frame = 0
			queue_redraw(), false, Vector2(x, 148), true)
		x += s.w if s != null else 55
		b.append(btn)
	if b.is_empty():
		return
	_set_menu({"sheet": null, "buttons": b, "on_finish": func() -> void:
		view = TournamentRun.pilot()
		_update_palette()}, true)


func _confirm_trade(har: int) -> void:
	var p: Dictionary = TournamentRun.pilot()
	var tv: int = HarEconomy.calculate_trade_value(p)
	var hv: int = HarEconomy.har_price(har, true)
	var cur: String = OmfLanguage.get_text(31 + int(p.har_id)).strip_edges()
	var nw: String = OmfLanguage.get_text(31 + har).strip_edges()
	var t: String
	if tv == hv:
		t = _sprintf(OmfLanguage.get_text(520), [cur, nw])
	elif tv > hv:
		t = _sprintf(OmfLanguage.get_text(518), [cur, nw, "$ %dK" % (tv - hv)])
	else:
		t = _sprintf(OmfLanguage.get_text(519), [cur, "$ %dK" % (hv - tv), nw])
	var done: Callable = func() -> void:
		view = TournamentRun.pilot()
		_update_palette()
		# trade + confirm both close back to the customize menu
		if not stack.is_empty():
			menu = stack.pop_back()
		_focus()
	var b: Array = [
		_button(6, 0, OmfLanguage.get_text(229, "YES"), func() -> void:
			HarEconomy.trade(p, har)
			TournamentRun.save()
			done.call()),
		_button(6, 1, OmfLanguage.get_text(228, "NO"), done),
	]
	_set_menu({"sheet": [1, 3], "buttons": b, "labels": [[Rect2(10, 155, 300, 10), t, TEXT_MEDIUM_GREEN]], "esc": done}, true)


## lab_menu_select_create(): sheet 1#4, buttons anim 7 (select, left, right), title at 87,155.
func _select_menu(title: String, on_select: Callable, on_left: Callable, on_right: Callable, on_finish: Callable) -> Dictionary:
	var b: Array = [
		_button(7, 0, OmfLanguage.get_text(223, "SELECT"), func() -> void:
			on_select.call()),
		_button(7, 1, "", func() -> void: on_left.call(), Callable(), func() -> void: pass),
		_button(7, 2, "", func() -> void: on_right.call(), Callable(), func() -> void: pass),
	]
	return {"sheet": [1, 4], "buttons": b, "labels": [[Rect2(87, 155, 150, 10), title, TEXT_MEDIUM_GREEN]],
		"on_finish": on_finish, "lr": [on_left, on_right]}


func _open_load() -> void:
	saves = TournamentRun.list_saves().filter(func(c: Dictionary) -> bool:
		return not TournamentRun.active or String(c.pilot.name) != String(TournamentRun.pilot().name))
	if saves.is_empty():
		popup = OmfLanguage.get_text(158 if TournamentRun.active else 157)
		return
	save_idx = 0
	dash = DASH_LOAD
	hint = ""
	_show_save()
	_set_menu(_select_menu(OmfLanguage.get_text(225), func() -> void:
		TournamentRun.load_chr(saves[save_idx])
		TournamentRun.save()
		_open_main(), _prev_save, _next_save, _open_main), true)


func _open_delete() -> void:
	saves = TournamentRun.list_saves().filter(func(c: Dictionary) -> bool:
		return not TournamentRun.active or String(c.pilot.name) != String(TournamentRun.pilot().name))
	if saves.is_empty():
		popup = OmfLanguage.get_text(159)
		return
	save_idx = 0
	dash = DASH_DELETE
	hint = ""
	_show_save()
	_set_menu(_select_menu(OmfLanguage.get_text(226), func() -> void:
		TournamentRun.delete_save(String(saves[save_idx].pilot.name))
		_open_main(), _prev_save, _next_save, _open_main), true)


func _show_save() -> void:
	view = saves[save_idx].pilot
	_update_palette()
	queue_redraw()


func _prev_save() -> void:
	save_idx = (save_idx - 1 + saves.size()) % saves.size()
	_show_save()


func _next_save() -> void:
	save_idx = (save_idx + 1) % saves.size()
	_show_save()


## DASHBOARD_SIM: practice fight against any ranked pilot; the result is not recorded.
func _open_sim() -> void:
	var p: Dictionary = TournamentRun.pilot()
	sim_rank = int(p.rank) - 1
	if sim_rank < 1:
		sim_rank = 2
	dash = DASH_SIM
	hint = ""
	var move: Callable = func(d: int) -> void:
		_sim_move(d)
	_set_menu(_select_menu(OmfLanguage.get_text(227), func() -> void:
		var idx: int = _enemy_at_rank(sim_rank)
		if idx >= 0:
			TournamentRun.prepare_fight(idx)
			TournamentRun.sim_fight = true
			get_tree().change_scene_to_file(VS_SCENE), func() -> void: move.call(-1), func() -> void: move.call(1), _open_main), true)


## Ranks the SIM carousel can pick (every competitor except the player), in rank order.
func _sim_ranks() -> Array:
	var p: Dictionary = TournamentRun.pilot()
	var out: Array = []
	for r: int in range(1, int(p.enemies_ex_unranked) + 2):
		if r != int(p.rank) and _enemy_at_rank(r) >= 0:
			out.append(r)
	return out


func _sim_move(d: int) -> void:
	var rs: Array = _sim_ranks()
	var i: int = rs.find(sim_rank)
	var j: int = clampi(i + d, 0, rs.size() - 1)
	if i >= 0 and j != i:
		sim_rank = int(rs[j])
		_sim_slide = float(d) # carousel slides from the old position
		_sim_scroll = -1
	queue_redraw()


func _enemy_at_rank(r: int) -> int:
	for i: int in TournamentRun.enemies().size():
		if int(TournamentRun.enemies()[i].rank) == r:
			return i
	return -1


# ---- new pilot chain: CHARACTER (photo) -> name -> difficulty -> tournament (NewPilotFlow) ----

func _open_new_player() -> void:
	name_input = ""
	new_pilot = TournamentRun.new_pilot("", 0, 0)
	view = new_pilot
	_open_photo_select()


## NAME step (after the character): keyboard, or the holo on-screen keyboard / Android system
## keyboard where needed (HoloOsk.should_show, `--osk=on|off|auto`).
func _open_name_entry() -> void:
	dash = DASH_NEW_PLAYER
	hint = ""
	view = new_pilot
	_update_palette()
	menu = {"sheet": null, "buttons": [], "selected": 0}
	_osk_open()
	queue_redraw()


func _leave_name(step: int) -> void:
	_osk_close()
	if step == NewPilotFlow.EXIT:
		_open_main()
	elif step == NewPilotFlow.PHOTO:
		_open_photo_select()
	else:
		_open_difficulty()


func _use_hd_controls() -> bool:
	return HoloUi.hd


func _open_photo_select() -> void:
	dash = DASH_SELECT_PIC
	hint = ""
	photo_sel = 0
	var owner_n: int = PilotPortraits.player_photo_count(_use_hd_controls())
	var n: int = owner_n if owner_n > 0 else maxi(1, TournamentRun.players_pic().size())
	var set_photo: Callable = func(d: int) -> void:
		photo_sel = (photo_sel + d + n) % n
		new_pilot.photo_id = photo_sel
		var ph: Array = TournamentRun.players_pic()
		if owner_n > 0:
			new_pilot.female = PilotPortraits.PLAYER_PHOTO_FEMALE[photo_sel]
		else:
			new_pilot.female = photo_sel < ph.size() and int(ph[photo_sel].sex) != 0
		_update_palette()
		queue_redraw()
	stack.clear()
	menu = {}
	set_photo.call(0) # apply the current choice (palette/female flag) before the first draw
	var title: String = "SELECT YOUR CHARACTER" if String(new_pilot.name).is_empty() else _sprintf(OmfLanguage.get_text(224, "SELECT A PHOTO FOR %s"), [new_pilot.name])
	_set_menu(_select_menu(title, _open_name_entry, func() -> void: set_photo.call(-1), func() -> void: set_photo.call(1), _open_main))


func _open_difficulty() -> void:
	dash = DASH_DIFFICULTY
	hint = ""
	var b: Array = []
	for i: int in 4:
		var d: int = i
		b.append(_button(2, i, OmfLanguage.get_text(444 + i, ["ALUMINIUM", "IRON", "STEEL", "HEAVY METAL"][i]), func() -> void:
			new_pilot.difficulty = d
			_open_trnselect_for(new_pilot, true)))
	stack.clear()
	menu = {}
	_set_menu({"sheet": [1, 6], "buttons": b, "labels": [[Rect2(87, 155, 150, 10), "SELECT A DIFFICULTY LEVEL", TEXT_MEDIUM_GREEN]],
		"esc": func() -> void:
			if new_pilot.is_empty() or String(new_pilot.name).is_empty():
				_open_main()
			else:
				_open_name_entry()})


func _open_trnselect() -> void:
	_open_trnselect_for(TournamentRun.pilot().duplicate(true))


## `with_none`: the new-pilot step. Entry 0 is NO TOURNAMENT and is the selection when the step
## opens; nothing starts until the player confirms (NewPilotFlow TOURNAMENT step).
func _open_trnselect_for(p: Dictionary, with_none: bool = false) -> void:
	trns = TournamentRun.list_tournaments()
	if trns.is_empty() and not with_none:
		popup = "NO TOURNAMENT FILES (*.TRN) FOUND"
		return
	if with_none:
		trns.insert(0, TournamentRun.none_entry())
	trn_idx = NewPilotFlow.initial_selection() if with_none else 0
	hint = ""
	dash = DASH_TRNSELECT
	stack.clear()
	menu = {}
	var m: Dictionary = _select_menu(OmfLanguage.get_text(486, "SELECT TOURNAMENT"), func() -> void:
		if bool(trns[trn_idx].get("none", false)):
			TournamentRun.start_without_tournament(p)
		else:
			TournamentRun.start_tournament(p, trns[trn_idx])
		_open_main(), func() -> void:
			trn_idx = (trn_idx - 1 + trns.size()) % trns.size()
			tex_cache.erase("logo")
			queue_redraw(), func() -> void:
			trn_idx = (trn_idx + 1) % trns.size()
			tex_cache.erase("logo")
			queue_redraw(), _open_main)
	_set_menu(m)


# ---- helpers -----------------------------------------------------------------------

func _after_change() -> void:
	TournamentRun.save()
	view = TournamentRun.pilot()
	_update_palette()
	queue_redraw()


## score_format(): thousands separators.
static func _fmt(v: int) -> String:
	var s: String = str(absi(v))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if v < 0 else "") + s + out


static func _sprintf(fmt: String, args: Array) -> String:
	var out: String = fmt
	for a: Variant in args:
		var i: int = out.find("%s")
		if i < 0:
			break
		out = out.substr(0, i) + str(a) + out.substr(i + 2)
	return out


# ---- input -------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if HoloUi.toggle_event(event):
		_set_hd(HoloUi.hd)
		if stack.is_empty() and dash == DASH_STATS or dash == DASH_HANGAR or dash == DASH_PAINT:
			stack.clear()
			_open_main() # main menu entries differ: 2097 BUY/SELL in 2D, TUNING/HANGAR in HD
		elif menu.get("tuning", false) and not stack.is_empty():
			menu = stack.pop_back() # rebuild TUNING: PAINT JOB (HD) <-> colour wheels (2D)
			_open_customize(selling, true)
		return
	if _use_hd_controls() and popup.is_empty() and dash != DASH_NEW_PLAYER and _hd_mouse(event):
		return
	if not popup.is_empty():
		if event.is_pressed() and not event.is_echo():
			popup = ""
			queue_redraw()
		return
	if dash == DASH_NEW_PLAYER:
		_name_input(event)
		return
	if dash == DASH_TRNSELECT and event is InputEventJoypadButton and event.pressed and menu.has("lr"):
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER or event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			Sfx.play_simple(19)
			(menu.lr[0 if event.button_index == JOY_BUTTON_LEFT_SHOULDER else 1] as Callable).call()
			return
	var esc: bool = event.is_action_pressed("ui_cancel")
	var pa: Array = InputSetup.event_action(event)
	var act: int = pa[1] if not pa.is_empty() else 0
	if act == 0:
		if event.is_action_pressed("ui_left"): act = A.ACT_LEFT
		elif event.is_action_pressed("ui_right"): act = A.ACT_RIGHT
		elif event.is_action_pressed("ui_up"): act = A.ACT_UP
		elif event.is_action_pressed("ui_down"): act = A.ACT_DOWN
		elif event.is_action_pressed("ui_accept"): act = A.ACT_PUNCH
	if esc:
		Sfx.play_simple(20)
		if menu.has("esc"):
			(menu.esc as Callable).call()
		else:
			_finish_menu()
		queue_redraw()
		return
	if menu.is_empty() or menu.buttons.is_empty():
		return
	if act in [A.ACT_LEFT, A.ACT_RIGHT, A.ACT_UP, A.ACT_DOWN]:
		# lab_menu_select: focusing the arrow buttons scrolls; here left/right scroll directly
		if menu.has("lr") and (act == A.ACT_LEFT or act == A.ACT_RIGHT):
			Sfx.play_simple(19)
			(menu.lr[0 if act == A.ACT_LEFT else 1] as Callable).call()
			return
		var n: int = _find_next(act)
		if n >= 0 and n != menu.selected:
			menu.selected = n
			Sfx.play_simple(19)
			_focus()
	elif (act & (A.ACT_PUNCH | A.ACT_KICK)) != 0:
		var b: Dictionary = menu.buttons[menu.selected]
		if _enabled(b):
			Sfx.play_simple(20)
			(b.action as Callable).call()
			queue_redraw()


func _name_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		var k: InputEventKey = event
		if _osk != null and _osk.visible and k.physical_keycode != 0 and not OS.has_feature("android") and _osk_mode == HoloOsk.MODE_AUTO:
			_osk_close() # a physical keyboard is in use: the holo keyboard is not needed
		if k.keycode == KEY_ESCAPE:
			_leave_name(NewPilotFlow.back(NewPilotFlow.NAME))
		elif k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER:
			_name_key("OK")
		elif k.keycode == KEY_BACKSPACE:
			_name_key("BACK")
		elif k.unicode > 0:
			_name_key(String.chr(k.unicode))
	elif event.is_action_pressed("ui_cancel") and not (event is InputEventKey) and not (event is InputEventJoypadButton and _osk != null and _osk.visible):
		_leave_name(NewPilotFlow.back(NewPilotFlow.NAME)) # touch BACK button
	queue_redraw()


## One typed key (keyboard or OSK) through the shared name rules.
func _name_key(key: String) -> void:
	var r: Dictionary = NewPilotFlow.apply_key(name_input, key)
	name_input = r.name
	if r.confirm:
		new_pilot.name = name_input.strip_edges()
		_osk_close()
		_name_confirmed()
	queue_redraw()


func _name_confirmed() -> void:
	_open_difficulty()


# ---- on-screen keyboard (HoloOsk) -------------------------------------------------------
var _osk: HoloOsk = null
var _osk_mode: int = HoloOsk.MODE_AUTO


func _osk_open() -> void:
	var flags: Dictionary = HoloOsk.platform_flags()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--osk="):
			_osk_mode = HoloOsk.parse_mode(a.get_slice("=", 1))
	if _osk_mode < 0:
		_osk_mode = HoloOsk.MODE_AUTO
	var touch: bool = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	var native: bool = HoloOsk.use_native(flags, DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD))
	var has_kb: bool = not (touch or Input.get_connected_joypads().size() > 0) # desktop: assume one until it is seen missing
	if native and _osk_mode != HoloOsk.MODE_ON:
		DisplayServer.virtual_keyboard_show(name_input, Rect2(0, size.y * 0.1, size.x, size.y * 0.1),
			DisplayServer.KEYBOARD_TYPE_DEFAULT, NewPilotFlow.MAX_NAME, name_input.length(), name_input.length())
		return
	if not HoloOsk.should_show(_osk_mode, flags, touch, has_kb, Input.get_connected_joypads().size() > 0):
		return
	if _osk == null:
		_osk = HoloOsk.new()
		add_child(_osk)
		_osk.key_pressed.connect(_name_key)
	_osk.open()
	var to: Node = get_node_or_null("/root/TouchOverlay")
	if to != null:
		to.set_suppressed(true)


func _osk_close() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()
	if _osk != null and _osk.visible:
		_osk.close()
		var to: Node = get_node_or_null("/root/TouchOverlay")
		if to != null:
			to.set_suppressed(false)


func _process(delta: float) -> void:
	if _sim_slide != 0.0:
		_sim_slide = move_toward(_sim_slide, 0.0, delta * 5.0)
		queue_redraw()
	_acc += delta * 1000.0
	var changed: bool = false
	while _acc >= TICK_MS:
		_acc -= TICK_MS
		_ticks += 1
		if _ticks % 5 == 0:
			mech_frame += 1
			changed = true
	if changed or HoloUi.hd:
		queue_redraw()


# ---- drawing -----------------------------------------------------------------------

func _tex(key: String, s: AfFile.AfSprite, p: PackedColorArray, dim: bool = false) -> Texture2D:
	if not tex_cache.has(key):
		var use: PackedColorArray = p
		if dim:
			# video_draw_offset(img, x, y, 5, 0x5F): disabled buttons are drawn with shifted colours
			use = p.duplicate()
			for i: int in 0x60:
				use[i] = p[mini(i + 5, 255)]
		tex_cache[key] = PalTex.make(s.pixels, s.w, s.h, use, 0)
	return tex_cache[key]


func _draw_sprite(anim: int, idx: int, offset: Vector2 = Vector2.ZERO, dim: bool = false) -> void:
	var s: AfFile.AfSprite = _sprite(anim, idx)
	if s == null:
		return
	var t: Texture2D = _tex("%d/%d/%s" % [anim, idx, dim], s, pal, dim)
	if t != null:
		draw_texture(t, Vector2(s.x, s.y) + offset)


func _c(i: int) -> Color:
	return pal[i] if i < pal.size() else Color.WHITE


func _draw() -> void:
	if HoloUi.hd:
		_draw_hd()
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	var sc: float = minf(size.x / BASE.x, size.y / BASE.y)
	draw_set_transform((size - BASE * sc) * 0.5, 0.0, Vector2(sc, sc))
	if bk == null:
		UiKit.text_line(self, font, Vector2(60, 90), "MECHLAB.BK MISSING (ORIGINAL DATA NEEDED)", Color.WHITE)
		UiKit.text_line(self, font, Vector2(60, 100), "ESC: BACK", Color.WHITE)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if not tex_cache.has("bg"):
		tex_cache["bg"] = bk.background_texture(pal)
	draw_texture(tex_cache["bg"], Vector2.ZERO)
	for i: int in 3:
		if (dash == DASH_TRNSELECT or dash == DASH_SIM) and i > 0:
			continue
		_draw_sprite(14, i)
	# menu sheet + buttons
	if not menu.is_empty():
		if menu.get("sheet") != null:
			_draw_sprite(menu.sheet[0], menu.sheet[1])
		for i: int in menu.buttons.size():
			_draw_button(menu.buttons[i], i == menu.selected)
		if menu.get("har_picture", false):
			_draw_sprite(5, int(TournamentRun.pilot().har_id))
		for l: Array in menu.get("labels", []):
			var txt: String = header_text if l[1] == "h" else (details_text if l[1] == "d" else String(l[1]))
			PalTex.draw_text(self, font, l[0], txt, _c(l[2]), Color(0, 0, 0, 0), Vector2(1, 1), 0 if l[1] in ["h", "d"] else 1, 0)
	# HAR turntable (anim 15 + har)
	if not view.is_empty() and not (dash in [DASH_NEW_PLAYER, DASH_TRNSELECT, DASH_SIM]):
		var m: AfFile.AfMove = bk.anims.get(15 + int(view.har_id))
		if m != null and not m.sprites.is_empty():
			var fi: int = mech_frame % m.sprites.size()
			_draw_sprite(15 + int(view.har_id), fi)
	match dash:
		DASH_STATS, DASH_LOAD, DASH_DELETE, DASH_SELECT_PIC, DASH_DIFFICULTY:
			if not view.is_empty():
				_draw_dashboard(view)
		DASH_NEW_PLAYER:
			_draw_sprite(1, 5)
			PalTex.draw_text(self, font, Rect2(110, 43, 100, 50), OmfLanguage.get_text(192, "ENTER YOUR NAME"), _c(TEXT_MEDIUM_GREEN), Color(0, 0, 0, 0), Vector2(1, 1), 1, 0)
			var cursor: String = "_" if (_ticks / 30) % 2 == 0 else ""
			UiKit.text_line(self, font, Vector2(114, 62), name_input + cursor, _c(MECHLAB_BRIGHT_GREEN), false)
		DASH_TRNSELECT:
			_draw_trnselect()
		DASH_SIM:
			_draw_sim()
	if not hint.is_empty() and dash != DASH_NEW_PLAYER:
		PalTex.draw_text(self, font, Rect2(32, 131, 248, 13), hint, _c(MECHLAB_YELLOW))
	if not popup.is_empty():
		UiKit.draw_box(self, Rect2(40, 70 - 24, 240, 48), 0.85)
		PalTex.draw_text(self, big_font, Rect2(60, 70 - 24, 200, 48), popup, _c(TEXT_MEDIUM_GREEN))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_button(b: Dictionary, selected: bool) -> void:
	var en: bool = _enabled(b)
	var r: Rect2 = b.rect
	var off: Vector2 = r.position - Vector2(_sprite(b.anim, b.idx).x, _sprite(b.anim, b.idx).y) if _sprite(b.anim, b.idx) != null else Vector2.ZERO
	if not en:
		_draw_sprite(b.anim, b.idx, off, true)
	elif selected or b.always:
		_draw_sprite(b.anim, b.idx, off)
	var label: String = b.label
	if label.is_empty():
		return
	var col: Color = _c(TEXT_TRN_BLUE)
	var mg: Array = b.get("margin", [0, 0, 0, 0])
	r = Rect2(r.position.x + mg[0], r.position.y + mg[2], r.size.x - mg[0] - mg[1], r.size.y - mg[2] - mg[3])
	if b.vertical:
		var y: float = r.position.y + floorf((r.size.y - label.length() * 7) / 2.0)
		for ch: String in label:
			UiKit.text_line(self, font, Vector2(r.position.x + floorf((r.size.x - 6) / 2.0) + 1, y), ch, col, false)
			y += 7
	else:
		PalTex.draw_text(self, font, r, label, col, Color(0, 0, 0, 0), Vector2(1, 1), 1, 0 if b.get("top", false) else 1)


## lab_dash_main: photo, name/rank/wins/losses/money/tournament, HAR name + moves, gauges.
func _draw_dashboard(p: Dictionary) -> void:
	var np: Texture2D = PilotPortraits.for_tournament(p, not p.has("trn_index"))
	var ph: Dictionary = TournamentRun.photo_for(p, true) if not p.has("trn_index") else {}
	if np != null:
		PilotPortraits.draw_fill(self, np, Rect2(12, 1, 64, 56))
	elif not ph.is_empty() and not (ph.sprite.pixels as PackedByteArray).is_empty():
		var key: String = "photo/%d" % int(p.photo_id)
		if not tex_cache.has(key):
			tex_cache[key] = PalTex.make(ph.sprite.pixels, ph.sprite.w, ph.sprite.h, pal, 0)
		if tex_cache[key] != null:
			draw_texture(tex_cache[key], Vector2(12, 1))
	var dg: Color = _c(MECHLAB_DARK_GREEN)
	var bg: Color = _c(MECHLAB_BRIGHT_GREEN)
	UiKit.text_line(self, font, Vector2(12, 58), String(p.name), bg, false)
	UiKit.text_line(self, font, Vector2(18, 64), "RANK: NO RANK" if int(p.rank) == 0 else "RANK: %d" % int(p.rank), dg, false)
	UiKit.text_line(self, font, Vector2(18, 70), "WINS: %d" % int(p.wins), dg, false)
	UiKit.text_line(self, font, Vector2(12, 76), "LOSES: %d" % int(p.losses), dg, false)
	UiKit.text_line(self, font, Vector2(12, 82), "MONEY: $ %sK" % _fmt(int(p.money)), dg, false)
	UiKit.text_line(self, font, Vector2(12, 88), String(p.get("trn_desc", "")) if not String(p.get("trn_desc", "")).is_empty() or p.has("trn_index") else "NO ACTIVE TOURNAMENT", bg, false)
	var hn: String = OmfLanguage.get_text(31 + int(p.har_id), MatchSetup.HAR_NAMES[int(p.har_id)]).strip_edges()
	UiKit.text_center(self, font, 2, 220, 100, hn, bg)
	PalTex.draw_text(self, font, Rect2(220, 19, 100, 70), OmfLanguage.get_text(492 + int(p.har_id)), bg, Color(0, 0, 0, 0), Vector2(1, 1), 1, 0)
	_draw_gauges(p)


func _draw_gauges(p: Dictionary) -> void:
	var dg: Color = _c(MECHLAB_DARK_GREEN)
	var h: int = int(p.har_id)
	var small: Array = [["POWER", "power", 95], ["AGILITY", "agility", 106], ["ENDURANCE", "endurance_level", 117]]
	for g: Array in small:
		UiKit.text_line(self, font, Vector2(12, g[2]), g[0], dg, false)
		_gauge(Vector2(12, g[2] + 7), 25, int(p[g[1]]) + 1, false)
	var big: Array = [["ARM POWER", "arm_power", HarEconomy.MAX_ARM_POWER, 125, 95], ["LEG POWER", "leg_power", HarEconomy.MAX_LEG_POWER, 125, 106],
		["ARMOR", "armor", HarEconomy.MAX_ARMOR, 125, 117], ["ARM SPEED", "arm_speed", HarEconomy.MAX_ARM_SPEED, 228, 95],
		["LEG SPEED", "leg_speed", HarEconomy.MAX_LEG_SPEED, 228, 106], ["STUN RES", "stun_resistance", HarEconomy.MAX_STUN_RES, 228, 117]]
	for g: Array in big:
		UiKit.text_line(self, font, Vector2(g[3], g[4]), g[0], dg, false)
		_gauge(Vector2(g[3], g[4] + 7), int((g[2] as Array)[h]) + 1, int(p[g[1]]) + 1, true)


## gauge.c: small 3x3 / big 8x3 blocks in palette 0xA0..0xA7, lit then unlit.
func _gauge(at: Vector2, count: int, lit: int, big: bool) -> void:
	var w: int = 8 if big else 3
	for i: int in count:
		var on: bool = i < lit
		var rows: Array = [0xA7, 0xA5, 0xA3] if on else [0xA3, 0xA2, 0xA1]
		for y: int in 3:
			draw_rect(Rect2(at.x + i * w, at.y + y, w - (0 if big else 0), 1), _c(rows[y]))
		draw_rect(Rect2(at.x + i * w + w - 1, at.y, 1, 3), _c(0xA1 if on else 0xA0))


## OMF:2100 logo rect: the banner scaled to fit the original TRN logo box (above the
## description), centred, aspect kept.
## OMF:2100 owner banners: one uniform layout for every circuit tournament (logo box with a
## margin inside the panel, description below it), so wide banners never overflow.
const BANNER_BOX: Rect2 = Rect2(70, 7, 180, 54)
const BANNER_DESC: Rect2 = Rect2(22, 64, 276, 62)

static func _logo_fit(t: Dictionary) -> Rect2:
	var box: Rect2 = BANNER_BOX # same box with margin for every owner banner (never past the panel)
	var ts: Vector2 = (t.logo_tex as Texture2D).get_size()
	var k: float = minf(box.size.x / ts.x, box.size.y / ts.y)
	var sz: Vector2 = ts * k
	return Rect2(box.get_center() - sz * 0.5, sz)


## trnselect.c: tournament logo (palette 128..167 from the TRN) and stripped description.
func _draw_trnselect() -> void:
	var t: Dictionary = trns[trn_idx]
	var tp: PackedColorArray = pal.duplicate()
	for i: int in 40:
		tp[128 + i] = t.pal[i]
	var lg: Dictionary = t.logo
	if not tex_cache.has("logo") and not (lg.pixels as PackedByteArray).is_empty():
		tex_cache["logo"] = PalTex.make(lg.pixels, lg.w, lg.h, tp, 0)
	if t.get("logo_tex") != null:
		draw_texture_rect(t.logo_tex, _logo_fit(t), false)
	elif tex_cache.get("logo") != null:
		draw_texture(tex_cache["logo"], Vector2(lg.x, lg.y))
	var m: Dictionary = t.desc_meta
	var w: int = int(m.width)
	var x: int = 0
	if int(m.center) != 0:
		x = int(m.center) - w / 2
	elif w != 320:
		x = (320 - w) / 2
	var col: Color = tp[int(m.color)] if int(m.color) >= 0 else _c(0xA5)
	PalTex.draw_text(self, font, Rect2(x, int(m.vmove), w, 130 - int(m.vmove)), String(t.description), col)
	PalTex.draw_text(self, font, INFO_RECT, String(t.get("info", "")), _c(MECHLAB_YELLOW))


## lab_dash_sim: the selected rank's pilot.
func _draw_sim() -> void:
	var idx: int = _enemy_at_rank(sim_rank)
	if idx < 0:
		return
	var e: Dictionary = TournamentRun.enemies()[idx]
	var ph: Dictionary = TournamentRun.photo_for(e, false)
	var np: Texture2D = PilotPortraits.for_tournament(e, false)
	if np != null:
		PilotPortraits.draw_fill(self, np, Rect2(126, 0, 64, 56))
	elif not ph.is_empty() and not (ph.sprite.pixels as PackedByteArray).is_empty():
		var ppal: PackedColorArray = pal.duplicate()
		for i: int in 48:
			ppal[i] = ph.pal[i]
		var key: String = "sim/%d" % idx
		if not tex_cache.has(key):
			tex_cache[key] = PalTex.make(ph.sprite.pixels, ph.sprite.w, ph.sprite.h, ppal, 0)
		if tex_cache[key] != null:
			draw_texture(tex_cache[key], Vector2(126, 0))
	var dg: Color = _c(TEXT_MEDIUM_GREEN)
	UiKit.text_center(self, font, 58, 126, 50, "Rank %d" % sim_rank, dg)
	UiKit.text_line(self, font, Vector2(18, 70), "NAME: %s" % String(e.name), dg, false)
	UiKit.text_line(self, font, Vector2(12, 76), "MODEL: %s" % OmfLanguage.get_text(31 + int(e.har_id)).strip_edges(), dg, false)
	UiKit.text_line(self, font, Vector2(168, 70), "WINS: %d" % int(e.wins), dg, false)
	UiKit.text_line(self, font, Vector2(162, 76), "LOSES: %d" % int(e.losses), dg, false)
	_draw_gauges(e)


# ---- HD green holo layout (HoloLayout; F4 / --menu-2d = original MECHLAB.BK screen) -------
# Same layout as the original: every sheet/button/text/gauge keeps its MECHLAB.BK / upstream
# logical rect, redrawn as green holo vector elements; the focused button glows (no pointer),
# arrows/gamepad move spatially like find_next_button, hover/touch focus, click activates.
# The 3D turntable HAR sits where anim 15 + har_id rotates, painted with the mechlab palette.

var _stage: HarStage3D
var _rows: Array = [] # [screen Rect2, button index]
var _sim_rows: Array = [] # [screen Rect2, rank] of the HD standings list
var _sim_slots: Array = [] # [screen Rect2, step] of the carousel side portraits / arrows
var _sim_slide: float = 0.0 # carousel animation offset in slots, decays to 0
var _sim_scroll: int = -1 # first standings row shown (-1 = follow the selection)
var _swipe_from: Vector2 = Vector2.INF


func _set_hd(on: bool) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if on else CanvasItem.TEXTURE_FILTER_NEAREST
	if on and _stage == null:
		_stage = HarStage3D.new()
		_stage.spin = true
		add_child(_stage)
	elif not on and _stage != null:
		_stage.queue_free()
		_stage = null
	queue_redraw()


## SIM carousel: swipe/drag left-right, click side portraits/arrows, wheel scrolls standings.
func _sim_pointer(event: InputEvent) -> bool:
	var pressed: bool = false
	var released: bool = false
	var pos: Vector2
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		pos = mb.position
		if mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and mb.pressed:
			var n: int = TournamentRun.standings().size()
			var first: int = _sim_scroll if _sim_scroll >= 0 else _sim_first_row()
			_sim_scroll = clampi(first + (-1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1), 0, maxi(0, n - STAND_ROWS))
			queue_redraw()
			return true
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return false
		pressed = mb.pressed
		released = not mb.pressed
	elif event is InputEventScreenTouch:
		pos = (event as InputEventScreenTouch).position
		pressed = (event as InputEventScreenTouch).pressed
		released = not pressed
	else:
		return false
	if pressed:
		_swipe_from = pos
		for sl: Array in _sim_slots:
			if (sl[0] as Rect2).has_point(pos):
				return false # resolved on release
		return false
	if released and _swipe_from != Vector2.INF:
		var dx: float = pos.x - _swipe_from.x
		var from: Vector2 = _swipe_from
		_swipe_from = Vector2.INF
		if absf(dx) > size.x * 0.04:
			Sfx.play_simple(19)
			_sim_move(-1 if dx > 0 else 1)
			return true
		for sl: Array in _sim_slots:
			if (sl[0] as Rect2).has_point(from) and (sl[0] as Rect2).has_point(pos):
				Sfx.play_simple(19)
				_sim_move(int(sl[1]))
				return true
	return false


func _hd_mouse(event: InputEvent) -> bool:
	var pos: Vector2
	var click: bool = false
	if dash == DASH_SIM and _sim_pointer(event):
		return true
	if event is InputEventMouseMotion:
		pos = (event as InputEventMouseMotion).position
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pos = (event as InputEventMouseButton).position
		click = true
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		pos = (event as InputEventScreenTouch).position
		click = true
	else:
		return false
	if dash == DASH_SIM:
		for r: Array in _sim_rows:
			if (r[0] as Rect2).has_point(pos):
				if click and int(r[1]) != int(TournamentRun.pilot().rank) and int(r[1]) != sim_rank:
					sim_rank = int(r[1])
					Sfx.play_simple(19)
					queue_redraw()
				return true
	if dash == DASH_TRNSELECT and HoloUi.hd:
		for k: int in _trn_tabs.size():
			if _trn_tabs[k].has_point(pos):
				if click and k != trn_idx:
					trn_idx = k
					tex_cache.erase("logo")
					Sfx.play_simple(19)
					queue_redraw()
				return true
		if _trn_btn.has_point(pos):
			if click and not menu.is_empty():
				Sfx.play_simple(20)
				(menu.buttons[0].action as Callable).call()
				queue_redraw()
			return true
	for r: Array in _rows:
		if (r[0] as Rect2).has_point(pos):
			var i: int = r[1]
			var b: Dictionary = menu.buttons[i]
			if not _selectable(b):
				return true
			if i != menu.selected:
				menu.selected = i
				Sfx.play_simple(19)
				_focus()
			if click and _enabled(b):
				Sfx.play_simple(20)
				(b.action as Callable).call()
				queue_redraw()
			return true
	return false


func _sprite_tex(anim: int, idx: int) -> Texture2D:
	var s: AfFile.AfSprite = _sprite(anim, idx)
	if s == null:
		return null
	return _tex("%d/%d/false" % [anim, idx], s, pal)


func _sprite_rect(anim: int, idx: int, offset: Vector2 = Vector2.ZERO) -> Rect2:
	var s: AfFile.AfSprite = _sprite(anim, idx)
	return Rect2(Vector2(s.x, s.y) + offset, Vector2(s.w, s.h)) if s != null else Rect2()


## Hologram mask of a button's artwork: the dark ink (figures, arrows, icons) becomes opaque
## white, the grey bevel/face transparent, so it can be tinted green or dark on the highlight.
func _holo_icon(anim: int, idx: int) -> Texture2D:
	var key: String = "holo/%d/%d" % [anim, idx]
	if tex_cache.has(key):
		return tex_cache[key]
	var t: Texture2D = _sprite_tex(anim, idx)
	var out: ImageTexture = null
	if t != null:
		var img: Image = t.get_image()
		img.convert(Image.FORMAT_RGBA8)
		for y: int in img.get_height():
			for x: int in img.get_width():
				var c: Color = img.get_pixel(x, y)
				var a: float = clampf((0.55 - c.get_luminance()) * 2.2, 0.0, 1.0) * c.a
				img.set_pixel(x, y, Color(1, 1, 1, a))
		out = ImageTexture.create_from_image(img)
	tex_cache[key] = out
	return out


## Union of the turntable frames (anim 15 + har): where the original robot rotates.
func _turntable_rect(har: int) -> Rect2:
	var m: AfFile.AfMove = bk.anims.get(15 + har) if bk != null else null
	var u: Rect2 = Rect2(110, 2, 100, 125)
	if m == null:
		return u
	var first: bool = true
	for s: AfFile.AfSprite in m.sprites:
		if s.w > 320 or s.h > 200:
			continue
		var r: Rect2 = Rect2(s.x, s.y, s.w, s.h)
		u = r if first else u.merge(r)
		first = false
	return u


func _draw_hd() -> void:
	var L: HoloLayout = HoloLayout.new(self, size, font, 160.0, 128.0)
	_rows.clear()
	_sim_rows.clear()
	_sim_slots.clear()
	var room: Array = []
	if bk != null:
		if not tex_cache.has("bg"):
			tex_cache["bg"] = bk.background_texture(pal)
		room.append([tex_cache["bg"], Rect2(0, 0, 320, 200)])
		for i: int in [1, 2]:
			if not ((dash == DASH_TRNSELECT or dash == DASH_SIM) and i > 0):
				room.append([_sprite_tex(14, i), _sprite_rect(14, i)])
	L.backdrop(size, room)
	if bk == null:
		L.text_line(Vector2(60, 90), "MECHLAB.BK MISSING (ORIGINAL DATA NEEDED)", HoloUi.GREEN)
		L.text_line(Vector2(60, 100), "ESC: BACK", HoloUi.GREEN)
		return
	# console (anim 14#0): bezel frame, hint strip, inner screen
	L.panel(Rect2(1, 129, 318, 70), HoloUi.GREEN, Color(0.0, 0.05, 0.04, 0.82), 6.0)
	L.panel(Rect2(13, 147, 294, 51), HoloUi.GREEN_DIM, Color(0.0, 0.03, 0.03, 0.5), 3.0, false)
	L.panel(Rect2(33, 131, 248, 14), HoloUi.GREEN, Color(0.0, 0.12, 0.08, 0.7), 3.0)
	# 3D turntable HAR
	var show_har: bool = not view.is_empty() and not (dash in [DASH_NEW_PLAYER, DASH_TRNSELECT, DASH_SIM])
	if _stage != null:
		_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS if show_har else SubViewport.UPDATE_DISABLED
		if show_har:
			_stage.set_har(int(view.har_id), _view_colors(view), false, pal.slice(0, 48))
	if show_har:
		var tr: Rect2 = L.r(_turntable_rect(int(view.har_id)))
		if _stage != null:
			# T-pose HAR at the original turntable sprite size (model height = anim 15+har box)
			var tdr: Rect2 = _stage.turntable_draw_rect(_turntable_rect(int(view.har_id)))
			if dash == DASH_PAINT or dash == DASH_HANGAR: # side panels: fit between them
				tdr = _stage.turntable_fit_rect(PAINT_GAP) # auto-fit: whole spin (arms/spikes/wings) inside the gap
			draw_texture_rect(_stage.get_texture(), L.rk(tdr), false)
	if dash == DASH_HANGAR:
		_hd_hangar(L)
	if dash == DASH_PAINT:
		_hd_paint(L) # panels under the hangar row buttons
	# menu sheet + buttons
	if not menu.is_empty():
		if menu.get("sheet") != null:
			var sr: Rect2 = _sprite_rect(menu.sheet[0], menu.sheet[1])
			if sr.size != Vector2.ZERO:
				(_console_layout(L) if sr.position.y >= 146.0 else L).panel(sr.grow(1), HoloUi.GREEN_DIM, Color(0.0, 0.08, 0.06, 0.55), 3.0, false)
		# console rows move as one centred block: wide screens never stretch a button across split_x
		var K: HoloLayout = _console_layout(L)
		for i: int in menu.buttons.size():
			var bl: HoloLayout = K if (menu.buttons[i].rect as Rect2).position.y >= 147.0 else L
			_hd_button(bl, menu.buttons[i], i == menu.selected)
			_rows.append([bl.r(menu.buttons[i].rect), i])
		if menu.get("har_picture", false):
			var hid: int = int(_lab_pilot().har_id)
			draw_texture_rect(_sprite_tex(5, hid), K.rk(_sprite_rect(5, hid)), false, Color(0.35, 1.0, 0.6, 0.9))
		for l: Array in menu.get("labels", []):
			var txt: String = header_text if l[1] == "h" else (details_text if l[1] == "d" else String(l[1]))
			((K if (l[0] as Rect2).position.y >= 147.0 else L) as HoloLayout).text_box(l[0], txt, HoloUi.GREEN, 0 if l[1] in ["h", "d"] else 1, 0)
	match dash:
		DASH_STATS, DASH_LOAD, DASH_DELETE, DASH_SELECT_PIC, DASH_DIFFICULTY:
			if not view.is_empty():
				_hd_dashboard(L, view)
		DASH_NEW_PLAYER:
			L.panel(_sprite_rect(1, 5), HoloUi.GREEN, Color(0.0, 0.08, 0.06, 0.85), 4.0)
			L.text_box(Rect2(110, 43, 100, 50), OmfLanguage.get_text(192, "ENTER YOUR NAME"), HoloUi.GREEN, 1, 0)
			L.panel(Rect2(111, 60, 99, 9), HoloUi.GREEN, Color(0.0, 0.02, 0.02, 0.9), 2.0, false)
			var cursor: String = "_" if (_ticks / 30) % 2 == 0 else ""
			L.text_line(Vector2(114, 61), name_input + cursor, HoloUi.GREEN)
		DASH_TRNSELECT:
			_hd_trnselect(L)
		DASH_SIM:
			_hd_sim(L)
	if not hint.is_empty() and dash != DASH_NEW_PLAYER:
		L.text_box(Rect2(32, 131, 248, 13), hint, HoloUi.AMBER, 1, 1, -1, true, HoloLayout.TEXT_PAD)
	if not popup.is_empty():
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))
		L.panel(Rect2(40, 46, 240, 48), HoloUi.AMBER, Color(0.02, 0.05, 0.03, 0.95), 5.0)
		L.text_box(Rect2(60, 46, 200, 48), popup, HoloUi.GREEN)


func _hd_button(L: HoloLayout, b: Dictionary, selected: bool) -> void:
	if b.has("draw"):
		(b.draw as Callable).call(L, selected)
		return
	var en: bool = _enabled(b)
	var r: Rect2 = b.rect
	var label: String = String(b.label)
	var icon: Texture2D = null
	var ir: Rect2 = r
	var true_col: bool = false
	# icon-only / picture buttons keep their original artwork as a hologram (colour wheel in true colours)
	if b.get("text_only", false) or int(b.anim) < 0:
		pass
	elif label.is_empty() or int(b.anim) in [2, 9] or (int(b.anim) == 8 and int(b.idx) in [0, 1, 2, 3, 7]):
		true_col = (int(b.anim) == 3 and int(b.idx) < 3) or int(b.anim) == 13
		icon = _sprite_tex(b.anim, b.idx) if true_col else _holo_icon(b.anim, b.idx)
	L.tint = HoloLayout.ORANGE if selling and b.get("sell_tint", false) else HoloUi.GREEN
	L.button(r, label, selected, en, b.get("margin", [0, 0, 0, 0]), b.get("top", false), b.vertical, icon, ir, true_col)
	L.tint = HoloUi.GREEN


## lab_dash_main at the original coordinates.
func _hd_dashboard(L: HoloLayout, p: Dictionary) -> void:
	var is_player: bool = not p.has("trn_index")
	var tex: Texture2D = PilotPortraits.for_tournament(p, is_player)
	if tex == null:
		var ph: Dictionary = TournamentRun.photo_for(p, true) if is_player else {}
		if not ph.is_empty() and not (ph.sprite.pixels as PackedByteArray).is_empty():
			var key: String = "photo/%d" % int(p.photo_id)
			if not tex_cache.has(key):
				tex_cache[key] = PalTex.make(ph.sprite.pixels, ph.sprite.w, ph.sprite.h, pal, 0)
			tex = tex_cache[key]
	L.portrait(tex, Rect2(12, 1, 64, 56))
	var dg: Color = HoloUi.GREEN_DIM
	var bg: Color = HoloUi.GREEN
	L.text_line(Vector2(12, 58), String(p.name), bg)
	L.text_line(Vector2(18, 64), "RANK: NO RANK" if int(p.rank) == 0 else "RANK: %d" % int(p.rank), dg)
	L.text_line(Vector2(18, 70), "WINS: %d" % int(p.wins), dg)
	L.text_line(Vector2(12, 76), "LOSES: %d" % int(p.losses), dg)
	L.text_line(Vector2(12, 82), "MONEY: $ %sK" % _fmt(int(p.money)), HoloUi.AMBER)
	L.text_line(Vector2(12, 88), String(p.get("trn_desc", "")) if not String(p.get("trn_desc", "")).is_empty() or p.has("trn_index") else "NO ACTIVE TOURNAMENT", bg)
	var hn: String = OmfLanguage.get_text(31 + int(p.har_id), MatchSetup.HAR_NAMES[int(p.har_id)]).strip_edges()
	L.text_center(2, 220, 100, hn, bg)
	L.text_box(Rect2(220, 19, 100, 70), OmfLanguage.get_text(492 + int(p.har_id)), bg, 1, 0)
	_hd_gauges(L, p)


func _hd_gauges(L: HoloLayout, p: Dictionary, col: Color = HoloUi.GREEN) -> void:
	var dg: Color = HoloUi.GREEN_DIM
	var h: int = int(p.har_id)
	for g: Array in [["POWER", "power", 95], ["AGILITY", "agility", 106], ["ENDURANCE", "endurance_level", 117]]:
		L.text_line(Vector2(12, g[2]), g[0], dg)
		L.gauge(Vector2(12, g[2] + 7), 25, int(p[g[1]]) + 1, false, col)
	var big: Array = [["ARM POWER", "arm_power", HarEconomy.MAX_ARM_POWER, 125, 95], ["LEG POWER", "leg_power", HarEconomy.MAX_LEG_POWER, 125, 106],
		["ARMOR", "armor", HarEconomy.MAX_ARMOR, 125, 117], ["ARM SPEED", "arm_speed", HarEconomy.MAX_ARM_SPEED, 228, 95],
		["LEG SPEED", "leg_speed", HarEconomy.MAX_LEG_SPEED, 228, 106], ["STUN RES", "stun_resistance", HarEconomy.MAX_STUN_RES, 228, 117]]
	for g: Array in big:
		L.text_line(Vector2(g[3], g[4]), g[0], dg)
		L.gauge(Vector2(g[3], g[4] + 7), int((g[2] as Array)[h]) + 1, int(p[g[1]]) + 1, true, col)


func _view_colors(p: Dictionary) -> Array:
	return [int(p.get("color_1", 0)), int(p.get("color_2", 0)), int(p.get("color_3", 0))]


## OMF:2100 tournament selection: one tab per tournament over one content panel (TrnTabs).
## The TRN logo palette (128..167) is still applied to the original-art fallback.
var _trn_tabs: Array[Rect2] = []
var _trn_btn: Rect2 = Rect2()


func _hd_trnselect(L: HoloLayout) -> void:
	var t: Dictionary = trns[trn_idx]
	var f: Font = HoloUi.font()
	var u: float = L.sc
	var lay: Dictionary = TrnTabs.layout(L.r(Rect2(0, 0, 320, 129)), trns.size(), u)
	var G: Color = HoloUi.GREEN
	var body: Color = Color(0.62, 1.0, 0.78)
	var lw: float = maxf(1.0, 0.35 * u)
	var panel: Rect2 = lay.panel
	# content panel first, tabs on top so the active tab opens into it
	var pp: PackedVector2Array = MenuHud.cut_rect(panel, 3.0 * u)
	draw_colored_polygon(pp, Color(0.0, 0.05, 0.04, 0.86))
	MenuHud.glow_line(self, pp, HoloUi.dim(G, 0.8), lw)
	_trn_tabs.clear()
	var n: int = trns.size()
	for i: int in n:
		var r: Rect2 = lay.tabs[i]
		_trn_tabs.append(r)
		var on: bool = i == trn_idx
		var cp: PackedVector2Array = MenuHud.cut_rect(r, 2.5 * u)
		draw_colored_polygon(cp, Color(G.r, G.g, G.b, 0.9) if on else Color(0.0, 0.10, 0.06, 0.85))
		var cx: float = r.position.x + r.size.x * 0.5
		if on:
			MenuHud.glow_line(self, cp, G, lw * 1.4)
			# notch: the tab body continues over the panel border so it reads as one piece
			draw_rect(Rect2(r.position.x + lw, panel.position.y - lw, r.size.x - 2.0 * lw, 2.0 * lw + 1.0), Color(G.r, G.g, G.b, 0.9))
		else:
			draw_polyline(cp, HoloUi.dim(G, 0.6), lw, true)
		var label: String = TrnTabs.short_name(String(trns[i].get("title", "")))
		var tc: Color = MenuHud.TEXT_DARK if on else Color(0.45, 0.85, 0.62)
		TextFit.draw(self, f, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 0.36 * 5.4 * u), label, int(5.4 * u), tc, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 0.8 * u * 2.0)
	# art frame (left): banner fitted with its aspect, never touching the tab bar
	var art: Rect2 = lay.art
	var ap: PackedVector2Array = MenuHud.cut_rect(art, 3.0 * u)
	draw_colored_polygon(ap, Color(0.0, 0.02, 0.02, 0.7))
	draw_polyline(ap, HoloUi.dim(G, 0.55), lw, true)
	var tex: Texture2D = t.get("logo_tex")
	if tex == null:
		var lg: Dictionary = t.logo
		if not tex_cache.has("logo") and not (lg.pixels as PackedByteArray).is_empty():
			var tp: PackedColorArray = pal.duplicate()
			for i: int in 40:
				tp[128 + i] = t.pal[i]
			tex_cache["logo"] = PalTex.make(lg.pixels, lg.w, lg.h, tp, 0)
		tex = tex_cache.get("logo")
	if tex != null:
		var box: Rect2 = art.grow(-1.5 * u)
		var k: float = minf(box.size.x / tex.get_width(), box.size.y / tex.get_height())
		var sz: Vector2 = tex.get_size() * k
		draw_texture_rect(tex, Rect2(box.get_center() - sz * 0.5, sz), false, Color(1, 1, 1, 1) if t.get("logo_tex") != null else Color(0.75, 1.0, 0.85, 0.92))
	else:
		TextFit.draw(self, f, Vector2(art.position.x, art.get_center().y + 2.0 * u), "FREE PLAY", int(9.0 * u), HoloUi.dim(G, 0.8), HORIZONTAL_ALIGNMENT_CENTER, art.size.x - 4.0 * u)
	# details (right): title, description, aligned info rows, enter button
	var tr: Rect2 = lay.title
	TextFit.draw(self, f, Vector2(tr.position.x, tr.position.y + tr.size.y * 0.5 + 0.36 * 7.4 * u), String(t.get("title", "")).to_upper(), int(7.4 * u), HoloUi.AMBER, HORIZONTAL_ALIGNMENT_LEFT, tr.size.x)
	draw_line(Vector2(tr.position.x, tr.end.y), Vector2(tr.end.x, tr.end.y), HoloUi.dim(G, 0.5), lw)
	var dr: Rect2 = lay.desc
	if dr.size.y > 8.0:
		var fb: Dictionary = TextFit.fit_block(f, String(t.get("description", "")).replace("\r", "").to_upper(), int(5.6 * u), dr.size.x, dr.size.y, TextFit.MIN_PX, 1.3)
		var y: float = dr.position.y
		for line: String in fb.lines:
			draw_string(f, Vector2(dr.position.x, y + fb.px), line, HORIZONTAL_ALIGNMENT_LEFT, dr.size.x, fb.px, body)
			y += fb.line_h
	var rows: Array = TrnTabs.info_rows(t)
	var rr: Rect2 = lay.rows
	var rh: float = lay.row_h
	var lab_w: float = minf(rr.size.x * 0.48, 38.0 * u)
	for i: int in rows.size():
		var ry: float = rr.position.y + i * rh
		draw_line(Vector2(rr.position.x, ry + rh), Vector2(rr.end.x, ry + rh), HoloUi.dim(G, 0.18), 1.0)
		var by: float = ry + rh * 0.5 + 0.36 * 5.0 * u
		TextFit.draw(self, f, Vector2(rr.position.x, by), String(rows[i][0]), int(5.0 * u), Color(0.45, 0.85, 0.62), HORIZONTAL_ALIGNMENT_LEFT, lab_w)
		TextFit.draw(self, f, Vector2(rr.position.x + lab_w, by), String(rows[i][1]), int(5.4 * u), HoloUi.AMBER, HORIZONTAL_ALIGNMENT_LEFT, rr.size.x - lab_w)
	_trn_btn = lay.btn
	var bp: PackedVector2Array = MenuHud.cut_rect(_trn_btn, 3.0 * u)
	draw_colored_polygon(bp, Color(G.r, G.g, G.b, 0.85))
	MenuHud.glow_line(self, bp, G, lw)
	TextFit.draw(self, f, Vector2(_trn_btn.position.x, _trn_btn.position.y + _trn_btn.size.y * 0.5 + 0.36 * 6.0 * u), OmfLanguage.get_text(223, "SELECT").to_upper(), int(6.0 * u), MenuHud.TEXT_DARK, HORIZONTAL_ALIGNMENT_CENTER, _trn_btn.size.x)
	L.text_box(INFO_RECT, "LEFT/RIGHT: SWITCH  ENTER: SELECT", HoloUi.dim(G, 0.85))


## lab_dash_sim at the original coordinates.
func _hd_sim(L: HoloLayout) -> void:
	var idx: int = _enemy_at_rank(sim_rank)
	if idx < 0:
		return
	var e: Dictionary = TournamentRun.enemies()[idx]
	var C: HoloLayout = _carousel_layout(L)
	_hd_carousel(L, C)
	var dg: Color = HoloUi.GREEN
	C.text_center(58, CAR_X - 25, 50, "Rank %d" % sim_rank, dg)
	L.text_line(Vector2(18, 70), "NAME: %s" % String(e.name), dg)
	L.text_line(Vector2(12, 76), "MODEL: %s" % OmfLanguage.get_text(31 + int(e.har_id)).strip_edges(), dg)
	# right block flush with the right edge (stays with the right gauge column at any aspect)
	L.text_line(Vector2(216, 70), "WINS: %d" % int(e.wins), dg, HORIZONTAL_ALIGNMENT_RIGHT, 98)
	L.text_line(Vector2(216, 76), "LOSES: %d" % int(e.losses), dg, HORIZONTAL_ALIGNMENT_RIGHT, 98)
	_hd_gauges(L, e, HoloUi.P2)
	_hd_standings(L)


## OMF:2100: SIM opponent carousel like lab_dash_sim (left/right changes the pilot), with the
## neighbouring opponents' portraits small and dimmed at the sides; slides on every change.
const CAR_X: float = 218.0 # centre of the carousel band (122..316)
const CAR_STEP: float = 62.0

## Console mapping (logical 13..307 below y 147): rigid, centred in the stretched console screen.
func _console_layout(L: HoloLayout) -> HoloLayout:
	var K: HoloLayout = HoloLayout.new(self, size, font, -1.0, L.split_y)
	K.off.x += (L.hx(13.0) + L.hx(307.0, true)) * 0.5 - K.hx(160.0)
	return K


## Carousel mapping: one rigid block centred in its band (121..317), so wide screens never split
## the portraits across the split_x gap.
func _carousel_layout(L: HoloLayout) -> HoloLayout:
	var C: HoloLayout = HoloLayout.new(self, size, font, -1.0, L.split_y)
	var band_c: float = (L.hx(121.0) + L.hx(317.0, true)) * 0.5
	C.off.x += band_c - C.hx(219.0)
	return C


func _hd_carousel(L: HoloLayout, C: HoloLayout) -> void:
	var rs: Array = _sim_ranks()
	var at: int = rs.find(sim_rank)
	if at < 0:
		return
	var items: Array = [] # [t, rank] drawn far first, centre last
	for k: int in range(-2, 3):
		if at + k >= 0 and at + k < rs.size():
			var t: float = k + _sim_slide
			if absf(t) < 1.75:
				items.append([t, int(rs[at + k])])
	items.sort_custom(func(a: Array, b: Array) -> bool: return absf(a[0]) > absf(b[0]))
	for it: Array in items:
		var t: float = it[0]
		var a: float = clampf(absf(t), 0.0, 1.0)
		var w: float = lerpf(64.0, 40.0, a)
		var h: float = w * 56.0 / 64.0
		var cx: float = CAR_X + t * CAR_STEP
		var lr: Rect2 = Rect2(cx - w * 0.5, 28.0 - h * 0.5, w, h)
		if lr.position.x < 121.0 or lr.end.x > 317.0:
			continue # never slide over the standings / off the band
		var e: Dictionary = TournamentRun.enemies()[_enemy_at_rank(int(it[1]))]
		C.portrait(PilotPortraits.for_tournament(e, false), lr, HoloUi.P2 if a < 0.5 else HoloUi.GREEN_DIM)
		if a > 0.01:
			draw_rect(C.rk(lr), Color(0, 0.02, 0.01, 0.55 * a))
			C.text_center(lr.end.y + 1.0, lr.position.x, lr.size.x, "RANK %d" % int(it[1]), HoloUi.GREEN_DIM)
		if absf(t) > 0.5 and absf(_sim_slide) < 0.01:
			_sim_slots.append([C.rk(lr), signi(int(round(t)))])
	# arrows
	var dg: Color = HoloUi.GREEN
	if at > 0:
		C.text_line(Vector2(123, 24), "<", dg)
		_sim_slots.append([C.r(Rect2(121, 18, 8, 20)), -1])
	if at < rs.size() - 1:
		C.text_line(Vector2(311, 24), ">", dg)
		_sim_slots.append([C.r(Rect2(309, 18, 8, 20)), 1])


## OMF:2100: the whole standings in one scrollable list (top-left area, wheel scrolls; follows the
## selection otherwise). Player row amber, selected opponent glows; click picks a rank.
const STAND_RECT: Rect2 = Rect2(4, 2, 116, 56)
const STAND_ROWS: int = 10

func _sim_first_row() -> int:
	var st: Array = TournamentRun.standings()
	var sel_pos: int = 0
	for i: int in st.size():
		if int(st[i].rank) == sim_rank:
			sel_pos = i
	return clampi(sel_pos - STAND_ROWS / 2, 0, maxi(0, st.size() - STAND_ROWS))


func _hd_standings(L: HoloLayout) -> void:
	var st: Array = TournamentRun.standings()
	if st.is_empty():
		return
	var first: int = _sim_scroll if _sim_scroll >= 0 else _sim_first_row()
	first = clampi(first, 0, maxi(0, st.size() - STAND_ROWS))
	var row_h: float = 50.0 / STAND_ROWS
	var fpx: int = int(row_h * L.sc * 0.78)
	var cr: Rect2 = STAND_RECT
	L.panel(cr, HoloUi.GREEN_DIM, Color(0.0, 0.03, 0.02, 0.75), 2.0, false)
	var title: String = "STANDINGS %d" % st.size() + ("  %d-%d" % [first + 1, mini(st.size(), first + STAND_ROWS)] if st.size() > STAND_ROWS else "")
	L.text_line(Vector2(cr.position.x + 3, cr.position.y - 0.5), title, HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fpx * 0.8))
	if st.size() > STAND_ROWS: # scrollbar
		var track: Rect2 = Rect2(cr.end.x - 2, cr.position.y + 5, 1, 50)
		draw_rect(L.r(track), HoloUi.dim(HoloUi.GREEN, 0.2))
		var hh: float = 50.0 * STAND_ROWS / st.size()
		draw_rect(L.r(Rect2(track.position.x, track.position.y + (50.0 - hh) * first / maxf(1, st.size() - STAND_ROWS), 1, hh)), HoloUi.GREEN)
	for rw: int in STAND_ROWS:
		var i: int = first + rw
		if i >= st.size():
			break
		var s: Dictionary = st[i]
		var y: float = cr.position.y + 5.0 + rw * row_h
		var rr: Rect2 = Rect2(cr.position.x + 1, y, cr.size.x - 4, row_h)
		var col: Color = HoloUi.GREEN
		if bool(s.player):
			col = HoloUi.AMBER
		elif int(s.rank) == sim_rank:
			ci_rect(L, rr, HoloUi.P2)
			col = Color(0.02, 0.06, 0.05)
		var har: String = OmfLanguage.get_text(31 + int(s.har_id)).strip_edges() if int(s.har_id) >= 0 and int(s.har_id) < 11 else ""
		var label: String = "%2d %s" % [int(s.rank), ("YOU (%s)" % String(s.name)) if bool(s.player) else String(s.name)]
		var hp: Vector2 = L.p(Vector2(rr.position.x + 2, y))
		var mid: float = row_h * L.sc * 0.5 + fpx * 0.36
		draw_string(HoloUi.font(), hp + Vector2(0, mid), label.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, (rr.size.x - 34) * L.sc, fpx, col)
		draw_string(HoloUi.font(), L.p(Vector2(rr.end.x - 32, y)) + Vector2(0, mid), har.to_upper(), HORIZONTAL_ALIGNMENT_RIGHT, 30 * L.sc, int(fpx * 0.85), col if col != HoloUi.GREEN else HoloUi.GREEN_DIM)
		_sim_rows.append([L.r(rr), int(s.rank)])


func ci_rect(L: HoloLayout, lr: Rect2, col: Color) -> void:
	draw_rect(L.r(lr), Color(col, 0.85))



# ---- OMF:2100 HANGAR (docs/design/HANGAR.md; HD only, the 2D original keeps 2097 BUY/SELL) ----
# Owned HARs on the left (highlight rows), the highlighted one turning on the platform in its
# colours, its value + upgrade levels on the right, actions in the console. SHOP lists all 11.

const HANGAR_LIST: Rect2 = Rect2(4, 2, 84, 125)
const HANGAR_INFO: Rect2 = Rect2(226, 2, 90, 125)
const HANGAR_ROW_H: float = 10.0


func _har_name(h: int) -> String:
	return OmfLanguage.get_text(31 + h, MatchSetup.HAR_NAMES[h]).strip_edges()


func _hangar_preview(e: Dictionary) -> void:
	var v: Dictionary = TournamentRun.pilot().duplicate(true)
	for k: String in HarEconomy.HANGAR_KEYS:
		v[k] = int(e[k])
	view = v
	mech_frame = 0
	_update_palette()
	queue_redraw()


func _stock_entry(h: int) -> Dictionary:
	var e: Dictionary = HarEconomy.snapshot(TournamentRun.pilot())
	e.har_id = h
	for u: Array in HarEconomy.UPGRADES:
		e[u[0]] = 0
	return e


func _hangar_button(r: Rect2, label: String, action: Callable, enabled: Callable, focus: Callable) -> Dictionary:
	return {"anim": -1, "idx": 0, "rect": r, "label": label, "action": action, "enabled": enabled, "focus": focus,
		"vertical": false, "always": false, "text_only": true, "select_disabled": true}


func _console_button(i: int, label: String, action: Callable, enabled: Callable, h: String, n: int = 4) -> Dictionary:
	if n == 5:
		return _hangar_button(Rect2(10 + i * 59, 158, 55, 22), label, action, enabled, func() -> void: hint = h)
	return _hangar_button(Rect2(18 + i * 72, 158, 66, 22), label, action, enabled, func() -> void: hint = h)


func _open_hangar(sel: int = -1) -> void:
	trade_idx = -1
	trade_ctx = {}
	var p: Dictionary = TournamentRun.pilot()
	if p.is_empty():
		return
	HarEconomy.sync_active(p)
	dash = DASH_HANGAR
	hangar_shop = false
	header_text = ""
	details_text = ""
	var owned: Array = p.hangar
	hangar_sel = clampi(hangar_sel, 0, owned.size() - 1)
	var b: Array = []
	for i: int in owned.size():
		var idx: int = i
		var e: Dictionary = owned[i]
		var lbl: String = _har_name(int(e.har_id))
		var row: Dictionary = _hangar_button(Rect2(HANGAR_LIST.position.x + 3, HANGAR_LIST.position.y + 12 + i * HANGAR_ROW_H, HANGAR_LIST.size.x - 6, HANGAR_ROW_H - 1),
			lbl, func() -> void: _hangar_switch(idx), Callable(), func() -> void:
				hangar_sel = idx
				hint = "ACTIVE ROBOT." if idx == int(p.hangar_active) else "PRESS TO MAKE THIS YOUR ACTIVE ROBOT."
				_hangar_preview(owned[idx]))
		row.draw = func(L: HoloLayout, sel_: bool) -> void: _hd_hangar_row(L, row.rect, _har_name(int(e.har_id)), idx == int(p.hangar_active), sel_)
		b.append(row)
	var n: int = b.size()
	b.append(_console_button(0, "SWITCH", func() -> void: _hangar_switch(hangar_sel),
		func() -> bool: return hangar_sel != int(p.hangar_active), "MAKE THE HIGHLIGHTED ROBOT YOUR ACTIVE ONE.", 5))
	b.append(_console_button(1, "SELL", _hangar_sell_confirm, func() -> bool: return HarEconomy.can_sell_har(p, hangar_sel),
		"SELL THE HIGHLIGHTED ROBOT (YOU MUST KEEP AT LEAST ONE).", 5))
	b.append(_console_button(2, "TRADE IN", _open_trade_in_shop, Callable(),
		"PART-EXCHANGE THE HIGHLIGHTED ROBOT (85 % OF ITS PRICE, UPGRADES LOST) FOR A NEW ONE.", 5))
	b.append(_console_button(3, "BUY ROBOT", func() -> void: _open_hangar_shop(), Callable(), "BUY A NEW ROBOT FROM THE FACTORY.", 5))
	b.append(_console_button(4, "DONE", _open_main, Callable(), "BACK TO THE MECHLAB.", 5))
	stack.clear()
	menu = {}
	var start: int = sel if sel >= 0 else hangar_sel
	_set_menu({"sheet": null, "buttons": b, "esc": _open_main, "selected": clampi(start, 0, b.size() - 1)})
	if start >= n:
		_hangar_preview(owned[hangar_sel])


func _hangar_switch(idx: int) -> void:
	var p: Dictionary = TournamentRun.pilot()
	if idx == int(p.hangar_active):
		return
	HarEconomy.switch_har(p, idx)
	TournamentRun.save()
	popup = "%s IS NOW YOUR ACTIVE ROBOT" % _har_name(int(p.har_id))
	_open_hangar(idx)


func _hangar_confirm(text: String, yes: Callable, back: Callable) -> void:
	var b: Array = [
		_button(6, 0, OmfLanguage.get_text(229, "YES"), func() -> void: yes.call()),
		_button(6, 1, OmfLanguage.get_text(228, "NO"), func() -> void: back.call()),
	]
	for x: Dictionary in b:
		x.text_only = true
	_set_menu({"sheet": [1, 3], "buttons": b, "labels": [[Rect2(10, 155, 300, 10), text, TEXT_MEDIUM_GREEN]], "esc": back, "selected": 1})


func _hangar_sell_confirm() -> void:
	var p: Dictionary = TournamentRun.pilot()
	var idx: int = hangar_sel
	var e: Dictionary = p.hangar[idx]
	var t: String = "SELL %s FOR $ %sK?" % [_har_name(int(e.har_id)), _fmt(HarEconomy.har_value(e))]
	_hangar_confirm(t, func() -> void:
		HarEconomy.sell_har(p, idx)
		hangar_sel = clampi(idx, 0, (p.hangar as Array).size() - 1)
		TournamentRun.save()
		_open_hangar(), func() -> void: _open_hangar(idx))


func _open_hangar_shop(sel: int = -1) -> void:
	trade_idx = -1
	trade_ctx = {}
	_open_shop_list(sel)


## TRADE IN: the shop lists every robot with its price after trading in the highlighted owned HAR.
func _open_trade_in_shop(sel: int = -1) -> void:
	trade_idx = hangar_sel
	trade_ctx = {}
	_open_shop_list(sel)


func _open_shop_list(sel: int = -1) -> void:
	var p: Dictionary = TournamentRun.pilot()
	if p.is_empty():
		return
	HarEconomy.ensure_hangar(p)
	shop_sel = clampi(sel if sel >= 0 else int(p.har_id), 0, 10)
	dash = DASH_HANGAR
	hangar_shop = true
	var b: Array = []
	for h: int in 11:
		var har: int = h
		b.append(_hangar_button(Rect2(HANGAR_LIST.position.x + 3, HANGAR_LIST.position.y + 12 + h * HANGAR_ROW_H, HANGAR_LIST.size.x - 6, HANGAR_ROW_H - 1),
			_har_name(h), func() -> void: _shop_pick(har), func() -> bool: return _shop_can(p, har), func() -> void:
				shop_sel = har
				if trade_idx >= 0:
					var ok: bool = _shop_can(p, har)
					hint = "PRICE AFTER TRADE-IN $ %sK" % _fmt(HarEconomy.price_after_trade_in(p.hangar[trade_idx], har)) + \
						("" if ok else ("  (SAME ROBOT)" if int(p.hangar[trade_idx].har_id) == har else "  (NOT ENOUGH MONEY)"))
				else:
					hint = "PRICE $ %sK" % _fmt(HarEconomy.har_price(har)) + ("" if HarEconomy.can_buy_har(p, har) else "  (NOT ENOUGH MONEY)")
				_hangar_preview(_stock_entry(har))))
	b.append(_console_button(2, "TRADE IN" if trade_idx >= 0 else "BUY", func() -> void: _shop_pick(shop_sel),
		func() -> bool: return _shop_can(p, shop_sel), "TRADE IN FOR THE HIGHLIGHTED ROBOT (STOCK, NO UPGRADES)." if trade_idx >= 0 else "BUY THE HIGHLIGHTED ROBOT (STOCK, NO UPGRADES)."))
	b.append(_console_button(3, "BACK", func() -> void: _open_hangar(), Callable(), "BACK TO THE HANGAR."))
	menu = {}
	_set_menu({"sheet": null, "buttons": b, "esc": func() -> void: _open_hangar(), "selected": clampi(sel if sel >= 0 else int(p.har_id), 0, 10)})


func _shop_can(p: Dictionary, har: int) -> bool:
	if trade_idx >= 0:
		return HarEconomy.can_trade_in(p, trade_idx, har)
	return HarEconomy.can_buy_har(p, har)


func _shop_pick(har: int) -> void:
	if trade_idx >= 0:
		_trade_in_confirm(har)
	else:
		_hangar_buy_confirm(har)


## Confirmation: HAR given, its trade-in value, the new HAR, price after trade-in, money left.
func _trade_in_confirm(har: int) -> void:
	var p: Dictionary = TournamentRun.pilot()
	var idx: int = trade_idx
	if not HarEconomy.can_trade_in(p, idx, har):
		return
	var old: Dictionary = p.hangar[idx]
	trade_ctx = {"old": int(old.har_id), "new": har, "value": HarEconomy.trade_in_value(old), "price": HarEconomy.har_price(har, true),
		"after": HarEconomy.price_after_trade_in(old, har), "money": int(p.money), "left": HarEconomy.money_after_trade_in(p, idx, har),
		"upgrades": int(HarEconomy.calculate_upgrades_value(old)) > 0}
	_hangar_confirm(("TRADE IN %s FOR %s?" % [_har_name(int(old.har_id)), _har_name(har)]).to_upper(), func() -> void:
		var i: int = HarEconomy.trade_in(p, idx, har)
		TournamentRun.save()
		trade_ctx = {}
		trade_idx = -1
		hangar_sel = maxi(i, 0)
		popup = "%s TRADED IN FOR %s" % [_har_name(int(old.har_id)), _har_name(har)]
		_open_hangar(i), func() -> void:
			trade_ctx = {}
			_open_trade_in_shop(har))


func _hangar_buy_confirm(har: int) -> void:
	var p: Dictionary = TournamentRun.pilot()
	if not HarEconomy.can_buy_har(p, har):
		return
	_hangar_confirm("BUY %s FOR $ %sK?" % [_har_name(har), _fmt(HarEconomy.har_price(har))], func() -> void:
		var i: int = HarEconomy.buy_har(p, har)
		TournamentRun.save()
		hangar_sel = i
		popup = "%s DELIVERED TO YOUR HANGAR" % _har_name(har)
		_open_hangar(i), func() -> void: _open_hangar_shop(har))


## Owned-HAR row: name left (shrunk to fit), small ACTIVE tag at the right edge, never wrapped.
func _hd_hangar_row(L: HoloLayout, r: Rect2, name_: String, active: bool, sel_: bool) -> void:
	L.button(r, "", sel_, true)
	var col: Color = HoloUi.TEXT_DARK if sel_ else HoloUi.GREEN
	var tag_w: float = 26.0 if active else 0.0
	L.text_line(r.position + Vector2(3, 1.5), name_, col, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 5 - tag_w)
	if active:
		L.text_line(r.position + Vector2(r.size.x - tag_w - 1, 1.5), "ACTIVE", HoloUi.TEXT_DARK if sel_ else HoloUi.AMBER, HORIZONTAL_ALIGNMENT_RIGHT, tag_w)


func _hd_trade_summary(L: HoloLayout, x: float, y: float) -> void:
	var c: Dictionary = trade_ctx
	var rows: Array = [
		["TRADE IN", HoloUi.AMBER], ["GIVE: " + _har_name(int(c.old)), HoloUi.GREEN],
		["VALUE (85 %%): $ %sK" % _fmt(int(c.value)), HoloUi.GREEN_DIM],
		["GET: " + _har_name(int(c.new)), HoloUi.GREEN], ["PRICE: $ %sK" % _fmt(int(c.price)), HoloUi.GREEN_DIM],
		["AFTER TRADE-IN:", HoloUi.AMBER], ["$ %sK" % _fmt(int(c.after)), HoloUi.AMBER],
		["MONEY: $ %sK" % _fmt(int(c.money)), HoloUi.GREEN_DIM], ["MONEY LEFT:", HoloUi.GREEN], ["$ %sK" % _fmt(int(c.left)), HoloUi.GREEN]]
	for i: int in rows.size():
		L.text_line(Vector2(x, y + i * 10.0 + (4.0 if i > 0 else 0.0)), rows[i][0], rows[i][1], HORIZONTAL_ALIGNMENT_LEFT, 80)
	if bool(c.upgrades):
		L.text_box(Rect2(x, y + 106, 82, 16), "UPGRADES ARE LOST", HoloUi.AMBER, 0, 0)


func _hd_hangar(L: HoloLayout) -> void:
	var p: Dictionary = TournamentRun.pilot()
	L.panel(HANGAR_LIST, HoloUi.GREEN_DIM, Color(0.0, 0.05, 0.04, 0.8), 4.0)
	if not trade_ctx.is_empty():
		var lx: float = HANGAR_LIST.position.x + 4
		L.text_line(HANGAR_LIST.position + Vector2(4, 2), "YOUR ROBOT GOES BACK", HoloUi.AMBER, HORIZONTAL_ALIGNMENT_LEFT, 76)
		L.text_line(Vector2(lx, 16), _har_name(int(trade_ctx.old)), HoloUi.GREEN, HORIZONTAL_ALIGNMENT_LEFT, 76)
		L.text_line(Vector2(lx, 26), "TO THE FACTORY", HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_LEFT, 76)
		L.text_line(Vector2(lx, 38), "YOU GET:", HoloUi.AMBER, HORIZONTAL_ALIGNMENT_LEFT, 76)
		L.text_line(Vector2(lx, 48), _har_name(int(trade_ctx.new)), HoloUi.GREEN, HORIZONTAL_ALIGNMENT_LEFT, 76)
		L.text_line(Vector2(lx, 58), "STOCK, NO UPGRADES", HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_LEFT, 76)
	else:
		L.text_line(HANGAR_LIST.position + Vector2(4, 2), ("TRADE IN FOR:" if trade_idx >= 0 else "FACTORY: ALL ROBOTS") if hangar_shop else "HANGAR: %d OWNED" % (p.hangar as Array).size(), HoloUi.AMBER, HORIZONTAL_ALIGNMENT_LEFT, 78)
	L.panel(HANGAR_INFO, HoloUi.GREEN_DIM, Color(0.0, 0.05, 0.04, 0.8), 4.0)
	if view.is_empty():
		return
	var x: float = HANGAR_INFO.position.x + 4
	var y: float = HANGAR_INFO.position.y + 2
	if not trade_ctx.is_empty():
		_hd_trade_summary(L, x, y)
		return
	L.text_line(Vector2(x, y), _har_name(int(view.har_id)), HoloUi.GREEN, HORIZONTAL_ALIGNMENT_LEFT, 80)
	var price: int = HarEconomy.har_price(int(view.har_id)) if hangar_shop else HarEconomy.har_value(view)
	var plabel: String = "PRICE: $ %sK" if hangar_shop else "VALUE: $ %sK"
	if hangar_shop and trade_idx >= 0:
		price = HarEconomy.price_after_trade_in(p.hangar[trade_idx], int(view.har_id))
		plabel = "TRADE-IN PRICE: $ %sK"
	L.text_line(Vector2(x, y + 9), plabel % _fmt(price), HoloUi.AMBER, HORIZONTAL_ALIGNMENT_LEFT, 80)
	L.text_line(Vector2(x, y + 17), "MONEY: $ %sK" % _fmt(int(p.money)), HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_LEFT, 80)
	var h: int = int(view.har_id)
	var rows: Array = [["ARM POWER", HarEconomy.ARM_POWER], ["LEG POWER", HarEconomy.LEG_POWER], ["ARM SPEED", HarEconomy.ARM_SPEED],
		["LEG SPEED", HarEconomy.LEG_SPEED], ["ARMOR", HarEconomy.ARMOR], ["STUN RES", HarEconomy.STUN_RES]]
	for i: int in rows.size():
		var ry: float = y + 28 + i * 13
		var u: int = rows[i][1]
		L.text_line(Vector2(x, ry), "%s %d/%d" % [rows[i][0], HarEconomy.level(view, u), HarEconomy.max_level(view, u)], HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_LEFT, 80)
		L.gauge(Vector2(x, ry + 7), HarEconomy.max_level(view, u) + 1, HarEconomy.level(view, u) + 1, true, HoloUi.GREEN)
	L.text_box(Rect2(x, y + 108, 82, 14), "DAMAGE: NONE" if int(view.get("damage", 0)) == 0 else "DAMAGE: %d" % int(view.damage), HoloUi.GREEN_DIM, 0, 0)
	if h < 0:
		return



# ---- OMF:2100 PAINT JOB (docs/design/PAINT_JOB.md) -------------------------------------

const PAINT_LEFT: Rect2 = Rect2(4, 2, 84, 125)
const PAINT_RIGHT: Rect2 = Rect2(226, 2, 90, 125)
## Free area between the paint side panels (below the MONEY line): the turntable is fitted here.
const PAINT_GAP: Rect2 = Rect2(92, 11, 130, 117)


const PAINT_COLS: int = 5
const PAINT_CELL: Vector2 = Vector2(16, 11)
const PAINT_CH_NAMES: Array = ["PRIMARY", "SECONDARY", "TERTIARY"]
var paint_ch: int = 0
var paint_slot: int = 0
var paint_focus_id: int = -1
var paint_orig: Array = []
var paint_note: String = ""


## Channel ch (0 primary = color_1 ..) -> palette range dst (2 = primary ... 0 = tertiary).
static func _paint_dst(ch: int) -> int:
	return 2 - ch


func _paint_ramp(id: int, ch: int) -> PackedColorArray:
	var ph: Dictionary = TournamentRun.photo_for(_lab_pilot(), true)
	return PaintJob.ramp(id, _paint_dst(ch), altpal, ph.pal if not ph.is_empty() else PackedColorArray())


func _paint_strip(L: HoloLayout, lr: Rect2, ramp: PackedColorArray, alpha: float = 1.0) -> void:
	var w: float = lr.size.x / 16.0
	for k: int in 16:
		var c: Color = ramp[k] if k < ramp.size() else Color.BLACK
		c.a = alpha
		draw_rect(L.r(Rect2(lr.position.x + k * w, lr.position.y, w + 0.05, lr.size.y)), c)


func _paint_preview(id: int) -> void:
	var v: Dictionary = _lab_pilot().duplicate(true)
	if id >= 0:
		v["color_%d" % (paint_ch + 1)] = id
	view = v
	_update_palette()
	queue_redraw()


## dev (DEV PILOT only, in memory): `--paint-dev-presets` seeds presets, `--paint-hover=N` focuses slot N.
func _dev_paint_presets() -> void:
	var p: Dictionary = _lab_pilot()
	if String(p.get("name", "")) != "DEV PILOT" or not OS.get_cmdline_user_args().has("--paint-dev-presets"):
		return
	p.paint_presets[1] = {"name": "A", "colors": [3, 7, 9]}
	p.paint_presets[2] = {"name": "B", "colors": [12, 1, 5]}
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--paint-hover="):
			var n: int = int(a.get_slice("=", 1))
			menu.selected = 3 + PaintJob.visible_ids(p).size() + n if n >= 0 else paint_ch
			_focus()


## Hover/focus preview of a preset slot: shows its three colours on the 3D HAR without touching
## the pilot (same `view` + _update_palette path as the colour preview). Empty slot = current paint.
func _paint_preview_preset(slot: int) -> void:
	var p: Dictionary = _lab_pilot()
	var pv: Dictionary = PaintJob.preset_preview(p, slot)
	var v: Dictionary = p.duplicate(true)
	for ch: int in (pv.colors as Array).size():
		v["color_%d" % (ch + 1)] = int(pv.colors[ch])
	view = v
	_update_palette()
	queue_redraw()


func _open_paint(sel_id: int = -1) -> void:
	var p: Dictionary = _lab_pilot()
	if p.is_empty():
		return
	PaintJob.ensure(p)
	if dash != DASH_PAINT:
		paint_orig = PaintJob.colors(p)
		stack.append(menu)
	dash = DASH_PAINT
	header_text = ""
	details_text = ""
	var b: Array = []
	for ch: int in 3:
		var c: int = ch
		var cb: Dictionary = _hangar_button(Rect2(PAINT_LEFT.position.x + 3, 13 + ch * 12, PAINT_LEFT.size.x - 6, 11), "",
			func() -> void: _paint_jump_grid(), Callable(), func() -> void:
				paint_ch = c
				paint_focus_id = -1
				_paint_preview(-1)
				hint = "%s PAINT: %s. PRESS TO PICK A COLOUR." % [PAINT_CH_NAMES[c], PaintJob.color_name(int(p["color_%d" % (c + 1)]))])
		cb.draw = func(L: HoloLayout, s: bool) -> void:
			var r: Rect2 = cb.rect
			L.button(r, "", s or paint_ch == c, true)
			L.text_line(r.position + Vector2(3, 2.5), PAINT_CH_NAMES[c], HoloUi.TEXT_DARK if s else HoloUi.GREEN, HORIZONTAL_ALIGNMENT_LEFT, 44)
			_paint_strip(L, Rect2(r.position.x + 48, r.position.y + 2.5, 28, 6), _paint_ramp(int(p["color_%d" % (c + 1)]), c))
		b.append(cb)
	var ids: Array = PaintJob.visible_ids(p)
	var first_sw: int = b.size()
	for i: int in ids.size():
		var id: int = ids[i]
		var r: Rect2 = Rect2(PAINT_RIGHT.position.x + 4 + (i % PAINT_COLS) * (PAINT_CELL.x + 0.5),
			PAINT_RIGHT.position.y + 13 + (i / PAINT_COLS) * (PAINT_CELL.y + 1), PAINT_CELL.x, PAINT_CELL.y)
		var sb: Dictionary = _hangar_button(r, "", func() -> void: _paint_pick(id), Callable(), func() -> void:
			paint_focus_id = id
			_paint_preview(id)
			var st: int = PaintJob.state(p, id)
			hint = "%s: %s" % [PaintJob.color_name(id), "PRESS TO APPLY." if st == PaintJob.OWNED else
				"UNLOCKED. BUY FOR $ %sK." % _fmt(PaintJob.price(id))])
		sb.paint_id = id
		sb.draw = func(L: HoloLayout, s: bool) -> void:
			var st: int = PaintJob.state(p, id)
			_paint_strip(L, r.grow(-1), _paint_ramp(id, paint_ch), 1.0 if st == PaintJob.OWNED else 0.35)
			if st == PaintJob.FOR_SALE:
				L.text_line(r.position + Vector2(0, 2.5), "$", HoloUi.AMBER, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			if int(p["color_%d" % (paint_ch + 1)]) == id:
				draw_rect(L.r(r), HoloUi.AMBER, false, maxf(1.0, 0.4 * L.sc))
			if s:
				MenuHud.glow_line(self, MenuHud.cut_rect(L.r(r.grow(1.2)), 1.5 * L.sc), HoloUi.GREEN, maxf(1.0, 0.5 * L.sc))
		b.append(sb)
	for i: int in PaintJob.PRESET_SLOTS:
		var slot: int = i
		# slot 0 (PILOT'S COLORS) is a full-width row; the 8 user presets are 2 x 4 below it
		var pr: Rect2 = Rect2(PAINT_LEFT.position.x + 3, 62, 78, 10) if i == 0 \
			else Rect2(PAINT_LEFT.position.x + 3 + ((i - 1) % 2) * 40, 74 + ((i - 1) / 2) * 12.5, 38, 11.5)
		var pb: Dictionary = _hangar_button(pr, "", func() -> void: _paint_slot_actions(slot), Callable(),
			func() -> void:
				paint_slot = slot
				paint_focus_id = -1
				_paint_preview_preset(slot)
				var pv: Dictionary = PaintJob.preset_preview(p, slot)
				var note: String = "PREVIEW. PRESS TO LOAD."
				if not (pv.blocked as Array).is_empty():
					note = "PREVIEW. LOCKED COLOURS%s WON'T LOAD." % ("" if int(pv.cost) == 0 else " (BUY FOR $ %sK)" % _fmt(int(pv.cost)))
				if PaintJob.is_locked(slot):
					hint = "PILOT'S COLORS: YOUR PILOT'S ORIGINAL HAR COLOURS. LOCKED: CANNOT BE EDITED OR OVERWRITTEN. PRESS TO LOAD."
				else:
					hint = "PRESET %d: %s" % [slot, "EMPTY. USE SAVE TO STORE THE CURRENT PAINT." if p.paint_presets[slot] == null else note])
		pb.draw = func(L: HoloLayout, s: bool) -> void:
			var e: Variant = p.paint_presets[slot]
			L.button(pr, "", s, true)
			if paint_slot == slot and not s:
				draw_rect(L.r(pr.grow(-0.5)), HoloUi.AMBER, false, maxf(1.0, 0.35 * L.sc))
			if PaintJob.is_locked(slot):
				L.text_line(pr.position + Vector2(2, 1.2), "PILOT'S COLORS", HoloUi.TEXT_DARK if s else HoloUi.AMBER)
			else:
				L.text_line(pr.position + Vector2(2, 1.2), "P%d" % slot, HoloUi.TEXT_DARK if s else HoloUi.GREEN)
			if e == null:
				L.text_line(pr.position + Vector2(14, 1.2), "EMPTY", HoloUi.dim(HoloUi.GREEN_DIM, 0.7))
			else:
				if not (PaintJob.preset_preview(p, slot).blocked as Array).is_empty():
					L.text_line(pr.position + Vector2(30, 1.2), "$", HoloUi.AMBER)
				for ch: int in 3:
					if PaintJob.is_locked(slot):
						_paint_strip(L, Rect2(pr.position.x + 56, pr.position.y + 1.6 + ch * 2.4, 20, 2.0), _paint_ramp(int((e as Dictionary).colors[ch]), ch))
					else:
						_paint_strip(L, Rect2(pr.position.x + 3, pr.position.y + 6.2 + ch * 1.6, 32, 1.4), _paint_ramp(int((e as Dictionary).colors[ch]), ch))
		b.append(pb)
	b.append(_console_button(0, "SAVE PRESET", func() -> void: _paint_save(), func() -> bool: return not PaintJob.is_locked(paint_slot),
		"STORE THE CURRENT PAINT IN THE HIGHLIGHTED PRESET SLOT. PILOT'S COLORS IS LOCKED."))
	b.append(_console_button(1, "LOAD PRESET", func() -> void: _paint_load(paint_slot), func() -> bool: return p.paint_presets[paint_slot] != null,
		"APPLY THE HIGHLIGHTED PRESET."))
	b.append(_console_button(2, "DELETE", func() -> void: _paint_delete(), func() -> bool: return p.paint_presets[paint_slot] != null and not PaintJob.is_locked(paint_slot),
		"CLEAR THE HIGHLIGHTED PRESET SLOT."))
	b.append(_console_button(3, "DONE", func() -> void: _paint_close(), Callable(), "KEEP THE NEW PAINT AND GO BACK."))
	var sel: int = paint_ch
	if sel_id >= 0 and ids.has(sel_id):
		sel = first_sw + ids.find(sel_id)
	var m: Dictionary = {"sheet": null, "buttons": b, "selected": sel, "esc": func() -> void: _paint_cancel()}
	menu = m
	_set_menu(m)


## Owner: ENTER on a preset slot selects it and moves the highlight to the actions below
## (SAVE PRESET, or LOAD PRESET when the slot is filled).
func _paint_slot_actions(slot: int) -> void:
	paint_slot = slot
	var want: String = "LOAD PRESET" if _lab_pilot().paint_presets[slot] != null else "SAVE PRESET"
	for i: int in menu.buttons.size():
		if String(menu.buttons[i].get("label", menu.buttons[i].get("text", ""))) == want:
			menu.selected = i
			_focus()
			return
	for i: int in menu.buttons.size(): # fallback: first console button after the slots
		if String(menu.buttons[i].get("hint", "")).begins_with("STORE THE CURRENT PAINT"):
			menu.selected = i
			_focus()
			return


func _paint_jump_grid() -> void:
	var cur: int = int(_lab_pilot()["color_%d" % (paint_ch + 1)])
	for i: int in menu.buttons.size():
		if int(menu.buttons[i].get("paint_id", -1)) == cur:
			menu.selected = i
			_focus()
			return


func _paint_pick(id: int) -> void:
	var p: Dictionary = _lab_pilot()
	match PaintJob.state(p, id):
		PaintJob.OWNED:
			PaintJob.apply(p, paint_ch, id)
			_lab_save()
			_paint_preview(-1)
			hint = "%s PAINT SET TO %s." % [PAINT_CH_NAMES[paint_ch], PaintJob.color_name(id)]
			_paint_back_to_channel()
		PaintJob.FOR_SALE:
			if not PaintJob.can_buy(p, id):
				popup = "NOT ENOUGH MONEY FOR %s ($ %sK)." % [PaintJob.color_name(id), _fmt(PaintJob.price(id))]
				return
			_hangar_confirm("BUY %s FOR $ %sK?" % [PaintJob.color_name(id), _fmt(PaintJob.price(id))], func() -> void:
				PaintJob.buy(p, id)
				PaintJob.apply(p, paint_ch, id)
				_lab_save()
				_paint_reopen(id), func() -> void: _paint_reopen(id))


func _paint_reopen(id: int) -> void:
	dash = DASH_PAINT
	_open_paint(id)
	_paint_back_to_channel()


## Owner: confirming a colour returns the highlight to its channel row on the left.
func _paint_back_to_channel() -> void:
	paint_focus_id = -1
	menu.selected = paint_ch
	_focus()


func _paint_save() -> void:
	if not PaintJob.save_preset(_lab_pilot(), paint_slot):
		hint = "PILOT'S COLORS IS LOCKED AND CANNOT BE OVERWRITTEN."
		return
	_lab_save()
	hint = "PAINT SAVED IN PRESET %d." % paint_slot
	queue_redraw()


func _paint_load(slot: int) -> void:
	paint_slot = slot
	if PaintJob.load_preset(_lab_pilot(), slot):
		_lab_save()
		_paint_preview(-1)
		hint = "PILOT'S COLORS LOADED." if PaintJob.is_locked(slot) else "PRESET %d LOADED." % slot


func _paint_delete() -> void:
	if not PaintJob.delete_preset(_lab_pilot(), paint_slot):
		hint = "PILOT'S COLORS IS LOCKED."
		return
	_lab_save()
	hint = "PRESET %d CLEARED." % paint_slot
	queue_redraw()


func _paint_close() -> void:
	dash = DASH_STATS
	paint_focus_id = -1
	_after_change()
	menu = stack.pop_back() if not stack.is_empty() else {}
	if menu.is_empty():
		_open_main()
	else:
		_focus()


## ESC: leave and restore the paint the pilot had when the menu opened (bought colours stay owned).
func _paint_cancel() -> void:
	var p: Dictionary = _lab_pilot()
	if paint_orig.size() == 3:
		for ch: int in 3:
			p["color_%d" % (ch + 1)] = int(paint_orig[ch])
	_paint_close()


func _hd_paint(L: HoloLayout) -> void:
	var p: Dictionary = _lab_pilot()
	L.panel(PAINT_LEFT, HoloUi.GREEN_DIM, Color(0.0, 0.06, 0.05, 0.8), 4.0)
	L.panel(PAINT_RIGHT, HoloUi.GREEN_DIM, Color(0.0, 0.06, 0.05, 0.8), 4.0)
	L.text_line(PAINT_LEFT.position + Vector2(4, 3), "PAINT: %s" % _har_name(int(p.har_id)), HoloUi.AMBER, HORIZONTAL_ALIGNMENT_LEFT, 76)
	L.text_line(Vector2(PAINT_LEFT.position.x + 4, 53), "PRESETS", HoloUi.AMBER)
	L.text_line(PAINT_RIGHT.position + Vector2(4, 3), "%s COLOURS" % PAINT_CH_NAMES[paint_ch], HoloUi.AMBER, HORIZONTAL_ALIGNMENT_LEFT, 82)
	var lc: int = PaintJob.locked_count(p)
	L.text_line(Vector2(PAINT_RIGHT.position.x + 4, PAINT_RIGHT.end.y - 9),
		"? x %d LOCKED" % lc if lc > 0 else "ALL UNLOCKED", HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_LEFT, 82)
	var id: int = paint_focus_id
	var st: String = ""
	if id >= 0:
		st = PaintJob.color_name(id) + ("  $ %sK" % _fmt(PaintJob.price(id)) if PaintJob.state(p, id) == PaintJob.FOR_SALE else "")
	L.text_center(92, 110, 130, st, HoloUi.GREEN)
	L.text_center(4, 110, 80, "MONEY: $ %sK" % _fmt(int(p.money)), HoloUi.AMBER)
