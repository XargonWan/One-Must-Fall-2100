## Newsroom after a single-player / tournament fight (NEWSROOM.BK). Logical port of OpenOMF
## src/game/scenes/newsroom.c (MIT, (C) OpenOMF Project): news text chosen by winner and the
## winner's remaining health (ENGLISH.DAT 87 + news_id + min(screen, 1)), ~1..~11 substitutions
## (names, HARs, pronouns 81.., arena "Stadium"), capitalisation fixup, two screens, then
## the next opponent (Arcade) / back to the mechlab (Tournament), or the CONTINUE? dialog (213)
## after an arcade loss. Not ported: the fight screen captures shown at (165,15), newsroom music cue.
extends Control

const A = preload("res://src/simulation/arena_const.gd")
const BASE: Vector2 = Vector2(320, 200)
const VS_SCENE: String = "res://scenes/modes/vs_screen.tscn"
const MENU_SCENE: String = "res://scenes/ui/main_menu.tscn"
const MECHLAB_SCENE: String = "res://scenes/tournament/mechlab.tscn"
const END_SCENE: String = "res://scenes/modes/cutscene.tscn"
const LOCAL_UI: String = "res://assets/ui/unlicensed/"
const NEWS_TEXT_COLOR: int = 0xCF
const LANG_STR_HAR: int = 31
const LANG_STR_PRONOUN: int = 81
const LANG_STR_NEWSROOM_NEWCHAMPION: int = 79
const LANG_STR_NEWSROOM_TEXT: int = 87

var bk: BkFile
var pal: PackedColorArray
var font: OmfBitmapFont
var tex_cache: Dictionary = {}
var news_id: int = 0
var screen: int = 0
var won: bool = true
var champion: bool = false
var text: String = ""
var dialog_visible: bool = false
var dialog_yes: bool = true
var names: Array = ["", ""]
var hars: Array = [0, 0]
var sexes: Array = [0, 0]
var rng: OmfRandom


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	InputSetup.ensure()
	font = OmfBitmapFont.load_font(LOCAL_UI + "fonts/graphchr.png", 8)
	bk = BkFile.load_path(OriginalData.find("NEWSROOM.BK"))
	if bk != null and not bk.palettes.is_empty():
		pal = bk.palettes[0]
	else:
		pal = PackedColorArray()
		pal.resize(256)
		pal.fill(Color(0.2, 0.2, 0.25))
		pal[NEWS_TEXT_COLOR] = Color(1, 0.9, 0.3)
	rng = OmfRandom.new(int(Time.get_ticks_usec()) & 0x7FFFFFFF)
	var tour: bool = TournamentRun.active
	var health: int
	if tour:
		won = TournamentRun.last_winner == 0
		health = TournamentRun.last_health
		champion = won and TournamentRun.just_became_champion
	else:
		won = ArcadeRun.player_won_last()
		health = ArcadeRun.last_health
	for p: int in 2:
		var pd: Dictionary = MatchSetup.pilot(p) if not tour else TournamentRun.fight_pilot(p)
		names[p] = String(pd.get("name", "")).strip_edges()
		hars[p] = MatchSetup.har_ids[p]
		sexes[p] = 1 if pd.get("female", false) else 0
	var base: int = 0 if won else 24
	if health > 75:
		news_id = base + rng.next_int(3) * 2
	elif health > 50:
		news_id = base + 6 + rng.next_int(3) * 2
	elif health > 25:
		news_id = base + 12 + rng.next_int(3) * 2
	else:
		news_id = base + 18 + rng.next_int(3) * 2
	_fixup()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if HoloUi.is_hd() else CanvasItem.TEXTURE_FILTER_NEAREST


func _pron(id: int) -> String:
	return OmfLanguage.get_text(id).strip_edges(false, true)


## newsroom_fixup_str()
func _fixup() -> void:
	var tid: int
	if champion and screen >= 2:
		tid = LANG_STR_NEWSROOM_NEWCHAMPION
	else:
		tid = LANG_STR_NEWSROOM_TEXT + news_id + mini(screen, 1)
	var t: String = OmfLanguage.get_text(tid, "%s DEFEATS %s" % [names[0], names[1]] if won else "%s DEFEATS %s" % [names[1], names[0]])
	t = t.replace("~11", _pron(LANG_STR_PRONOUN + 4 + sexes[1]))
	t = t.replace("~10", _pron(LANG_STR_PRONOUN + 2 + sexes[1]))
	t = t.replace("~9", _pron(LANG_STR_PRONOUN + sexes[1]))
	t = t.replace("~8", _pron(LANG_STR_PRONOUN + 4 + sexes[0]))
	t = t.replace("~7", _pron(LANG_STR_PRONOUN + 2 + sexes[0]))
	t = t.replace("~6", _pron(LANG_STR_PRONOUN + sexes[0]))
	t = t.replace("~5", "Stadium")
	t = t.replace("~4", _pron(hars[1] + LANG_STR_HAR))
	t = t.replace("~3", _pron(hars[0] + LANG_STR_HAR))
	t = t.replace("~2", names[1])
	t = t.replace("~1", names[0])
	text = OmfLanguage.capitalize_fixup(t)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if HoloUi.toggle_event(event):
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if HoloUi.hd else CanvasItem.TEXTURE_FILTER_NEAREST
		queue_redraw()
		return
	if HoloUi.hd and _hd_mouse(event):
		return
	var pa: Array = InputSetup.event_action(event)
	var act: int = pa[1] if not pa.is_empty() else 0
	var esc: bool = event.is_action_pressed("ui_cancel")
	var accept: bool = event.is_action_pressed("ui_accept") or (act & (A.ACT_PUNCH | A.ACT_KICK)) != 0
	if dialog_visible:
		if act == A.ACT_LEFT or act == A.ACT_RIGHT or event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
			dialog_yes = not dialog_yes
			Sfx.play_simple(19)
			queue_redraw()
		elif accept:
			Sfx.play_simple(20)
			_continue_clicked(dialog_yes)
		elif esc:
			_continue_clicked(false)
		return
	if esc or accept:
		screen += 1
		_fixup()
		if (screen >= 2 and not champion) or screen >= 3:
			_advance()


func _advance() -> void:
	if TournamentRun.active:
		get_tree().change_scene_to_file(TournamentRun.after_newsroom_scene())
		return
	if won:
		if ArcadeRun.game_won():
			var cs: GDScript = load("res://scenes/modes/cutscene.gd")
			cs.stage = 0
			get_tree().change_scene_to_file(END_SCENE)
			return
		ArcadeRun.pick_opponent()
		get_tree().change_scene_to_file(VS_SCENE)
	else:
		dialog_visible = true
		dialog_yes = true
		queue_redraw()


## newsroom_continue_dialog_clicked(); the scoreboard step is not ported (KNOWN_ISSUES).
func _continue_clicked(yes: bool) -> void:
	if yes:
		ArcadeRun.continue_after_loss()
		get_tree().change_scene_to_file(VS_SCENE)
	else:
		ArcadeRun.stop()
		get_tree().change_scene_to_file(MENU_SCENE)


func _draw_obj(anim: int, idx: int) -> void:
	var m: AfFile.AfMove = bk.anims.get(anim)
	if m == null or idx >= m.sprites.size():
		return
	var s: AfFile.AfSprite = m.sprites[idx]
	var key: String = "%d/%d" % [anim, idx]
	if not tex_cache.has(key):
		tex_cache[key] = PalTex.make(s.pixels, s.w, s.h, pal, 0)
	draw_texture(tex_cache[key], PalTex.sprite_pos(s, 0, 0))


func _draw() -> void:
	if HoloUi.hd:
		_draw_hd()
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	var sc: float = minf(size.x / BASE.x, size.y / BASE.y)
	draw_set_transform((size - BASE * sc) * 0.5, 0.0, Vector2(sc, sc))
	if bk != null:
		if not tex_cache.has("bg"):
			tex_cache["bg"] = bk.background_texture(pal)
		draw_texture(tex_cache["bg"], Vector2.ZERO)
		if champion and screen >= 2:
			_draw_obj(4, 1)
	# text box (menu_transparent_bg + newsroom background) at 20,131 280x55
	draw_rect(Rect2(20, 131, 280, 55), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(20.5, 131.5, 279, 54), pal[0xA6] if pal.size() > 0xA6 else Color.GREEN, false, 1.0)
	PalTex.draw_text(self, font, Rect2(21, 132, 278, 53), text, pal[NEWS_TEXT_COLOR])
	if dialog_visible:
		UiKit.draw_dialog(self, font, pal, Vector2(72, 60), OmfLanguage.get_text(213, "CONTINUE?"), dialog_yes)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---- HD green holo layout (HoloUi; F4 / --menu-2d = original NEWSROOM.BK screen) ----------

var _yes_rect: Rect2
var _no_rect: Rect2


func _hd_mouse(event: InputEvent) -> bool:
	var pos: Vector2
	var click: bool = false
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
	if dialog_visible:
		for k: int in 2:
			var r: Rect2 = _yes_rect if k == 0 else _no_rect
			if r.has_point(pos):
				if dialog_yes != (k == 0):
					dialog_yes = k == 0
					Sfx.play_simple(19)
					queue_redraw()
				if click:
					Sfx.play_simple(20)
					_continue_clicked(dialog_yes)
				return true
		return click
	if click:
		var ev: InputEventAction = InputEventAction.new()
		ev.action = "ui_accept"
		ev.pressed = true
		_unhandled_input(ev)
		return true
	return false


func _hd_portrait(p: int) -> Texture2D:
	if TournamentRun.active:
		return PilotPortraits.for_tournament(TournamentRun.fight_pilot(p), p == 0)
	return PilotPortraits.get_tex(MatchSetup.pilot_ids[p], "vs")


func _draw_hd() -> void:
	var s: float = HoloUi.scale(size)
	var t: float = Time.get_ticks_msec() / 1000.0
	HoloUi.backdrop(self, size, t)
	HoloUi.header(self, size, s, "WAR NEWS NETWORK", "LIVE // TOURNAMENT REPORT" if TournamentRun.active else "LIVE // FIGHT REPORT")
	var top: float = 96 * s
	var bottom: float = size.y - 72 * s
	var sw: float = 600 * s
	var sr: Rect2 = Rect2(size.x * 0.5 - sw * 0.5, top + 10 * s, sw, sw * 200.0 / 320.0 * 0.7)
	HoloUi.panel(self, sr.grow(8 * s), s, "ON AIR", HoloUi.AMBER)
	if bk != null:
		if not tex_cache.has("bg"):
			tex_cache["bg"] = bk.background_texture(pal)
		var bt: Texture2D = tex_cache["bg"]
		# studio picture, top 70 % of the 320x200 background (text box area cropped)
		draw_texture_rect_region(bt, sr, Rect2(0, 0, 320, 140))
	var pw: float = 220 * s
	var winner: int = 0 if won else 1
	for p: int in 2:
		var left: bool = p == 0
		var r: Rect2 = Rect2(40 * s if left else size.x - 40 * s - pw, top + 30 * s, pw, pw * 56.0 / 64.0)
		var col: Color = HoloUi.P1 if left else HoloUi.P2
		HoloUi.portrait(self, _hd_portrait(p), r, s, not left, col if p == winner else HoloUi.GREEN_DIM, t)
		HoloUi.text(self, Vector2(r.position.x, r.end.y + 26 * s), names[p], int(18 * s), col, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		HoloUi.text(self, Vector2(r.position.x, r.end.y + 48 * s), "WINNER" if p == winner else "DEFEATED", int(13 * s),
				HoloUi.AMBER if p == winner else HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var tr: Rect2 = Rect2(40 * s, sr.end.y + 30 * s, size.x - 80 * s, bottom - sr.end.y - 40 * s)
	HoloUi.panel(self, tr, s, "BREAKING NEWS")
	HoloUi.paragraph(self, Rect2(tr.position.x + 24 * s, tr.position.y + 22 * s, tr.size.x - 48 * s, tr.size.y - 30 * s), text, int(17 * s), HoloUi.GREEN)
	HoloUi.hint_bar(self, size, s, [["PUNCH", "CONTINUE"], ["F4", "2D"]] if not dialog_visible else [["\u2190\u2192", "MOVE"], ["PUNCH", "SELECT"]])
	if dialog_visible:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
		var dr: Rect2 = Rect2(size.x * 0.5 - 240 * s, size.y * 0.5 - 90 * s, 480 * s, 180 * s)
		HoloUi.panel(self, dr, s, "ARCADE", HoloUi.AMBER)
		HoloUi.text(self, Vector2(dr.position.x, dr.position.y + 64 * s), OmfLanguage.get_text(213, "CONTINUE?").strip_edges(), int(26 * s), HoloUi.GREEN, HORIZONTAL_ALIGNMENT_CENTER, dr.size.x)
		_yes_rect = Rect2(dr.position.x + 60 * s, dr.end.y - 70 * s, 160 * s, 44 * s)
		_no_rect = Rect2(dr.end.x - 220 * s, dr.end.y - 70 * s, 160 * s, 44 * s)
		for k: int in 2:
			var r2: Rect2 = _yes_rect if k == 0 else _no_rect
			var sel: bool = dialog_yes == (k == 0)
			if sel:
				HoloUi.highlight(self, r2, s, t)
			else:
				MenuHud.glow_line(self, MenuHud.cut_rect(r2, 7 * s), HoloUi.GREEN_DIM, 1.0)
			HoloUi.text(self, Vector2(r2.position.x, r2.position.y + 30 * s), OmfLanguage.get_text(229 - k, ["YES", "NO"][k]).strip_edges(), int(18 * s),
					HoloUi.TEXT_DARK if sel else HoloUi.GREEN, HORIZONTAL_ALIGNMENT_CENTER, r2.size.x)
