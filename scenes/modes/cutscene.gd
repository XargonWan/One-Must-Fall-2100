## Text cutscenes. Logical port of OpenOMF src/game/scenes/cutscene.c (MIT, (C) OpenOMF Project):
## SCENE_END (END.BK, ENGLISH.DAT 992, yellow 0xF8 at 10,5) -> SCENE_END1 (END1.BK, 993 + pilot,
## pilot face = anim 3 sprite pilot_id, 0xFD at 10,157) -> SCENE_END2 (END2.BK, 1003 + pilot) -> menu;
## SCENE_TRN_CUTSCENE (tournament BK + the TRN's per-pilot cutscene text, see TournamentRun).
## Lines are split on newlines; punch/kick advances. Not ported: BK ambient animations / face
## effects (anims 10+), the scoreboard after END2.
extends Control

const A = preload("res://src/simulation/arena_const.gd")
const BASE: Vector2 = Vector2(320, 200)
const MENU_SCENE: String = "res://scenes/ui/main_menu.tscn"
const END_TEXT: int = 992
const END1_TEXT: int = 993
const END2_TEXT: int = 1003

enum { STAGE_END, STAGE_END1, STAGE_END2, STAGE_TRN }

static var stage: int = STAGE_END
## Tournament cutscene: BK file name and text pages, next scene when done.
static var trn_bk: String = ""
static var trn_pages: PackedStringArray = []
static var trn_next: String = ""

var bk: BkFile
var pal: PackedColorArray
var font: OmfBitmapFont
var pages: PackedStringArray = []
var pos: int = 0
var text_pos: Vector2 = Vector2(10, 5)
var text_color: Color = Color.YELLOW
var face: int = -1
var tex_cache: Dictionary = {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	InputSetup.ensure()
	font = UiKit.font_small()
	var pid: int = MatchSetup.pilot_ids[0]
	var file: String = "END.BK"
	var text: String = ""
	match stage:
		STAGE_END:
			text = OmfLanguage.get_text(END_TEXT, "CONGRATULATIONS")
			UiKit.play_music(self, "res://assets/audio/unlicensed/original/end.ogg")
		STAGE_END1:
			file = "END1.BK"
			text = OmfLanguage.get_text(END1_TEXT + pid)
			text_pos = Vector2(10, 157)
			face = pid
		STAGE_END2:
			file = "END2.BK"
			text = OmfLanguage.get_text(END2_TEXT + pid)
			text_pos = Vector2(10, 160)
		STAGE_TRN:
			file = trn_bk
			text_pos = Vector2(10, 160)
			UiKit.play_music(self, "res://assets/audio/unlicensed/original/end.ogg")
	bk = BkFile.load_path(OriginalData.find(file)) if not file.is_empty() else null
	if bk != null and not bk.palettes.is_empty():
		pal = bk.palettes[0]
		var ci: int = 0xFD if stage == STAGE_END1 else 0xF8
		text_color = pal[ci]
	if stage == STAGE_TRN:
		pages = trn_pages
	else:
		pages = text.split("\n", false)
	if pages.is_empty():
		pages = [""]


func _unhandled_input(event: InputEvent) -> void:
	var pa: Array = InputSetup.event_action(event)
	var act: int = pa[1] if not pa.is_empty() else 0
	if not ((act & (A.ACT_PUNCH | A.ACT_KICK)) != 0 or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")):
		return
	if pos < pages.size() - 1 and not event.is_action_pressed("ui_cancel"):
		pos += 1
		queue_redraw()
		return
	match stage:
		STAGE_END:
			stage = STAGE_END1
			get_tree().reload_current_scene()
		STAGE_END1:
			stage = STAGE_END2
			get_tree().reload_current_scene()
		STAGE_TRN:
			get_tree().change_scene_to_file(trn_next if not trn_next.is_empty() else MENU_SCENE)
		_:
			stage = STAGE_END
			ArcadeRun.stop()
			get_tree().change_scene_to_file(MENU_SCENE)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	var sc: float = minf(size.x / BASE.x, size.y / BASE.y)
	draw_set_transform((size - BASE * sc) * 0.5, 0.0, Vector2(sc, sc))
	if bk != null:
		if not tex_cache.has("bg"):
			tex_cache["bg"] = bk.background_texture(pal)
		draw_texture(tex_cache["bg"], Vector2.ZERO)
		if face >= 0:
			var m: AfFile.AfMove = bk.anims.get(3)
			if m != null and face < m.sprites.size():
				var s: AfFile.AfSprite = m.sprites[face]
				if not tex_cache.has("face"):
					tex_cache["face"] = PalTex.make(s.pixels, s.w, s.h, pal, 0)
				draw_texture(tex_cache["face"], PalTex.sprite_pos(s, 0, 0))
	PalTex.draw_text(self, font, Rect2(text_pos, Vector2(300, 200 - text_pos.y)), pages[pos], text_color,
			Color(0, 0, 0, 0), Vector2(1, 1), 1, 0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
