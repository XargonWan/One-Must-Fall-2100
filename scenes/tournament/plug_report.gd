## OMF:2100: Plug McEllis is replaced by Dr. Lynn Yarr (owner art assets/tournament/lynn, three
## expressions picked by TournamentRun.mechanic_mood); Plug's original lines are kept for now.
## Plug McEllis' financial report after a tournament fight (VS.BK with player 2 = NULL).
## Logical port of the plug branch of OpenOMF src/game/scenes/vs.c (create_report_card,
## vs_render_fight_stats, calculate_available_trades) (MIT, (C) OpenOMF Project): Plug portrait
## (anim 2, happy frame 1 after a big win / enhancement), the player's HAR (anim 5), Plug's text
## (ENGLISH.DAT 587 + plug_text), FINANCIAL REPORT and FIGHT STATISTICS. Punch/kick -> mechlab.
## Not ported: damage scrapes on the HAR sprite (anim 9 decals), scientist/welder ambient objects;
## hit statistics are not tracked by the sim yet and show 0.
extends Control

const A = preload("res://src/simulation/arena_const.gd")
const BASE: Vector2 = Vector2(320, 200)
const MECHLAB_SCENE: String = "res://scenes/tournament/mechlab.tscn"
const COLOR_YELLOW: int = 0xCF
## Dr. Lynn Yarr's portrait box: bottom-left corner where Plug's portrait (anim 2) stood.
const LYNN_RECT: Rect2 = Rect2(2, 116, 82, 82)
const LYNN_DIR: String = "res://assets/tournament/lynn/lynn_%s.png"

var bk: BkFile
var pal: PackedColorArray
var font: OmfBitmapFont
var tex_cache: Dictionary = {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	InputSetup.ensure()
	font = UiKit.font_small()
	# dev: --plug-dev fakes a won tournament fight for screenshots
	if "--plug-dev" in OS.get_cmdline_user_args() and not TournamentRun.active:
		var t: Array = TournamentRun.list_tournaments()
		if not t.is_empty():
			TournamentRun.start_tournament(TournamentRun.new_pilot("DEV PILOT", 0, 0), t[0])
			TournamentRun.fight = {"winner": 0, "winnings": 120, "bonuses": 15, "repair_cost": 40, "profit": 95, "plug_text": TournamentRun.PLUG_WIN_BIG}
			for a: String in OS.get_cmdline_user_args():
				if a.begins_with("--plug-text="):
					TournamentRun.fight.plug_text = a.trim_prefix("--plug-text=").to_int()
	TournamentRun.refresh_trades()
	TournamentRun.save()
	bk = BkFile.load_path(OriginalData.find("VS.BK"))
	if bk != null and not bk.palettes.is_empty():
		pal = bk.palettes[0].duplicate()
	else:
		pal = PackedColorArray()
		pal.resize(256)
		pal.fill(Color(0.8, 0.8, 0.3))
	UiKit.play_music(self, "res://assets/audio/unlicensed/menu_theme.ogg")
	_set_hd(HoloUi.is_hd())


func _unhandled_input(event: InputEvent) -> void:
	if HoloUi.toggle_event(event):
		_set_hd(HoloUi.hd)
		return
	if HoloUi.hd and ((event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)):
		Sfx.play_simple(20)
		get_tree().change_scene_to_file(MECHLAB_SCENE)
		return
	var pa: Array = InputSetup.event_action(event)
	var act: int = pa[1] if not pa.is_empty() else 0
	if (act & (A.ACT_PUNCH | A.ACT_KICK)) != 0 or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_tree().change_scene_to_file(MECHLAB_SCENE)


func _draw_obj(anim: int, idx: int, ox: int, oy: int) -> void:
	if bk == null:
		return
	var m: AfFile.AfMove = bk.anims.get(anim)
	if m == null or idx < 0 or idx >= m.sprites.size():
		return
	var s: AfFile.AfSprite = m.sprites[idx]
	var key: String = "%d/%d" % [anim, idx]
	if not tex_cache.has(key):
		tex_cache[key] = PalTex.make(s.pixels, s.w, s.h, pal, 0)
	if tex_cache[key] != null:
		draw_texture(tex_cache[key], PalTex.sprite_pos(s, ox, oy))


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
	var fs: Dictionary = TournamentRun.fight
	var pt: int = int(fs.get("plug_text", 2))
	var happy: bool = pt == TournamentRun.PLUG_ENHANCEMENT or (pt >= TournamentRun.PLUG_WIN_BIG and pt < TournamentRun.PLUG_WIN_BIG + 3)
	_draw_obj(5, int(TournamentRun.pilot().get("har_id", 0)), 160, 0)
	var lynn: Texture2D = _lynn_tex(pt)
	if lynn != null:
		draw_texture_rect(lynn, LYNN_RECT, false)
		UiKit.text_line(self, font, Vector2(90, 149), TournamentRun.MECHANIC_NAME, pal[COLOR_YELLOW], false)
	else:
		_draw_obj(2, 1 if happy else 0, -10, 150)
	var y: Color = pal[COLOR_YELLOW]
	var sh: Color = pal[202]
	PalTex.draw_text(self, font, Rect2(90, 156, 200, 55), TournamentRun.plug_text(), y, sh, Vector2(1, 1), 1, 0)
	if int(fs.get("winner", -1)) >= 0:
		var g: Color = pal[0xA7] if pal.size() > 0xA7 else Color.GREEN
		UiKit.text_line(self, font, Vector2(163, 6), "FINANCIAL REPORT", y, false)
		_lines(Vector2(94, 16), ["WINNINGS:", "BONUSES:", "REPAIR COST:", "PROFIT:"], g, true)
		_lines(Vector2(250, 16), ["$ %sK" % _fmt(int(fs.winnings)), "$ %sK" % _fmt(int(fs.bonuses)),
			"$ %sK" % _fmt(int(fs.repair_cost)), "$ %sK" % _fmt(int(fs.profit))], g, false)
		UiKit.text_line(self, font, Vector2(163, 60), "FIGHT", y, false)
		UiKit.text_line(self, font, Vector2(163, 67), "STATISTICS", y, false)
		var labels: Array = ["HITS LANDED:", "AVERAGE DAMAGE:", "FAILED ATTACKS:", "HIT/MISS RATIO:"]
		_lines(Vector2(120, 79), labels, g, true)
		_lines(Vector2(276, 79), ["0", "0.0", "0", "0%"], g, false)
		UiKit.text_line(self, font, Vector2(163, 108), "OPPONENT", y, false)
		_lines(Vector2(120, 115), labels, g, true)
		_lines(Vector2(276, 115), ["0", "0.0", "0", "0%"], g, false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _lines(at: Vector2, rows: Array, col: Color, right_align: bool) -> void:
	for i: int in rows.size():
		var s: String = rows[i]
		var x: float = at.x
		if right_align:
			x = at.x + 150 - UiKit.text_width(font, s)
		UiKit.text_line(self, font, Vector2(x, at.y + i * 7), s, col, false)


static func _fmt(v: int) -> String:
	var s: String = str(absi(v))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if v < 0 else "") + s + out


# ---- HD green holo layout (HoloUi; F4 / --menu-2d = original VS.BK report) ----------------

var _stage: HarStage3D


func _set_hd(on: bool) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if on else CanvasItem.TEXTURE_FILTER_NEAREST
	if on and _stage == null:
		_stage = HarStage3D.new()
		add_child(_stage)
		var p: Dictionary = TournamentRun.pilot()
		_stage.set_har(int(p.get("har_id", 0)), [int(p.get("color_1", 0)), int(p.get("color_2", 0)), int(p.get("color_3", 0))], false, _har_ramp(p))
	elif not on and _stage != null:
		_stage.queue_free()
		_stage = null
	set_process(on)
	queue_redraw()


## palette_load_player_colors(&pilot->palette): ALTPALS for colours < 16, else the photo palette.
func _har_ramp(p: Dictionary) -> PackedColorArray:
	var out: PackedColorArray = PackedColorArray()
	out.resize(48)
	var alt: PackedColorArray = SpriteCache.load_altpal()
	var ph: Dictionary = TournamentRun.photo_for(p, true)
	var cols: Array = [int(p.get("color_3", 0)), int(p.get("color_2", 0)), int(p.get("color_1", 0))]
	for dst: int in 3:
		for k: int in 16:
			var c: int = cols[dst]
			if c < 16 and alt.size() == 256:
				out[dst * 16 + k] = alt[c * 16 + k]
			elif not ph.is_empty():
				out[dst * 16 + k] = ph.pal[dst * 16 + k]
			elif alt.size() == 256:
				out[dst * 16 + k] = alt[k]
	return out


func _process(_d: float) -> void:
	queue_redraw()


## Original VS.BK plug report layout (vs.c): HAR picture anim 5 at (160,0) -> 3D HAR in the
## same box, Plug portrait anim 2 at (-10,150), his text (90,156,200,55), FINANCIAL REPORT /
## FIGHT STATISTICS rows at the original coordinates; panels redrawn as green holo.
func _sprite_rect(anim: int, idx: int, ox: int, oy: int) -> Rect2:
	if bk == null or bk.anims.get(anim) == null or idx >= (bk.anims[anim] as AfFile.AfMove).sprites.size():
		return Rect2()
	var s: AfFile.AfSprite = bk.anims[anim].sprites[idx]
	return Rect2(PalTex.sprite_pos(s, ox, oy), Vector2(s.w, s.h))


func _obj_tex(anim: int, idx: int) -> Texture2D:
	if bk == null or bk.anims.get(anim) == null or idx >= (bk.anims[anim] as AfFile.AfMove).sprites.size():
		return null
	var s: AfFile.AfSprite = bk.anims[anim].sprites[idx]
	var key: String = "%d/%d" % [anim, idx]
	if not tex_cache.has(key):
		tex_cache[key] = PalTex.make(s.pixels, s.w, s.h, pal, 0)
	return tex_cache[key]


func _draw_hd() -> void:
	var L: HoloLayout = HoloLayout.new(self, size, font)
	var room: Array = []
	if bk != null:
		if not tex_cache.has("bg"):
			tex_cache["bg"] = bk.background_texture(pal)
		room.append([tex_cache["bg"], Rect2(0, 0, 320, 200)])
	L.backdrop(size, room)
	var fs: Dictionary = TournamentRun.fight
	var pt: int = int(fs.get("plug_text", 2))
	var happy: bool = pt == TournamentRun.PLUG_ENHANCEMENT or (pt >= TournamentRun.PLUG_WIN_BIG and pt < TournamentRun.PLUG_WIN_BIG + 3)
		# where anim 5 + har stands in the cage (measured on the original screen)
	var hr: Rect2 = Rect2(30, 0, 95, 140)
	if _stage != null:
		var sr: Rect2 = L.r(hr)
		var h: float = sr.size.y * 1.1
		var w: float = h * 640.0 / 720.0
		draw_texture_rect(_stage.get_texture(), Rect2(sr.get_center().x - w * 0.5, sr.end.y - h, w, h), false)
	# Plug: portrait in a holo frame + text panel
	var pr: Rect2 = _sprite_rect(2, 1 if happy else 0, -10, 150)
	L.panel(Rect2(86, 152, 230, 46), HoloUi.AMBER, Color(0.02, 0.04, 0.02, 0.85), 4.0)
	var lynn: Texture2D = _lynn_tex(pt)
	if lynn != null:
		L.panel(LYNN_RECT, HoloUi.AMBER, Color(0.02, 0.04, 0.02, 0.85), 4.0)
		draw_texture_rect(lynn, L.r(LYNN_RECT.grow(-1)), false)
		L.text_line(Vector2(90, 145), TournamentRun.MECHANIC_NAME, HoloUi.AMBER)
	elif pr.size != Vector2.ZERO:
		var ptex: Texture2D = _obj_tex(2, 1 if happy else 0)
		draw_texture_rect(ptex, L.r(pr), false, Color(0.9, 1.0, 0.9, 1.0))
		MenuHud.glow_line(self, MenuHud.cut_rect(L.r(pr.intersection(Rect2(0, 0, 320, 200))), 4 * L.sc), HoloUi.AMBER, maxf(1.0, 0.35 * L.sc))
	L.text_box(Rect2(90, 156, 200, 55), TournamentRun.plug_text(), HoloUi.AMBER, 1, 0)
	if int(fs.get("winner", -1)) >= 0:
		var y: Color = HoloUi.AMBER
		var g: Color = HoloUi.GREEN
		L.panel(Rect2(161, 3, 154, 50), HoloUi.GREEN, Color(0.0, 0.05, 0.04, 0.78), 4.0)
		L.panel(Rect2(161, 56, 154, 91), HoloUi.GREEN, Color(0.0, 0.05, 0.04, 0.78), 4.0)
		L.text_line(Vector2(163, 6), "FINANCIAL REPORT", y)
		_hd_lines(L, Vector2(94, 16), ["WINNINGS:", "BONUSES:", "REPAIR COST:", "PROFIT:"], HoloUi.GREEN_DIM, true)
		_hd_lines(L, Vector2(250, 16), ["$ %sK" % _fmt(int(fs.winnings)), "$ %sK" % _fmt(int(fs.bonuses)),
			"$ %sK" % _fmt(int(fs.repair_cost)), "$ %sK" % _fmt(int(fs.profit))], g, false)
		L.text_line(Vector2(163, 60), "FIGHT", y)
		L.text_line(Vector2(163, 67), "STATISTICS", y)
		var labels: Array = ["HITS LANDED:", "AVERAGE DAMAGE:", "FAILED ATTACKS:", "HIT/MISS RATIO:"]
		_hd_lines(L, Vector2(120, 79), labels, HoloUi.GREEN_DIM, true)
		_hd_lines(L, Vector2(276, 79), ["0", "0.0", "0", "0%"], g, false)
		L.text_line(Vector2(163, 108), "OPPONENT", y)
		_hd_lines(L, Vector2(120, 115), labels, HoloUi.GREEN_DIM, true)
		_hd_lines(L, Vector2(276, 115), ["0", "0.0", "0", "0%"], g, false)


func _hd_lines(L: HoloLayout, at: Vector2, rows: Array, col: Color, right_align: bool) -> void:
	for i: int in rows.size():
		var y: float = at.y + i * 7
		if right_align:
			L.text_line(Vector2(at.x, y), rows[i], col, HORIZONTAL_ALIGNMENT_RIGHT, 150)
		else:
			L.text_line(Vector2(at.x, y), rows[i], col)


func _lynn_tex(pt: int) -> Texture2D:
	var path: String = LYNN_DIR % TournamentRun.mechanic_mood(pt)
	if not tex_cache.has(path):
		var ct: CanvasTexture = null
		if ResourceLoader.exists(path):
			ct = CanvasTexture.new()
			ct.diffuse_texture = load(path)
			ct.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tex_cache[path] = ct
	return tex_cache[path]
