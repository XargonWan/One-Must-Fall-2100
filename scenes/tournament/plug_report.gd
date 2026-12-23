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

var bk: BkFile
var pal: PackedColorArray
var font: OmfBitmapFont
var tex_cache: Dictionary = {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	InputSetup.ensure()
	font = UiKit.font_small()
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
		_stage.set_har(int(p.get("har_id", 0)), [int(p.get("color_1", 0)), int(p.get("color_2", 0)), int(p.get("color_3", 0))])
	elif not on and _stage != null:
		_stage.queue_free()
		_stage = null
	set_process(on)
	queue_redraw()


func _process(_d: float) -> void:
	queue_redraw()


func _draw_hd() -> void:
	var s: float = HoloUi.scale(size)
	var t: float = Time.get_ticks_msec() / 1000.0
	HoloUi.backdrop(self, size, t)
	HoloUi.header(self, size, s, "PLUG REPORT", "TOURNAMENT MODE")
	var top: float = 96 * s
	var bottom: float = size.y - 72 * s
	var fs: Dictionary = TournamentRun.fight
	var hr: Rect2 = Rect2(40 * s, top, 420 * s, bottom - top - 150 * s)
	HoloUi.panel(self, hr, s, "YOUR ROBOT")
	if _stage != null:
		var w: float = hr.size.y * 640.0 / 720.0
		draw_texture_rect(_stage.get_texture(), Rect2(hr.get_center().x - w * 0.5, hr.position.y, w, hr.size.y), false)
	var hid: int = int(TournamentRun.pilot().get("har_id", 0))
	HoloUi.text(self, Vector2(hr.position.x + 18 * s, hr.end.y - 18 * s), OmfLanguage.get_text(31 + hid, MatchSetup.HAR_NAMES[hid]).strip_edges(), int(18 * s), HoloUi.GREEN)
	# Plug's message (original Plug portrait from VS.BK anim 2 if present)
	var mr: Rect2 = Rect2(40 * s, bottom - 135 * s, size.x - 80 * s, 125 * s)
	HoloUi.panel(self, mr, s, "PLUG McELLIS", HoloUi.AMBER)
	var pt: int = int(fs.get("plug_text", 2))
	var happy: bool = pt == TournamentRun.PLUG_ENHANCEMENT or (pt >= TournamentRun.PLUG_WIN_BIG and pt < TournamentRun.PLUG_WIN_BIG + 3)
	var face: Rect2 = Rect2(mr.position.x + 16 * s, mr.position.y + 16 * s, 120 * s, 100 * s)
	var ptex: Texture2D = PilotPortraits.by_slug("plug", "vs")
	if ptex == null and bk != null:
		var m: AfFile.AfMove = bk.anims.get(2)
		var idx: int = 1 if happy else 0
		if m != null and idx < m.sprites.size():
			var key: String = "plug/%d" % idx
			if not tex_cache.has(key):
				var sp: AfFile.AfSprite = m.sprites[idx]
				tex_cache[key] = PalTex.make(sp.pixels, sp.w, sp.h, pal, 0)
			ptex = tex_cache[key]
	HoloUi.portrait(self, ptex, face, s, false, HoloUi.AMBER, t)
	HoloUi.paragraph(self, Rect2(face.end.x + 20 * s, mr.position.y + 18 * s, mr.end.x - face.end.x - 40 * s, mr.size.y - 24 * s),
			TournamentRun.plug_text(), int(15 * s), HoloUi.AMBER)
	var rx: float = hr.end.x + 24 * s
	var rw: float = size.x - 40 * s - rx
	if int(fs.get("winner", -1)) >= 0:
		var fr: Rect2 = Rect2(rx, top, rw, 150 * s)
		HoloUi.panel(self, fr, s, "FINANCIAL REPORT")
		var rows: Array = [["WINNINGS", int(fs.winnings)], ["BONUSES", int(fs.bonuses)], ["REPAIR COST", int(fs.repair_cost)], ["PROFIT", int(fs.profit)]]
		for i: int in rows.size():
			var y: float = fr.position.y + (40 + i * 26) * s
			var c: Color = HoloUi.AMBER if i == 3 else HoloUi.GREEN
			if i == 3:
				draw_line(Vector2(fr.position.x + 20 * s, y - 18 * s), Vector2(fr.end.x - 20 * s, y - 18 * s), HoloUi.dim(HoloUi.GREEN, 0.3), 1.0)
			HoloUi.text(self, Vector2(fr.position.x + 24 * s, y), rows[i][0], int(15 * s), HoloUi.GREEN_DIM)
			HoloUi.text(self, Vector2(fr.position.x, y), "$ %sK" % _fmt(rows[i][1]), int(15 * s), c, HORIZONTAL_ALIGNMENT_RIGHT, fr.size.x - 24 * s)
		var sr: Rect2 = Rect2(rx, fr.end.y + 24 * s, rw, hr.end.y - fr.end.y - 24 * s)
		HoloUi.panel(self, sr, s, "FIGHT STATISTICS")
		var labels: Array = ["HITS LANDED", "AVERAGE DAMAGE", "FAILED ATTACKS", "HIT/MISS RATIO"]
		var vals: Array = ["0", "0.0", "0", "0%"]
		HoloUi.text(self, Vector2(sr.position.x, sr.position.y + 30 * s), "YOU", int(13 * s), HoloUi.P1, HORIZONTAL_ALIGNMENT_RIGHT, sr.size.x - 150 * s)
		HoloUi.text(self, Vector2(sr.position.x, sr.position.y + 30 * s), "OPPONENT", int(13 * s), HoloUi.P2, HORIZONTAL_ALIGNMENT_RIGHT, sr.size.x - 24 * s)
		for i: int in labels.size():
			var y2: float = sr.position.y + (56 + i * 24) * s
			HoloUi.text(self, Vector2(sr.position.x + 24 * s, y2), labels[i], int(14 * s), HoloUi.GREEN_DIM)
			HoloUi.text(self, Vector2(sr.position.x, y2), vals[i], int(14 * s), HoloUi.GREEN, HORIZONTAL_ALIGNMENT_RIGHT, sr.size.x - 150 * s)
			HoloUi.text(self, Vector2(sr.position.x, y2), vals[i], int(14 * s), HoloUi.GREEN, HORIZONTAL_ALIGNMENT_RIGHT, sr.size.x - 24 * s)
	else:
		var er: Rect2 = Rect2(rx, top, rw, hr.size.y)
		HoloUi.panel(self, er, s, "FINANCIAL REPORT")
		HoloUi.text(self, Vector2(er.position.x, er.get_center().y), "NO FIGHT RESULT", int(18 * s), HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_CENTER, er.size.x)
	HoloUi.hint_bar(self, size, s, [["PUNCH", "CONTINUE"], ["ESC", "MECHLAB"], ["F4", "2D"]])
