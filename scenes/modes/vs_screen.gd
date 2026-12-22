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

var bk: BkFile
var pal: PackedColorArray
var small_font: OmfBitmapFont
var tex_cache: Dictionary = {}
var two_players: bool = false
static var _cpu_arena: int = 0
var photo_tex: Array = [null, null]
var photo_sprite: Array = [{}, {}]


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	InputSetup.ensure()
	two_players = MatchSetup.mode == MatchSetup.MODE_TWO_PLAYERS
	small_font = OmfBitmapFont.load_font(LOCAL_UI + "fonts/charsmal.png", 6)
	bk = BkFile.load_path(OriginalData.find("VS.BK"))
	if bk == null or bk.palettes.is_empty():
		return
	pal = bk.palettes[0].duplicate()
	var altpal: PackedColorArray = SpriteCache.load_altpal()
	if altpal.size() == 256:
		for p: int in 2:
			var info: Array = MatchSetup.PILOT_INFO[MatchSetup.pilot_ids[p]]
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


func _unhandled_input(event: InputEvent) -> void:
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
				PilotPortraits.draw(self, np, Rect2(0 if p == 0 else 320 - 64, 200 - 56, 64, 56), p == 1)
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
				PilotPortraits.draw(self, t, r, p == 1)
			elif p == 0:
				_draw_obj(4, p1.pilot_id, -10, 150)
			else:
				_draw_obj(4, p2.pilot_id, 330, 150, true)
		n1 = OmfLanguage.get_text(20 + p1.pilot_id, p1.name).strip_edges()
		n2 = OmfLanguage.get_text(20 + p2.pilot_id, p2.name).strip_edges()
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
				OmfLanguage.get_text(749 + 11 * p1.pilot_id + p2.pilot_id), pal[COLOR_YELLOW])
		PalTex.draw_text(self, small_font, Rect2(110, 170, 150, 30),
				OmfLanguage.get_text(870 + 11 * p2.pilot_id + p1.pilot_id), pal[COLOR_YELLOW])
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
