## VS screen (VS.BK). Logical port of OpenOMF src/game/scenes/vs.c (MIT, (C) OpenOMF
## Project): left half of the background mirrored to the right, both HARs (anim 5, sprite =
## har id), pilot portraits (anim 4), "P1 VS. P2" title, 2-player arena selection (anim 3
## sprite, ENGLISH.DAT names 56+/descriptions 66+, left/right to change), 1-player insults
## (749 + 11*p1 + p2 / 870 + 11*p2 + p1). Punch or kick starts the fight.
## Not ported: scientist/welder/gantry ambient animations, tournament plug report.
extends Control

const A = preload("res://src/simulation/arena_const.gd")
const BASE: Vector2 = Vector2(320, 200)
const MELEE_SCENE: String = "res://scenes/modes/melee_select.tscn"
const ARENA_SCENE: String = "res://scenes/modes/versus_proto.tscn"
const LOCAL_UI: String = "res://assets/ui/unlicensed/"
const COLOR_YELLOW: int = 0xCF
const COLOR_GREEN: int = 0xA7
const Prefight = preload("res://src/modes/prefight_lines.gd")
const TYPE_CPS: float = 45.0 # pre-fight text typing speed (chars/s), like the newsroom

var bk: BkFile
var pal: PackedColorArray
var small_font: OmfBitmapFont
var tex_cache: Dictionary = {}
var two_players: bool = false # two human-chosen sides + arena choice (VERSUS MODE, TRAINING MODE)
var training: bool = false
static var _cpu_arena: int = 0
var photo_tex: Array = [null, null]
var photo_sprite: Array = [{}, {}]
var _lines: Array = ["", ""] # pre-fight exchange: P1 taunt, P2 reply
var _lines_t0: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	InputSetup.ensure()
	if "--melee-2p" in OS.get_cmdline_user_args():
		MatchSetup.mode = MatchSetup.MODE_TWO_PLAYERS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--vs-pilots="): # dev: open VS directly with pilot ids, e.g. 21,0
			var ps: PackedStringArray = a.get_slice("=", 1).split(",")
			MatchSetup.pilot_ids = [ps[0].to_int(), ps[ps.size() - 1].to_int()]
	training = MatchSetup.mode == MatchSetup.MODE_TRAINING
	two_players = MatchSetup.mode == MatchSetup.MODE_TWO_PLAYERS or training
	small_font = OmfBitmapFont.load_font(LOCAL_UI + "fonts/charsmal.png", 6)
	bk = BkFile.load_path(OriginalData.find("VS.BK"))
	if bk == null or bk.palettes.is_empty():
		return
	pal = bk.palettes[0].duplicate()
	var altpal: PackedColorArray = SpriteCache.load_altpal()
	if altpal.size() == 256:
		for p: int in 2:
			var info: Array = MatchSetup.pilot_info(MatchSetup.pilot_ids[p])
			var by_dst: Array = [info[5], info[4], info[3]]
			var pc: Array = MatchSetup.pilot(p).get("colors", [])
			if pc.size() == 3:
				by_dst = [pc[2], pc[1], pc[0]]
			for dst: int in 3:
				for k: int in 16:
					pal[p * 48 + dst * 16 + k] = altpal[int(by_dst[dst]) * 16 + k]
		pal[0] = Color.BLACK
	# mirror the left half of the background onto the right (surface_sub SUB_METHOD_MIRROR)
	for y: int in bk.height:
		for x: int in 160:
			bk.background[y * bk.width + 319 - x] = bk.background[y * bk.width + x]
	if TournamentRun.active:
		_load_tournament_photos()
	elif two_players:
		MatchSetup.arena = 0
	else:
		# 1 player mode cycles through the arenas
		MatchSetup.arena = _cpu_arena
		_cpu_arena = (_cpu_arena + 1) % 5
		if MatchSetup.pilot_ids[1] == MatchSetup.PILOT_KREISSACK:
			MatchSetup.arena = 0
	_pick_lines()
	_set_hd(HoloUi.is_hd())


func _pick_lines() -> void:
	var a: int = int(MatchSetup.pilot(0).get("pilot_id", MatchSetup.pilot_ids[0]))
	var b: int = int(MatchSetup.pilot(1).get("pilot_id", MatchSetup.pilot_ids[1]))
	var seed_value: int = int(Time.get_ticks_usec())
	if TournamentRun.active:
		# player is a custom pilot (generic taunt); opponent by name (2097 TRN quotes don't fit 2100)
		_lines = Prefight.pick("", Prefight.slug_of(_hd_name(1)), seed_value)
	else:
		_lines = Prefight.for_pilots(a, b, seed_value)
	_lines_t0 = Time.get_ticks_msec() / 1000.0


## Typed-out exchange: P1 line (left, P1 colour) then the reply (right, P2 colour).
func _draw_exchange(r: Rect2, s: float, t: float) -> void:
	var px: int = int(15 * s)
	var n: float = (t - _lines_t0) * TYPE_CPS
	var l0: String = String(_lines[0])
	var l1: String = String(_lines[1])
	var c0: int = clampi(int(n), 0, l0.length())
	var c1: int = clampi(int(n - l0.length() - TYPE_CPS * 0.4), 0, l1.length())
	var half: float = r.size.y * 0.5
	var lab: int = int(12 * s)
	HoloUi.text(self, Vector2(r.position.x, r.position.y + lab), _hd_name(0).to_upper(), lab, HoloUi.P1)
	HoloUi.paragraph(self, Rect2(r.position.x, r.position.y + lab + 2 * s, r.size.x * 0.8, half - lab), l0.substr(0, c0), px, HoloUi.P1)
	if c1 > 0 or c0 >= l0.length():
		var y1: float = r.position.y + half
		HoloUi.text(self, Vector2(r.position.x, y1 + lab), _hd_name(1).to_upper(), lab, HoloUi.P2, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x)
		HoloUi.paragraph(self, Rect2(r.position.x + r.size.x * 0.2, y1 + lab + 2 * s, r.size.x * 0.8, half - lab), l1.substr(0, c1), px, HoloUi.P2, HORIZONTAL_ALIGNMENT_RIGHT)


func _unhandled_input(event: InputEvent) -> void:
	if HoloUi.toggle_event(event):
		_set_hd(HoloUi.hd)
		return
	if HoloUi.hd and _hd_mouse(event):
		return
	if event.is_action_pressed("ui_cancel"):
		# vs.c: tournament match cancelled -> mechlab; running arcade campaign -> menu (quit dialog not ported)
		if TournamentRun.active:
			get_tree().change_scene_to_file("res://scenes/tournament/mechlab.tscn")
		elif ArcadeRun.active and ArcadeRun.sp_wins[0] != 0:
			ArcadeRun.stop()
			get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
		else:
			get_tree().change_scene_to_file(MELEE_SCENE)
		return
	if bk == null:
		if event.is_action_pressed("ui_accept"):
			_fight()
		return
	var pa: Array = InputSetup.event_action(event)
	if pa.is_empty():
		return
	var act: int = pa[1]
	if (act & (A.ACT_PUNCH | A.ACT_KICK)) != 0:
		_fight()
	elif act == A.ACT_UP or act == A.ACT_LEFT:
		MatchSetup.arena = (MatchSetup.arena + 4) % 5
	elif act == A.ACT_DOWN or act == A.ACT_RIGHT:
		MatchSetup.arena = (MatchSetup.arena + 1) % 5
	queue_redraw()


func _fight() -> void:
	MatchSetup.start_fight = true
	get_tree().change_scene_to_file(ARENA_SCENE)


func _sprite(anim: int, idx: int) -> AfFile.AfSprite:
	var m: AfFile.AfMove = bk.anims.get(anim)
	if m == null or idx < 0 or idx >= m.sprites.size():
		return null
	return m.sprites[idx]


func _draw_obj(anim: int, idx: int, ox: int, oy: int, face_left: bool = false, offset: int = 0, limit: int = 255) -> void:
	var s: AfFile.AfSprite = _sprite(anim, idx)
	if s == null:
		return
	var key: String = "%d/%d/%s/%d" % [anim, idx, face_left, offset]
	if not tex_cache.has(key):
		tex_cache[key] = PalTex.make(s.pixels, s.w, s.h, pal, 0, offset, limit, face_left)
	var t: ImageTexture = tex_cache[key]
	if t != null:
		draw_texture(t, PalTex.sprite_pos(s, ox, oy, face_left))


func _draw() -> void:
	if HoloUi.hd:
		_draw_hd()
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	var sc: float = minf(size.x / BASE.x, size.y / BASE.y)
	draw_set_transform((size - BASE * sc) * 0.5, 0.0, Vector2(sc, sc))
	if bk == null:
		var df: Font = ThemeDB.fallback_font
		draw_string(df, Vector2(40, 100), "VS.BK MISSING - ENTER: FIGHT", HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if not tex_cache.has("bg"):
		tex_cache["bg"] = bk.background_texture(pal)
	draw_texture(tex_cache["bg"], Vector2.ZERO)
	var p1: Dictionary = MatchSetup.pilot(0)
	var p2: Dictionary = MatchSetup.pilot(1)
	_draw_obj(5, MatchSetup.har_ids[0], 160, 0)
	_draw_obj(5, MatchSetup.har_ids[1], 160, 0, true, 48, 96)
	var n1: String
	var n2: String
	if TournamentRun.active:
		for p: int in 2:
			var np: Texture2D = PilotPortraits.for_tournament(TournamentRun.fight_pilot(p), p == 0)
			if np != null:
				PilotPortraits.draw_fill(self, np, Rect2(0 if p == 0 else 320 - 64, 200 - 56, 64, 56), PackedVector2Array(), p == 1)
			elif photo_tex[p] != null:
				var ph: Dictionary = photo_sprite[p]
				var pos: Vector2 = Vector2(-10 + int(ph.x), 150 + int(ph.y)) if p == 0 else Vector2(330 - int(ph.x) - int(ph.w), 150 + int(ph.y))
				# portraits stand on the bottom edge like the anim 4 sprites
				pos.y = 200 - int(ph.h)
				pos.x = 0 if p == 0 else 320 - int(ph.w)
				draw_texture_rect(photo_tex[p], Rect2(pos, Vector2(int(ph.w), int(ph.h))), false)
		n1 = String(p1.name).strip_edges()
		n2 = String(p2.name).strip_edges()
	else:
		for p: int in 2:
			var pid: int = p1.pilot_id if p == 0 else p2.pilot_id
			var t: Texture2D = PilotPortraits.get_tex(pid, "vs")
			if t != null:
				# Bust standing on the bottom corner, like the anim 4 sprites.
				var r: Rect2 = Rect2(0 if p == 0 else 320 - 64, 200 - 56, 64, 56)
				PilotPortraits.draw_fill(self, t, r, PackedVector2Array(), p == 1)
			elif p == 0:
				_draw_obj(4, p1.pilot_id, -10, 150)
			else:
				_draw_obj(4, p2.pilot_id, 330, 150, true)
		n1 = MatchSetup.pilot_name(int(p1.pilot_id))
		n2 = MatchSetup.pilot_name(int(p2.pilot_id))
	PalTex.draw_text(self, small_font, Rect2(0, 3, 320, 6), "%s VS. %s" % [n1, n2], pal[COLOR_YELLOW], pal[202], Vector2(1, 1), 1, 0)
	if TournamentRun.active:
		# tournament insult: the opponent's first quote at (100,145), 150 wide
		var q: Array = p2.get("quotes", [])
		if not q.is_empty():
			PalTex.draw_text(self, small_font, Rect2(100, 145, 150, 60), String(q[0]), pal[COLOR_YELLOW])
	elif two_players:
		_menu_bg(Rect2(55, 150, 211, 50))
		_draw_obj(3, MatchSetup.arena, 59, 155)
		PalTex.draw_text(self, small_font, Rect2(56 + 72, 152, 211 - 74, 6),
				OmfLanguage.get_text(56 + MatchSetup.arena, "ARENA %d" % MatchSetup.arena), pal[COLOR_GREEN])
		PalTex.draw_text(self, small_font, Rect2(56 + 72, 153, 211 - 74, 50),
				OmfLanguage.get_text(66 + MatchSetup.arena), pal[COLOR_GREEN])
	else:
		PalTex.draw_text(self, small_font, Rect2(77, 150, 150, 30),
				MatchSetup.vs_quote(749, int(p1.pilot_id), int(p2.pilot_id)), pal[COLOR_YELLOW])
		PalTex.draw_text(self, small_font, Rect2(110, 170, 150, 30),
				MatchSetup.vs_quote(870, int(p2.pilot_id), int(p1.pilot_id)), pal[COLOR_YELLOW])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _menu_bg(r: Rect2) -> void:
	var w: int = int(r.size.x)
	var h: int = int(r.size.y)
	var o: Vector2 = r.position
	for x: int in range(5, w, 5):
		draw_rect(Rect2(o.x + x, o.y, 1, h), pal[172])
	for y: int in range(4, h, 5):
		draw_rect(Rect2(o.x, o.y + y, w, 1), pal[172])
	draw_rect(Rect2(o.x + 1.5, o.y + 1.5, w - 3, h - 3), pal[162], false, 1.0)
	draw_rect(Rect2(o.x + 0.5, o.y + 0.5, w - 2, h - 2), pal[164], false, 1.0)


## Tournament: pilot photos from PLAYERS.PIC / the tournament PIC (photo palette in 0..47).
func _load_tournament_photos() -> void:
	for p: int in 2:
		var pd: Dictionary = TournamentRun.fight_pilot(p)
		var ph: Dictionary = TournamentRun.photo_for(pd, p == 0)
		if ph.is_empty() or (ph.sprite.pixels as PackedByteArray).is_empty():
			continue
		var ppal: PackedColorArray = pal.duplicate()
		for i: int in 48:
			ppal[i] = ph.pal[i]
		photo_sprite[p] = ph.sprite
		photo_tex[p] = PalTex.make(ph.sprite.pixels, ph.sprite.w, ph.sprite.h, ppal, 0, 0, 255, p == 1)


# ---- HD green holo layout (HoloUi; F4 / --menu-2d = original VS.BK screen) ----------------

var _stages: Array = []
var _btn: Dictionary = {} # name -> Rect2 of the last HD draw


func _set_hd(on: bool) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if on else CanvasItem.TEXTURE_FILTER_NEAREST
	if on and _stages.is_empty():
		for p: int in 2:
			var st: HarStage3D = HarStage3D.new()
			add_child(st)
			_stages.append(st)
			var pc: Array = MatchSetup.pilot(p).get("colors", [])
			if pc.size() != 3:
				var info: Array = MatchSetup.pilot_info(MatchSetup.pilot_ids[p])
				pc = [info[3], info[4], info[5]]
			st.set_har(MatchSetup.har_ids[p], pc, p == 1)
	elif not on:
		for st: HarStage3D in _stages:
			st.queue_free()
		_stages.clear()
	set_process(on)
	queue_redraw()


func _process(_d: float) -> void:
	queue_redraw()


func _hd_mouse(event: InputEvent) -> bool:
	var pos: Vector2
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pos = (event as InputEventMouseButton).position
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		pos = (event as InputEventScreenTouch).position
	else:
		return false
	for k: String in _btn:
		if (_btn[k] as Rect2).has_point(pos):
			match k:
				"prev":
					Sfx.play_simple(19)
					MatchSetup.arena = (MatchSetup.arena + 4) % 5
				"next":
					Sfx.play_simple(19)
					MatchSetup.arena = (MatchSetup.arena + 1) % 5
				"fight":
					Sfx.play_simple(20)
					_fight()
			queue_redraw()
			return true
	return false


func _mode_title() -> String:
	return "TRAINING MODE" if training else ("VERSUS MODE" if two_players else "ARCADE MODE")


func _hd_name(p: int) -> String:
	var pd: Dictionary = MatchSetup.pilot(p)
	if TournamentRun.active:
		return String(pd.name).strip_edges()
	return MatchSetup.pilot_name(int(pd.pilot_id))


func _draw_hd() -> void:
	var s: float = HoloUi.scale(size)
	var t: float = Time.get_ticks_msec() / 1000.0
	HoloUi.backdrop(self, size, t)
	_btn.clear()
	var mode: String = "TOURNAMENT" if TournamentRun.active else _mode_title()
	HoloUi.header(self, size, s, "VERSUS", mode)
	var top: float = 96 * s
	var col_w: float = 400 * s
	var bottom: float = size.y - HoloUi.edge(size) - 40 * s
	for p: int in 2:
		var left: bool = p == 0
		var pcol: Color = HoloUi.P1 if left else HoloUi.P2
		var x0: float = HoloUi.edge(size) if left else size.x - HoloUi.edge(size) - col_w
		var rect: Rect2 = Rect2(x0, top, col_w, bottom - top - 140 * s)
		HoloUi.panel(self, rect, s, ("DUMMY" if training and not left else "PLAYER %d" % (p + 1)) if (two_players or left) else "OPPONENT", pcol)
		# 3D HAR fills the panel; portrait card in the lower outer corner
		if p < _stages.size():
			var hr: Rect2 = Rect2(rect.position.x, rect.position.y + 4 * s, rect.size.x, rect.size.y - 30 * s)
			var w: float = hr.size.y * 640.0 / 720.0
			var hx: float = hr.position.x + hr.size.x * (0.62 if left else 0.38) - w * 0.5
			draw_texture_rect((_stages[p] as HarStage3D).get_texture(), Rect2(hx, hr.position.y, w, hr.size.y), false)
		var tex: Texture2D
		if TournamentRun.active:
			tex = PilotPortraits.for_tournament(TournamentRun.fight_pilot(p), left)
		else:
			tex = PilotPortraits.get_tex(int(MatchSetup.pilot(p).pilot_id), "vs")
		var pw: float = 170 * s
		var pr: Rect2 = Rect2(rect.position.x + 16 * s if left else rect.end.x - 16 * s - pw, rect.position.y + 24 * s, pw, pw * 56.0 / 64.0)
		HoloUi.portrait(self, tex, pr, s, not left, pcol, t)
		var al: int = HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT
		var tx: float = rect.position.x + 18 * s
		HoloUi.text(self, Vector2(tx, rect.end.y - 46 * s), _hd_name(p), int(24 * s), pcol, al, rect.size.x - 36 * s)
		var hn: String = MatchSetup.HAR_NAMES[clampi(MatchSetup.har_ids[p], 0, MatchSetup.HAR_NAMES.size() - 1)]
		HoloUi.text(self, Vector2(tx, rect.end.y - 20 * s), hn, int(16 * s), HoloUi.GREEN_DIM, al, rect.size.x - 36 * s)
	var mid_x: float = HoloUi.edge(size) + col_w
	var mid_w: float = size.x - 2 * mid_x
	var pulse: float = 0.8 + 0.2 * sin(t * 4.0)
	HoloUi.text(self, Vector2(mid_x, top + 170 * s), "VS", int(72 * s), HoloUi.dim(HoloUi.AMBER, pulse), HORIZONTAL_ALIGNMENT_CENTER, mid_w)
	HoloUi.text(self, Vector2(mid_x, top + 210 * s), "%s  //  %s" % [_hd_name(0), _hd_name(1)], int(14 * s), HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_CENTER, mid_w)
	# bottom panel: arena choice (2P) / taunts (1P) / quote (tournament)
	var br: Rect2 = Rect2(40 * s, bottom - 120 * s, size.x - 80 * s, 110 * s)
	var p1: Dictionary = MatchSetup.pilot(0)
	var p2: Dictionary = MatchSetup.pilot(1)
	var inner: Rect2 = Rect2(br.position.x + 24 * s, br.position.y + 14 * s, br.size.x - 48 * s, br.size.y - 20 * s)
	if TournamentRun.active:
		HoloUi.panel(self, br, s, "PRE-FIGHT", HoloUi.P2)
		_draw_exchange(inner, s, t)
	elif two_players:
		HoloUi.panel(self, br, s, "ARENA")
		var a: int = MatchSetup.arena
		var pv: Rect2 = Rect2(br.position.x + 70 * s, br.position.y + 14 * s, 128 * s, 82 * s)
		var sp: AfFile.AfSprite = _sprite(3, a) if bk != null else null
		if sp != null:
			var key: String = "hdarena/%d" % a
			if not tex_cache.has(key):
				tex_cache[key] = PalTex.make(sp.pixels, sp.w, sp.h, pal, 0)
			draw_texture_rect(tex_cache[key], pv, false)
		MenuHud.glow_line(self, MenuHud.cut_rect(pv, 6 * s), HoloUi.GREEN, 1.0)
		var prev: Rect2 = Rect2(br.position.x + 16 * s, br.position.y + 34 * s, 40 * s, 42 * s)
		var next: Rect2 = Rect2(br.end.x - 56 * s, br.position.y + 34 * s, 40 * s, 42 * s)
		for r: Rect2 in [prev, next]:
			HoloUi.highlight(self, r, s, t)
		HoloUi.text(self, Vector2(prev.position.x, prev.position.y + 30 * s), "<", int(26 * s), HoloUi.TEXT_DARK, HORIZONTAL_ALIGNMENT_CENTER, prev.size.x)
		HoloUi.text(self, Vector2(next.position.x, next.position.y + 30 * s), ">", int(26 * s), HoloUi.TEXT_DARK, HORIZONTAL_ALIGNMENT_CENTER, next.size.x)
		_btn["prev"] = prev
		_btn["next"] = next
		var tx2: float = pv.end.x + 20 * s
		HoloUi.text(self, Vector2(tx2, br.position.y + 34 * s), OmfLanguage.get_text(56 + a, "ARENA %d" % a).strip_edges(), int(20 * s), HoloUi.GREEN)
		HoloUi.text(self, Vector2(0, br.position.y + 34 * s), "%d / 5" % (a + 1), int(14 * s), HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_RIGHT, next.position.x - 16 * s)
		HoloUi.paragraph(self, Rect2(tx2, br.position.y + 42 * s, next.position.x - tx2 - 20 * s, br.size.y - 48 * s), OmfLanguage.get_text(66 + a), int(13 * s), HoloUi.GREEN)
	else:
		HoloUi.panel(self, br, s, "PRE-FIGHT")
		_draw_exchange(inner, s, t)
	var fb: Rect2 = Rect2(size.x * 0.5 - 110 * s, top + 250 * s, 220 * s, 44 * s)
	HoloUi.highlight(self, fb, s, t)
	HoloUi.text(self, Vector2(fb.position.x, fb.position.y + 30 * s), "FIGHT", int(22 * s), HoloUi.TEXT_DARK, HORIZONTAL_ALIGNMENT_CENTER, fb.size.x)
	_btn["fight"] = fb
	if two_players and not TournamentRun.active:
		# the bottom panel holds the arena choice: exchange goes under the FIGHT button
		var er: Rect2 = Rect2(mid_x - 40 * s, fb.end.y + 12 * s, mid_w + 80 * s, br.position.y - fb.end.y - 20 * s)
		if er.size.y > 60 * s:
			_draw_exchange(er, s, t)
	var hints: Array = [["PUNCH", "FIGHT"], ["ESC", "BACK"]]
	if OS.is_debug_build():
		hints.append(["F4", "2D"]) # dev only: OMF:2100 exposes no 2D option
	if two_players and not TournamentRun.active:
		hints.push_front(["\u2190\u2192", "ARENA"])
	HoloUi.hint_bar(self, size, s, hints)
