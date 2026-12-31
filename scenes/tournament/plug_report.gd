## OMF:2100: Plug McEllis is replaced by Dr. Lynn Yarr (owner art assets/tournament/lynn, three
## expressions picked by TournamentRun.mechanic_mood); Plug's original lines are kept for now.
## Plug McEllis' financial report after a tournament fight (VS.BK with player 2 = NULL).
## Logical port of the plug branch of OpenOMF src/game/scenes/vs.c (create_report_card,
## vs_render_fight_stats, calculate_available_trades) (MIT, (C) OpenOMF Project): Plug portrait
## (anim 2, happy frame 1 after a big win / enhancement), the player's HAR (anim 5), Plug's text
## (ENGLISH.DAT 587 + plug_text), FINANCIAL REPORT and FIGHT STATISTICS. Punch/kick -> mechlab.
## Gantry crew as in vs.c (tournament branch, player 2 = NULL): scientist (anim 8) on a left gantry,
## welder (anim 7, spawns spark anim 6) on another left level, gantry railing (anim 11, top layer),
## run by BkAmbient at STATIC_TICKS. OMF:2100 addition: upstream data has no sound here (VS.BK has
## no 's' tags and the welder gets no sound table), each welder flare (spark anim 6 visible
## run) triggers one weld burst on the tick it is shown (WeldSync); --log-sounds prints the ticks.
## Not ported: damage scrapes on the HAR sprite (anim 9 decals); hit statistics are not tracked by
## the sim yet and show 0.
extends Control

const A = preload("res://src/simulation/arena_const.gd")
const BASE: Vector2 = Vector2(320, 200)
const MECHLAB_SCENE: String = "res://scenes/tournament/mechlab.tscn"
const COLOR_YELLOW: int = 0xCF
## Dr. Lynn Yarr's portrait box: bottom-left corner where Plug's portrait (anim 2) stood.
const LYNN_RECT: Rect2 = Rect2(2, 116, 82, 82)
## Dialogue box: left edge / bottom edge in logical units, max width = this fraction of the screen.
const DLG_LEFT: float = 86.0
const DLG_BOTTOM: float = 198.0
const DLG_MAX_FRAC: float = 0.58


## Max dialogue box width in logical units: a fraction of the screen, never past the right edge.
static func dialogue_max_w(screen: Vector2, sc: float) -> float:
	var edge: float = HoloLayout.edge_margin(screen) / sc
	return minf(DLG_MAX_FRAC * screen.x / sc, screen.x / sc - DLG_LEFT - edge)
const LYNN_DIR: String = "res://assets/tournament/lynn/lynn_%s.png"

var bk: BkFile
var pal: PackedColorArray
var font: OmfBitmapFont
var tex_cache: Dictionary = {}
var crew: BkAmbient
var _fx: Control
var _log_sounds: bool = false
var _force_welder: int = -1
## OMF:2100: welder spark crackle (SOUNDS.DAT id, upstream volume 0..127)
## 'br' frames: upstream brightens what lies beneath via the VGA remap table (EFFECT_GLOW);
## approximated as additive blending of the sprite, boosted.
const GLOW_MOD: Color = Color(2.2, 2.0, 1.6, 1.0)
## Upper-arm angle below horizontal of the anim 5 repair-bay picture per HAR id (measured on the sprite).
## Repair-pose arm length factor per HAR (the sprite's arms are shorter than the model's): Gargoyle R4.
const REPAIR_ARM_LEN: Dictionary = {8: 0.7, 6: 0.68}
const REPAIR_ARM_DEG: Dictionary = {0: 48.0, 10: 42.0, 5: 65.0, 4: 62.0, 7: 55.0, 6: 50.0, 8: 52.0}
## HAR ids whose repair-bay forearms hang straight down from the elbow (Nova).
const REPAIR_FOREARM_DOWN: Array[int] = [10, 5, 7, 6]
## Per-HAR forearm swing from vertical in the repair bay (negative = inward; Katana's hands rest at the hips).
const REPAIR_FOREARM_OUT: Dictionary = {5: -50.0, 7: -40.0, 6: 38.0}
## Katana: blades point outward, this many degrees below horizontal, like the waist spikes of the sprite.
const REPAIR_BLADE_DEG: Dictionary = {5: 15.0}
## Gargoyle: wings (wing_root chain) raised this many degrees in the screen plane, like the sprite's up-out wings.
const REPAIR_WING_DEG: Dictionary = {8: 28.0}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	InputSetup.ensure()
	font = UiKit.font_small()
	# dev: --plug-dev fakes a won tournament fight for screenshots
	if "--plug-dev" in OS.get_cmdline_user_args() and not TournamentRun.active:
		var t: Array = TournamentRun.list_tournaments()
		if not t.is_empty():
			var dev_pilot: Dictionary = TournamentRun.new_pilot("DEV PILOT", 0, 0)
			for ha: String in OS.get_cmdline_user_args():
				if ha.begins_with("--plug-har="): # dev: render the bay for this HAR id
					dev_pilot.har_id = ha.trim_prefix("--plug-har=").to_int()
			TournamentRun.start_tournament(dev_pilot, t[0])
			TournamentRun.fight = {"winner": 0, "winnings": 120, "bonuses": 15, "repair_cost": 40, "profit": 95, "plug_text": TournamentRun.PLUG_WIN_BIG}
			for a: String in OS.get_cmdline_user_args():
				if a.begins_with("--plug-text="):
					TournamentRun.fight.plug_text = a.trim_prefix("--plug-text=").to_int()
				if a.begins_with("--plug-paint="): # dev: fake signature colour unlocks (ids, comma list)
					TournamentRun.fight.paint_unlocked = Array(a.trim_prefix("--plug-paint=").split(",")).map(func(v: String) -> int: return v.to_int())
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
	_setup_crew()
	_set_hd(HoloUi.is_hd())


## vs.c scene create, scientist/welder/gantry part (tournament: no right-hand gantry).
static func spawn_position(index: int, scientist: bool) -> Vector2:
	match index:
		0:
			if scientist:
				return Vector2(90, 80)
			return [Vector2(90, 80), Vector2(30, 80), Vector2(120, 80)][randi() % 3]
		1:
			if scientist:
				return Vector2(230, 80)
			return [Vector2(230, 80), Vector2(200, 80), Vector2(260, 80)][randi() % 3]
		2:
			return Vector2(90, 118)
		3:
			return Vector2(230, 118)
		4:
			return Vector2(90, 150)
		5:
			return Vector2(230, 150)
	return Vector2(160, 200)


func _setup_crew() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_log_sounds = "--log-sounds" in args
	for a: String in args:
		if a.begins_with("--plug-seed="):
			seed(a.trim_prefix("--plug-seed=").to_int())
		if a.begins_with("--plug-welder="): # dev: force the welder gantry (0, 2, 4)
			_force_welder = a.trim_prefix("--plug-welder=").to_int()
	crew = BkAmbient.new(bk)
	crew.log_ticks = _log_sounds
	var weld: WeldSync = WeldSync.new()
	add_child(weld)
	weld.setup(crew, _log_sounds)
	add_child(WorkshopAmbience.new())
	if bk == null:
		return
	var sp: int = randi() % 4
	if sp % 2 == 1:
		sp -= 1 # there is no right hand gantry
	var sc: Vector2 = spawn_position(sp, true)
	sc.x += 50 if sp % 2 else -50
	crew.add(8, sc, sp % 2 == 1)
	var wp: int = randi() % 6
	while wp % 2 == 1 or wp == sp:
		wp = (randi() % 3) * 2
	if _force_welder >= 0 and _force_welder != sp:
		wp = _force_welder
	crew.add(7, spawn_position(wp, false), wp % 2 == 1, 0, true)
	crew.add(11, Vector2.ZERO, false, 1)
	for a: String in args:
		if a.begins_with("--plug-tick="): # dev: fast-forward the crew to a scene tick (same moment in 2D/HD shots)
			for i: int in a.trim_prefix("--plug-tick=").to_int():
				crew.step()
	if _log_sounds:
		print("[plug] scientist pos=%d at %s, welder pos=%d" % [sp, sc, wp])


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
	_draw_crew(Callable(), 0)
	_draw_crew(Callable(), 1)
	var lynn: Texture2D = _lynn_tex(pt)
	if lynn != null:
		draw_texture_rect(lynn, LYNN_RECT, false)
		UiKit.text_line(self, font, Vector2(90, 149), TournamentRun.MECHANIC_NAME, pal[COLOR_YELLOW], false)
	else:
		_draw_obj(2, 1 if happy else 0, -10, 150)
	var y: Color = pal[COLOR_YELLOW]
	var sh: Color = pal[202]
	PalTex.draw_text(self, font, Rect2(90, 156, 200, 55), TournamentRun.plug_text(), y, sh, Vector2(1, 1), 1, 0)
	var pb: String = _paint_banner()
	if not pb.is_empty():
		PalTex.draw_text(self, font, Rect2(4, 4, 152, 20), pb, y, sh, Vector2(1, 1), 1, 0)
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


## Crew sprites of one render layer; xf maps a logical rect to the screen (identity in 2D, where
## the canvas transform scales). Glowing ('br') frames go to the additive _fx overlay.
func _draw_crew(xf: Callable, layer: int) -> void:
	if crew == null:
		return
	for d: Array in crew.draw_list():
		if int(d[5]) != layer or bool(d[4]):
			continue
		if _bay != null and int(d[0]) == 11: # gantry railing sprite: the 3D bay has real railings
			continue
		var tex: Texture2D = _crew_tex(int(d[0]), int(d[1]), bool(d[3]))
		if tex == null:
			continue
		var r: Rect2 = Rect2(d[2], d[6])
		draw_texture_rect(tex, xf.call(r) if xf.is_valid() else r, false)


func _draw_fx() -> void:
	if crew == null:
		return
	var L: HoloLayout = HoloLayout.new(self, size, font) if HoloUi.hd else null
	var sc: float = minf(size.x / BASE.x, size.y / BASE.y)
	var off: Vector2 = (size - BASE * sc) * 0.5
	for d: Array in crew.draw_list():
		if not bool(d[4]):
			continue
		var tex: Texture2D = _crew_tex(int(d[0]), int(d[1]), bool(d[3]))
		if tex == null:
			continue
		var r: Rect2 = Rect2(d[2], d[6])
		_fx.draw_texture_rect(tex, L.r(r) if L != null else Rect2(off + r.position * sc, r.size * sc), false, GLOW_MOD)


func _crew_tex(anim: int, idx: int, flip: bool) -> Texture2D:
	var key: String = "crew/%d/%d/%s" % [anim, idx, flip]
	if not tex_cache.has(key):
		var s: AfFile.AfSprite = bk.anims[anim].sprites[idx]
		var it: ImageTexture = PalTex.make(s.pixels, s.w, s.h, pal, 0, 0, 255, flip)
		var ct: CanvasTexture = null
		if it != null:
			ct = CanvasTexture.new()
			ct.diffuse_texture = it
			ct.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tex_cache[key] = ct
	return tex_cache[key]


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
var _bay: BayView3D # 3D bay (BAY 3D setting); null = the original 2D bay picture


func _set_hd(on: bool) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if on else CanvasItem.TEXTURE_FILTER_NEAREST
	if on and _stage == null:
		_stage = HarStage3D.new()
		add_child(_stage)
		var p: Dictionary = TournamentRun.pilot()
		_stage.set_har(int(p.get("har_id", 0)), [int(p.get("color_1", 0)), int(p.get("color_2", 0)), int(p.get("color_3", 0))], false, _har_ramp(p))
		_stage.set_repair_pose(float(REPAIR_ARM_DEG.get(int(p.get("har_id", 0)), 40.0)), int(p.get("har_id", 0)) in REPAIR_FOREARM_DOWN,
			float(REPAIR_FOREARM_OUT.get(int(p.get("har_id", 0)), NAN)), float(REPAIR_BLADE_DEG.get(int(p.get("har_id", 0)), NAN)), {}, float(REPAIR_WING_DEG.get(int(p.get("har_id", 0)), NAN)), float(REPAIR_ARM_LEN.get(int(p.get("har_id", 0)), 1.0)))
		if BayView3D.active(): # one 3D world: bay + robot (docs/design/BAY_3D.md), the stage viewport only poses the model
			_bay = BayView3D.new()
			add_child(_bay)
			_bay.host_robot(_stage, _repair_body(int(p.get("har_id", 0))))
	elif not on and _stage != null:
		_stage.queue_free()
		_stage = null
		if _bay != null:
			_bay.queue_free()
			_bay = null
	set_process(true)
	queue_redraw()


## palette_load_player_colors(&pilot->palette): ALTPALS for colours < 16, else the photo palette.
func _har_ramp(p: Dictionary) -> PackedColorArray:
	var out: PackedColorArray = PackedColorArray()
	out.resize(48)
	var alt: PackedColorArray = SpriteCache.load_altpal()
	var ph: Dictionary = TournamentRun.photo_for(p, true)
	var cols: Array = [int(p.get("color_3", 0)), int(p.get("color_2", 0)), int(p.get("color_1", 0))]
	for dst: int in 3:
		var rr: PackedColorArray = PaintJob.ramp(int(cols[dst]), dst, alt, ph.pal if not ph.is_empty() else PackedColorArray())
		for k: int in 16:
			out[dst * 16 + k] = rr[k]
	return out


func _process(d: float) -> void:
	if crew != null:
		crew.update(d)
	if _fx == null:
		_fx = Control.new()
		_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
		var m: CanvasItemMaterial = CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_fx.material = m
		_fx.draw.connect(_draw_fx)
		add_child(_fx)
	_fx.queue_redraw()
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


## Logical rect of the HAR body (head top to feet) inside the anim 5 picture; the sprite also
## carries cage background, so x centre / rows are measured per HAR (default: whole sprite).
const REPAIR_BODY: Dictionary = {}


func _repair_body(har: int) -> Rect2:
	if REPAIR_BODY.has(har):
		return REPAIR_BODY[har]
	return _sprite_rect(5, har, 160, 0)


func _draw_hd() -> void:
	var L: HoloLayout = HoloLayout.new(self, size, font)
	var room: Array = []
	if _bay == null and bk != null:
		if not tex_cache.has("bg"):
			tex_cache["bg"] = bk.background_texture(pal)
		room.append([tex_cache["bg"], Rect2(0, 0, 320, 200)])
	L.backdrop(size, room)
	if _bay != null: # 3D bay + robot, one viewport, full colour (the holo tint is for the flat 2D picture)
		var f: Rect2 = L.r(Rect2(0, 0, 100, 100)) # L.r(0,0,320,200) is the full-bleed rect: use the uniform logical->screen map
		var u: float = f.size.x / 100.0
		var frame: Rect2 = Rect2(f.position, Vector2(320.0, 200.0) * u)
		_bay.set_backdrop_from_screen(frame, L.cover())
		draw_texture_rect(_bay.get_texture(), frame, false)
	var fs: Dictionary = TournamentRun.fight
	var pt: int = int(fs.get("plug_text", 2))
	var happy: bool = pt == TournamentRun.PLUG_ENHANCEMENT or (pt >= TournamentRun.PLUG_WIN_BIG and pt < TournamentRun.PLUG_WIN_BIG + 3)
	# 3D HAR over the anim 5 repair-bay picture (vs.c: (160,0), sprite = har id): front view,
	# body height = REPAIR_BODY rows of that sprite, centred on its body axis
	var har: int = int(TournamentRun.pilot().get("har_id", 0))
	if _stage != null and _bay == null:
		var hr: Rect2 = _repair_body(har)
		var sr: Rect2 = L.r(hr)
		var h: float = sr.size.y
		var w: float = h * float(_stage.size.x) / float(_stage.size.y)
		draw_texture_rect(_stage.get_texture(), Rect2(sr.get_center().x - w * 0.5, sr.position.y, w, h), false)
	_draw_crew(L.r, 0)
	_draw_crew(L.r, 1)
	# Plug: portrait in a holo frame + text panel
	var pr: Rect2 = _sprite_rect(2, 1 if happy else 0, -10, 150)
	# dialogue box sized to its text (rigid, anchored bottom-left next to Lynn; see HoloLayout.dialogue_size)
	var B: HoloLayout = HoloLayout.new(self, size, font, 100000.0, 0.0)
	var ptext: String = TournamentRun.plug_text()
	var dlg: Dictionary = HoloLayout.dialogue_size(ptext, B.adv, B.cell_h, dialogue_max_w(size, B.sc))
	var box: Rect2 = Rect2(Vector2(DLG_LEFT, DLG_BOTTOM) - Vector2(0, (dlg.size as Vector2).y), dlg.size)
	B.panel(box, HoloUi.AMBER, Color(0.02, 0.04, 0.02, 0.85), 4.0)
	var lynn: Texture2D = _lynn_tex(pt)
	if lynn != null:
		# owner: no frame, Lynn cut out (transparent art) standing in the bottom-left corner,
		# anchored to the screen bottom so she doesn't cover the HAR
		var c: Rect2 = HoloUi.content_rect(lynn)
		var dst_full: Rect2 = L.r(LYNN_RECT)
		var h: float = dst_full.size.y
		var w: float = h * c.size.x / c.size.y
		var dst: Rect2 = Rect2(Vector2(dst_full.position.x, size.y - h), Vector2(w, h))
		draw_texture_rect_region(lynn, dst, c)
		B.text_line(Vector2(box.position.x + 2, box.position.y - B.cell_h - 2), TournamentRun.MECHANIC_NAME, HoloUi.AMBER)
	elif pr.size != Vector2.ZERO:
		var ptex: Texture2D = _obj_tex(2, 1 if happy else 0)
		draw_texture_rect(ptex, L.rk(pr), false, Color(0.9, 1.0, 0.9, 1.0))
		MenuHud.glow_line(self, MenuHud.cut_rect(L.r(pr.intersection(Rect2(0, 0, 320, 200))), 4 * L.sc), HoloUi.AMBER, maxf(1.0, 0.35 * L.sc))
	B.text_box(Rect2(box.position.x + 5, box.position.y + 4, box.size.x - 10, box.size.y - 8), ptext, HoloUi.AMBER, 1, 0)
	var pb: String = _paint_banner()
	if not pb.is_empty():
		var pulse: float = 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.006)
		L.panel(Rect2(3, 3, 154, 22), HoloUi.AMBER * Color(1, 1, 1, pulse), Color(0.06, 0.04, 0.0, 0.88), 4.0)
		L.text_box(Rect2(5, 5, 150, 18), pb, HoloUi.AMBER, 1, 1)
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


## OMF:2100 signature colours unlocked by this fight (TournamentRun.record_result -> fight.paint_unlocked).
func _paint_banner() -> String:
	var ids: Array = TournamentRun.fight.get("paint_unlocked", []) as Array
	if ids.is_empty():
		return ""
	var names: PackedStringArray = []
	for id: Variant in ids:
		names.append(PaintJob.color_name(int(id)).to_upper())
	return "NEW PAINT UNLOCKED: %s\nAVAILABLE IN PAINT JOB" % ", ".join(names)
