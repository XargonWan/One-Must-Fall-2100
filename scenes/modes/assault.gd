## ASSAULT mode scene (docs/design/ASSAULT.md): side-scrolling beat-'em-up across a very long asteroid.
## The player's HAR walks left/right/up/down (depth lanes), jumps with its own button (D / pad shoulder),
## punches with A, kicks with S. Scaled-down enemy HARs enter from both sides; reaching the GO >> sign at
## the far right end of the map wins. Simulation: AssaultSim. Presentation only here: procedural space
## background with parallax, the shared HarView3D for every fighter (one slot per spawned enemy), HUD in the
## green holo style of MenuHud / HoloUi.
## Dev flags: --assault-seed=N --assault-x=PX (start there) --assault-bot (scripted player) --assault-hp=N
extends Control

const A = preload("res://src/simulation/arena_const.gd")
const PauseMenu = preload("res://scenes/modes/pause_menu.gd")
const MENU_SCENE: String = "res://scenes/ui/main_menu.tscn"
const LOCAL_UI: String = "res://assets/ui/unlicensed/"
const BLOCKOUT: String = "res://assets/hars/jaguar/models/jaguar_blockout.glb"
const VIEW_H: float = 290.0 ## logical rows visible (the 1v1 arenas show 200): wider so a crowd fits
const TOP: float = 200.0 - VIEW_H ## logical row at the top of the screen (negative: sky above the 320x200 field)
const GREEN: Color = MenuHud.GREEN
const GREEN_DIM: Color = MenuHud.GREEN_DIM
const LANE_Z: float = 0.08 ## 3D depth (m) per lane px, so nearer fighters draw over farther ones

var sim: AssaultSim
var mission: Dictionary = {}
var waves: Array = []
var clock: SimClock = SimClock.new()
var ctrl: InputController = InputController.new()
var cache: SpriteCache = SpriteCache.new()
var view3d: HarView3D
var pause_menu: Control
var font: OmfBitmapFont
var player_af: AfFile
var cam_draw: float = 0.0
var sparks: Array = [] # [x, y, ttl, color]
var banner: String = ""
var banner_t: float = 0.0
var _t: float = 0.0
var _no_data: bool = false
var _bot: bool = "--assault-bot" in OS.get_cmdline_user_args()
var _portrait: Texture2D
var _stars: PackedVector2Array = PackedVector2Array()
var _leaving: bool = false
var _flash: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	InputSetup.ensure()
	font = OmfBitmapFont.load_font(LOCAL_UI + "fonts/graphchr.png", 8)
	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	pause_menu.resumed.connect(func() -> void: clock.paused = false)
	pause_menu.quit_confirmed.connect(func() -> void:
		clock.paused = false
		_leave.call_deferred()) # never change scene inside the input callback
	pause_menu.speed_changed.connect(_set_speed)
	if OriginalData.find("FIGHTR0.AF").is_empty():
		_no_data = true
		return
	var seed: int = int(Time.get_ticks_usec()) & 0x7FFFFFFF
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for a: String in args:
		if a.begins_with("--assault-seed="):
			seed = a.get_slice("=", 1).to_int()
	mission = AssaultMission.load_mission(AssaultRun.mission_id)
	waves = AssaultMission.build(mission, seed)
	var pp: Dictionary = AssaultMission.player_pilot(AssaultRun.state)
	var colors: Array = [pp.colors]
	var ramps: Array = [pp.get("ramp", PackedColorArray())]
	for w: Dictionary in waves:
		for e: Dictionary in w.enemies:
			colors.append(e.pilot.colors)
			ramps.append(e.pilot.get("ramp", PackedColorArray()))
	var bk: BkFile = BkFile.load_path(OriginalData.find("ARENA0.BK"))
	cache.setup(bk.palettes[0] if bk != null and not bk.palettes.is_empty() else PackedColorArray(), SpriteCache.load_altpal(), colors, ramps)
	player_af = OriginalData.load_af(int(pp.har_id))
	var ms: Dictionary = Settings.match_settings() if Settings != null else {}
	ms["tournament"] = true
	ms["rounds"] = 0
	sim = AssaultSim.new(player_af, int(pp.har_id), pp, mission, waves,
		func(id: int) -> AfFile: return OriginalData.load_af(id), seed, ms)
	sim.speed = int(Settings.get_value("gameplay/speed")) + 5
	sim.speed_slowdown_previous = sim.speed
	for a: String in args:
		if a.begins_with("--assault-x="):
			var x: int = a.get_slice("=", 1).to_int()
			sim.hars[0].pos_x = Fixedpt.from_int(x)
			sim.cam_x = clampi(x - 140, 0, sim.length - sim.view_w)
			while sim.next_wave < sim.waves.size() and int(sim.waves[sim.next_wave].x) < x - 200:
				sim.next_wave += 1 # skip the waves behind the start point
		elif a.begins_with("--assault-hp="):
			sim.hars[0].health = clampi(a.get_slice("=", 1).to_int(), 1, sim.hars[0].health_max)
	cam_draw = float(sim.cam_x)
	view3d = HarView3D.new()
	view3d.setup(self, [MatchSetup.HAR_NAMES[int(pp.har_id)].to_lower()], cache.base_palette, BLOCKOUT)
	if not AssaultRun.state.is_empty():
		_portrait = PilotPortraits.for_tournament({"photo_id": AssaultRun.state.photo}, true)
	_make_stars()
	UiKit.play_music(self, CampaignRun.THEME)
	banner = String(mission.title).to_upper()
	banner_t = 3.0


func _make_stars() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2034
	for i: int in 220:
		_stars.append(Vector2(rng.randf() * 1600.0, TOP + rng.randf() * (130.0 - TOP)))


func _set_speed(v: int) -> void:
	if sim == null:
		return
	if sim.speed_slowdown_time >= 0:
		sim.speed_slowdown_previous = v + 5
	else:
		sim.speed = v + 5


## Touch overlay: fight layout (PUNCH/KICK/JUMP/PAUSE) unless paused or finished.
func is_paused() -> bool:
	return _no_data or pause_menu.visible or (sim != null and sim.finished)


func uses_jump() -> bool:
	return true


func _scale() -> float:
	return size.y / VIEW_H


func _unhandled_input(event: InputEvent) -> void:
	if _no_data:
		if PauseMenu.is_toggle(event) or event.is_action_pressed("ui_accept"):
			_leave.call_deferred()
		return
	if pause_menu.visible:
		return
	if sim != null and sim.finished:
		if PauseMenu.is_toggle(event) or event.is_action_pressed("ui_accept") or event.is_action_pressed("p1_punch") or event.is_action_pressed("p1_kick"):
			_leave.call_deferred()
			get_viewport().set_input_as_handled()
		return
	if PauseMenu.is_toggle(event):
		_pause()
		get_viewport().set_input_as_handled()


func _pause() -> void:
	if sim == null or pause_menu.visible:
		return
	pause_menu.forfeit = true
	pause_menu.har_name = MatchSetup.HAR_NAMES[sim.hars[0].har_id]
	pause_menu.font2d = font
	pause_menu.training = null
	pause_menu.sim = sim
	pause_menu.setup_moves([{"name": pause_menu.har_name, "af": player_af}], false, false)
	pause_menu.open()
	clock.paused = true


func _leave() -> void:
	if _leaving or not is_inside_tree():
		return
	_leaving = true
	Sfx.stop_all()
	if sim != null and AssaultRun.active:
		AssaultRun.finish(sim) # damage is kept even when the run is forfeited from the pause menu
	if AssaultRun.active:
		AssaultRun.clear()
		get_tree().change_scene_to_file(CampaignFight.COCKPIT)
	else:
		get_tree().change_scene_to_file(MENU_SCENE)


# ---- per frame ------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if sim == null:
		queue_redraw()
		return
	var s: float = _scale()
	sim.view_w = clampi(int(size.x / s), 320, 800)
	clock.ms_per_tick = float(sim.ms_per_tick())
	var n: int = clock.advance(delta * 1000.0)
	for i: int in n:
		if sim.finished:
			break
		var act: int
		if _bot:
			act = _bot_act()
		else:
			var held: Dictionary = InputSetup.held_assault(0)
			act = ctrl.poll(int(held.act))
			sim.lane_input = int(held.lane)
		sim.events.clear()
		sim.step([act])
		_handle_events()
	for sp: Array in sparks:
		sp[2] -= n
	sparks = sparks.filter(func(sp: Array) -> bool: return sp[2] > 0)
	banner_t -= delta
	_flash = maxf(0.0, _flash - delta * 3.0)
	cam_draw = lerpf(cam_draw, float(sim.cam_x), 1.0 - exp(-delta * 5.0))
	_update_3d()
	queue_redraw()


func _bot_act() -> int:
	var p: Har = sim.hars[0]
	var held: int = 0
	sim.lane_input = 0
	var en: Array[Har] = sim.living_enemies()
	if en.is_empty():
		return ctrl.poll(A.ACT_RIGHT)
	var tg: Har = en[0]
	for e: Har in en:
		if absi(e.px() - p.px()) < absi(tg.px() - p.px()):
			tg = e
	var dx: int = tg.px() - p.px()
	sim.lane_input = signi(tg.lane - p.lane) if absi(tg.lane - p.lane) > 2 else 0
	if absi(dx) > 40:
		held = A.ACT_RIGHT if dx > 0 else A.ACT_LEFT
	elif sim.tick % 12 == 0:
		held = A.ACT_PUNCH
	elif sim.tick % 12 == 6:
		held = A.ACT_KICK
	return ctrl.poll(held)


func _handle_events() -> void:
	for e: Dictionary in sim.events:
		match e.type:
			"sound":
				Sfx.play_event(e)
			"hit":
				var shift: float = _lane_shift(int(e.player))
				sparks.append([e.x, e.y - shift, 8, Color(1, 0.85, 0.3)])
			"block":
				sparks.append([e.x, e.y - _lane_shift(int(e.player)), 8, Color(0.5, 0.8, 1)])
			"spawn":
				_ensure_slot(int(e.player))
			"remove":
				view3d.remove_fighter(int(e.player))
			"wave":
				banner = "WAVE %d / %d" % [e.n, e.of]
				banner_t = 2.0
			"wave_clear":
				banner = "AREA CLEAR"
				banner_t = 2.0
			"goal":
				banner = "MISSION COMPLETE"
				banner_t = 100000.0
			"lost":
				banner = "MISSION FAILED"
				banner_t = 100000.0
			"ko":
				_flash = 0.25


## Pixels a fighter on lane `lane` is lifted above the near floor line (the far lane is 40 px up).
func _lane_shift(id: int) -> float:
	if id < 0 or id >= sim.hars.size():
		return 0.0
	return float(AssaultSim.LANE_MAX - sim.hars[id].lane)


func _ensure_slot(id: int) -> void:
	while view3d.models.size() <= id:
		var slot: int = view3d.models.size()
		var entry: Dictionary = sim.entries.get(slot, {})
		var nm: String = MatchSetup.HAR_NAMES[int(entry.har_id)].to_lower() if not entry.is_empty() else "jaguar"
		view3d.add_fighter(nm, slot)


func _update_3d() -> void:
	if view3d == null:
		return
	var s: float = _scale()
	view3d.resize(Vector2i(maxi(int(size.x), 16), maxi(int(size.y), 16)))
	view3d.set_view(Rect2(cam_draw, TOP, size.x / s, VIEW_H))
	for i: int in sim.hars.size():
		if i >= view3d.models.size() or view3d.models[i] == null or sim.removed.has(i):
			continue
		var h: Har = sim.hars[i]
		var shift: float = _lane_shift(i)
		var sp: AfFile.AfSprite = h.current_sprite()
		var fl: float = 0.4 if h.in_stasis_ticks > 0 else 0.0
		var z: float = h.lane * LANE_Z
		if sp == null:
			view3d.update(i, 0, 0, true, h.anim_id, h.cur_sprite_id, false, fl)
			continue
		var face_right: bool = (h.direction == A.FACE_RIGHT) != ((h.flipmode & A.FLIP_HORIZONTAL) != 0)
		var flip_v: bool = (h.flipmode & A.FLIP_VERTICAL) != 0
		var gy: float = h.py() + h.o_correction_y - shift
		var top_y: float = h.py() + sp.y + h.o_correction_y - shift
		view3d.update(i, h.px() + h.o_correction_x * (1 if h.direction == A.FACE_RIGHT else -1), gy, face_right,
			h.anim_id, h.cur_sprite_id, true, fl, flip_v, h.y_percent / 100.0, top_y, h, float(A.FLOOR) - shift, z)


# ---- drawing --------------------------------------------------------------------------

func _w2s(wx: float, wy: float) -> Vector2:
	var s: float = _scale()
	return Vector2((wx - cam_draw) * s, (wy - TOP) * s)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	if _no_data:
		draw_string(HoloUi.font(), Vector2(40, 80), "ORIGINAL DATA MISSING: ASSAULT needs the OMF 2097 files", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, GREEN)
		return
	if sim == null:
		return
	var s: float = _scale()
	_draw_background(s)
	if view3d != null and view3d.viewport != null:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_texture_rect(view3d.viewport.get_texture(), Rect2(Vector2.ZERO, size), false)
	draw_set_transform(Vector2(-cam_draw * s, -TOP * s), 0.0, Vector2(s, s))
	for sp: Array in sparks:
		var rr: float = 2.0 + (8 - sp[2]) * 0.8
		draw_circle(Vector2(sp[0], sp[1]), rr, Color(sp[3], sp[2] / 8.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_enemy_bars(s)
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, _flash * 0.25))
	_draw_hud()
	_draw_go_arrow()
	_draw_banner()


func _hash(i: int) -> float:
	var x: int = (i * 73856093) ^ (i * 19349663 >> 3) ^ 0x5bd1e995
	x = (x ^ (x >> 13)) * 1274126177
	return float((x ^ (x >> 16)) & 0xffff) / 65535.0


func _layer(par: float) -> void:
	var s: float = _scale()
	draw_set_transform(Vector2(-cam_draw * par * s, -TOP * s), 0.0, Vector2(s, s))


func _ellipse(c: Vector2, rx: float, ry: float, col: Color, n: int = 20) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for k: int in n:
		var a: float = TAU * k / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


func _draw_background(s: float) -> void:
	var vw: float = size.x / s
	# deep space gradient
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var bands: int = 20
	for b: int in bands:
		var k: float = float(b) / bands
		draw_rect(Rect2(0, size.y * k * 0.7, size.x, size.y * 0.7 / bands + 1), Color(0.004 + 0.012 * k, 0.008 + 0.02 * k, 0.03 + 0.07 * k))
	# stars (very slow parallax, wrap every 1600 logical px)
	_layer(0.03)
	for i: int in _stars.size():
		var st: Vector2 = _stars[i]
		var x: float = fposmod(st.x - cam_draw * 0.03, 1600.0) + cam_draw * 0.03
		var tw: float = 0.55 + 0.45 * sin(_t * (1.0 + _hash(i) * 2.0) + i)
		draw_rect(Rect2(x, st.y, 0.8 + _hash(i + 9) * 0.7, 0.8), Color(0.8, 0.9, 1.0, 0.25 + 0.55 * tw * _hash(i + 3)))
	# Earth, huge and low on the left, and the Sun's glare
	_layer(0.02)
	var ec: Vector2 = Vector2(vw * 0.16 + 20.0, -48.0) + Vector2(cam_draw * 0.02, 0)
	_ellipse(ec, 66.0, 66.0, Color(0.15, 0.35, 0.8, 0.12), 40)
	_ellipse(ec, 61.0, 61.0, Color(0.03, 0.09, 0.25), 40)
	_ellipse(ec + Vector2(-5, -4), 55.0, 55.0, Color(0.07, 0.22, 0.55), 40)
	_ellipse(ec + Vector2(-10, -8), 44.0, 44.0, Color(0.12, 0.34, 0.72), 36)
	for k: int in 9:
		var a: float = _hash(k) * TAU
		var r: float = _hash(k + 20) * 38.0
		_ellipse(ec + Vector2(cos(a), sin(a)) * r + Vector2(-8, -6), 7.0 + _hash(k + 40) * 9.0, 2.0 + _hash(k + 60) * 2.0, Color(0.9, 0.95, 1.0, 0.28))
	for k: int in 5:
		var a2: float = _hash(k + 80) * TAU
		var r2: float = _hash(k + 90) * 34.0
		_ellipse(ec + Vector2(cos(a2), sin(a2)) * r2 + Vector2(-12, -8), 6.0 + _hash(k + 100) * 8.0, 4.0 + _hash(k + 110) * 4.0, Color(0.18, 0.42, 0.2, 0.55))
	var sun: Vector2 = Vector2(vw * 0.82, -96.0) + Vector2(cam_draw * 0.02, 0)
	for k: int in 4:
		_ellipse(sun, 5.0 + k * 7.0, 5.0 + k * 7.0, Color(1.0, 0.9, 0.6, 0.18 - k * 0.04), 20)
	_ellipse(sun, 3.0, 3.0, Color(1, 1, 0.9), 12)
	# far ridge
	_layer(0.22)
	var x0: float = floorf(cam_draw * 0.22 / 24.0) * 24.0 - 48.0
	var pts: PackedVector2Array = PackedVector2Array()
	var xx: float = x0
	while xx < x0 + vw + 120.0:
		pts.append(Vector2(xx, 112.0 - _hash(int(xx / 24.0) + 500) * 22.0))
		xx += 24.0
	pts.append(Vector2(xx, 140))
	pts.append(Vector2(x0, 140))
	draw_colored_polygon(pts, Color(0.07, 0.07, 0.09))
	# mining structures
	_layer(0.55)
	var first: int = int(floorf(cam_draw * 0.55 / 150.0)) - 1
	for i: int in range(first, first + int(vw / 150.0) + 3):
		_structure(i, float(i) * 150.0 + _hash(i + 700) * 60.0, 138.0)
	# regolith ground
	_ground(s, vw)
	_layer(1.0)
	_goal_sign()


func _structure(i: int, x: float, y: float) -> void:
	var kind: int = int(_hash(i + 300) * 5.0)
	var steel: Color = Color(0.13, 0.14, 0.17)
	var lit: Color = Color(1.0, 0.82, 0.4, 0.9)
	match kind:
		0: # derrick
			var h: float = 56.0 + _hash(i + 1) * 18.0
			draw_colored_polygon(PackedVector2Array([Vector2(x - 12, y), Vector2(x - 3, y - h), Vector2(x + 3, y - h), Vector2(x + 12, y)]), steel)
			for k: int in 5:
				var yy: float = y - h * (k + 1) / 6.0
				draw_line(Vector2(x - 9 + k, yy), Vector2(x + 9 - k, yy + 8), Color(0.3, 0.32, 0.38), 1.0)
				draw_line(Vector2(x + 9 - k, yy), Vector2(x - 9 + k, yy + 8), Color(0.3, 0.32, 0.38), 1.0)
			draw_rect(Rect2(x - 3, y - h - 5, 6, 5), Color(0.2, 0.22, 0.26))
			draw_circle(Vector2(x, y - h - 7), 1.4, Color(1, 0.2, 0.2, 0.4 + 0.6 * maxf(0.0, sin(_t * 3.0 + i))))
		1: # habitat dome
			_ellipse(Vector2(x, y), 34.0, 26.0, steel)
			draw_rect(Rect2(x - 34, y, 68, 8), Color(0.1, 0.11, 0.13))
			for k: int in 6:
				if _hash(i * 7 + k) > 0.35:
					draw_rect(Rect2(x - 26 + k * 9.0, y - 12 - (k % 3) * 3, 5, 3), lit)
		2: # tank farm
			for k: int in 3:
				var tx: float = x - 24 + k * 24.0
				draw_rect(Rect2(tx - 9, y - 34 - (k % 2) * 8, 18, 34 + (k % 2) * 8), steel)
				draw_rect(Rect2(tx - 9, y - 34 - (k % 2) * 8, 3, 34 + (k % 2) * 8), Color(0.24, 0.26, 0.31))
				draw_line(Vector2(tx - 9, y - 18), Vector2(tx + 9, y - 18), Color(0.4, 0.14, 0.1), 2.0)
		3: # conveyor gantry
			draw_line(Vector2(x - 50, y), Vector2(x + 50, y - 44), Color(0.2, 0.22, 0.27), 4.0)
			for k: int in 4:
				var gx: float = x - 40 + k * 26.0
				draw_line(Vector2(gx, y - (gx - (x - 50)) * 0.44 + 2), Vector2(gx, y), steel, 3.0)
			draw_rect(Rect2(x + 44, y - 56, 14, 14), Color(0.18, 0.2, 0.25))
			draw_rect(Rect2(x + 47, y - 52, 8, 4), lit)
		_: # radar dish
			draw_line(Vector2(x, y), Vector2(x, y - 30), steel, 3.0)
			_ellipse(Vector2(x + 2, y - 34), 15.0, 7.0, Color(0.22, 0.24, 0.29))
			draw_circle(Vector2(x + 2, y - 41), 1.2, Color(0.4, 1.0, 0.6, 0.5 + 0.5 * sin(_t * 2.0 + i)))


func _ground(s: float, vw: float) -> void:
	# base plane in logical px from the ridge down; the walkable lane band is y 150..190
	_layer(1.0)
	var top: float = 132.0
	draw_rect(Rect2(cam_draw - 4, top, vw + 8, 80), Color(0.17, 0.155, 0.145))
	var bands: Array = [[132.0, 8.0, Color(0.11, 0.1, 0.1)], [140.0, 10.0, Color(0.14, 0.13, 0.125)], [150.0, 40.0, Color(0.2, 0.185, 0.17)], [190.0, 12.0, Color(0.16, 0.145, 0.135)]]
	for b: Array in bands:
		draw_rect(Rect2(cam_draw - 4, b[0], vw + 8, b[1]), b[2])
	# craters and rubble: deterministic per 64 px cell
	var c0: int = int(floorf(cam_draw / 64.0)) - 1
	for c: int in range(c0, c0 + int(vw / 64.0) + 3):
		var cx: float = c * 64.0 + _hash(c + 11) * 50.0
		var cy: float = 154.0 + _hash(c + 21) * 34.0
		if _hash(c + 31) > 0.45:
			var rx: float = 6.0 + _hash(c + 41) * 14.0
			_ellipse(Vector2(cx, cy), rx, rx * 0.28, Color(0.1, 0.09, 0.085))
			_ellipse(Vector2(cx - 1, cy - 0.6), rx * 0.9, rx * 0.22, Color(0.25, 0.23, 0.21))
		else:
			for k: int in 4:
				draw_rect(Rect2(cx + k * 5.0 - 6.0, cy + (k % 2) * 2.0, 2.0 + _hash(c * 5 + k) * 3.0, 1.5), Color(0.09, 0.085, 0.08))
	# mining rails and lane limits
	var r0: int = int(floorf(cam_draw / 32.0)) - 1
	for r: int in range(r0, r0 + int(vw / 32.0) + 3):
		draw_rect(Rect2(r * 32.0, 144.0, 3.0, 3.0), Color(0.3, 0.3, 0.34))
		draw_rect(Rect2(r * 32.0, 196.0, 5.0, 2.0), Color(0.55, 0.45, 0.12, 0.8))
	draw_line(Vector2(cam_draw - 4, 143.5), Vector2(cam_draw + vw + 4, 143.5), Color(0.32, 0.33, 0.37), 1.5)
	draw_line(Vector2(cam_draw - 4, 195.5), Vector2(cam_draw + vw + 4, 195.5), Color(0.55, 0.45, 0.12, 0.6), 1.0)
	# flood-light poles, near the floor edge
	var p0: int = int(floorf(cam_draw / 240.0)) - 1
	for p: int in range(p0, p0 + int(vw / 240.0) + 3):
		var px: float = p * 240.0 + 100.0
		draw_line(Vector2(px, 146), Vector2(px, 100), Color(0.2, 0.21, 0.25), 2.0)
		draw_rect(Rect2(px - 5, 96, 10, 4), Color(0.9, 0.95, 1.0))
		draw_colored_polygon(PackedVector2Array([Vector2(px - 5, 100), Vector2(px + 5, 100), Vector2(px + 26, 150), Vector2(px - 26, 150)]), Color(0.85, 0.92, 1.0, 0.05))


## GO >> sign standing at the right end of the map (the winning spot), green holo like the menus.
func _goal_sign() -> void:
	var gx: float = float(sim.length) - 190.0
	if gx > cam_draw + size.x / _scale() + 40.0:
		return
	var steel: Color = Color(0.16, 0.18, 0.22)
	draw_line(Vector2(gx, 150), Vector2(gx, 44), steel, 4.0)
	draw_line(Vector2(gx + 124, 150), Vector2(gx + 124, 44), steel, 4.0)
	draw_line(Vector2(gx - 4, 46), Vector2(gx + 128, 46), steel, 4.0)
	var panel: Rect2 = Rect2(gx + 8, 54, 108, 72)
	draw_colored_polygon(MenuHud.cut_rect(panel, 8.0), MenuHud.PANEL)
	MenuHud.glow_line(self, MenuHud.cut_rect(panel, 8.0), GREEN, 1.4)
	# finish line across the lanes where the mission is won (px >= length - GOAL_MARGIN)
	var fx: float = float(sim.length - AssaultSim.GOAL_MARGIN)
	var glow: float = 0.5 + 0.3 * sin(_t * 4.0)
	for k: int in 3:
		draw_line(Vector2(fx + k * 3.0, 150.0), Vector2(fx + k * 3.0 - 6.0, 194.0), Color(GREEN.r, GREEN.g, GREEN.b, (0.5 - k * 0.15) * glow), 1.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var s: float = _scale()
	var pulse: float = 0.75 + 0.25 * sin(_t * 5.0)
	var f: Font = HoloUi.font()
	var go_px: int = int(44.0 * s)
	var c: Vector2 = _w2s(gx + 62, 100)
	var gw: float = f.get_string_size("GO", HORIZONTAL_ALIGNMENT_LEFT, -1, go_px).x
	draw_string(f, c + Vector2(-gw * 0.5, 0), "GO", HORIZONTAL_ALIGNMENT_LEFT, -1, go_px, Color(GREEN.r, GREEN.g, GREEN.b, pulse))
	var ar_px: int = int(30.0 * s)
	var aw: float = f.get_string_size(">>", HORIZONTAL_ALIGNMENT_LEFT, -1, ar_px).x
	var shift: float = fposmod(_t * 6.0, 4.0) * s
	draw_string(f, _w2s(gx + 62, 120) + Vector2(-aw * 0.5 + shift, 0), ">>", HORIZONTAL_ALIGNMENT_LEFT, -1, ar_px, Color(GREEN.r, GREEN.g, GREEN.b, pulse))


func _draw_enemy_bars(s: float) -> void:
	var f: Font = HoloUi.font()
	for h: Har in sim.living_enemies():
		var top: Vector2 = _w2s(h.px(), float(A.FLOOR) - _lane_shift(h.player_id) - 68.0 + (h.py() - A.FLOOR))
		if top.x < -40 or top.x > size.x + 40:
			continue
		var w: float = 36.0 * s
		var r: Rect2 = Rect2(top.x - w * 0.5, top.y, w, 3.0 * s)
		draw_rect(r.grow(1.0 * s), Color(0, 0.05, 0.03, 0.85))
		draw_rect(Rect2(r.position, Vector2(w * clampf(float(h.health) / maxf(1.0, h.health_max), 0.0, 1.0), r.size.y)), GREEN)
		var col: Color = cache.base_palette[h.player_id * 48 + 32 + 7] if h.player_id * 48 + 39 < cache.base_palette.size() else GREEN
		draw_rect(Rect2(r.position + Vector2(-5.0 * s, -0.5 * s), Vector2(3.5 * s, 4.0 * s)), col)
		var e: Dictionary = sim.entries.get(h.player_id, {})
		draw_string(f, Vector2(r.position.x, r.position.y - 2.0 * s), String(e.get("name", "")).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, w + 14.0 * s, int(5.5 * s), Color(GREEN, 0.9))


func _draw_hud() -> void:
	var s: float = HoloUi.scale(size)
	var p: Har = sim.hars[0]
	var edge: float = HoloUi.edge(size)
	var f: Font = HoloUi.font()
	# player panel (top left)
	var pw: float = 330.0 * s
	var ph: float = 78.0 * s
	var panel: Rect2 = Rect2(edge, edge, pw, ph)
	draw_colored_polygon(MenuHud.cut_rect(panel, 12.0 * s), MenuHud.PANEL)
	MenuHud.glow_line(self, MenuHud.cut_rect(panel, 12.0 * s), GREEN, maxf(1.0, 1.3 * s))
	var tx: float = panel.position.x + 14.0 * s
	if _portrait != null:
		var pr: Rect2 = Rect2(panel.position + Vector2(8.0, 8.0) * s, Vector2(52.0, 62.0) * s)
		HoloUi.portrait(self, _portrait, pr, s, false, GREEN, _t)
		tx = pr.end.x + 10.0 * s
	var pname: String = String(p.pilot.get("name", "PILOT")).to_upper()
	draw_string(f, Vector2(tx, panel.position.y + 20.0 * s), pname, HORIZONTAL_ALIGNMENT_LEFT, panel.end.x - tx - 8.0 * s, int(15.0 * s), GREEN)
	draw_string(f, Vector2(tx, panel.position.y + 35.0 * s), MatchSetup.HAR_NAMES[p.har_id], HORIZONTAL_ALIGNMENT_LEFT, -1, int(11.0 * s), GREEN_DIM)
	var bw: float = panel.end.x - tx - 14.0 * s
	HoloUi.bar(self, Rect2(tx, panel.position.y + 42.0 * s, bw, 11.0 * s), float(maxi(p.health, 0)), float(p.health_max), GREEN, 24)
	HoloUi.bar(self, Rect2(tx, panel.position.y + 57.0 * s, bw, 6.0 * s), float(p.health_max) if p.endurance < 0 else float(maxi(0, p.endurance_max - p.endurance)), float(p.endurance_max), Color(0.3, 0.8, 1.0), 24)
	# mission strip (top centre): title + progress along the asteroid with wave ticks
	var mw: float = minf(size.x * 0.34, 520.0 * s)
	var mp: Rect2 = Rect2((size.x - mw) * 0.5, edge, mw, 46.0 * s)
	draw_colored_polygon(MenuHud.cut_rect(mp, 10.0 * s), MenuHud.PANEL)
	MenuHud.glow_line(self, MenuHud.cut_rect(mp, 10.0 * s), GREEN, maxf(1.0, 1.2 * s))
	draw_string(f, Vector2(mp.position.x + 12.0 * s, mp.position.y + 17.0 * s), String(mission.title).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, mw - 24.0 * s, int(13.0 * s), GREEN)
	var tr: Rect2 = Rect2(mp.position.x + 12.0 * s, mp.position.y + 28.0 * s, mw - 24.0 * s, 6.0 * s)
	draw_rect(tr, Color(0, 0.08, 0.04, 0.9))
	draw_rect(Rect2(tr.position, Vector2(tr.size.x * sim.progress(), tr.size.y)), GREEN)
	for w: Dictionary in sim.waves:
		var wx: float = tr.position.x + tr.size.x * clampf(float(int(w.x) - 70) / float(sim.length - 140), 0.0, 1.0)
		draw_line(Vector2(wx, tr.position.y - 2.0 * s), Vector2(wx, tr.end.y + 2.0 * s), GREEN_DIM, 1.0)
	draw_string(f, Vector2(mp.position.x + 12.0 * s, mp.end.y - 3.0 * s), "ASTEROID %s" % mission.asteroid, HORIZONTAL_ALIGNMENT_LEFT, -1, int(9.0 * s), GREEN_DIM)
	# kills (top right)
	var kp: Rect2 = Rect2(size.x - edge - 190.0 * s, edge, 190.0 * s, 46.0 * s)
	draw_colored_polygon(MenuHud.cut_rect(kp, 10.0 * s), MenuHud.PANEL)
	MenuHud.glow_line(self, MenuHud.cut_rect(kp, 10.0 * s), GREEN, maxf(1.0, 1.2 * s))
	draw_string(f, Vector2(kp.position.x + 12.0 * s, kp.position.y + 18.0 * s), "HOSTILES DOWN", HORIZONTAL_ALIGNMENT_LEFT, -1, int(10.0 * s), GREEN_DIM)
	draw_string(f, Vector2(kp.position.x + 12.0 * s, kp.position.y + 39.0 * s), "%d / %d" % [sim.kills, sim.total_enemies], HORIZONTAL_ALIGNMENT_LEFT, -1, int(20.0 * s), GREEN)
	HoloUi.hint_bar(self, size, s, [["ARROWS", "MOVE"], ["A", "PUNCH"], ["S", "KICK"], ["D", "JUMP"], ["ESC", "PAUSE"]])


## Flashing "GO >>" at the right edge when the screen is clear and the way on is open (classic beat-'em-up cue).
func _draw_go_arrow() -> void:
	if sim.locked or sim.result != "" or sim.wave_active or sim.hars[0].px() >= sim.length - 400:
		return
	if sim.next_wave == 0 and sim.hars[0].px() < 200:
		pass
	if fposmod(_t, 1.0) > 0.65:
		return
	var s: float = HoloUi.scale(size)
	var f: Font = HoloUi.font()
	var px: int = int(34.0 * s)
	var txt: String = "GO >>"
	var w: float = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(f, Vector2(size.x - w - 60.0 * s, size.y * 0.45), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px, GREEN)


func _draw_banner() -> void:
	if banner.is_empty() or (banner_t <= 0.0 and not sim.finished):
		return
	var s: float = HoloUi.scale(size)
	var f: Font = HoloUi.font()
	var big: bool = sim.result != ""
	var px: int = int((40.0 if big else 28.0) * s)
	var w: float = f.get_string_size(banner, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var r: Rect2 = Rect2((size.x - w) * 0.5 - 30.0 * s, size.y * 0.3, w + 60.0 * s, px * 1.8)
	draw_colored_polygon(MenuHud.cut_rect(r, 14.0 * s), MenuHud.PANEL)
	MenuHud.glow_line(self, MenuHud.cut_rect(r, 14.0 * s), GREEN if sim.result != "lost" else Color(1.0, 0.45, 0.35), maxf(1.0, 1.5 * s))
	draw_string(f, Vector2(r.position.x + 30.0 * s, r.position.y + px * 1.2), banner, HORIZONTAL_ALIGNMENT_LEFT, -1, px, GREEN if sim.result != "lost" else Color(1.0, 0.45, 0.35))
	if sim.finished:
		var hint: String = "%d / %d HOSTILES DOWN     PRESS PUNCH TO CONTINUE" % [sim.kills, sim.total_enemies]
		var hpx: int = int(13.0 * s)
		draw_string(f, Vector2((size.x - f.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hpx).x) * 0.5, r.end.y + 24.0 * s), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hpx, GREEN)
