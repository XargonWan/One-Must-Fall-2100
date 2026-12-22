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
	UiKit.play_music(self, "res://assets/audio/unlicensed/original/menu.ogg")


func _unhandled_input(event: InputEvent) -> void:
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
