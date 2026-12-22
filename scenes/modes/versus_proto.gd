## VERSUS test mode: Jaguar vs Jaguar (any HAR id) on ARENA0, driven by the authoritative
## MatchSim. Presentation only reads simulation state; the clock converts wall time to
## OMF ticks (game_state_ms_per_dyntick). Sprites are the original AF frames decoded with
## the arena palette + ALTPALS player colours (local data only, git-ignored).
## Keys: P1 arrows + A punch / S kick, P2 I J K L + O punch / P kick, pads 1/2.
## F1 debug overlay, F2 3D blockout overlay, ESC back to menu.
extends Control

const A = preload("res://src/simulation/arena_const.gd")
const BASE: Vector2 = Vector2(320, 200)
const MENU_SCENE: String = "res://scenes/ui/main_menu.tscn"
const LOCAL_UI: String = "res://assets/ui/unlicensed/"
const MUSIC: String = "res://assets/audio/unlicensed/original/arena0.ogg"
const BLOCKOUT: String = "res://assets/hars/jaguar/models/jaguar_blockout.glb"
const PILOTS: Array = [
	{"name": "CRYSTAL", "power": 5, "agility": 16, "endurance_level": 9, "colors": [5, 11, 8]},
	{"name": "STEFFAN", "power": 13, "agility": 9, "endurance_level": 8, "colors": [10, 15, 7]},
]
const HAR_NAMES: PackedStringArray = ["JAGUAR", "SHADOW", "THORN", "PYROS", "ELECTRA", "KATANA", "SHREDDER",
	"FLAIL", "GARGOYLE", "CHRONOS", "NOVA"]
const MODES: PackedStringArray = ["1 PLAYER VS CPU", "2 PLAYERS", "CPU VS CPU (DEMO)"]

enum { PHASE_SELECT, PHASE_FIGHT, PHASE_NO_DATA }

var phase: int = PHASE_SELECT
var mode: int = 0
var har_ids: Array[int] = [0, 0]
var sim: MatchSim
var clock: SimClock = SimClock.new()
var ctrls: Array[InputController] = [InputController.new(), InputController.new()]
var ais: Array = [null, null]
var cache: SpriteCache = SpriteCache.new()
var afs: Array = []
var bk: BkFile
var bg_tex: Texture2D
var font: OmfBitmapFont
var small_font: OmfBitmapFont
var debug: bool = false
var show_3d: bool = false
var banner: String = ""
var banner_ticks: int = 0
var sparks: Array = [] # [x, y, ttl, color]
var end_timer: float = -1.0
var viewport3d: SubViewport
var models: Array[Node3D] = []
var _t: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_setup_input_map()
	font = OmfBitmapFont.load_font(LOCAL_UI + "fonts/graphchr.png", 8)
	small_font = OmfBitmapFont.load_font(LOCAL_UI + "fonts/charsmal.png", 6)
	for i: int in 2:
		afs.append(OriginalData.load_af(har_ids[i]))
	if afs[0] == null or afs[1] == null:
		phase = PHASE_NO_DATA
	bk = BkFile.load_path(OriginalData.find("ARENA0.BK"))
	var pal: PackedColorArray = PackedColorArray()
	if bk != null and not bk.palettes.is_empty():
		pal = bk.palettes[0]
		bg_tex = bk.background_texture(pal)
	cache.setup(pal, SpriteCache.load_altpal(), [PILOTS[0].colors, PILOTS[1].colors])
	_play_music()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for a: String in args:
		if a.begins_with("--versus-mode="):
			mode = clampi(a.get_slice("=", 1).to_int(), 0, 2)
		elif a == "--versus-debug":
			debug = true
		elif a == "--versus-3d":
			show_3d = true
	if "--versus-autostart" in args and phase == PHASE_SELECT:
		_start_fight()


func _setup_input_map() -> void:
	var keys: Dictionary = {
		"p1_up": [KEY_UP], "p1_down": [KEY_DOWN], "p1_left": [KEY_LEFT], "p1_right": [KEY_RIGHT],
		"p1_punch": [KEY_A], "p1_kick": [KEY_S],
		"p2_up": [KEY_I], "p2_down": [KEY_K], "p2_left": [KEY_J], "p2_right": [KEY_L],
		"p2_punch": [KEY_O], "p2_kick": [KEY_P],
	}
	for action: String in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.4)
		for k: int in keys[action]:
			var ev: InputEventKey = InputEventKey.new()
			ev.physical_keycode = k as Key
			InputMap.action_add_event(action, ev)
		var dev: int = 0 if action.begins_with("p1") else 1
		var name: String = action.substr(3)
		match name:
			"up": _add_pad(action, dev, JOY_BUTTON_DPAD_UP, JOY_AXIS_LEFT_Y, -1.0)
			"down": _add_pad(action, dev, JOY_BUTTON_DPAD_DOWN, JOY_AXIS_LEFT_Y, 1.0)
			"left": _add_pad(action, dev, JOY_BUTTON_DPAD_LEFT, JOY_AXIS_LEFT_X, -1.0)
			"right": _add_pad(action, dev, JOY_BUTTON_DPAD_RIGHT, JOY_AXIS_LEFT_X, 1.0)
			"punch":
				_add_pad(action, dev, JOY_BUTTON_X, -1, 0)
				_add_pad(action, dev, JOY_BUTTON_Y, -1, 0)
			"kick":
				_add_pad(action, dev, JOY_BUTTON_A, -1, 0)
				_add_pad(action, dev, JOY_BUTTON_B, -1, 0)


func _add_pad(action: String, dev: int, button: int, axis: int, axis_value: float) -> void:
	var b: InputEventJoypadButton = InputEventJoypadButton.new()
	b.device = dev
	b.button_index = button as JoyButton
	InputMap.action_add_event(action, b)
	if axis >= 0:
		var m: InputEventJoypadMotion = InputEventJoypadMotion.new()
		m.device = dev
		m.axis = axis as JoyAxis
		m.axis_value = axis_value
		InputMap.action_add_event(action, m)


func _play_music() -> void:
	if not ResourceLoader.exists(MUSIC):
		return
	var stream: AudioStream = load(MUSIC)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = -6.0
	add_child(p)
	p.play()


func _start_fight() -> void:
	var pilots: Array = [PILOTS[0], PILOTS[1]]
	sim = MatchSim.new(afs, har_ids, pilots, int(Time.get_unix_time_from_system()) & 0x7FFFFFFF)
	ais = [null, null]
	if mode == 0:
		ais[1] = BasicAi.new(1, 7)
	elif mode == 2:
		ais[0] = BasicAi.new(0, 3)
		ais[1] = BasicAi.new(1, 7)
	phase = PHASE_FIGHT
	end_timer = -1.0
	if show_3d:
		_ensure_3d()


func _held(p: int) -> int:
	var pre: String = "p%d_" % (p + 1)
	var h: int = 0
	if Input.is_action_pressed(pre + "up"): h |= A.ACT_UP
	if Input.is_action_pressed(pre + "down"): h |= A.ACT_DOWN
	if Input.is_action_pressed(pre + "left"): h |= A.ACT_LEFT
	if Input.is_action_pressed(pre + "right"): h |= A.ACT_RIGHT
	if Input.is_action_pressed(pre + "punch"): h |= A.ACT_PUNCH
	if Input.is_action_pressed(pre + "kick"): h |= A.ACT_KICK
	return h


func _process(delta: float) -> void:
	_t += delta
	if phase == PHASE_FIGHT and sim != null:
		clock.ms_per_tick = float(sim.ms_per_tick())
		var n: int = clock.advance(delta * 1000.0)
		for i: int in n:
			if sim.finished:
				break
			var acts: Array = [0, 0]
			for p: int in 2:
				var held: int = ais[p].think(sim) if ais[p] != null else _held(p)
				acts[p] = ctrls[p].poll(held)
			sim.events.clear()
			sim.step(acts)
			_handle_events()
		if banner_ticks > 0:
			banner_ticks -= n
		for s: Array in sparks:
			s[2] -= n
		sparks = sparks.filter(func(s: Array) -> bool: return s[2] > 0)
		if sim.finished:
			if end_timer < 0.0:
				end_timer = 3.0
			end_timer -= delta
			if end_timer <= 0.0:
				get_tree().change_scene_to_file(MENU_SCENE)
		if show_3d:
			_update_3d()
	queue_redraw()


func _handle_events() -> void:
	for e: Dictionary in sim.events:
		match e.type:
			"round_start":
				banner = "READY" if e.rounds == 1 else "ROUND %d" % (e.round + 1)
				banner_ticks = 60
			"fight":
				banner = "FIGHT!"
				banner_ticks = 40
			"hit":
				sparks.append([e.x, e.y, 8, Color(1, 0.85, 0.3)])
			"block":
				sparks.append([e.x, e.y, 8, Color(0.5, 0.8, 1)])
			"ko":
				banner = "K.O."
				banner_ticks = 80
			"match_over":
				banner = "PLAYER %d WINS" % (e.winner + 1)
				banner_ticks = 100000


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().change_scene_to_file(MENU_SCENE)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F1:
			debug = not debug
		elif event.keycode == KEY_F2:
			show_3d = not show_3d
			if show_3d:
				_ensure_3d()
			elif viewport3d != null:
				viewport3d.get_parent().remove_child(viewport3d)
				viewport3d.queue_free()
				viewport3d = null
				models.clear()
	if phase == PHASE_SELECT:
		if event.is_action_pressed("ui_down"):
			mode = (mode + 1) % MODES.size()
		elif event.is_action_pressed("ui_up"):
			mode = (mode + MODES.size() - 1) % MODES.size()
		elif event.is_action_pressed("ui_accept"):
			_start_fight()


# ---- 3D blockout overlay (F2) ------------------------------------------------

func _ensure_3d() -> void:
	if viewport3d != null or not ResourceLoader.exists(BLOCKOUT):
		return
	viewport3d = SubViewport.new()
	viewport3d.size = Vector2i(320 * 4, 200 * 4)
	viewport3d.transparent_bg = true
	viewport3d.own_world_3d = true
	viewport3d.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport3d)
	var cam: Camera3D = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 200 * 0.05
	cam.position = Vector3(0, 5, 20)
	viewport3d.add_child(cam)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -30, 0)
	viewport3d.add_child(sun)
	var scene: PackedScene = load(BLOCKOUT)
	for i: int in 2:
		var m: Node3D = scene.instantiate()
		viewport3d.add_child(m)
		models.append(m)


func _update_3d() -> void:
	if sim == null:
		return
	for i: int in models.size():
		var h: Har = sim.hars[i]
		models[i].position = Vector3((h.px() - 160) * 0.05, (200 - h.py()) * 0.05, 0)
		models[i].rotation_degrees.y = 180.0 if h.direction == A.FACE_RIGHT else 0.0


# ---- drawing ------------------------------------------------------------------

func _scale() -> float:
	return minf(size.x / BASE.x, size.y / BASE.y)


func _origin() -> Vector2:
	return (size - BASE * _scale()) * 0.5


func _text(f: OmfBitmapFont, pos: Vector2, s: String, c: Color, centered: bool = false) -> void:
	if f != null:
		if centered:
			pos.x -= f.text_width(s) / 2.0
		f.draw(self, pos + Vector2(1, 1), s, Color(0, 0, 0, 0.8))
		f.draw(self, pos, s, c)
	else:
		var df: Font = ThemeDB.fallback_font
		var fs: int = 8
		if centered:
			pos.x -= df.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x / 2.0
		draw_string(df, pos + Vector2(0, 7), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	var shake: Vector2 = Vector2.ZERO
	if sim != null and (sim.screen_shake_horizontal > 0 or sim.screen_shake_vertical > 0):
		shake = Vector2(sin(sim.screen_shake_horizontal) * 5.0 * sim.screen_shake_horizontal / 15.0,
				sin(sim.screen_shake_vertical) * 5.0 * sim.screen_shake_vertical / 15.0)
	draw_set_transform(_origin() + shake * _scale(), 0.0, Vector2(_scale(), _scale()))
	if bg_tex != null:
		draw_texture(bg_tex, Vector2.ZERO)
	else:
		draw_rect(Rect2(0, 0, 320, 200), Color(0.08, 0.1, 0.16))
		draw_rect(Rect2(0, A.FLOOR, 320, 10), Color(0.2, 0.18, 0.15))
	if show_3d and viewport3d != null:
		# 3D blockout drawn behind the sprites (rest pose only, not animated yet)
		draw_texture_rect(viewport3d.get_texture(), Rect2(Vector2.ZERO, BASE), false, Color(1, 1, 1, 0.85))
	match phase:
		PHASE_NO_DATA:
			_draw_no_data()
		PHASE_SELECT:
			_draw_select()
		PHASE_FIGHT:
			_draw_fight()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_no_data() -> void:
	# Fallback blockout boxes so the screen still shows the intended layout.
	for i: int in 2:
		var x: float = [A.HAR1_START_POS, A.HAR2_START_POS][i]
		draw_rect(Rect2(x - 15, A.FLOOR - 70, 30, 70), Color(0.6, 0.3, 0.2) if i == 0 else Color(0.2, 0.4, 0.7))
	_text(font, Vector2(160, 40), "ORIGINAL DATA MISSING", Color("#ffc779"), true)
	_text(small_font, Vector2(160, 60), "COPY FIGHTR0.AF AND ARENA0.BK", Color.WHITE, true)
	_text(small_font, Vector2(160, 70), "RUN TOOLS/EXTRACTION/EXTRACT_LOCAL.PY", Color.WHITE, true)
	_text(small_font, Vector2(160, 90), "ESC: BACK", Color(0.8, 0.8, 0.8), true)


func _draw_select() -> void:
	draw_rect(Rect2(60, 50, 200, 100), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(60, 50, 200, 100), Color("#ffc779"), false)
	_text(font, Vector2(160, 58), "%s VS %s" % [HAR_NAMES[har_ids[0]], HAR_NAMES[har_ids[1]]], Color("#ffc779"), true)
	for i: int in MODES.size():
		var c: Color = Color.WHITE if i == mode else Color("#796945")
		_text(font, Vector2(160, 78 + i * 12), MODES[i], c, true)
	_text(small_font, Vector2(160, 122), "UP/DOWN SELECT  ENTER START", Color(0.8, 0.8, 0.8), true)
	_text(small_font, Vector2(160, 132), "P1 ARROWS A=PUNCH S=KICK", Color(0.7, 0.7, 0.7), true)
	_text(small_font, Vector2(160, 140), "P2 IJKL O=PUNCH P=KICK", Color(0.7, 0.7, 0.7), true)


func _sprite_rect(o: SimObject, s: AfFile.AfSprite) -> Array:
	var flip: int = o.flipmode
	if o.direction == A.FACE_LEFT:
		flip ^= A.FLIP_HORIZONTAL
	var w: int = s.w
	var h: int = s.h * o.y_percent / 100
	var x: int
	var y: int
	if (o.flipmode & A.FLIP_VERTICAL) != 0:
		y = o.py() - (s.y - o.o_correction_y) - h
		if o.anim_id == Har.ANIM_JUMPING:
			y -= AfFile.JUMP_COORD_ADJUSTMENT * 2
	else:
		y = o.py() + (s.y + o.o_correction_y)
	if (flip & A.FLIP_HORIZONTAL) != 0:
		x = o.px() - (s.x + o.o_correction_x) - w
	else:
		x = o.px() + (s.x + o.o_correction_x)
	return [Rect2(x, y, w, h), flip]


func _owner_player(o: SimObject) -> int:
	if o is Har:
		return (o as Har).player_id
	var oh: Har = o.owner_har() as Har
	return oh.player_id if oh != null else 0


func _draw_object(o: SimObject, shadow: bool) -> void:
	var s: AfFile.AfSprite = o.current_sprite()
	if s == null:
		return
	var p: int = _owner_player(o)
	var tex: ImageTexture = cache.texture(p, "af", o.anim_id, o.cur_sprite_id, s)
	if tex == null:
		return
	var rf: Array = _sprite_rect(o, s)
	var r: Rect2 = rf[0]
	var flip: int = rf[1]
	var alpha: float = 1.0
	if o.sprite_duration > 0:
		var moment: float = float(o.sprite_timer) / float(o.sprite_duration)
		alpha = clampf(o.blend_start + (o.blend_finish - o.blend_start) * moment, 0, 255) / 255.0
	else:
		alpha = o.blend_finish / 255.0
	if (o.frame_effects & 1) != 0 or (o is Har and (o as Har).in_stasis_ticks > 0):
		alpha *= 0.6
	var dst: Rect2 = r
	if shadow:
		var sh: float = r.size.y / 4.0
		var sy: float = A.FLOOR + (s.y + o.o_correction_y) * o.y_percent / 100.0 / 4.0
		dst = Rect2(r.position.x, sy, r.size.x, sh)
	var tflip: int = flip & (A.FLIP_HORIZONTAL | (0 if shadow else A.FLIP_VERTICAL))
	if tflip != 0:
		tex = cache.texture(p, "af", o.anim_id, o.cur_sprite_id, s, tflip)
	var mod: Color = Color(0, 0, 0, 0.45 * alpha) if shadow else Color(1, 1, 1, alpha)
	draw_texture_rect(tex, dst, false, mod)
	if debug and not shadow:
		draw_rect(r, Color(0, 1, 0, 0.6), false, 0.5)
		draw_rect(Rect2(o.px() - 2, o.py() - 2, 4, 4), Color(1, 0, 1))
		if o.anim != null and not o.hit_pixels_disabled:
			var fl: int = -1 if o.direction == A.FACE_LEFT else 1
			for cc: Array in o.anim.coords:
				if cc[2] == o.cur_sprite_id:
					draw_rect(Rect2(o.px() + cc[0] * fl, o.py() + cc[1], 1, 1), Color(1, 0.1, 0.1))


func _draw_fight() -> void:
	for o: SimObject in sim.objects:
		if o.cast_shadow:
			_draw_object(o, true)
	# HARs in list order, projectiles/effects on top
	for o: SimObject in sim.objects:
		if o is Har:
			_draw_object(o, false)
	for o: SimObject in sim.objects:
		if not (o is Har):
			_draw_object(o, false)
	for s: Array in sparks:
		var rr: float = 2.0 + (8 - s[2]) * 0.8
		draw_circle(Vector2(s[0], s[1]), rr, Color(s[3], s[2] / 8.0))
	_draw_hud()
	if debug:
		_draw_debug()


func _draw_hud() -> void:
	for i: int in 2:
		var h: Har = sim.hars[i]
		var x0: float = 8.0 if i == 0 else 192.0
		var hp: float = clampf(float(h.health) / float(h.health_max), 0.0, 1.0)
		var en: float = 0.0
		if h.endurance >= 0:
			en = clampf(float(h.endurance_max - h.endurance) / float(h.endurance_max), 0.0, 1.0)
		draw_rect(Rect2(x0 - 1, 7, 122, 7), Color(0, 0, 0, 0.8))
		var hw: float = 120.0 * hp
		var hx: float = x0 if i == 1 else x0 + 120.0 - hw
		draw_rect(Rect2(hx, 8, hw, 5), Color(0.85, 0.15, 0.1))
		draw_rect(Rect2(x0 - 1, 15, 122, 4), Color(0, 0, 0, 0.8))
		var ew: float = 120.0 * en
		var ex: float = x0 if i == 1 else x0 + 120.0 - ew
		var flash: bool = en < 0.5 and int(_t * 8) % 2 == 0
		draw_rect(Rect2(ex, 16, ew, 2), Color(0.95, 0.85, 0.2) if not flash else Color(1, 1, 1))
		var label: String = "%s %s" % [PILOTS[i].name, HAR_NAMES[h.har_id]]
		_text(small_font, Vector2(x0 if i == 0 else x0 + 120 - label.length() * 6, 21), label, Color("#ffc779"))
		for k: int in ceili(sim.rounds / 2.0):
			var px: float = (x0 + 4 + k * 8) if i == 0 else (x0 + 112 - k * 8)
			var won: bool = sim.rounds_won[i] > k
			draw_rect(Rect2(px, 29, 5, 5), Color(1, 0.8, 0.2) if won else Color(0.25, 0.25, 0.25))
	var secs: int = sim.round_ticks() * sim.ms_per_tick() / 1000 if sim.arena_state != MatchSim.ARENA_STARTING else 0
	_text(font, Vector2(160, 8), "%02d" % mini(secs, 99), Color.WHITE, true)
	if banner_ticks > 0 and banner != "":
		_text(font, Vector2(160, 80), banner, Color("#ffc779"), true)


func _draw_debug() -> void:
	draw_rect(Rect2(0, 144, 320, 56), Color(0, 0, 0, 0.6))
	for i: int in 2:
		var h: Har = sim.hars[i]
		var f: AnimScript.Frame = h.current_frame()
		var letter: String = char(65 + f.sprite) if f != null else "-"
		var lines: PackedStringArray = [
			"P%d ANIM %d FRAME %s TICK %d %s" % [i + 1, h.anim_id, letter, h.tick, h.st_name()],
			"HP %d/%d END %d/%d" % [h.health, h.health_max, h.endurance, h.endurance_max],
			"POS %d,%d VEL %d,%d IN %s" % [h.px(), h.py(), Fixedpt.to_int(h.vel_x), Fixedpt.to_int(h.vel_y), Har._cstring(h.inputs)],
		]
		for k: int in lines.size():
			_text(small_font, Vector2(4, 146 + (i * 3 + k) * 7), lines[k], Color(0.7, 1, 0.7) if i == 0 else Color(0.7, 0.85, 1))
	_text(small_font, Vector2(4, 190), "TICK %d MS/TICK %d HITPAUSE %d OBJ %d" % [sim.tick, sim.ms_per_tick(), sim.hit_pause, sim.objects.size()], Color(1, 1, 0.6))
