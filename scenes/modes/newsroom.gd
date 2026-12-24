## Newsroom after a single-player / tournament fight (NEWSROOM.BK). Logical port of OpenOMF
## src/game/scenes/newsroom.c (MIT, (C) OpenOMF Project): news text chosen by winner and the
## winner's remaining health (ENGLISH.DAT 87 + news_id + min(screen, 1)), ~1..~11 substitutions
## (names, HARs, pronouns 81.., arena "Stadium"), capitalisation fixup, two screens, then
## the next opponent (Arcade) / back to the mechlab (Tournament), or the CONTINUE? dialog (213)
## after an arcade loss. Fight screen captures (MatchSetup.screencaps, taken by versus_proto) at
## (165,15) 140x100: screen 0 = winner's victory pose, then the KO blow. Not ported: music cue.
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
# HD owner-art newsroom (assets/ui/news, tools/conversion/build_news_art.py): studio set, the
# fight capture in its TV, the anchor with random blinks and a rough per-letter lip-sync while
# the news text is revealed (presentation only; 2D path shows the whole text at once).
const NEWS_DIR: String = "res://assets/ui/news/"
const REVEAL_CPS: float = 18.0
const PAUSE_STOP: float = 0.28 # . ! ?
const PAUSE_COMMA: float = 0.14 # , ; :
const BLINK_SEQ: Array = [1, 2, 2, 3] # eye patches: 0 open, 1 narrow, 2 closed, 3 narrow
const BLINK_STEP: float = 0.045
var news_meta: Dictionary = {}
var news_tex: Dictionary = {}
var reveal: float = 0.0 # characters of `text` shown (HD)
var _hold: float = 0.0
var _blink_t: float = 2.0
var _blink_i: int = -1
var _blink_acc: float = 0.0
var _blink_every: float = 0.0 # dev: fixed blink interval (--news-blink=S)
var mouth: int = 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	InputSetup.ensure()
	UiKit.play_music(self, "res://assets/audio/unlicensed/menu_theme.ogg") # owner: main theme after the fight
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
	_load_news_art()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--news-blink="):
			_blink_every = maxf(0.2, a.get_slice("=", 1).to_float())
	_blink_t = _blink_every if _blink_every > 0.0 else 1.0 + randf() * 2.0


func _load_news_art() -> void:
	var f: FileAccess = FileAccess.open(NEWS_DIR + "news_art.json", FileAccess.READ)
	if f == null:
		return
	var m: Variant = JSON.parse_string(f.get_as_text())
	if not m is Dictionary:
		return
	news_meta = m
	for k: String in ["set", "reporter"]:
		news_tex[k] = load(NEWS_DIR + k + ".webp")
	for i: int in (news_meta.get("eye_names", []) as Array).size():
		news_tex["eyes_%d" % i] = load(NEWS_DIR + "eyes_%d.webp" % i)
	for i: int in 12:
		news_tex["mouth_%d" % i] = load(NEWS_DIR + "mouth_%d.webp" % i)


## Rough viseme for one letter (mouth shape ids documented in build_news_art.py / news_art.json).
func _viseme(ch: String) -> int:
	var v: Dictionary = news_meta.get("visemes", {})
	var c: String = ch.to_upper()
	if c == "A": return int(v.get("A", 4))
	if c == "E": return int(v.get("E", 7))
	if c == "I" or c == "Y": return int(v.get("I", 8))
	if c == "O": return int(v.get("O", 5))
	if c == "U" or c == "W" or c == "R": return int(v.get("U", 5))
	if c in ["M", "B", "P"]: return int(v.get("MBP", 11))
	if c in ["F", "V"]: return int(v.get("FV", 9))
	if c in ["L", "T", "D", "N", "S", "Z", "C", "J"]: return int(v.get("LTDNS", 1))
	if c >= "A" and c <= "Z" or c >= "0" and c <= "9": return int(v.get("other", 2))
	return int(v.get("rest", 0))


func _process(delta: float) -> void:
	if not HoloUi.hd or news_meta.is_empty():
		return
	var n: int = text.length()
	if reveal < n:
		if _hold > 0.0:
			_hold -= delta
		else:
			var before: int = int(reveal)
			reveal = minf(reveal + delta * REVEAL_CPS, n)
			var now: int = int(reveal)
			if now > before:
				var ch: String = text[now - 1]
				mouth = _viseme(ch)
				if ch in [".", "!", "?"]:
					_hold = PAUSE_STOP
				elif ch in [",", ";", ":"]:
					_hold = PAUSE_COMMA
	else:
		mouth = 0 # closed when the text is fully shown
	_blink_t -= delta
	if _blink_i < 0 and _blink_t <= 0.0:
		_blink_i = 0
		_blink_acc = 0.0
	if _blink_i >= 0:
		_blink_acc += delta
		if _blink_acc >= BLINK_STEP:
			_blink_acc = 0.0
			_blink_i += 1
			if _blink_i >= BLINK_SEQ.size():
				_blink_i = -1
				_blink_t = _blink_every if _blink_every > 0.0 else 2.0 + randf() * 3.5
	queue_redraw()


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
	reveal = 0.0
	_hold = 0.0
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
	if (esc or accept) and HoloUi.hd and not news_meta.is_empty() and reveal < text.length():
		reveal = text.length() # first press shows the whole text
		queue_redraw()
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


const CAP_RECT: Rect2 = Rect2(165, 15, 140, 100)

## newsroom_overlay_render: screen 0 shows SCREENCAP_POSE, later screens SCREENCAP_BLOW; falls back
## to the other capture, then to the fight's arena background.
func _screencap() -> Texture2D:
	var caps: Array = MatchSetup.screencaps
	var want: int = 1 if screen == 0 else 0
	if caps.size() == 2:
		if caps[want] != null:
			return caps[want]
		if caps[1 - want] != null:
			return caps[1 - want]
	if not tex_cache.has("arena"):
		var abk: BkFile = BkFile.load_path(OriginalData.find("ARENA%d.BK" % MatchSetup.arena))
		tex_cache["arena"] = abk.background_texture(abk.palettes[0]) if abk != null and not abk.palettes.is_empty() else null
	return tex_cache["arena"]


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
		var cap: Texture2D = _screencap()
		if cap != null:
			_draw_cover(cap, CAP_RECT)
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


## Original NEWSROOM.BK layout: studio picture full screen, news text box (20,131,280,55),
## CONTINUE? dialog at (72,60) 176x60 with YES/NO halves; boxes redrawn as green holo panels.
func _draw_hd() -> void:
	var L: HoloLayout = HoloLayout.new(self, size, font)
	HoloUi.backdrop(self, size, L.t)
	if not news_meta.is_empty() and news_tex.get("set") != null:
		_draw_studio()
	elif bk != null:
		if not tex_cache.has("bg"):
			tex_cache["bg"] = bk.background_texture(pal)
		draw_texture_rect(tex_cache["bg"], L.cover(), false, Color(0.85, 0.95, 0.9, 1.0))
		var cap: Texture2D = _screencap()
		if cap != null:
			_draw_cover(cap, L.rc(CAP_RECT)) # inside the BK TV frame (cover-mapped room)
	if bk != null and champion and screen >= 2:
		var m: AfFile.AfMove = bk.anims.get(4)
		if m != null and m.sprites.size() > 1:
			var sp: AfFile.AfSprite = m.sprites[1]
			if not tex_cache.has("4/1"):
				tex_cache["4/1"] = PalTex.make(sp.pixels, sp.w, sp.h, pal, 0)
			draw_texture_rect(tex_cache["4/1"], L.rc(Rect2(PalTex.sprite_pos(sp, 0, 0), Vector2(sp.w, sp.h))), false)
	var shown: String = text if news_meta.is_empty() else text.substr(0, int(reveal))
	# owner: lower-third bar at the bottom edge, leaving the anchor's face and collar visible
	var tb: Rect2 = Rect2(20, 131, 280, 55) if news_meta.is_empty() else Rect2(10, 148, 300, 50) # up to 6 lines, below the chin
	L.panel(tb, HoloUi.GREEN, Color(0.0, 0.05, 0.04, 0.82), 4.0)
	L.text_box(tb.grow(-1), text, HoloUi.GREEN, 1, 1, shown.length())
	if dialog_visible:
		var at: Vector2 = Vector2(72, 60)
		var w: float = 320 - 2 * at.x
		L.panel(Rect2(at, Vector2(w, 60)), HoloUi.AMBER, Color(0.02, 0.05, 0.03, 0.95), 5.0)
		L.text_box(Rect2(at.x + 2, at.y + 4, w - 4, 36), OmfLanguage.get_text(213, "CONTINUE?"), HoloUi.GREEN)
		for k: int in 2:
			var lr: Rect2 = Rect2(at.x + 10 + k * w / 2, at.y + 41, w / 2 - 20, 12)
			var sel: bool = dialog_yes == (k == 0)
			L.button(lr, OmfLanguage.get_text(229 - k, ["YES", "NO"][k]).strip_edges(), sel, true)
			if k == 0:
				_yes_rect = L.r(lr)
			else:
				_no_rect = L.r(lr)


## Owner studio set scaled to cover the screen, fight capture in the set's TV screen, anchor in
## front of the desk (left, head clear of the TV and above the news panel), blink + mouth patches.
func _draw_studio() -> void:
	var ss: Vector2 = Vector2(news_meta["set_size"][0], news_meta["set_size"][1])
	var cs: float = maxf(size.x / ss.x, size.y / ss.y)
	var o: Vector2 = (size - ss * cs) * 0.5
	draw_texture_rect(news_tex["set"], Rect2(o, ss * cs), false)
	var tv: Array = news_meta["tv_rect"]
	var tvr: Rect2 = Rect2(o + Vector2(tv[0], tv[1]) * cs, Vector2(tv[2], tv[3]) * cs)
	var cap: Texture2D = _screencap()
	if cap != null:
		# owner: no black bands -> cover the TV screen, cropping the capture's top/bottom (ceiling, floor)
		var cs2: Vector2 = Vector2(cap.get_width(), cap.get_height())
		var k2: float = maxf(tvr.size.x / cs2.x, tvr.size.y / cs2.y)
		var vis: Vector2 = tvr.size / k2
		var src: Rect2 = Rect2((cs2.x - vis.x) * 0.5, (cs2.y - vis.y) * 0.5, vis.x, vis.y)
		draw_texture_rect_region(cap, tvr, src)
		var tt: float = Time.get_ticks_msec() / 1000.0
		for y: int in int(tvr.size.y / 3.0): # faint scanlines
			draw_line(Vector2(tvr.position.x, tvr.position.y + y * 3.0), Vector2(tvr.end.x, tvr.position.y + y * 3.0), Color(0, 0, 0, 0.12))
		draw_rect(tvr, Color(0.4, 0.7, 1.0, 0.05 + 0.02 * sin(tt * 3.0)))
	var rs: Vector2 = Vector2(news_meta["reporter_size"][0], news_meta["reporter_size"][1])
	var rh: float = ss.y * 0.80
	var k: float = rh / rs.y # reporter px -> set px
	var rp: Vector2 = Vector2(ss.x * 0.33 - rs.x * k * 0.5, ss.y - rh) # head centred between logo and TV
	var to_screen: Callable = func(r: Array) -> Rect2:
		return Rect2(o + (rp + Vector2(r[0], r[1]) * k) * cs, Vector2(r[2], r[3]) * k * cs)
	draw_texture_rect(news_tex["reporter"], to_screen.call([0, 0, rs.x, rs.y]), false)
	var eye: int = 0 if _blink_i < 0 else int(BLINK_SEQ[_blink_i])
	var et: Texture2D = news_tex.get("eyes_%d" % eye)
	if et != null and eye != 0: # open = the base art itself
		draw_texture_rect(et, to_screen.call(news_meta["eye_rect"]), false)
	var mt: Texture2D = news_tex.get("mouth_%d" % mouth)
	if mt != null:
		draw_texture_rect(mt, to_screen.call(news_meta["mouth_rect"]), false)


## Draws `tex` filling `dst` (centre crop, no stretching, no bands).
func _draw_cover(tex: Texture2D, dst: Rect2) -> void:
	var ts: Vector2 = Vector2(tex.get_width(), tex.get_height())
	var k: float = maxf(dst.size.x / ts.x, dst.size.y / ts.y)
	var vis: Vector2 = dst.size / k
	draw_texture_rect_region(tex, dst, Rect2((ts - vis) * 0.5, vis))
