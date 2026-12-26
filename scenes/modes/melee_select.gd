## Pilot + HAR selection (MELEE.BK). Logical port of OpenOMF src/game/scenes/melee.c
## (MIT, (C) OpenOMF Project): 5x2 cursor grid for P1 (red) / P2 (blue, violet when both on
## the same cell), pilot page with stats/bio, HAR page with idle animations, ESC back to the
## pilot page, punch selects, punch+kick undoes, 1P mode picks a random CPU pilot/HAR, the
## Nova cheat (visit all cells, press down 11 times on Katana, select Flail): kept ONLY on the
## 2D fallback (5x2 BK grid has no Nova cell); the HD HAR page lists Nova as a normal 11th cell.
## Deviations (docs/KNOWN_ISSUES.md): page fade darkens the whole screen instead of palette
## range 0..0x5F; the pilot-stat cheat and colour hotkeys are not ported.
extends Control

const A = preload("res://src/simulation/arena_const.gd")
const BASE: Vector2 = Vector2(320, 200)
const MENU_SCENE: String = "res://scenes/ui/main_menu.tscn"
const VS_SCENE: String = "res://scenes/modes/vs_screen.tscn"
const LOCAL_UI: String = "res://assets/ui/unlicensed/"
const MUSIC: String = "res://assets/audio/unlicensed/menu_theme.ogg"
const TICK_MS: float = 10.0
const FADE_TIME: int = 32
const MAX_STAT: int = 20
const TEXT_GREEN: int = 0xA6
const TEXT_SHADOW_GREEN: int = 0xA2
const TEXT_BLACK: int = 0xD1
const TEXT_SHADOW_BLACK: int = 0xD7

enum { PILOT_SELECT = 0, HAR_SELECT = 1 }

var bk: BkFile
var bk_pal: PackedColorArray
var pal: PackedColorArray
var altpal: PackedColorArray
var bg_tex: Texture2D
var small_font: OmfBitmapFont
var tex_cache: Dictionary = {}
var two_players: bool = false # two cursors (VERSUS MODE and TRAINING MODE)
var training: bool = false # TRAINING MODE: P1 keys pick the player, then the dummy
var page: int = PILOT_SELECT
var next_page: int = PILOT_SELECT
var fade_time: int = 0
var cursor: Array = [[0, 0, false], [0, 0, false]] # row, column, done
var pilot_id_a: int = MatchSetup.PILOT_CRYSTAL
var pilot_id_b: int = MatchSetup.PILOT_SHIRRO
var stats: Array = [[0, 0, 0], [0, 0, 0]]
var ticks: int = 0
var tickbase: Array[int] = [0, 0]
var har_tick: Array[int] = [0, 0]
var har_script: Array = [null, null]
var cheat_selected: Array = [[], []]
var katana_down_count: Array[int] = [0, 0]
## HD HAR page: selected HAR id per player (0..10) on the HAR_COLS grid (6 + 5 cells); the 2D
## page keeps the original 5x2 `cursor`.
const HAR_COLS: int = MatchSetup.HAR_COLS
var har_sel: Array[int] = [0, 0]
var _hd_prev: int = -1 # last HD/2D state seen by _set_hd (-1 = none yet)
var _acc: float = 0.0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## HD pilot page: 23-pilot roster (10 originals + OMF:2100 pilots) in a ROSTER_COLS grid; sel = roster index.
## The 2D original screen keeps its 5x2 cursor (new pilots are not reachable there).
const ROSTER_COLS: int = 6 # 18 pilots -> 3 full rows of 6
var roster: Array[int] = MatchSetup.roster()
var sel: Array[int] = [0, 4]


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	InputSetup.ensure()
	CodexToast.show_pending(self) # discoveries from the last match, never during a fight
	rng.randomize()
	if "--melee-2p" in OS.get_cmdline_user_args():
		MatchSetup.mode = MatchSetup.MODE_TWO_PLAYERS
	training = MatchSetup.mode == MatchSetup.MODE_TRAINING or "--training" in OS.get_cmdline_user_args()
	if training:
		MatchSetup.mode = MatchSetup.MODE_TRAINING
	two_players = MatchSetup.mode == MatchSetup.MODE_TWO_PLAYERS or training
	small_font = OmfBitmapFont.load_font(LOCAL_UI + "fonts/charsmal.png", 6)
	altpal = SpriteCache.load_altpal()
	bk = BkFile.load_path(OriginalData.find("MELEE.BK"))
	if bk == null or bk.palettes.is_empty():
		return
	bk_pal = bk.palettes[0]
	pal = bk_pal.duplicate()
	for i: int in 2:
		cheat_selected[i] = []
		cheat_selected[i].resize(11)
		cheat_selected[i].fill(0)
	for a: String in OS.get_cmdline_user_args():
		if a == "--melee-har-page":
			MatchSetup.configured = true
		elif a.begins_with("--melee-pilots="): # dev: pilot ids for --melee-har-page, e.g. 20,24
			var ids: PackedStringArray = a.get_slice("=", 1).split(",")
			for k: int in mini(2, ids.size()):
				MatchSetup.pilot_ids[k] = int(ids[k])
	for a2: String in OS.get_cmdline_user_args():
		if a2.begins_with("--melee-hars="): # dev: HAR ids for --melee-har-page, e.g. 10,10
			var hs: PackedStringArray = a2.get_slice("=", 1).split(",")
			for k: int in mini(2, hs.size()):
				MatchSetup.har_ids[k] = clampi(int(hs[k]), 0, 10)
	if MatchSetup.configured:
		page = HAR_SELECT
		pilot_id_a = MatchSetup.pilot_ids[0]
		pilot_id_b = MatchSetup.pilot_ids[1]
		_restore_cursors_to(MatchSetup.har_ids[0], MatchSetup.har_ids[1])
		har_sel = [clampi(MatchSetup.har_ids[0], 0, 10), clampi(MatchSetup.har_ids[1], 0, 10)]
		_create_grayscale_har_colors()
		_load_pilot_colors(0)
		if two_players:
			_load_pilot_colors(1)
	else:
		page = PILOT_SELECT
		_restore_cursors_to(_pilot_cursor(pilot_id_a), _pilot_cursor(pilot_id_b))
		_load_pilot_portraits_palette()
	_sync_sel()
	_load_pilot_stats(0)
	_load_pilot_stats(1)
	_update_har(0)
	if two_players:
		_update_har(1)
	_play_music()
	_set_hd(HoloUi.is_hd())


func _play_music() -> void:
	Music.play(MUSIC, 0.0)

# ---- palette ------------------------------------------------------------------

func _set_pal(i: int, c: Color) -> void:
	pal[i] = c
	tex_cache.clear()


func _load_pilot_portraits_palette() -> void:
	pal = bk_pal.duplicate()
	for idx: int in range(0x01, 0x60):
		var src: Color = bk_pal[idx + 0xA0]
		pal[idx] = Color8(PalTex.c6to8((src.r8 >> 2) / 2), PalTex.c6to8((src.g8 >> 2) / 2), PalTex.c6to8((src.b8 >> 2) / 2))
	tex_cache.clear()


func _create_grayscale_har_colors() -> void:
	for i: int in 16:
		var v: int = (i << 3) | (i >> 1)
		for k: int in 3:
			pal[i + 16 * k] = Color8(v, v, v)
	pal[0] = Color.BLACK
	tex_cache.clear()


## load_pilot_colors(): pilot colours from ALTPALS into player range (palette_load_player_colors).
func _load_pilot_colors(player: int) -> void:
	if altpal.size() != 256:
		return
	var pid: int = pilot_id_a if player == 0 else pilot_id_b
	var info: Array = MatchSetup.pilot_info(pid)
	var by_dst: Array = [info[5], info[4], info[3]]
	for dst: int in 3:
		for k: int in 16:
			pal[player * 48 + dst * 16 + k] = altpal[int(by_dst[dst]) * 16 + k]
	pal[0] = Color.BLACK
	tex_cache.clear()


# ---- state ----------------------------------------------------------------------

## 5x2 cursor cell standing for a pilot: originals their own cell, new pilots their default HAR.
func _pilot_cursor(pid: int) -> int:
	return pid if pid >= 0 and pid < 10 else MatchSetup.default_har(pid)


func _sync_sel() -> void:
	sel = [maxi(0, roster.find(pilot_id_a)), maxi(0, roster.find(pilot_id_b))]


## HD pilot page navigation over the roster grid (rows of ROSTER_COLS, last row shorter):
## left/right wrap inside the row, up/down stop at the edges like the original cursor.
func _hd_pilot_action(player: int, action: int) -> void:
	var c: Array = cursor[player]
	if c[2]:
		if action == (A.ACT_PUNCH | A.ACT_KICK):
			c[2] = false
		return
	if action == A.ACT_PUNCH or action == A.ACT_KICK:
		_select(player)
		return
	var old: int = sel[player]
	var idx: int = MatchSetup.grid_move(old, roster.size(), ROSTER_COLS, action)
	_reset_cursor_blinky(player)
	if idx != old:
		Sfx.play_simple(19, (idx % ROSTER_COLS) * 100 / ROSTER_COLS - 50)
		_set_roster_pilot(player, idx)


## HD HAR page navigation over the 11 HARs (6 + 5 grid, Nova is the last cell).
func _hd_har_action(player: int, action: int) -> void:
	var c: Array = cursor[player]
	if c[2]:
		if action == (A.ACT_PUNCH | A.ACT_KICK):
			c[2] = false
		return
	if action == A.ACT_PUNCH or action == A.ACT_KICK:
		_select(player)
		return
	var old: int = har_sel[player]
	var idx: int = MatchSetup.grid_move(old, MatchSetup.HAR_NAMES.size(), HAR_COLS, action)
	_reset_cursor_blinky(player)
	if idx != old:
		Sfx.play_simple(19, (idx % HAR_COLS) * 100 / HAR_COLS - 50)
		har_sel[player] = idx


func _set_roster_pilot(player: int, idx: int) -> void:
	sel[player] = idx
	var pid: int = roster[idx]
	if player == 0:
		pilot_id_a = pid
	else:
		pilot_id_b = pid
	var pc: int = _pilot_cursor(pid)
	cursor[player][0] = pc / 5
	cursor[player][1] = pc % 5
	_load_pilot_stats(player)
	cheat_selected[player][_cursor_index(player)] = 1


## Cell index of player p: HAR id on the HD HAR page, 5x2 pilot cell otherwise.
func _cursor_index(p: int) -> int:
	if _hd_har():
		return har_sel[p]
	return 5 * cursor[p][0] + cursor[p][1]


func _hd_har() -> bool:
	return HoloUi.hd and page == HAR_SELECT


func _cursors_match() -> bool:
	if _hd_har():
		return har_sel[0] == har_sel[1]
	return cursor[0][0] == cursor[1][0] and cursor[0][1] == cursor[1][1]


func _restore_cursors_to(a: int, b: int) -> void:
	if a == MatchSetup.HAR_NOVA:
		a = MatchSetup.HAR_FLAIL
	if b == MatchSetup.HAR_NOVA:
		b = MatchSetup.HAR_FLAIL
	cursor = [[a / 5, a % 5, false], [b / 5, b % 5, false]]


func _load_pilot_stats(player: int) -> void:
	var pid: int = pilot_id_a if player == 0 else pilot_id_b
	var info: Array = MatchSetup.pilot_info(pid)
	stats[player] = [info[0], info[1], info[2]]


func _update_har(player: int) -> void:
	var m: AfFile.AfMove = bk.anims.get(18 + _cursor_index(player))
	har_script[player] = AnimScript.parse(m.anim_string) if m != null else null
	har_tick[player] = 0


func _reset_cursor_blinky(player: int) -> void:
	if _cursors_match() or player == 0:
		tickbase[0] = ticks
	if _cursors_match() or player == 1:
		tickbase[1] = ticks


func _start_page_transition(p: int) -> void:
	next_page = p
	fade_time = FADE_TIME
	if page == HAR_SELECT:
		_create_grayscale_har_colors()


func _finish_page_transition() -> void:
	page = next_page
	if page == PILOT_SELECT:
		_load_pilot_portraits_palette()
	else:
		_create_grayscale_har_colors()


func _process(delta: float) -> void:
	if bk == null:
		queue_redraw()
		return
	_acc += delta * 1000.0
	var n: int = 0
	while _acc >= TICK_MS and n < 10:
		_acc -= TICK_MS
		n += 1
		_tick()
	queue_redraw()


## melee_tick()
func _tick() -> void:
	if page == HAR_SELECT and ticks % 10 == 1:
		for p: int in (2 if two_players else 1):
			har_tick[p] += 1
	ticks += 1
	if fade_time > 0:
		fade_time -= 1
		if fade_time == FADE_TIME / 2:
			_finish_page_transition()
		elif fade_time == 0 and page == HAR_SELECT:
			_load_pilot_colors(0)
			if two_players:
				_load_pilot_colors(1)


func _unhandled_input(event: InputEvent) -> void:
	if bk == null:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
			get_tree().change_scene_to_file(MENU_SCENE)
		return
	if HoloUi.toggle_event(event):
		_set_hd(HoloUi.hd)
		return
	if HoloUi.hd and fade_time == 0 and _hd_mouse(event):
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		use_new_portraits = not use_new_portraits
		queue_redraw()
		return
	if fade_time > 0:
		return
	if event.is_action_pressed("ui_cancel"):
		Sfx.play_simple(20)
		if page == HAR_SELECT:
			_restore_cursors_to(_pilot_cursor(pilot_id_a), _pilot_cursor(pilot_id_b))
			_sync_sel()
			_start_page_transition(PILOT_SELECT)
		else:
			MatchSetup.configured = false
			get_tree().change_scene_to_file(MENU_SCENE)
		return
	var pa: Array = InputSetup.event_action(event)
	if pa.is_empty():
		return
	var player: int = pa[0]
	if player == 1 and not two_players:
		return
	player = training_player(player)
	handle_action(player, pa[1])


## TRAINING MODE has one human: the P1 controls pick the player first, then (cursor 0 locked) the dummy.
func training_player(player: int) -> int:
	if training and player == 0 and bool(cursor[0][2]) and not bool(cursor[1][2]):
		return 1
	return player


func _mode_title() -> String:
	return MatchSetup.mode_title(MatchSetup.mode)


## handle_action()
func handle_action(player: int, action: int) -> void:
	if HoloUi.hd and page == PILOT_SELECT:
		_hd_pilot_action(player, action)
		return
	if _hd_har():
		_hd_har_action(player, action)
		return
	var c: Array = cursor[player]
	if c[2]:
		if action == (A.ACT_PUNCH | A.ACT_KICK):
			c[2] = false
		return
	var old_row: int = c[0]
	var old_col: int = c[1]
	match action:
		A.ACT_LEFT:
			c[1] -= 1
			if c[1] < 0:
				c[1] = 4
			_reset_cursor_blinky(player)
		A.ACT_RIGHT:
			c[1] += 1
			if c[1] > 4:
				c[1] = 0
			_reset_cursor_blinky(player)
		A.ACT_UP:
			if c[0] == 1:
				c[0] = 0
			_reset_cursor_blinky(player)
		A.ACT_DOWN:
			if c[0] == 0:
				c[0] = 1
			_reset_cursor_blinky(player)
			if c[0] == 1 and c[1] == 0:
				katana_down_count[player] = mini(katana_down_count[player] + 1, 11)
		A.ACT_PUNCH, A.ACT_KICK:
			_select(player)
	if old_row != c[0] or old_col != c[1]:
		Sfx.play_simple(19, c[1] * 100 / 5 - 50)
		if page == PILOT_SELECT:
			if player == 0:
				pilot_id_a = _cursor_index(player)
			else:
				pilot_id_b = _cursor_index(player)
			_load_pilot_stats(player)
			_sync_sel()
		else:
			_update_har(player)
	cheat_selected[player][_cursor_index(player)] = 1


func _select(player: int) -> void:
	cursor[player][2] = true
	Sfx.play_simple(20)
	if not (cursor[0][2] and (cursor[1][2] or not two_players)):
		return
	cursor[0][2] = false
	cursor[1][2] = false
	if page == PILOT_SELECT:
		_start_page_transition(HAR_SELECT)
		har_sel = [_pilot_cursor(pilot_id_a), _pilot_cursor(pilot_id_b)] if HoloUi.hd else [0, 0]
		_update_har(0)
		if not HoloUi.hd:
			pilot_id_a = _cursor_index(0)
		for i: int in 2:
			cheat_selected[i].fill(0)
		cheat_selected[0][_cursor_index(0)] = 1
		if two_players:
			_update_har(1)
			if not HoloUi.hd:
				pilot_id_b = _cursor_index(1)
			cheat_selected[1][_cursor_index(1)] = 1
		return
	var nova: Array[bool] = [false, false]
	for i: int in 2:
		nova[i] = not HoloUi.hd and katana_down_count[i] >= 11 and not (0 in cheat_selected[i])
	var hars: Array[int] = [_cursor_index(0), _cursor_index(1)]
	for i: int in 2:
		if nova[i] and cursor[i][0] == 1 and cursor[i][1] == 2:
			hars[i] = MatchSetup.HAR_NOVA
	if not two_players and ArcadeRun.active:
		# ARCADE MODE: unbeaten opponent / Kreissack on Nova (melee.c sp_wins branch)
		MatchSetup.pilot_ids = [pilot_id_a, pilot_id_b]
		ArcadeRun.pick_opponent()
		pilot_id_b = MatchSetup.pilot_ids[1]
		hars[1] = MatchSetup.har_ids[1]
	elif not two_players:
		# VERSUS test mode vs CPU: random CPU pilot (not the player's) and HAR (rand_int(10));
		# the pool is the whole roster, OMF:2100 pilots included.
		while true:
			var i: int = roster[rng.randi_range(0, roster.size() - 1)]
			if i == pilot_id_a:
				continue
			pilot_id_b = i
			hars[1] = rng.randi_range(0, 9)
			break
	MatchSetup.pilot_ids = [pilot_id_a, pilot_id_b]
	MatchSetup.har_ids = [hars[0], hars[1]]
	MatchSetup.stats = [stats[0].duplicate(), stats[1].duplicate()]
	MatchSetup.configured = true
	get_tree().change_scene_to_file(VS_SCENE)


# ---- drawing ----------------------------------------------------------------------

func _scale() -> float:
	return minf(size.x / BASE.x, size.y / BASE.y)


func _tex(key: String, s: AfFile.AfSprite, transparent: int = 0, offset: int = 0, limit: int = 255,
		flip: bool = false, remap_gray: bool = false) -> ImageTexture:
	if s == null:
		return null
	if tex_cache.has(key):
		return tex_cache[key]
	var px: PackedByteArray = s.pixels
	if remap_gray:
		# surface_convert_har_to_grayscale(sheet, 8)
		px = px.duplicate()
		for i: int in px.size():
			var v: int = px[i]
			if v != transparent and v < 0x60:
				px[i] = 0xD0 + 8 * (v % 0x10) / 0x0F
	var t: ImageTexture = PalTex.make(px, s.w, s.h, pal, transparent, offset, limit, flip)
	tex_cache[key] = t
	return t


func _sprite(anim: int, idx: int) -> AfFile.AfSprite:
	var m: AfFile.AfMove = bk.anims.get(anim)
	if m == null or idx < 0 or idx >= m.sprites.size():
		return null
	return m.sprites[idx]


## Owner-made OMF:2100 portraits (assets/pilots/portraits, project-licensed). F3 toggles
## them against the original MELEE.BK portraits. Falls back to the original when missing.
var use_new_portraits: bool = true
## Visible inner area of the big portrait frame (UI px) for P1; P2 is mirrored.
const BIG_RECT: Rect2 = Rect2(5, 5, 53, 45)


## kind: "big" (192x160) or "thumb" (204x144), built by tools/conversion/build_pilot_portraits.py
## at 4x UI size; wrapped in a CanvasTexture with linear filtering (the menu itself is NEAREST).
func _new_portrait(pid: int, kind: String) -> Texture2D:
	return PilotPortraits.get_tex(pid, kind)


func _draw_pilot_portrait(pid: int, ox: int = 0, face_left: bool = false) -> void:
	var t: Texture2D = _new_portrait(pid, "big") if use_new_portraits else null
	if t == null:
		_draw_static(4, pid, ox, 0, face_left)
		return
	var r: Rect2 = BIG_RECT
	if face_left:
		r.position.x = ox - BIG_RECT.position.x - BIG_RECT.size.x
	draw_rect(r, Color.BLACK)
	PilotPortraits.draw_fill(self, t, r, PackedVector2Array(), face_left, Color.WHITE, "big")


## New-style grid thumbnails: cell (11 + 62*col, 115 + 42*row) 51x36, pilot = 5*row + col.
## Selected cells full brightness, cursor colour as a 1px frame.
func _draw_new_thumbnails() -> void:
	if not use_new_portraits:
		return
	for i: int in 10:
		var t: Texture2D = _new_portrait(i, "thumb")
		if t == null:
			continue
		var cell: Rect2 = Rect2(11 + 62 * (i % 5), 115 + 42 * (i / 5), 51, 36)
		var sel: bool = _cursor_index(0) == i or (two_players and _cursor_index(1) == i)
		draw_rect(cell, Color.BLACK)
		PilotPortraits.draw_fill(self, t, cell, PackedVector2Array(), false, Color.WHITE if sel else Color(0.45, 0.45, 0.5), "thumb")
	for p: int in (2 if two_players else 1):
		var c: int = _cursor_index(p)
		var col: Color = Color(0.9, 0.1, 0.1) if p == 0 else Color(0.2, 0.3, 1.0)
		if two_players and _cursors_match():
			col = Color(0.8, 0.2, 0.8)
		draw_rect(Rect2(11 + 62 * (c % 5), 115 + 42 * (c / 5), 51, 36), col, false, 1.0)


func _draw_static(anim: int, idx: int, ox: int = 0, oy: int = 0, face_left: bool = false,
		offset: int = 0, limit: int = 255, remap_gray: bool = false) -> void:
	var s: AfFile.AfSprite = _sprite(anim, idx)
	if s == null:
		return
	var t: ImageTexture = _tex("%d/%d/%s/%d/%s" % [anim, idx, face_left, offset, remap_gray], s, 0, offset, limit, face_left, remap_gray)
	if t != null:
		draw_texture(t, PalTex.sprite_pos(s, ox, oy, face_left))


func _text(rect: Rect2, s: String, green: bool, halign: int = 1, margin: int = 0) -> void:
	if green:
		PalTex.draw_text(self, small_font, rect, s, pal[TEXT_GREEN], pal[TEXT_SHADOW_GREEN], Vector2(1, 1), halign, 1, margin)
	else:
		PalTex.draw_text(self, small_font, rect, s, pal[TEXT_BLACK], pal[TEXT_SHADOW_BLACK], Vector2(-1, -1), halign, 1, margin)


func _draw() -> void:
	if HoloUi.hd:
		_draw_hd()
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	var sc: float = _scale()
	draw_set_transform((size - BASE * sc) * 0.5, 0.0, Vector2(sc, sc))
	if bk == null:
		var df: Font = ThemeDB.fallback_font
		draw_string(df, Vector2(40, 90), "MELEE.BK MISSING: RUN TOOLS/EXTRACTION/EXTRACT_LOCAL.PY", HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
		draw_string(df, Vector2(40, 110), "ESC: BACK", HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if not tex_cache.has("bg"):
		tex_cache["bg"] = bk.background_texture(pal)
	draw_texture(tex_cache["bg"], Vector2.ZERO)
	if page == PILOT_SELECT:
		_render_pilot_select()
	else:
		_render_har_select()
	if two_players:
		_text(Rect2(8, 107, 152, 6), "Wins: %d" % MatchSetup.wins[0], false, 0)
		_text(Rect2(160, 107, 152, 6), "Wins: %d" % MatchSetup.wins[1], false, 2)
	if fade_time > 0:
		var level: int
		if fade_time < FADE_TIME / 2:
			level = 4 - (FADE_TIME / 2 - fade_time) * 8 / FADE_TIME
		else:
			level = (FADE_TIME - fade_time) * 8 / FADE_TIME
		draw_rect(Rect2(Vector2.ZERO, BASE), Color(0, 0, 0, level / 4.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _menu_bg(r: Rect2) -> void:
	# menu_background_create(MenuBackgroundMeleeVs): grid lines 172, borders 162/164, bg transparent
	var w: int = int(r.size.x)
	var h: int = int(r.size.y)
	var o: Vector2 = r.position
	for x: int in range(5, w, 5):
		draw_rect(Rect2(o.x + x, o.y, 1, h), pal[172])
	for y: int in range(4, h, 5):
		draw_rect(Rect2(o.x, o.y + y, w, 1), pal[172])
	draw_rect(Rect2(o.x + 1.5, o.y + 1.5, w - 3, h - 3), pal[162], false, 1.0)
	draw_rect(Rect2(o.x + 0.5, o.y + 0.5, w - 2, h - 2), pal[164], false, 1.0)


func _bar(x: int, y: int, value: int) -> void:
	# progressbar PROGRESSBAR_THEME_MELEE (80x8): bevel 0xA2, fill 0xA7 / 0xA5 / 0xA3
	var w: int = 80
	var h: int = 8
	draw_rect(Rect2(x, y, w, h), pal[0])
	draw_rect(Rect2(x + 0.5, y + 0.5, w - 1, h - 1), pal[0xA2], false, 1.0)
	var fw: int = (w - 2) * (value * 100 / MAX_STAT) / 100
	if fw > 0:
		draw_rect(Rect2(x + 1, y + 1, fw, h - 2), pal[0xA5])
		draw_rect(Rect2(x + 1, y + 1, fw, 1), pal[0xA7])
		draw_rect(Rect2(x + 1, y + 1, 1, h - 2), pal[0xA7])
		draw_rect(Rect2(x + 1, y + h - 2, fw, 1), pal[0xA3])
		draw_rect(Rect2(x + fw, y + 1, 1, h - 2), pal[0xA3])


func _blinky(t: int) -> int:
	return roundi((cos(float(t) / 25.0) + 1.0) * 64.0)


func _render_highlights() -> void:
	var base: int = 120
	var a_off: int = _blinky(ticks - tickbase[0])
	var b_off: int = _blinky(ticks - tickbase[1])
	var red: Color = Color8(base + (64 if cursor[0][2] else a_off), 0, 0)
	var blue: Color = Color8(0, 0, base + (64 if cursor[1][2] else b_off))
	var violet: Color = Color8(base + a_off, 0, base + a_off)
	if two_players and _cursors_match():
		_highlight(cursor[0], violet)
	else:
		if two_players:
			_highlight(cursor[1], blue)
		_highlight(cursor[0], red)


func _highlight(c: Array, col: Color) -> void:
	draw_rect(Rect2(11 + 62 * c[1], 115 + 42 * c[0], 51, 36), col)


func _render_pilot_select() -> void:
	_text(Rect2(0, 52, 66, 6), MatchSetup.pilot_name(pilot_id_a), false)
	if fade_time == 0:
		_render_stats_panel(0, 70, 0, 74)
	_draw_static(5, 0 if two_players else 1)
	if two_players:
		_text(Rect2(320 - 66, 52, 66, 6), MatchSetup.pilot_name(pilot_id_b), false)
		if fade_time == 0:
			_render_stats_panel(1, 320 - 70 - 90, 320 - 160, 320 - 66 - 90)
	else:
		_text(Rect2(160, 97, 160, 6), OmfLanguage.get_text(187, "CHOOSE YOUR PILOT"), true)
	_draw_static(0, 0)
	_draw_pilot_portrait(pilot_id_a)
	if fade_time == 0:
		_render_highlights()
		_draw_static(3, _cursor_index(0))
	if two_players:
		_draw_pilot_portrait(pilot_id_b, 320, true)
		if fade_time == 0:
			_draw_static(3, _cursor_index(1))
	if fade_time == 0:
		_draw_new_thumbnails()


func _render_stats_panel(player: int, stats_x: int, bio_x: int, text_x: int) -> void:
	var pid: int = pilot_id_a if player == 0 else pilot_id_b
	_menu_bg(Rect2(stats_x, 0, 90, 61))
	_menu_bg(Rect2(bio_x, 62, 160, 43))
	_text(Rect2(bio_x + 4, 66, 156, 34), MatchSetup.pilot_bio(pid), true, 1, 2)
	var labels: PackedStringArray = ["POWER", "AGILITY", "ENDURANCE"]
	for st: int in 3:
		_text(Rect2(text_x, 4 + st * 18, 85, 6), OmfLanguage.get_text(216 + st, labels[st]), true)
		_bar(text_x, 12 + st * 18, stats[player][st])


func _render_har_select() -> void:
	_draw_static(5, 0 if two_players else 1)
	_draw_static(1, 0, 0, 0, false, 0, 255, fade_time == 0)
	_draw_pilot_portrait(pilot_id_a)
	_text(Rect2(0, 52, 66, 6), MatchSetup.pilot_name(pilot_id_a), false)
	if two_players:
		_text(Rect2(320 - 66, 52, 66, 6), MatchSetup.pilot_name(pilot_id_b), false)
		_draw_pilot_portrait(pilot_id_b, 320, true)
	else:
		_text(Rect2(160, 97, 160, 6), OmfLanguage.get_text(186, "CHOOSE YOUR ROBOT"), true)
	if fade_time == 0:
		_render_highlights()
		_render_har_portrait(0)
		_draw_har(0, 110, false)
		var title: String = MatchSetup.HAR_NAMES[_cursor_index(0)]
		if two_players:
			title = "%s VS. %s" % [MatchSetup.HAR_NAMES[_cursor_index(0)], MatchSetup.HAR_NAMES[_cursor_index(1)]]
		_text(Rect2(0, 107, 320, 6), title, false)
		if two_players:
			_render_har_portrait(1)
			_draw_har(1, 210, true)


## Enabled HAR portrait: 51x36 cell of the anim 1 sheet, transparent index 0xD0,
## pal offset player*48 / limit (player+1)*48 (render_enabled_portrait).
func _render_har_portrait(player: int) -> void:
	var sheet: AfFile.AfSprite = _sprite(1, 0)
	if sheet == null:
		return
	var row: int = cursor[player][0]
	var col: int = cursor[player][1]
	var key: String = "harp/%d/%d/%d" % [player, row, col]
	if not tex_cache.has(key):
		var px: PackedByteArray = PackedByteArray()
		px.resize(51 * 36)
		for y: int in 36:
			for x: int in 51:
				var sx: int = 62 * col + x
				var sy: int = 42 * row + y
				px[y * 51 + x] = sheet.pixels[sy * sheet.w + sx] if sx < sheet.w and sy < sheet.h else 0xD0
		tex_cache[key] = PalTex.make(px, 51, 36, pal, 0xD0, player * 48, (player + 1) * 48)
	var t: ImageTexture = tex_cache[key]
	if t != null:
		draw_texture(t, Vector2(sheet.x + 62 * col, sheet.y + 42 * row))


func _draw_har(player: int, x: int, face_left: bool) -> void:
	var sc: AnimScript = har_script[player]
	var anim: int = 18 + _cursor_index(player)
	if sc == null or sc.total_ticks() <= 0:
		return
	var f: AnimScript.Frame = sc.frame_at(har_tick[player] % sc.total_ticks())
	if f == null:
		return
	var off: int = 48 if player == 1 else 0
	var lim: int = 96 if player == 1 else 255
	_draw_static(anim, f.sprite, x, 95, face_left, off, lim)


# ---- HD green holo layout (HoloUi; F4 / --menu-2d = original MELEE.BK screen) -------------

var _stages: Array = []
var _cells: Array[Rect2] = []
var _hd_t: float = 0.0


func _set_hd(on: bool) -> void:
	if page == HAR_SELECT and _hd_prev != -1 and (_hd_prev == 1) != on:
		_sync_har_cursors(on)
	_hd_prev = 1 if on else 0
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if on else CanvasItem.TEXTURE_FILTER_NEAREST
	if on and _stages.is_empty():
		for i: int in 2:
			var st: HarStage3D = HarStage3D.new()
			add_child(st)
			_stages.append(st)
	elif not on:
		for st: HarStage3D in _stages:
			st.queue_free()
		_stages.clear()
	queue_redraw()


## F4 toggle on the HAR page: carry the selection between the 6-column HD grid and the 5x2
## 2D cursor (Nova has no 2D cell and falls back to Flail, where its cheat lives).
func _sync_har_cursors(to_hd: bool) -> void:
	if to_hd:
		var a: int = 5 * cursor[0][0] + cursor[0][1]
		var b: int = 5 * cursor[1][0] + cursor[1][1]
		har_sel = [a, b]
	else:
		_restore_cursors_to(har_sel[0], har_sel[1])


func _pilot_colors(pid: int) -> Array:
	var info: Array = MatchSetup.pilot_info(pid)
	return [info[3], info[4], info[5]]


## Mouse/touch: hover moves P1's highlight, click selects (same as punch).
func _hd_mouse(event: InputEvent) -> bool:
	var pos: Vector2
	if event is InputEventMouseMotion:
		pos = (event as InputEventMouseMotion).position
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pos = (event as InputEventMouseButton).position
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		pos = (event as InputEventScreenTouch).position
	else:
		return false
	for i: int in _cells.size():
		if _cells[i].has_point(pos) and page == PILOT_SELECT:
			if not cursor[0][2] and sel[0] != i:
				Sfx.play_simple(19, (i % ROSTER_COLS) * 100 / ROSTER_COLS - 50)
				_set_roster_pilot(0, i)
			if not (event is InputEventMouseMotion):
				handle_action(0, A.ACT_PUNCH)
			return true
		if _cells[i].has_point(pos):
			var c: Array = cursor[0]
			if not c[2] and _cursor_index(0) != i:
				Sfx.play_simple(19, (i % HAR_COLS) * 100 / HAR_COLS - 50)
				har_sel[0] = i
				_reset_cursor_blinky(0)
			if not (event is InputEventMouseMotion):
				handle_action(0, A.ACT_PUNCH)
			return true
	return false


## HARs without a MELEE.BK portrait cell (Nova): bust crop (51:36) of the FIGHTR<id> idle sprite
## in the arena palette with P1's colours, so the cell matches the other 51x36 thumbnails.
func _extra_har_portrait(idx: int) -> Texture2D:
	var af: AfFile = OriginalData.load_af(idx)
	var arena: BkFile = BkFile.load_path(OriginalData.find("ARENA0.BK"))
	if af == null or arena == null or arena.palettes.is_empty() or not af.moves.has(Har.ANIM_IDLE):
		return null
	var m: AfFile.AfMove = af.moves[Har.ANIM_IDLE]
	if m.sprites.is_empty():
		return null
	var sp: AfFile.AfSprite = m.sprites[0]
	var cache: SpriteCache = SpriteCache.new()
	cache.setup(arena.palettes[0], altpal, [_pilot_colors(pilot_id_a), _pilot_colors(pilot_id_b)])
	var full: ImageTexture = cache.texture(0, "melee%d" % idx, Har.ANIM_IDLE, 0, sp)
	if full == null:
		return null
	var img: Image = full.get_image()
	var ch: int = mini(sp.h, int(round(sp.w * 36.0 / 51.0)))
	var out: Image = Image.create(51, 36, false, Image.FORMAT_RGBA8)
	var crop: Image = img.get_region(Rect2i(0, 0, sp.w, ch))
	crop.resize(51, 36, Image.INTERPOLATE_NEAREST)
	out.blit_rect(crop, Rect2i(0, 0, 51, 36), Vector2i.ZERO)
	return ImageTexture.create_from_image(out)


func _har_portrait_tex(idx: int) -> Texture2D:
	# MELEE.BK anim 1 cell, player colour range of P1 (bright, linear-scaled in HD)
	var key: String = "hdharp/%d" % idx
	if tex_cache.has(key):
		return tex_cache[key]
	if idx >= 10:
		tex_cache[key] = _extra_har_portrait(idx)
		return tex_cache[key]
	var sheet: AfFile.AfSprite = _sprite(1, 0)
	var t: ImageTexture = null
	if sheet != null:
		var hp: PackedColorArray = pal.duplicate()
		var cols: Array = _pilot_colors(pilot_id_a)
		var by_dst: Array = [cols[2], cols[1], cols[0]]
		if altpal.size() == 256:
			for dst: int in 3:
				for k: int in 16:
					hp[dst * 16 + k] = altpal[int(by_dst[dst]) * 16 + k]
		var px: PackedByteArray = PackedByteArray()
		px.resize(51 * 36)
		var row: int = idx / 5
		var col: int = idx % 5
		for y: int in 36:
			for x: int in 51:
				var sx: int = 62 * col + x
				var sy: int = 42 * row + y
				px[y * 51 + x] = sheet.pixels[sy * sheet.w + sx] if sx < sheet.w and sy < sheet.h else 0xD0
		t = PalTex.make(px, 51, 36, hp, 0xD0, 0, 48)
	tex_cache[key] = t
	return t


func _process_hd() -> void:
	if _stages.is_empty():
		return
	var show: bool = page == HAR_SELECT
	for p: int in 2:
		var st: HarStage3D = _stages[p]
		var active: bool = show and (p == 0 or two_players)
		st.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
		if active:
			var pid: int = pilot_id_a if p == 0 else pilot_id_b
			st.set_har(_cursor_index(p), _pilot_colors(pid), p == 1)


func _draw_hd() -> void:
	_hd_t = Time.get_ticks_msec() / 1000.0
	_process_hd()
	var s: float = HoloUi.scale(size)
	var t: float = _hd_t
	HoloUi.backdrop(self, size, t)
	if bk == null:
		HoloUi.text(self, Vector2(60 * s, 300 * s), "MELEE.BK MISSING: RUN TOOLS/EXTRACTION/EXTRACT_LOCAL.PY", int(18 * s), HoloUi.AMBER)
		HoloUi.hint_bar(self, size, s, [["ESC", "BACK"]])
		return
	var pilot_page: bool = page == PILOT_SELECT
	HoloUi.header(self, size, s, "SELECT PILOT" if pilot_page else "SELECT ROBOT",
			_mode_title() + "  //  MELEE")
	if pilot_page:
		_draw_hd_pilot_page(s, t)
	else:
		_draw_hd_har_page(s, t)
	HoloUi.hint_bar(self, size, s, [["ARROWS", "MOVE"], ["PUNCH", "SELECT"], ["P+K", "UNDO"], ["ESC", "BACK"]] + ([["F4", "2D"]] if OS.is_debug_build() else []))
	if fade_time > 0:
		var level: int
		if fade_time < FADE_TIME / 2:
			level = 4 - (FADE_TIME / 2 - fade_time) * 8 / FADE_TIME
		else:
			level = (FADE_TIME - fade_time) * 8 / FADE_TIME
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, level / 4.0))


## Pilot page: tall player panels (portrait 4:3 head and shoulders, stats, bio) on the sides,
## the roster grid (ROSTER_COLS columns, 2:3 head-and-shoulders cells) in the middle.
func _draw_hd_pilot_page(s: float, t: float) -> void:
	var col_w: float = 300 * s
	var top: float = 96 * s
	var bottom: float = size.y - HoloUi.edge(size) - 32 * s - 12 * s
	for p: int in 2:
		var left: bool = p == 0
		var x0: float = HoloUi.edge(size) if left else size.x - HoloUi.edge(size) - col_w
		var rect: Rect2 = Rect2(x0, top, col_w, bottom - top)
		if p == 1 and not two_players:
			_draw_hd_cpu(rect, s, t, true)
			continue
		var pid: int = pilot_id_a if left else pilot_id_b
		_draw_hd_pilot_panel(p, pid, rect, s, t, HoloUi.P1 if left else HoloUi.P2, cursor[p][2])
	var mid: Rect2 = Rect2(HoloUi.edge(size) + col_w + 20 * s, top, size.x - 2 * (HoloUi.edge(size) + col_w + 20 * s), bottom - top)
	var msg: String = OmfLanguage.get_text(187, "CHOOSE YOUR PILOT").strip_edges()
	HoloUi.text(self, Vector2(mid.position.x, mid.position.y + 22 * s), msg, int(20 * s), HoloUi.GREEN, HORIZONTAL_ALIGNMENT_CENTER, mid.size.x)
	if two_players:
		HoloUi.text(self, Vector2(mid.position.x, mid.position.y + 44 * s), "WINS  %d : %d" % [MatchSetup.wins[0], MatchSetup.wins[1]], int(14 * s), HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_CENTER, mid.size.x)
	_draw_hd_roster(Rect2(mid.position.x, mid.position.y + 56 * s, mid.size.x, mid.size.y - 56 * s), s, t)


var _max_pw_cache: Dictionary = {}


func _max_portrait_w(ph: float, s: float) -> float:
	var key: String = "%.2f" % ph
	if not _max_pw_cache.has(key):
		var w: float = 0.0
		for pid: int in roster:
			var t: Texture2D = PilotPortraits.get_tex(pid, "hd")
			if t != null:
				w = maxf(w, HoloUi.portrait_width_for(t, ph, 4.0 * s))
		_max_pw_cache[key] = w if w > 0.0 else ph * 4.0 / 3.0
	return _max_pw_cache[key]


func _draw_hd_pilot_panel(p: int, pid: int, rect: Rect2, s: float, t: float, pcol: Color, done: bool) -> void:
	var left: bool = p == 0
	HoloUi.panel(self, rect, s, MatchSetup.side_label(p, MatchSetup.mode), pcol)
	var pw: float = rect.size.x - 32 * s
	var tex: Texture2D = PilotPortraits.get_tex(pid, "hd") if use_new_portraits else null
	var ph: float = pw * 0.62
	var fw: float = minf(pw, _max_portrait_w(ph, s)) # owner: fixed size = widest portrait in the roster
	var fx: float = rect.position.x + 16 * s if left else rect.end.x - 16 * s - fw
	var pr: Rect2 = Rect2(fx, rect.position.y + 24 * s, fw, ph)
	HoloUi.portrait(self, tex, pr, s, not left, pcol, t)
	pr = Rect2(rect.position.x + 16 * s, pr.position.y, pw, ph) # text/bars below keep the panel width
	var y: float = pr.end.y + 28 * s
	HoloUi.text(self, Vector2(pr.position.x, y), MatchSetup.pilot_name(pid), int(22 * s), pcol)
	if MatchSetup.is_extra(pid):
		HoloUi.text(self, Vector2(pr.position.x, y), "OMF:2100", int(11 * s), HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_RIGHT, pr.size.x)
	y += 10 * s
	var labels: PackedStringArray = ["POWER", "AGILITY", "ENDURANCE"]
	for st: int in 3:
		HoloUi.text(self, Vector2(pr.position.x, y + 16 * s), OmfLanguage.get_text(216 + st, labels[st]).strip_edges(), int(12 * s), HoloUi.GREEN_DIM)
		HoloUi.bar(self, Rect2(pr.position.x + 110 * s, y + 4 * s, pr.size.x - 110 * s, 14 * s), stats[p][st], MAX_STAT, pcol)
		y += 22 * s
	y += 12 * s
	draw_rect(Rect2(pr.position.x, y, pr.size.x, 1.0 * s), HoloUi.dim(pcol, 0.4))
	HoloUi.paragraph(self, Rect2(pr.position.x, y + 8 * s, pr.size.x, rect.end.y - y - 16 * s),
			MatchSetup.pilot_bio(pid), int(13 * s), HoloUi.GREEN)
	if done:
		HoloUi.text(self, Vector2(rect.position.x, rect.position.y + 20 * s), "READY ", int(14 * s), pcol, HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 16 * s)


## Roster grid: cells keep the 2:3 aspect of the "cell" portrait crop, so the face fills the
## cell; the name sits on a strip over the shoulders.
func _draw_hd_roster(r: Rect2, s: float, t: float) -> void:
	_cells.clear()
	var n: int = roster.size()
	var rows: int = (n + ROSTER_COLS - 1) / ROSTER_COLS
	var gap: float = 10 * s
	var cw: float = (r.size.x - (ROSTER_COLS - 1) * gap) / ROSTER_COLS
	var ch: float = (r.size.y - (rows - 1) * gap) / rows
	ch = minf(ch, cw * 1.5)
	cw = minf(cw, ch / 1.5)
	var gw: float = ROSTER_COLS * cw + (ROSTER_COLS - 1) * gap
	var gh: float = rows * ch + (rows - 1) * gap
	var o: Vector2 = r.position + Vector2((r.size.x - gw) * 0.5, (r.size.y - gh) * 0.5)
	for i: int in n:
		var pid: int = roster[i]
		var row: int = i / ROSTER_COLS
		var row_len: int = mini(ROSTER_COLS, n - row * ROSTER_COLS)
		var rx: float = o.x + (gw - (row_len * cw + (row_len - 1) * gap)) * 0.5
		var cell: Rect2 = Rect2(rx + (i % ROSTER_COLS) * (cw + gap), o.y + row * (ch + gap), cw, ch)
		_cells.append(cell)
		var a: bool = sel[0] == i
		var b: bool = two_players and sel[1] == i
		var tex: Texture2D = PilotPortraits.get_tex(pid, "cell") if use_new_portraits else null
		var lit: bool = a or b
		HoloUi.portrait(self, tex, cell, s, false, HoloUi.GREEN if lit else HoloUi.GREEN_DIM, t if lit else 0.0)
		if not lit:
			draw_colored_polygon(MenuHud.cut_rect(cell, cell.size.x * 0.14), Color(0, 0.04, 0.02, 0.4))
		var strip: Rect2 = Rect2(cell.position.x + 2 * s, cell.end.y - 20 * s, cell.size.x - 4 * s, 18 * s)
		draw_rect(strip, Color(0, 0.05, 0.03, 0.78))
		var pname: String = MatchSetup.pilot_name(pid)
		# Long names (Christian, Annabelle) shrink to fit the narrower 8-column cells.
		var fs: int = int(clampf(cell.size.x / (pname.length() * 0.62 * s), 8, 12) * s)
		HoloUi.text(self, Vector2(cell.position.x, cell.end.y - 6 * s), pname, fs, HoloUi.GREEN if lit else HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_CENTER, cell.size.x)
		if a:
			HoloUi.highlight(self, cell, s, t if not cursor[0][2] else 0.0, HoloUi.P1, false)
			HoloUi.text(self, cell.position + Vector2(6 * s, 16 * s), "P1", int(12 * s), HoloUi.P1)
		if b:
			HoloUi.highlight(self, cell.grow(-4 * s) if a else cell, s, t if not cursor[1][2] else 0.0, HoloUi.P2, false)
			HoloUi.text(self, Vector2(cell.position.x, cell.position.y + 16 * s), "P2", int(12 * s), HoloUi.P2, HORIZONTAL_ALIGNMENT_RIGHT, cell.size.x - 6 * s)


## HAR page: original HD layout (player panels with the posed 3D HAR, 5x2 robot grid).
func _draw_hd_har_page(s: float, t: float) -> void:
	var pilot_page: bool = false
	var col_w: float = 360 * s
	var top: float = 96 * s
	var grid_h: float = 2 * 80 * s + 10 * s
	var grid_y: float = size.y - HoloUi.edge(size) - 32 * s - grid_h - 16 * s
	var side_h: float = grid_y - top - 20 * s
	for p: int in 2:
		var left: bool = p == 0
		var x0: float = HoloUi.edge(size) if left else size.x - HoloUi.edge(size) - col_w
		var rect: Rect2 = Rect2(x0, top, col_w, side_h)
		var pcol: Color = HoloUi.P1 if left else HoloUi.P2
		if p == 1 and not two_players:
			_draw_hd_cpu(rect, s, t, pilot_page)
			continue
		var pid: int = pilot_id_a if left else pilot_id_b
		var done: bool = cursor[p][2]
		_draw_hd_player(p, pid, rect, s, t, pcol, pilot_page, done)
	# centre column: title + grid
	var mid: Rect2 = Rect2(HoloUi.edge(size) + col_w + 24 * s, top, size.x - 2 * (HoloUi.edge(size) + col_w + 24 * s), side_h)
	if not pilot_page:
		var t1: String = MatchSetup.HAR_NAMES[_cursor_index(0)]
		HoloUi.text(self, Vector2(mid.position.x, mid.position.y + 60 * s), t1, int(30 * s), HoloUi.P1, HORIZONTAL_ALIGNMENT_CENTER, mid.size.x)
		if two_players:
			HoloUi.text(self, Vector2(mid.position.x, mid.position.y + 110 * s), "VS", int(40 * s), HoloUi.AMBER, HORIZONTAL_ALIGNMENT_CENTER, mid.size.x)
			HoloUi.text(self, Vector2(mid.position.x, mid.position.y + 160 * s), MatchSetup.HAR_NAMES[_cursor_index(1)], int(30 * s), HoloUi.P2, HORIZONTAL_ALIGNMENT_CENTER, mid.size.x)
		else:
			var d: String = OmfLanguage.get_text(492 + _cursor_index(0))
			HoloUi.panel(self, Rect2(mid.position.x, mid.position.y + 90 * s, mid.size.x, mid.size.y - 90 * s), s, "ROBOT DATA")
			HoloUi.paragraph(self, Rect2(mid.position.x + 18 * s, mid.position.y + 110 * s, mid.size.x - 36 * s, mid.size.y - 120 * s), d, int(14 * s), HoloUi.GREEN)
	_draw_hd_grid(Rect2(HoloUi.edge(size), grid_y, size.x - 2.0 * HoloUi.edge(size), grid_h), s, t, pilot_page)


func _draw_hd_player(p: int, pid: int, rect: Rect2, s: float, t: float, pcol: Color, pilot_page: bool, done: bool) -> void:
	var left: bool = p == 0
	var name: String = MatchSetup.pilot_name(pid)
	HoloUi.panel(self, rect, s, MatchSetup.side_label(p, MatchSetup.mode), pcol)
	if pilot_page:
		var pr: Rect2 = Rect2(rect.position.x + 16 * s, rect.position.y + 24 * s, rect.size.x - 32 * s, (rect.size.x - 32 * s) * 0.5)
		var tex: Texture2D = PilotPortraits.get_tex(pid, "big") if use_new_portraits else null
		HoloUi.portrait(self, tex, pr, s, not left, pcol, t)
		var y: float = pr.end.y + 30 * s
		HoloUi.text(self, Vector2(pr.position.x, y), name, int(22 * s), pcol)
		y += 14 * s
		var labels: PackedStringArray = ["POWER", "AGILITY", "ENDURANCE"]
		for st: int in 3:
			HoloUi.text(self, Vector2(pr.position.x, y + 16 * s), OmfLanguage.get_text(216 + st, labels[st]).strip_edges(), int(12 * s), HoloUi.GREEN_DIM)
			HoloUi.bar(self, Rect2(pr.position.x + 120 * s, y + 4 * s, pr.size.x - 120 * s, 14 * s), stats[p][st], MAX_STAT, pcol)
			y += 22 * s
		pass
	else:
		var hr: Rect2 = Rect2(rect.position.x + 8 * s, rect.position.y + 30 * s, rect.size.x - 16 * s, rect.size.y - 90 * s)
		draw_rect(Rect2(hr.position.x, hr.end.y - 4 * s, hr.size.x, 2 * s), HoloUi.dim(pcol, 0.4))
		if p < _stages.size():
			var tex: Texture2D = (_stages[p] as HarStage3D).get_texture()
			var asp: float = 640.0 / 720.0
			var w: float = hr.size.y * asp
			draw_texture_rect(tex, Rect2(hr.position.x + (hr.size.x - w) * 0.5, hr.position.y, w, hr.size.y), false)
		var tex2: Texture2D = PilotPortraits.get_tex(pid, "hd") if use_new_portraits else null
		var mini: Rect2 = Rect2(rect.position.x + 16 * s, rect.end.y - 56 * s, 64 * s, 48 * s)
		HoloUi.portrait(self, tex2, mini, s, not left, pcol, t)
		HoloUi.text(self, Vector2(mini.end.x + 12 * s, mini.position.y + 18 * s), name, int(16 * s), pcol)
		HoloUi.text(self, Vector2(mini.end.x + 12 * s, mini.position.y + 38 * s), MatchSetup.HAR_NAMES[_cursor_index(p)], int(14 * s), HoloUi.GREEN_DIM)
	if done:
		HoloUi.text(self, Vector2(rect.position.x, rect.position.y + 20 * s), "READY ", int(14 * s), pcol, HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 16 * s)


func _draw_hd_cpu(rect: Rect2, s: float, t: float, pilot_page: bool) -> void:
	HoloUi.panel(self, rect, s, "OPPONENT", HoloUi.P2)
	var c: Vector2 = rect.get_center()
	HoloUi.text(self, Vector2(rect.position.x, c.y - 30 * s), "?", int(110 * s), HoloUi.dim(HoloUi.P2, 0.35 + 0.1 * sin(t * 2.0)), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
	var label: String = "CPU // UNKNOWN" if not ArcadeRun.active else "NEXT CHALLENGER"
	HoloUi.text(self, Vector2(rect.position.x, c.y + 40 * s), label, int(16 * s), HoloUi.P2, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
	HoloUi.text(self, Vector2(rect.position.x, c.y + 64 * s), "PILOT" if pilot_page else "ROBOT", int(12 * s), HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)


func _draw_hd_grid(r: Rect2, s: float, t: float, pilot_page: bool) -> void:
	_cells.clear()
	var gap: float = 12 * s
	# HAR page: 6 + 5 cells (Nova last), the short row centred; pilot page: 5x2 originals only
	var cols: int = 5 if pilot_page else HAR_COLS
	var n: int = 10 if pilot_page else MatchSetup.HAR_NAMES.size()
	var rows: int = (n + cols - 1) / cols
	var cw: float = (r.size.x - (cols - 1) * gap) / cols
	var ch: float = (r.size.y - (rows - 1) * gap) / rows
	for i: int in n:
		var row_len: int = mini(cols, n - (i / cols) * cols)
		var rx: float = r.position.x + (r.size.x - (row_len * cw + (row_len - 1) * gap)) * 0.5
		var cell: Rect2 = Rect2(rx + (i % cols) * (cw + gap), r.position.y + (i / cols) * (ch + gap), cw, ch)
		_cells.append(cell)
		var a: bool = _cursor_index(0) == i
		var b: bool = two_players and _cursor_index(1) == i
		draw_colored_polygon(MenuHud.cut_rect(cell, 10 * s), HoloUi.PANEL)
		var inner: Rect2 = cell.grow(-4 * s)
		if pilot_page:
			var tex: Texture2D = PilotPortraits.get_tex(i, "thumb") if use_new_portraits else null
			if tex != null:
				PilotPortraits.draw_fill(self, tex, inner, PackedVector2Array(), false,
						Color.WHITE if (a or b) else Color(0.5, 0.6, 0.55))
			var nm: String = MatchSetup.pilot_name(i)
			draw_rect(Rect2(inner.position.x, inner.end.y - 20 * s, inner.size.x, 20 * s), Color(0, 0.05, 0.03, 0.75))
			HoloUi.text(self, Vector2(inner.position.x, inner.end.y - 6 * s), nm, int(13 * s), HoloUi.GREEN if (a or b) else HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_CENTER, inner.size.x)
		else:
			var pt: Texture2D = _har_portrait_tex(i)
			if pt != null:
				var fit2: float = minf(inner.size.x / 51.0, (inner.size.y - 20 * s) / 36.0)
				var dsz2: Vector2 = Vector2(51, 36) * fit2
				draw_texture_rect(pt, Rect2(inner.position + Vector2((inner.size.x - dsz2.x) * 0.5, 0), dsz2), false,
						Color.WHITE if (a or b) else Color(0.45, 0.55, 0.5))
			HoloUi.text(self, Vector2(inner.position.x, inner.end.y - 6 * s), MatchSetup.HAR_NAMES[i], int(13 * s), HoloUi.GREEN if (a or b) else HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_CENTER, inner.size.x)
		MenuHud.glow_line(self, MenuHud.cut_rect(cell, 10 * s), HoloUi.dim(HoloUi.GREEN, 0.25), 1.0)
		if a:
			HoloUi.highlight(self, cell, s, t if not cursor[0][2] else 0.0, HoloUi.P1, false)
			HoloUi.text(self, cell.position + Vector2(10 * s, 18 * s), "P1", int(13 * s), HoloUi.P1)
		if b:
			HoloUi.highlight(self, cell.grow(-5 * s) if a else cell, s, t if not cursor[1][2] else 0.0, HoloUi.P2, false)
			HoloUi.text(self, Vector2(cell.position.x, cell.position.y + 18 * s), "P2", int(13 * s), HoloUi.P2, HORIZONTAL_ALIGNMENT_RIGHT, cell.size.x - 10 * s)
