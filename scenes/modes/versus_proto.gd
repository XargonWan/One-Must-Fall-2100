## VERSUS mode arena: any two of the 11 original HARs on ARENA0-4 (chosen on the melee/VS
## screens via MatchSetup), driven by the authoritative MatchSim. Presentation only reads simulation state; the clock converts wall time to
## OMF ticks (game_state_ms_per_dyntick). Sprites are the original AF frames decoded with
## the arena palette + ALTPALS player colours (local data only, git-ignored). Sim sound
## events are played by the Sfx autoload (SOUNDS.DAT).
## Dev flags: --versus-autostart --versus-mode=0|1|2 --versus-hars=a,b --versus-arena=n
## Keys: P1 arrows + A punch / S kick, P2 I J K L + O punch / P kick, pads 1/2.
## F1 debug overlay, F2 cycles fighters: original sprites / posed 3D models / both overlaid
## (sprite fallback for frames without a fitted pose), ESC back to menu. --versus-3d / --versus-view=0|1|2.
extends Control

const A = preload("res://src/simulation/arena_const.gd")
const DynCamera = preload("res://src/presentation/dyn_camera.gd")
const HarFx = preload("res://src/presentation/har_fx.gd")
const Crowd = preload("res://src/audio/crowd.gd")
const PauseMenu = preload("res://scenes/modes/pause_menu.gd")
const Arena2Fx = preload("res://src/presentation/arena2_fx.gd")
const BASE: Vector2 = Vector2(320, 200)
const MENU_SCENE: String = "res://scenes/ui/main_menu.tscn"
const LOCAL_UI: String = "res://assets/ui/unlicensed/"
const MUSIC: String = "res://assets/audio/unlicensed/original/arena%d.ogg"
const MELEE_SCENE: String = "res://scenes/modes/melee_select.tscn"
const BLOCKOUT: String = "res://assets/hars/jaguar/models/jaguar_blockout.glb"
const HAR_NAMES: PackedStringArray = MatchSetup.HAR_NAMES
const MODES: PackedStringArray = ["1 PLAYER VS CPU", "2 PLAYERS", "CPU VS CPU (DEMO)", "TRAINING"]

enum { PHASE_SELECT, PHASE_FIGHT, PHASE_NO_DATA }

var phase: int = PHASE_SELECT
var mode: int = 0
var har_ids: Array[int] = [0, 0]
var pilots: Array = []
var arena: int = 0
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
enum { VIEW_SPRITES, VIEW_3D, VIEW_OVERLAY }
const VIEW_NAMES: PackedStringArray = ["SPRITES", "3D", "OVERLAY"]
var view_mode: int = VIEW_3D # owner: 3D fighters by default (sprite fallback per frame); F2 cycles
var view_banner: float = 0.0
var view3d: HarView3D
var arena3d: ArenaView3D # 3D arena backdrop instead of the BK picture (default ON, --arena3d=off / Settings ARENA 3D)
var _arena3d_on: bool = false
var _arena_rect: Rect2 # Same shaken frame for the arena, HARs and offscreen texture replay.
var _arena2_fx: Arena2Fx
var _no_hud: bool = false # dev --no-hud: skip the fight HUD (arena colour measurements)
var _guides: bool = false # dev --arena-guides: 1 px magenta playfield guides (walls 20/300, floor 190, corners) for overlay checks
var _arena3d_zoom: float = 0.0 # dev --arena3d-zoom=Z: fixed wide/zoom frame to show the lateral extension
var har_fx: HarFx # 3D particle effects of special moves/projectiles (data/hars/effects.json)
var _fx_test: Array = [] # dev --fx-test=har,anim: [har id, anim id]; P1 fires the move whenever idle
var drawn_3d: Array[bool] = [false, false]
var banner: String = ""
var banner_ticks: int = 0
var verbose_sound: bool = "--log-sounds" in OS.get_cmdline_user_args()
var sparks: Array = [] # [x, y, ttl, color]
var end_timer: float = -1.0
var _t: float = 0.0
var announce_hd: AnnouncementHd # HD announcement layer; null with --announce-original
var crowd: Node = null # crowd cheering (gameplay/crowd_cheering), presentation only
var _pause_at: int = -1
var _log_frames: bool = "--log-frames" in OS.get_cmdline_user_args()
var training: TrainingSession = null # TRAINING MODE (--training): dummy control, input display, pause options
var pause_menu: Control # arena.c game_menu (ESC / Start); fight frozen while visible
var dyncam = DynCamera.new() # presentation-only zoom/pan of the fight view (gameplay/dynamic_camera)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if not "--announce-original" in OS.get_cmdline_user_args():
		announce_hd = AnnouncementHd.new()
		add_child(announce_hd)
	InputSetup.ensure()
	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	pause_menu.resumed.connect(_on_pause_closed)
	pause_menu.quit_confirmed.connect(func() -> void:
		_on_pause_closed()
		_leave_arena.call_deferred()) # never change scene inside the input callback (crash on quit)
	pause_menu.speed_changed.connect(_set_speed)
	font = OmfBitmapFont.load_font(LOCAL_UI + "fonts/graphchr.png", 8)
	small_font = OmfBitmapFont.load_font(LOCAL_UI + "fonts/charsmal.png", 6)
	view_mode = VIEW_3D # owner: no 2D mode in OMF:2100; original sprites are only a fallback until our own assets exist
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var autostart: bool = MatchSetup.start_fight or "--versus-autostart" in args
	mode = MatchSetup.mode
	for a: String in args:
		if a.begins_with("--versus-mode="):
			mode = clampi(a.get_slice("=", 1).to_int(), 0, 3)
		elif a.begins_with("--versus-hars="):
			var hs: PackedStringArray = a.get_slice("=", 1).split(",")
			MatchSetup.har_ids = [clampi(hs[0].to_int(), 0, 10), clampi(hs[hs.size() - 1].to_int(), 0, 10)]
		elif a.begins_with("--versus-pilots="): # dev: pilot ids, e.g. HUD portrait checks
			var ps: PackedStringArray = a.get_slice("=", 1).split(",")
			MatchSetup.pilot_ids = [ps[0].to_int(), ps[ps.size() - 1].to_int()]
		elif a.begins_with("--versus-arena="):
			MatchSetup.arena = clampi(a.get_slice("=", 1).to_int(), 0, 4)
		elif a.begins_with("--pause-at="): # dev: open the pause menu at this sim tick
			_pause_at = a.get_slice("=", 1).to_int()
		elif a == "--training": # dev: straight into TRAINING MODE (--versus-hars=a,b --versus-arena=n)
			mode = MatchSetup.MODE_TRAINING
			MatchSetup.mode = mode
			autostart = true
		elif a == "--versus-debug":
			debug = true
		elif a == "--versus-arcade": # dev: CPU vs CPU fight that ends in the arcade newsroom
			ArcadeRun.start(1)
			mode = 2
		elif a.begins_with("--fx-test="): # dev: --fx-test=<har name|id>,<anim id>
			var parts: PackedStringArray = a.get_slice("=", 1).split(",")
			var hid: int = HAR_NAMES.find(parts[0].to_upper()) if not parts[0].is_valid_int() else parts[0].to_int()
			_fx_test = [maxi(hid, 0), parts[1].to_int() if parts.size() > 1 else 11]
			if "--fx-p2" in OS.get_cmdline_user_args(): # the tested HAR is player 2 (faces left)
				_fx_test.append(1)
				MatchSetup.har_ids = [MatchSetup.har_ids[0], _fx_test[0]]
			else:
				MatchSetup.har_ids = [_fx_test[0], MatchSetup.har_ids[1]]
			mode = 1
			autostart = true
		elif a == "--arena3d-zoom" or a.begins_with("--arena3d-zoom="):
			_arena3d_zoom = a.get_slice("=", 1).to_float() if "=" in a else 0.8
		elif a == "--no-hud":
			_no_hud = true
		elif a == "--arena-guides":
			_guides = true
		elif a == "--versus-3d":
			view_mode = VIEW_3D
		elif a.begins_with("--versus-view="):
			view_mode = clampi(a.get_slice("=", 1).to_int(), 0, 2)
	MatchSetup.start_fight = false
	if OriginalData.find("FIGHTR0.AF").is_empty():
		phase = PHASE_NO_DATA
	elif autostart:
		_start_fight()
	else:
		_load_match_data()


func _load_match_data() -> void:
	har_ids = [MatchSetup.har_ids[0], MatchSetup.har_ids[1]]
	pilots = [MatchSetup.pilot(0), MatchSetup.pilot(1)]
	arena = MatchSetup.arena
	afs = []
	for i: int in 2:
		afs.append(OriginalData.load_af(har_ids[i]))
	bk = BkFile.load_path(OriginalData.find("ARENA%d.BK" % arena))
	var pal: PackedColorArray = PackedColorArray()
	bg_tex = null
	if bk != null and not bk.palettes.is_empty():
		pal = bk.palettes[0]
		bg_tex = bk.background_texture(pal)
	cache.setup(pal, SpriteCache.load_altpal(), [pilots[0].colors, pilots[1].colors],
		[pilots[0].get("ramp", PackedColorArray()), pilots[1].get("ramp", PackedColorArray())])
	_play_music()


func _play_music() -> void:
	Music.play(MUSIC % arena) # fight: switch to the arena track

## Mode menu: demo picks random pilots/HARs/arena (vs.c: rand_int(5) for demo play) and
## fights at once; 1P / 2P go through the melee selection screen.
func _choose_mode() -> void:
	MatchSetup.mode = mode
	MatchSetup.configured = false
	MatchSetup.wins = [0, 0]
	MatchSetup.reset_stats()
	Sfx.play_simple(20)
	if mode == MatchSetup.MODE_DEMO:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.randomize()
		MatchSetup.pilot_ids = [rng.randi_range(0, 9), rng.randi_range(0, 9)]
		MatchSetup.har_ids = [rng.randi_range(0, 9), rng.randi_range(0, 9)]
		MatchSetup.arena = rng.randi_range(0, 4)
		_start_fight()
	else:
		get_tree().change_scene_to_file(MELEE_SCENE)


func _start_fight() -> void:
	_load_match_data()
	_arena2_fx = Arena2Fx.new(bk) if arena == 2 and bk != null else null
	if afs[0] == null or afs[1] == null:
		phase = PHASE_NO_DATA
		return
	# CONFIGURATION > GAMEPLAY (settings.c gameplay.*) outside tournaments, which bring their own
	var ms: Dictionary = MatchSetup.settings
	if not TournamentRun.active and ms.is_empty():
		ms = Settings.match_settings()
		MatchSetup.ai_difficulty = int(Settings.get_value("gameplay/difficulty"))
	sim = MatchSim.new(afs, har_ids, pilots, int(Time.get_unix_time_from_system()) & 0x7FFFFFFF, ms)
	if not TournamentRun.active:
		sim.speed = int(Settings.get_value("gameplay/speed")) + 5 # game_state_create: settings speed + 5
		sim.speed_slowdown_previous = sim.speed
	dyncam.reset()
	if crowd == null: # always created; it follows gameplay/crowd_cheering live
		crowd = Crowd.new()
		crowd.verbose = verbose_sound
		add_child(crowd)
	if bk != null:
		sim.attach_bk(bk.anims, bk.sound_table)
	sim.player_is_ai = [mode == 2, mode == 0 or mode == 2]
	for sp: int in 2: # arena.c: score multipliers by difficulty (tournament table), total only for human players
		sim.scores[sp].selectable = not sim.player_is_ai[sp]
		sim.scores[sp].tournament = TournamentRun.active
		sim.scores[sp].difficulty = MatchSetup.ai_difficulty
	CodexEvents.emit_fight_start(pilots, har_ids, mode, arena, [not sim.player_is_ai[0], not sim.player_is_ai[1] and mode != MatchSetup.MODE_TRAINING])
	if mode == MatchSetup.MODE_TRAINING:
		sim.training = true
		training = TrainingSession.new()
		training.ai = AiController.new(1, MatchSetup.ai_difficulty, pilots[1].get("pilot_id", 0), int(Time.get_ticks_usec()) & 0x7FFFFFFF)
		training.ai.attach(sim)
		training.apply_health(sim)
		for a: String in OS.get_cmdline_user_args(): # dev: scripted specials for screenshots
			if a == "--training-scrap": # dev: ALWAYS ALLOW SCRAP on, P1 performs SCRAP 1 (screenshots)
				training.always_scrap = true
				for mv: Dictionary in MoveList.flatten(MoveList.build(sim.hars[0].af)):
					if int(mv.group) == MoveList.G_SCRAP:
						training.dev_p1_seq.assign(MoveList.demo_actions(mv))
						break
			if a.begins_with("--training-p1-special=") or a.begins_with("--training-dummy-special="):
				var sp: Array = []
				var who: int = 0 if a.begins_with("--training-p1-") else 1
				for mv: Dictionary in MoveList.flatten(MoveList.build(sim.hars[who].af)):
					if int(mv.group) == MoveList.G_SPECIAL:
						sp.append(mv)
				var n: int = a.get_slice("=", 1).to_int()
				if n >= 0 and n < sp.size():
					if who == 0:
						training.dev_p1_seq.assign(MoveList.demo_actions(sp[n]))
					else:
						training.send_move(sp[n])
	else:
		training = null
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--versus-hp="): # dev: start health of both HARs, for quick KO/announcer checks
			for h: Har in sim.hars:
				h.health = clampi(a.get_slice("=", 1).to_int(), 1, h.health_max)
	for p: int in 2:
		if not sim.player_is_ai[p]:
			MenuHarPreference.record_used(har_ids[p])
			break
	ais = [null, null]
	var seed: int = int(Time.get_ticks_usec()) & 0x7FFFFFFF
	if mode == 0:
		ais[1] = AiController.new(1, MatchSetup.ai_difficulty, pilots[1].get("pilot_id", 0), seed)
	elif mode == 2:
		ais[0] = AiController.new(0, MatchSetup.ai_difficulty, pilots[0].get("pilot_id", 0), seed ^ 0x5bd1e995)
		ais[1] = AiController.new(1, MatchSetup.ai_difficulty, pilots[1].get("pilot_id", 0), seed)
	for a: Variant in ais:
		if a != null:
			a.attach(sim)
	phase = PHASE_FIGHT
	end_timer = -1.0
	MatchSetup.screencaps = [null, null]
	_caps_taken = [false, false]
	if view_mode != VIEW_SPRITES:
		_ensure_3d()


func _process(delta: float) -> void:
	_t += delta
	if _log_frames and phase == PHASE_FIGHT and sim != null: # dev: frame times around screencaps
		print("[frame] tick=%d dt_ms=%.1f caps=%s" % [sim.tick, delta * 1000.0, str(_caps_taken)])
	if phase == PHASE_FIGHT and sim != null and is_paused():
		queue_redraw() # frozen: no ticks, timers, camera, crowd step or 3D pose update
		return
	if phase == PHASE_FIGHT and sim != null:
		clock.ms_per_tick = float(sim.ms_per_tick())
		var n: int = clock.advance(delta * 1000.0)
		for i: int in n:
			if sim.finished:
				break
			var acts: Array = [0, 0]
			if training != null: # input injection into the second controller; P1 stays human
				acts = training.actions(sim, ctrls[0], InputSetup.held(0)) # ONE poll of P1 (punch/kick are edge-triggered)
			else:
				for p: int in 2:
					acts[p] = ais[p].poll(sim) if ais[p] != null else ctrls[p].poll(InputSetup.held(p))
			sim.events.clear()
			if not _fx_test.is_empty():
				acts = [0, 0] # dev: both fighters stand still, only the tested move plays
				_fx_test_step()
			sim.step(acts)
			if training != null:
				training.after_step(sim)
			_handle_events()
			if _pause_at >= 0 and sim.tick >= _pause_at:
				_pause_at = -1
				pause()
				for a: String in OS.get_cmdline_user_args(): # dev: open a pause page directly (screenshots)
					if a == "--pause-page=train" and training != null:
						pause_menu.set("page", 4) # PAGE_TRAIN
						pause_menu.set("_tsel", TrainingSession.R_SCRAP)
					elif a == "--pause-page=moves":
						pause_menu.set("page", 3) # PAGE_MOVES
				break
		if banner_ticks > 0:
			banner_ticks -= n
		for s: Array in sparks:
			s[2] -= n
		sparks = sparks.filter(func(s: Array) -> bool: return s[2] > 0)
		if not _caps_taken[SCREENCAP_BLOW]:
			for i: int in 2:
				if sim.hars[i].health <= 0: # har.c: screencap of the KO blow (both HARs)
					_caps_taken[SCREENCAP_BLOW] = true
					_screencap(SCREENCAP_BLOW, i, 1 - i)
					break
		if sim.finished:
			if end_timer < 0.0:
				end_timer = 3.0
			end_timer -= delta
			if end_timer <= 1.6 and not _caps_taken[SCREENCAP_POSE] and sim.winner >= 0 and sim.winner < 2:
				_caps_taken[SCREENCAP_POSE] = true # arena_screengrab_winner: victory pose
				_screencap(SCREENCAP_POSE, sim.winner, -1)
			if end_timer <= 0.0:
				_leave_arena()
		if crowd != null:
			crowd.st.on_health(float(sim.hars[0].health) / maxf(1.0, sim.hars[0].health_max),
				float(sim.hars[1].health) / maxf(1.0, sim.hars[1].health_max))
		var won: int = sim.winner if sim.over and sim.winner >= 0 and sim.winner < 2 else -1
		if arena3d != null:
			DynCamera.win_half_x = size.x / (2.0 * ArenaView3D.fit_scale(size))
		dyncam.locals = [not sim.player_is_ai[0], not sim.player_is_ai[1]] if not (sim.player_is_ai[0] and sim.player_is_ai[1]) else [true, true]
		dyncam.step(delta, Vector2(sim.hars[0].px(), sim.hars[0].py()), Vector2(sim.hars[1].px(), sim.hars[1].py()),
			won, bool(Settings.get_value("gameplay/dynamic_camera")), int(Settings.get_value("gameplay/camera_speed")))
		if _arena3d_zoom > 0.0: # dev: fixed frame (wide when < 1)
			dyncam.zoom = _arena3d_zoom
			dyncam.center = DynCamera.BASE * 0.5
		if view_mode != VIEW_SPRITES:
			_update_3d()
	view_banner -= delta
	queue_redraw()


# ---- newsroom screen captures (har_screencap.c) -------------------------------------------
const SCREENCAP_BLOW: int = 0
const SCREENCAP_POSE: int = 1
const SCREENCAP_SIZE: Vector2 = Vector2(178, 100) # 16:9 for the HD newsroom TV (the 140x100 BK frame centre-crops it)
var _caps_taken: Array = [false, false]
var _cap_hide: bool = false
var _cap_tasks: Array[int] = [] # tint tasks, joined before the scene leaves
var _ci: CanvasItem = self # draw target of the world layer (offscreen screencap replays it)


## Renders one frame without HUD/announcements and keeps the logical rect around HAR `a`
## (panned out to include HAR `b` when given) as a grey-blue newsroom photo.
func _screencap(id: int, a: int, b: int) -> void:
	var ha: Har = sim.hars[a]
	var r: Rect2 = Rect2(ha.px() - SCREENCAP_SIZE.x * 0.5, ha.py() - SCREENCAP_SIZE.y * 0.9, SCREENCAP_SIZE.x, SCREENCAP_SIZE.y)
	if b >= 0:
		var hb: Har = sim.hars[b]
		var x0: float = minf(ha.px(), hb.px()) - SCREENCAP_SIZE.x * 0.5
		var w: float = absf(ha.px() - hb.px()) + SCREENCAP_SIZE.x
		var h: float = SCREENCAP_SIZE.y * w / SCREENCAP_SIZE.x
		r = Rect2(x0, r.position.y - (h - SCREENCAP_SIZE.y) * 0.5, w, h)
	r.size = r.size.min(BASE)
	r.position = r.position.clamp(Vector2.ZERO, BASE - r.size)
	# Offscreen: a SubViewport replays the world layer (no HUD, no announcements) framed on r,
	# so the on-screen frame never changes; the grey-blue tint runs on a worker thread.
	var px: Vector2i = Vector2i(int(SCREENCAP_SIZE.x * 4), int(SCREENCAP_SIZE.y * 4))
	var vp: SubViewport = SubViewport.new()
	vp.size = px
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var layer: CapLayer = CapLayer.new()
	layer.host = self
	layer.xf = Transform2D(0.0, Vector2(px.x / r.size.x, px.y / r.size.y), 0.0, Vector2.ZERO) * Transform2D(0.0, -r.position)
	layer.size = Vector2(px)
	vp.add_child(layer)
	add_child(vp)
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return
	var cap: Image = vp.get_texture().get_image()
	vp.queue_free()
	_cap_tasks.append(WorkerThreadPool.add_task(func() -> void:
		cap.convert(Image.FORMAT_RGB8)
		# surface_to_grayscale onto the newsroom's blue-grey ramp
		for y: int in cap.get_height():
			for x: int in cap.get_width():
				var l: float = cap.get_pixel(x, y).get_luminance()
				cap.set_pixel(x, y, Color(0.08, 0.1, 0.16).lerp(Color(0.86, 0.92, 1.0), l))
		_store_cap.call_deferred(id, cap)))


func _store_cap(id: int, cap: Image) -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--dump-caps="): # dev: save the newsroom captures
			cap.save_png(arg.get_slice("=", 1) + "/screencap_%d.png" % id)
	MatchSetup.screencaps[id] = ImageTexture.create_from_image(cap)


class CapLayer extends Control:
	var host: Node
	var xf: Transform2D

	func _draw() -> void:
		if is_instance_valid(host):
			host._draw_capture(self, xf)


## Replays the world (BK + fighters + effects, unzoomed logical space) onto `ci`.
func _draw_capture(ci: CanvasItem, xf: Transform2D) -> void:
	if sim == null:
		return
	ci.draw_set_transform_matrix(xf)
	if bg_tex != null:
		ci.draw_texture(bg_tex, Vector2.ZERO)
	_ci = ci
	_draw_world()
	_ci = self


## Crowd fades out over the scene change: the player moves to the root and frees itself.
func _crowd_fade_out() -> void:
	if crowd == null:
		return
	var c: Node = crowd
	crowd = null
	c.st.stop()
	c.reparent(get_tree().root)
	get_tree().create_timer(1.0).timeout.connect(c.queue_free)


## arena.c: back to the melee HAR page after a 1P/2P match, menu after the demo.
func _leave_arena() -> void:
	if not is_inside_tree():
		return
	Sfx.stop_all()
	_crowd_fade_out()
	if CampaignFight.active:
		CampaignFight.finish(sim)
		get_tree().change_scene_to_file(CampaignFight.COCKPIT)
		return
	if TournamentRun.active and TournamentRun.sim_fight:
		TournamentRun.sim_fight = false
		get_tree().change_scene_to_file("res://scenes/tournament/mechlab.tscn")
		return
	if (ArcadeRun.active or TournamentRun.active) and sim != null:
		var hp: Array = [maxi(sim.hars[0].health, 0), maxi(sim.hars[1].health, 0)]
		var mx: Array = [sim.hars[0].health_max, sim.hars[1].health_max]
		if not sim.finished:
			# ESC during the fight: forfeit (arena.c PLUG_FORFEIT / quit to the menu in arcade)
			if TournamentRun.active:
				TournamentRun.record_result(1, [0, hp[1]], mx, [0, 0], [0, 0])
				TournamentRun.fight.plug_text = TournamentRun.PLUG_FORFEIT
				get_tree().change_scene_to_file("res://scenes/tournament/plug_report.tscn")
			else:
				ArcadeRun.stop()
				get_tree().change_scene_to_file(MENU_SCENE)
			return
		var w: int = sim.winner
		if TournamentRun.active:
			TournamentRun.record_result(w, hp, mx, [0, 0], [0, 0])
		else:
			ArcadeRun.record_result(w, hp[w] * 100 / maxi(1, mx[w]) if w >= 0 else 0)
		CodexEvents.emit_run_result(w, pilots, har_ids)
		get_tree().change_scene_to_file("res://scenes/modes/newsroom.tscn")
		return
	if mode == MatchSetup.MODE_DEMO or not MatchSetup.configured:
		get_tree().change_scene_to_file(MENU_SCENE)
	else:
		get_tree().change_scene_to_file(MELEE_SCENE)


func _handle_events() -> void:
	for e: Dictionary in sim.events:
		match e.type:
			"sound":
				if verbose_sound:
					print("[sound] tick=%d id=%d vol=%d" % [sim.tick, e.id, e.volume])
				Sfx.play_event(e)
			"announce":
				if verbose_sound:
					print("[announce] tick=%d kind=%d bk_anim=%d" % [sim.tick, e.kind, e.bk_anim])
			"round_start":
				if crowd != null:
					crowd.st.on_round_start()
				if sim.has_announcements():
					continue # BK READY / ROUND n animations replace the text fallback
				banner = "READY" if e.rounds == 1 else "ROUND %d" % (e.round + 1)
				banner_ticks = 60
			"fight":
				if sim.has_announcements():
					continue
				banner = "FIGHT!"
				banner_ticks = 40
			"hit":
				if not _fx_burst(e, false):
					sparks.append([e.x, e.y, 8, Color(1, 0.85, 0.3)])
				if crowd != null:
					crowd.hit(int(e.damage), sim.hars[clampi(int(e.player), 0, 1)].health_max)
			"block":
				if not _fx_burst(e, true):
					sparks.append([e.x, e.y, 8, Color(0.5, 0.8, 1)])
			"ko":
				if crowd != null:
					crowd.st.on_ko()
				if sim.has_announcements():
					continue
				banner = "K.O."
				banner_ticks = 80
			"match_over":
				if e.winner >= 0 and e.winner < 2:
					MatchSetup.wins[e.winner] += 1
				CodexEvents.emit_match(sim, pilots, har_ids, mode, arena) # state + toast queue only; the toast shows after the match
				if sim.has_announcements():
					continue # YOU WIN / YOU LOSE came from the BK
				banner = "PLAYER %d WINS" % (e.winner + 1)
				banner_ticks = 100000


func is_paused() -> bool:
	return pause_menu != null and pause_menu.visible


## Opens the pause menu (arena.c: ESC toggles menu_visible + game_state_set_paused).
func pause() -> void:
	if phase != PHASE_FIGHT or sim == null or is_paused():
		return
	pause_menu.forfeit = CampaignFight.active or (TournamentRun.active and not TournamentRun.sim_fight)
	pause_menu.har_name = HAR_NAMES[har_ids[0]]
	pause_menu.font2d = font
	pause_menu.training = training
	pause_menu.sim = sim
	pause_menu.setup_moves([{"name": HAR_NAMES[har_ids[0]], "af": afs[0]}, {"name": HAR_NAMES[har_ids[1]], "af": afs[1]}],
			mode == MatchSetup.MODE_TWO_PLAYERS or mode == MatchSetup.MODE_TRAINING, mode == MatchSetup.MODE_TRAINING)
	pause_menu.open()
	clock.paused = true
	if crowd != null:
		crowd.paused = true


func _on_pause_closed() -> void:
	clock.paused = false
	if crowd != null:
		crowd.paused = false


## arena_speed_slide: game speed = slider + 5, applied live (sim reads it per tick).
func _set_speed(v: int) -> void:
	if sim == null:
		return
	if sim.speed_slowdown_time >= 0:
		sim.speed_slowdown_previous = v + 5
	else:
		sim.speed = v + 5


func _unhandled_input(event: InputEvent) -> void:
	if is_paused():
		return
	if PauseMenu.is_toggle(event):
		if phase == PHASE_FIGHT:
			if sim.finished:
				_leave_arena.call_deferred()
			else:
				pause() # demo too (OMF:2100: QUIT leaves, like upstream's ESC-quits demo)
			get_viewport().set_input_as_handled()
		elif CampaignFight.active:
			_leave_arena.call_deferred()
		else:
			get_tree().change_scene_to_file(MENU_SCENE)
		return
	if training != null and phase == PHASE_FIGHT and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F6:
			training.toggle_recording()
		elif event.keycode == KEY_F7:
			training.reset_positions(sim)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F1:
			debug = not debug
		elif event.keycode == KEY_F2 and (OS.is_debug_build() or debug): # dev tool only
			view_mode = (view_mode + 1) % 3
			view_banner = 1.5
			if view_mode != VIEW_SPRITES:
				_ensure_3d()
				_update_3d()
			elif view3d != null:
				view3d.free_view()
				view3d = null
				drawn_3d = [false, false]
	if phase == PHASE_SELECT:
		if event.is_action_pressed("ui_down"):
			mode = (mode + 1) % MODES.size()
		elif event.is_action_pressed("ui_up"):
			mode = (mode + MODES.size() - 1) % MODES.size()
		elif event.is_action_pressed("ui_accept"):
			_choose_mode()


# ---- 3D fighters (F2) ---------------------------------------------------------

func _ensure_3d() -> void:
	if view3d != null or phase != PHASE_FIGHT:
		return
	_ensure_arena3d()
	view3d = HarView3D.new()
	view3d.setup(self, [HAR_NAMES[har_ids[0]].to_lower(), HAR_NAMES[har_ids[1]].to_lower()], cache.base_palette, BLOCKOUT)
	har_fx = HarFx.new()
	har_fx.setup(view3d.viewport, [HAR_NAMES[har_ids[0]].to_lower(), HAR_NAMES[har_ids[1]].to_lower()], cache.base_palette,
			int(Settings.get_value("graphics/particles")))
	har_fx.view = view3d


func _ensure_arena3d() -> void:
	_arena3d_on = ArenaView3D.flag_enabled()
	if arena3d != null or not _arena3d_on or not ArenaView3D.has_scene(arena):
		return
	arena3d = ArenaView3D.new()
	if not arena3d.setup(self, arena, size):
		arena3d = null
		return
	DynCamera.extra_x = ARENA3D_EXTRA_X # the 3D arena has content beyond the 320 px BK (docs/design/ARENAS_3D.md)
	DynCamera.min_zoom = minf(0.6, _arena3d_zoom) if _arena3d_zoom > 0.0 else DynCamera.HARD_MIN_ZOOM # < 1: the hard HAR framing may zoom out past the BK


## Lateral content of every 3D arena beyond x 0..320 (logical px, each side): the camera window may
## travel until its edge reaches -400 / 720.
const ARENA3D_EXTRA_X: float = 400.0


## Rect (pre-transform logical px) the 3D layers are drawn over: the WHOLE window for a 3D arena
## (any aspect), the dynamic camera's 320x200 frame for the 2D BK.
func _view_rect() -> Rect2:
	if arena3d != null and phase == PHASE_FIGHT and not _cap_hide:
		return _arena_rect
	return _world_rect()


## Window-sized 3D layers (arena + HAR viewport) when the 3D arena is active.
func _fit_3d_viewports() -> void:
	if arena3d == null:
		return
	arena3d.resize(size)
	if view3d != null:
		view3d.resize(arena3d.viewport.size)


func _update_3d() -> void:
	if sim == null or view3d == null:
		return
	for i: int in 2:
		var h: Har = sim.hars[i]
		var s: AfFile.AfSprite = h.current_sprite()
		var fl: float = 0.4 if h.in_stasis_ticks > 0 else 0.0
		if s == null:
			drawn_3d[i] = view3d.update(i, 0, 0, true, h.anim_id, h.cur_sprite_id, false, fl)
			continue
		# sprite flips/squash in 3D (same geometry as _sprite_rect): the 'r' tag flips facing, the 'f' tag
		# mirrors vertically about the HAR's position (thrown/held HARs), the 'y' tag squashes about the
		# sprite top; HarView3D.update shifts jump frames (flipped too) by JUMP_COORD_ADJUSTMENT
		var face_right: bool = (h.direction == A.FACE_RIGHT) != ((h.flipmode & A.FLIP_HORIZONTAL) != 0)
		var flip_v: bool = (h.flipmode & A.FLIP_VERTICAL) != 0
		var gy: float = h.py() + h.o_correction_y
		var top_y: float = h.py() + s.y + h.o_correction_y
		drawn_3d[i] = view3d.update(i, h.px() + h.o_correction_x * (1 if h.direction == A.FACE_RIGHT else -1),
				gy, face_right, h.anim_id, h.cur_sprite_id, true, fl, flip_v, h.y_percent / 100.0, top_y, h)
		if not drawn_3d[i]:
			_note_3d_fallback(i, h)
		elif flip_v or h.y_percent != 100:
			flipped_3d_total += 1 # frames that used to fall back to sprites (thrown/held/squashed)
			if flip_v:
				flip_shot_n += 1
				if flip_shot_n == 6:
					_shot_flip()

	if har_fx != null:
		har_fx.update(sim, _fx_rect, _owner_player, [0.0, -2.0], get_process_delta_time())


## 3D impact sparks at the sim's hit point (replaces the 2D spark circles when 3D effects are on).
func _fx_burst(e: Dictionary, blocked: bool) -> bool:
	if view_mode != VIEW_3D or har_fx == null or view3d == null:
		return false
	var att: int = 1 - clampi(int(e.get("player", 0)), 0, 1)
	return har_fx.burst(float(e.x), float(e.y), int(e.get("damage", 0)), blocked, 1.5, HAR_NAMES[har_ids[att]].to_lower())


## Logical sprite rect of a sim object for HarFx (Rect2() without a sprite).
func _fx_rect(o: SimObject) -> Rect2:
	var s: AfFile.AfSprite = o.current_sprite()
	return _sprite_rect(o, s)[0] if s != null else Rect2()


## Dev --fx-test=har,anim: P1 plays the move as soon as it stands idle (screenshots of its effects).
func _fx_test_step() -> void:
	var h: Har = sim.hars[int(_fx_test[2]) if _fx_test.size() > 2 else 0]
	if sim.tick < 30 or h.state != Har.STATE_STANDING or h.executing_move or h.anim_id != Har.ANIM_IDLE:
		return
	if h.af.get_move(int(_fx_test[1])) == null:
		return
	h.clear_rehits()
	h.set_ani(int(_fx_test[1]), false)
	h.executing_move = true


var flip_shot_n: int = 0

## Dev: `--shot-flip=/abs.png` saves the viewport on the first vertically flipped (thrown) 3D frame.
func _shot_flip() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shot-flip="):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(a.get_slice("=", 1))
			print("SHOT_FLIP saved")


## Dev counter of frames drawn as 2D sprites because the 3D view could not pose them (missing pose).
## `--log-3d-fallbacks` prints every new (har, anim, sprite) once and a total when the scene exits.
var fallback_3d: Dictionary = {}
var fallback_3d_total: int = 0
var flipped_3d_total: int = 0


func _note_3d_fallback(i: int, h: Har) -> void:
	fallback_3d_total += 1
	var key: String = "%s m%d f%d flip%d y%d" % [HAR_NAMES[har_ids[i]], h.anim_id, h.cur_sprite_id, h.flipmode, h.y_percent]
	if not fallback_3d.has(key):
		fallback_3d[key] = 0
		if OS.get_cmdline_user_args().has("--log-3d-fallbacks"):
			print("3D_FALLBACK ", key)
	fallback_3d[key] += 1


func _exit_tree() -> void:
	for t: int in _cap_tasks:
		WorkerThreadPool.wait_for_task_completion(t)
	_cap_tasks.clear()
	if OS.get_cmdline_user_args().has("--log-3d-fallbacks"):
		print("3D_FALLBACK_TOTAL ", fallback_3d_total, " flipped/squashed drawn in 3D ", flipped_3d_total, " ", fallback_3d)


# ---- drawing ------------------------------------------------------------------

## Dynamic camera transform of the world layer (logical -> logical); identity outside fights
## and on newsroom screencap frames, so captures keep the unzoomed framing.
func _world_xf() -> Transform2D:
	if phase != PHASE_FIGHT or _cap_hide:
		return Transform2D.IDENTITY
	return dyncam.transform()


func _world_rect() -> Rect2:
	if phase != PHASE_FIGHT or _cap_hide:
		return Rect2(Vector2.ZERO, BASE)
	return DynCamera.visible_rect(DynCamera.clamp_center(dyncam.center, dyncam.zoom), dyncam.zoom)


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
	if sim != null and Settings.get_value("graphics/screen_shake") and (sim.screen_shake_horizontal > 0 or sim.screen_shake_vertical > 0):
		shake = Vector2(sin(sim.screen_shake_horizontal) * 5.0 * sim.screen_shake_horizontal / 15.0,
				sin(sim.screen_shake_vertical) * 5.0 * sim.screen_shake_vertical / 15.0)
	var base_xf: Transform2D = Transform2D(0.0, Vector2(_scale(), _scale()), 0.0, _origin() + shake * _scale())
	draw_set_transform_matrix(base_xf * _world_xf())
	if announce_hd != null:
		announce_hd.begin(base_xf)
		announce_hd.queue_redraw()
	if arena3d != null and phase == PHASE_FIGHT:
		_arena_rect = ArenaView3D.window_rect(size, _world_xf(), shake)
		_fit_3d_viewports()
		arena3d.set_view(_arena_rect)
		draw_texture_rect(arena3d.viewport.get_texture(), _arena_rect, false)
	elif bg_tex != null:
		draw_texture(bg_tex, Vector2.ZERO)
	else:
		draw_rect(Rect2(0, 0, 320, 200), Color(0.08, 0.1, 0.16))
		draw_rect(Rect2(0, A.FLOOR, 320, 10), Color(0.2, 0.18, 0.15))
	if _arena2_fx != null and phase == PHASE_FIGHT and sim.arena_state == MatchSim.ARENA_FIGHTING:
		var cue: Vector2i = Arena2Fx.cue(sim.state_ticks, int(Settings.get_value("graphics/particles")),
			bool(sim.match_settings.hazards) and bool(Settings.get_value("gameplay/hazards")), bool(Settings.get_value("graphics/glow")))
		if cue.x != 0:
			var frame: Dictionary = _arena2_fx.sample(cue)
			if not frame.is_empty():
				draw_texture(frame.texture, frame.position)
	if _guides and phase == PHASE_FIGHT:
		ArenaView3D.draw_guides(self)
	match phase:
		PHASE_NO_DATA:
			_draw_no_data()
		PHASE_SELECT:
			_draw_select()
		PHASE_FIGHT:
			_draw_fight()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if training != null and phase == PHASE_FIGHT and sim != null:
		TrainingHud.draw(self, size, training, sim)


func _draw_no_data() -> void:
	# Fallback blockout boxes so the screen still shows the intended layout.
	for i: int in 2:
		var x: float = [A.HAR1_START_POS, A.HAR2_START_POS][i]
		draw_rect(Rect2(x - 15, A.FLOOR - 70, 30, 70), Color(0.6, 0.3, 0.2) if i == 0 else Color(0.2, 0.4, 0.7))
	_text(font, Vector2(160, 40), "ORIGINAL DATA MISSING", Color("#ffc779"), true)
	_text(small_font, Vector2(160, 60), "COPY THE OMF2097 FILES (FIGHTR*.AF, *.BK)", Color.WHITE, true)
	_text(small_font, Vector2(160, 70), "RUN TOOLS/EXTRACTION/EXTRACT_LOCAL.PY", Color.WHITE, true)
	_text(small_font, Vector2(160, 90), "ESC: BACK", Color(0.8, 0.8, 0.8), true)


func _draw_select() -> void:
	draw_rect(Rect2(60, 50, 200, 100), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(60, 50, 200, 100), Color("#ffc779"), false)
	_text(font, Vector2(160, 58), "VERSUS", Color("#ffc779"), true)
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
	return [Rect2(Vector2(x, y) + _launch_offset(o), Vector2(w, h)), flip]


const LAUNCH_TICKS: int = 12
var _launch_flash: Dictionary = {}
var _launch_off: Dictionary = {} # projectile instance id -> sim tick it was first drawn


## Visual-only start offset of a launched projectile: the sim spawns it at the ORIGINAL object offset (gameplay
## unchanged) while the 3D model's launcher (preset `launch.bones`) sits elsewhere, so the sprite/effects start at
## the launcher bone tip and slide to the simulated position over LAUNCH_TICKS. Muzzle flash at the bone tip.
func _launch_offset(o: SimObject) -> Vector2:
	if not (o is Projectile) or har_fx == null or view_mode != VIEW_3D or view3d == null \
			or "--fx-no-launch" in OS.get_cmdline_user_args(): # the flag: A/B screenshots against the old spawn point
		return Vector2.ZERO
	var id: int = o.get_instance_id()
	var born: int = int(_launch_off.get(id, sim.tick))
	var k: float = 1.0 - float(sim.tick - born) / float(LAUNCH_TICKS)
	if k <= 0.0:
		_launch_off[id] = born
		return Vector2.ZERO
	var p: int = _owner_player(o)
	var pn: String = HarFx.object_preset(har_fx.data, HAR_NAMES[har_ids[p]].to_lower(), o.anim_id) if p >= 0 else ""
	var lc: Dictionary = (har_fx.data.presets[pn] as Dictionary).get("launch", {}) if pn != "" else {}
	if lc.is_empty():
		_launch_off[id] = born - LAUNCH_TICKS
		return Vector2.ZERO
	var pt: Vector2 = har_fx.launch_point(p, o.direction == A.FACE_RIGHT, lc) # live: the arm is still swinging up
	if pt == Vector2.INF:
		return Vector2.ZERO
	# muzzle flash once the arm has swung up to the muzzle (or after 6 ticks at the latest)
	if not _launch_flash.has(id) and (pt.distance_to(Vector2(o.px(), o.py())) < 16.0 or sim.tick - born >= 6):
		_launch_flash[id] = true
		har_fx.oneshot(str(lc.get("flash", "")), pt.x, pt.y, 1.0, 1.5)
		if har_fx.log_unmapped:
			print("FX_LAUNCH tick=%d (+%d) point=%s sim=%s" % [sim.tick, sim.tick - born, pt, Vector2(o.px(), o.py())])
	_launch_off[id] = born
	return (pt - Vector2(o.px(), o.py())) * k


func _owner_player(o: SimObject) -> int:
	if o is Har:
		return (o as Har).player_id
	var oh: Har = o.owner_har() as Har
	return oh.player_id if oh != null else 0


func _draw_object(o: SimObject, shadow: bool, alpha_mul: float = 1.0) -> void:
	var s: AfFile.AfSprite = o.current_sprite()
	if s == null:
		return
	var p: int = -1 if o is Announcement else _owner_player(o)
	var src: String = "bk" if o is Announcement else "af"
	var tex: ImageTexture = cache.texture(p, src, o.anim_id, o.cur_sprite_id, s)
	if tex == null:
		return
	var rf: Array = _sprite_rect(o, s)
	var r: Rect2 = rf[0]
	var flip: int = rf[1]
	var alpha := HarView3D.frame_opacity(o)
	if (o.frame_effects & 1) != 0 or (o is Har and (o as Har).in_stasis_ticks > 0):
		alpha *= 0.6
	var dst: Rect2 = r
	if shadow:
		var sh: float = r.size.y / 4.0
		var sy: float = A.FLOOR + (s.y + o.o_correction_y) * o.y_percent / 100.0 / 4.0
		dst = Rect2(r.position.x, sy, r.size.x, sh)
	var tflip: int = flip & (A.FLIP_HORIZONTAL | (0 if shadow else A.FLIP_VERTICAL))
	if tflip != 0:
		tex = cache.texture(p, src, o.anim_id, o.cur_sprite_id, s, tflip)
	alpha *= alpha_mul
	if o is Announcement and announce_hd != null and not shadow and announce_hd.add(o.anim_id, o.cur_sprite_id, dst,
			(tflip & A.FLIP_HORIZONTAL) != 0, (tflip & A.FLIP_VERTICAL) != 0, Color(1, 1, 1, alpha)):
		return # same BK frame/rect/blend, drawn in HD by the child layer
	var mod: Color = Color(0, 0, 0, 0.45 * alpha) if shadow else Color(1, 1, 1, alpha)
	_ci.draw_texture_rect(tex, dst, false, mod)
	if debug and not shadow:
		_ci.draw_rect(r, Color(0, 1, 0, 0.6), false, 0.5)
		_ci.draw_rect(Rect2(o.px() - 2, o.py() - 2, 4, 4), Color(1, 0, 1))
		if o.anim != null and not o.hit_pixels_disabled:
			var fl: int = -1 if o.direction == A.FACE_LEFT else 1
			for cc: Array in o.anim.coords:
				if cc[2] == o.cur_sprite_id:
					_ci.draw_rect(Rect2(o.px() + cc[0] * fl, o.py() + cc[1], 1, 1), Color(1, 0.1, 0.1))


func _draw_fight() -> void:
	_draw_world()
	_draw_overlay()


## HARs drawn as 3D models cast the projected 3D silhouette (HarView3D HAR SHADOWS) instead of the squashed
## sprite shadow, and effect objects drawn as 3D presets (Shadow's images) have no sprite shadow either.
func _shadow_is_3d(o: SimObject) -> bool:
	if view_mode != VIEW_3D or view3d == null:
		return false
	if o is Har:
		var hp: int = (o as Har).player_id
		return drawn_3d[hp] and hp < view3d.floor_sh.size() and view3d.floor_sh[hp] != null
	return har_fx != null and har_fx.covers(o, _owner_player(o))


## Fight world (BK-space): shadows, 3D fighters, sprites, effects. Draws on `_ci` so the
## offscreen screencap viewport can replay it without touching the on-screen frame.
func _draw_world() -> void:
	for o: SimObject in sim.objects:
		if o.cast_shadow and not _shadow_is_3d(o):
			_draw_object(o, true)
	# HARs in list order, projectiles/effects on top
	if view_mode != VIEW_SPRITES and view3d != null:
		var vis: Rect2 = _view_rect()
		if _ci == self: # capture replays the frame's 3D texture at its world rect
			view3d.set_view(vis)
		_ci.draw_texture_rect(view3d.viewport.get_texture(), vis, false)
	for o: SimObject in sim.objects:
		if o is Har:
			var hp: int = (o as Har).player_id
			if view_mode == VIEW_3D and view3d != null and drawn_3d[hp]:
				continue # posed model drawn; sprite is the fallback for unposed frames
			_draw_object(o, false, 0.5 if view_mode == VIEW_OVERLAY and drawn_3d[hp] else 1.0)
	for o: SimObject in sim.objects:
		if not (o is Har) and not (o is Announcement):
			if view_mode == VIEW_3D and har_fx != null and har_fx.covers(o, _owner_player(o)):
				continue # drawn as a 3D effect preset; the sprite is only the fallback
			_draw_object(o, false)
	var fx: int = int(Settings.get_value("graphics/particles")) # 0 off, 1 low, 2 high
	for s: Array in sparks if fx > 0 else []:
		var rr: float = 2.0 + (8 - s[2]) * 0.8
		_ci.draw_circle(Vector2(s[0], s[1]), rr, Color(s[3], s[2] / 8.0))
		if fx == 2: # high: outer glow ring + four streaks
			_ci.draw_arc(Vector2(s[0], s[1]), rr * 1.8, 0.0, TAU, 16, Color(s[3], s[2] / 16.0), 1.0)
			for k: int in 4:
				var d: Vector2 = Vector2.from_angle(k * PI * 0.5 + PI * 0.25) * rr
				_ci.draw_line(Vector2(s[0], s[1]) + d, Vector2(s[0], s[1]) + d * 2.2, Color(s[3], s[2] / 8.0), 1.0)


## Screen-fixed layer: pillarbox, announcements, HUD, debug.
func _draw_overlay() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if arena3d == null and _world_xf() != Transform2D.IDENTITY: # zoomed world spills past the 320x200 box: keep the pillarbox clean
		var o: Vector2 = _origin()
		var e: Vector2 = o + BASE * _scale()
		draw_rect(Rect2(0, 0, o.x, size.y), Color.BLACK)
		draw_rect(Rect2(e.x, 0, size.x - e.x, size.y), Color.BLACK)
		draw_rect(Rect2(0, 0, size.x, o.y), Color.BLACK)
		draw_rect(Rect2(0, e.y, size.x, size.y - e.y), Color.BLACK)
	draw_set_transform(_origin(), 0.0, Vector2(_scale(), _scale())) # announcements + HUD stay fixed on screen
	for o: SimObject in sim.objects:
		if o is Announcement:
			_draw_object(o, false) # RENDER_LAYER_TOP
	if not _no_hud:
		_draw_hud()
	if debug:
		_draw_debug()
	if view_banner > 0.0:
		_text(small_font, Vector2(316 - VIEW_NAMES[view_mode].length() * 6, 190), VIEW_NAMES[view_mode], Color("#ffc779"))


func _draw_hud() -> void:
	# OMF:2097 layout (bars in the top corners, both portraits side by side at top centre,
	# names under the bars) in the green holo style of MenuHud; health is green.
	var G: Color = MenuHud.GREEN
	var GD: Color = MenuHud.GREEN_DIM
	var pulse: float = 0.75 + 0.25 * sin(_t * 3.0)
	const BW: float = 100.0
	# responsive HD HUD: bar groups anchored to the top corners a few px from the screen
	# edges, portraits + timer centred at the top (2D fallback keeps the 320x200 box).
	var hs: float = _scale()
	var edge: float = HoloLayout.edge_margin(size) if HoloUi.hd else 0.0
	var top: float = edge - 2.0 * hs if HoloUi.hd else _origin().y
	var anchors: Array = [Vector2(edge - 2.0 * hs, top) if HoloUi.hd else _origin(),
		Vector2(size.x - edge - 318.0 * hs, top) if HoloUi.hd else _origin(),
		Vector2(_origin().x, top)]
	for i: int in 2:
		var h: Har = sim.hars[i]
		var right: bool = i == 1
		draw_set_transform(anchors[i], 0.0, Vector2(hs, hs))
		var x0: float = 5.0 if i == 0 else 320.0 - 5.0 - BW
		var hp: float = clampf(float(h.health) / float(h.health_max), 0.0, 1.0)
		var en: float = 0.0
		if h.endurance >= 0:
			en = clampf(float(h.endurance_max - h.endurance) / float(h.endurance_max), 0.0, 1.0)
		# bars
		var panel: Rect2 = Rect2(x0 - 2, 3, BW + 4, 14)
		draw_colored_polygon(MenuHud.cut_rect(panel, 3.0), MenuHud.PANEL)
		MenuHud.glow_line(self, MenuHud.cut_rect(panel, 3.0), GD, 1.0)
		draw_rect(Rect2(x0, 5, BW, 6), Color(0, 0.15, 0.06, 0.9))
		var hw: float = BW * hp
		var hx: float = x0 if right else x0 + BW - hw
		draw_rect(Rect2(hx, 5, hw, 6), G * Color(1, 1, 1, 0.92))
		draw_rect(Rect2(hx, 5, hw, 2), Color(0.8, 1, 0.9, 0.6))
		for k: int in range(1, 10):
			draw_line(Vector2(x0 + k * 10, 5), Vector2(x0 + k * 10, 11), Color(0, 0.08, 0.03, 0.8))
		draw_rect(Rect2(x0, 12, BW, 3), Color(0, 0.15, 0.06, 0.9))
		var ew: float = BW * en
		var ex: float = x0 if right else x0 + BW - ew
		var flash: bool = en < 0.5 and int(_t * 8) % 2 == 0
		draw_rect(Rect2(ex, 12, ew, 3), Color(0.55, 1.0, 0.95) if not flash else Color(1, 1, 1))
		# names under the bars
		var l1: String = String(pilots[i].name).to_upper()
		var l2: String = HAR_NAMES[h.har_id]
		for k: int in 2:
			var t: String = [l1, l2][k]
			t = TextFit.clamp_chars(t, BW, 6.0) # bitmap font: never run into the portrait frame
			_text(small_font, Vector2(x0 if i == 0 else x0 + BW - t.length() * 6, 19 + k * 8), t, G)
		# rounds won
		for k: int in ceili(sim.rounds / 2.0):
			var px: float = (x0 + k * 9) if i == 0 else (x0 + BW - 6 - k * 9)
			var won: bool = sim.rounds_won[i] > k
			var pts: PackedVector2Array = PackedVector2Array([Vector2(px + 3, 36), Vector2(px + 6, 39), Vector2(px + 3, 42), Vector2(px, 39), Vector2(px + 3, 36)])
			if won:
				draw_colored_polygon(pts, G)
			draw_polyline(pts, G if won else GD, 1.0)
		# portraits side by side at top centre; inner bottom corner notched for the timer,
		# mugshot clipped to the frame polygon (textured polygon, no overflow).
		draw_set_transform(anchors[2], 0.0, Vector2(hs, hs))
		var prect: Rect2 = Rect2(112.0 if i == 0 else 164.0, 2.0, 44.0, 40.0)
		var fr: PackedVector2Array = _portrait_frame(prect, right)
		draw_colored_polygon(fr, MenuHud.PANEL)
		var por: Texture2D = _hud_portrait(i)
		if por != null:
			PilotPortraits.draw_fill(self, por, prect, fr, right, Color(0.8, 1.0, 0.88, 0.95))
		for y: int in range(int(prect.position.y), int(prect.end.y), 2):
			var xa: float = prect.position.x
			var xb: float = prect.end.x
			if y >= CUT_Y0:
				if right:
					xa = _cut_x(y, true)
				else:
					xb = _cut_x(y, false)
			draw_line(Vector2(xa, y), Vector2(xb, y), Color(0, 0.12, 0.05, 0.22))
		MenuHud.glow_line(self, fr, G * Color(1, 1, 1, pulse), 1.0)
	var secs: int = sim.round_ticks() * sim.ms_per_tick() / 1000 if sim.arena_state != MatchSim.ARENA_STARTING else 0
	var ty: float = CUT_Y0 + 4.0
	var tp: PackedVector2Array = PackedVector2Array([Vector2(_cut_x(ty, false) + 2.0, ty), Vector2(_cut_x(ty, true) - 2.0, ty),
		Vector2(_cut_x(42.0, true) - 2.0, 42.0), Vector2(_cut_x(42.0, false) + 2.0, 42.0), Vector2(_cut_x(ty, false) + 2.0, ty)])
	if training == null: # training has no round timer: hide the box instead of showing INF
		draw_colored_polygon(tp, MenuHud.PANEL)
		MenuHud.glow_line(self, tp, GD, 1.0)
		_text(small_font, Vector2(160, 32), "%02d" % mini(secs, 99), G, true)
	draw_set_transform(_origin(), 0.0, Vector2(hs, hs))
	if banner_ticks > 0 and banner != "":
		_text(font, Vector2(160, 80), banner, G, true)
	_draw_scores(anchors, hs)


## SCORE (OMF 2097 chr_score_render, docs/design/SCORE_TEXT.md): the running total under the round pips
## (humans only) and the flying texts (CONSECUTIVE HITS / HIT COMBO / bonuses) that start at the HAR or
## screen centre, hang ~25 ticks, then slide to the total. Plain overlay text -> green holo colour.
func _draw_scores(anchors: Array, hs: float) -> void:
	if sim.training:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(hs, hs))
	for i: int in 2:
		var sc: ScoreKeeper = sim.scores[i]
		var tgt: Vector2 = (anchors[i] as Vector2) / hs + Vector2(4.0 if i == 0 else 316.0, SCORE_Y)
		if sc.selectable:
			var tot: String = ScoreKeeper.format(sc.score)
			var tw: float = _score_w(tot)
			_text(small_font, tgt - Vector2(tw if i == 1 else 0.0, 0.0), tot, MenuHud.GREEN)
		for t: Dictionary in sc.visible_texts():
			var w: float = _score_w(String(t.text))
			var from: Vector2 = _origin() / hs + Vector2(t.start) - Vector2(w * 0.5, 0.0)
			var to: Vector2 = tgt - Vector2(w if i == 1 else 0.0, 0.0)
			_text(small_font, to.lerp(from, float(t.position)), String(t.text), MenuHud.GREEN)


const SCORE_Y: float = 45.0 # just under the round pips (2097: y 32 under the name lines)


func _score_w(s: String) -> float:
	return small_font.text_width(s) if small_font != null else s.length() * 6.0


## Portrait frame: cut outer top corner, notch at the inner bottom corner for the timer.
## Portrait frame: cut outer top corner, oblique cut at the inner bottom corner for the timer.
## Inner edge goes from (CUT_X0, CUT_Y0) down to (CUT_X1, bottom) on P1, mirrored on P2.
const CUT_Y0: float = 22.0
const CUT_X0: float = 156.0
const CUT_X1: float = 144.0


func _cut_x(y: float, right: bool) -> float:
	var x: float = CUT_X0 + (CUT_X1 - CUT_X0) * clampf((y - CUT_Y0) / (42.0 - CUT_Y0), 0.0, 1.0)
	return 320.0 - x if right else x


func _portrait_frame(r: Rect2, right: bool) -> PackedVector2Array:
	var a: Vector2 = r.position
	var b: Vector2 = r.end
	var c: float = 5.0
	if not right:
		return PackedVector2Array([Vector2(a.x + c, a.y), Vector2(b.x, a.y), Vector2(b.x, CUT_Y0),
			Vector2(CUT_X1, b.y), Vector2(a.x, b.y), Vector2(a.x, a.y + c), Vector2(a.x + c, a.y)])
	return PackedVector2Array([Vector2(a.x, a.y), Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), Vector2(b.x, b.y),
		Vector2(320.0 - CUT_X1, b.y), Vector2(a.x, CUT_Y0), Vector2(a.x, a.y)])


var _hud_por: Array = [null, null]
var _hud_por_done: Array = [false, false]


## Fighter portrait next to the health bar (owner request): pilot thumb, tournament photo as fallback.
func _hud_portrait(i: int) -> Texture2D:
	if not _hud_por_done[i]:
		_hud_por_done[i] = true
		var p: Dictionary = pilots[i] if pilots[i] is Dictionary else {}
		var t: Texture2D = null
		if CampaignFight.active and i == 1:
			t = CampaignFight.portrait(p.portrait)
		elif MatchSetup.override_pilots.size() == 2:
			# tournament: enemies carry trn_index (and a TRN photo_id!) -> portrait by name; the player by photo
			var src: Dictionary = TournamentRun.fight_pilot(i) if TournamentRun.active else p
			t = PilotPortraits.for_tournament(src, not src.has("trn_index"))
		if t == null and p.has("pilot_id"):
			t = PilotPortraits.by_slug(MatchSetup.portrait_slug(int(p.pilot_id)), "vs")
		_hud_por[i] = t
	return _hud_por[i]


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
