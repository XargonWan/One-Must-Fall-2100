## Main menu, laid out like OMF:2097 / OpenOMF (src/game/scenes/mainmenu.c):
## 320x200 logical screen, MAIN.BK background, menu frame at (165,5) size 151x119, big font.
## Enabled: VERSUS (test mode), ARCADE MODE (mainmenu_1v1), VERSUS MODE
## (mainmenu_1v2 -> melee), TOURNAMENT PLAY (mainmenu_mechlab), QUIT.
extends Control

const BASE: Vector2 = Vector2(320, 200)
const FRAME: Rect2 = Rect2(165, 5, 151, 144)
const LOCAL_UI: String = "res://assets/ui/unlicensed/"
const MUSIC_ORIGINAL: String = "res://assets/audio/unlicensed/menu_theme.ogg" # owner-chosen remix (unlicensed placeholder)
const MUSIC_FALLBACK: String = "res://assets/audio/unlicensed/original/menu.ogg"
const VERSUS_SCENE: String = "res://scenes/modes/versus_proto.tscn"
const MELEE_SCENE: String = "res://scenes/modes/melee_select.tscn"
const MECHLAB_SCENE: String = "res://scenes/tournament/mechlab.tscn"

# Colours from MAIN.BK palette indices used by OpenOMF's main menu
# (0xFE primary/inactive, 0xFF active, 0xC0 disabled + shadow, 0xFE border).
var col_inactive: Color = Color("#ffc779")
var col_active: Color = Color("#ffffff")
var col_disabled: Color = Color("#796945")
var col_shadow: Color = Color("#796945")
var col_border: Color = Color("#ffc779")

## [label, enabled, action]
var items: Array[Array] = [
	["ARCADE MODE", true, "arcade"],
	["VERSUS MODE", true, "two_players"],
	["TRAINING MODE", true, "training"],
	["TOURNAMENT PLAY", true, "tournament"],
	["CAMPAIGN MODE", true, "campaign"],
	["NETWORK PLAY", false, ""],
	["CONFIGURATION", true, "config"],
	["THE STORY SO FAR", true, "story"],
	["CODEX", true, "codex"], # HD only: hidden (greyed) in the 2D fallback menu
	["HELP", false, ""],
	["DEMO", true, "vs_demo"],
	["SCOREBOARD", false, ""],
	["QUIT", true, "quit"],
]
var selected: int = 0
var bg: Texture2D
var font: OmfBitmapFont
var small_font: OmfBitmapFont
var _t: float = 0.0
## 3D city + green HUD (default); the original 2D MAIN.BK menu stays as fallback
## (`--menu-2d`, headless, or F4 toggles at runtime).
var use_3d: bool = true
var city: MenuCity3D
var hud: MenuHud = MenuHud.new()


func _ready() -> void:
	if "--print-build-info" in OS.get_cmdline_user_args():
		var bi: Dictionary = UpdateLogic.build_info()
		print("build_info ", JSON.stringify(bi))
		print("updater available=", UpdateLogic.available(bi), " channel_tag='", UpdateLogic.channel_tag(String(bi.kind)),
				"' os=", OS.get_name(), " asset_suffix='", UpdateLogic.SUFFIX.get(OS.get_name(), ""), "'")
		for p: String in ["res://assets/audio/unlicensed/menu_theme.ogg", "res://assets/audio/unlicensed/original/menu.ogg",
				"res://assets/audio/unlicensed/original/arena0.ogg", "res://assets/audio/sfx/weld_0.wav"]:
			print("audio ", p, " exists=", ResourceLoader.exists(p))
		print("menu music resolves to ", Music.resolve("res://assets/audio/unlicensed/menu_theme.ogg"))
		get_tree().quit()
		return
	if "--check-data" in OS.get_cmdline_user_args():
		for f: String in ["FIGHTR0.AF", "ARENA0.BK", "MELEE.BK", "SOUNDS.DAT"]:
			print("data ", f, " -> '", OriginalData.find(f), "' res_exists=",
					FileAccess.file_exists("res://assets/original/unlicensed/" + f))
		print("dir ", DirAccess.get_files_at("res://assets/original/unlicensed/"))
		get_tree().quit()
		return
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists(LOCAL_UI + "main/main_bg.png"):
		bg = load(LOCAL_UI + "main/main_bg.png")
	font = OmfBitmapFont.load_font(LOCAL_UI + "fonts/graphchr.png", 8)
	small_font = OmfBitmapFont.load_font(LOCAL_UI + "fonts/charsmal.png", 6)
	_load_colors()
	use_3d = not ("--menu-2d" in OS.get_cmdline_user_args()) and DisplayServer.get_name() != "headless"
	_set_3d(use_3d)
	if UpdateLogic.available(UpdateLogic.build_info()) or UpdateLogic.test_override(UpdateLogic.build_info(), OS.get_cmdline_user_args()) != "":
		# ONE Updater per process, parented to the root so it (and a running download) survives every menu
		# scene change; each menu visit only rebinds it. The automatic check belongs to the first menu of the
		# process (UpdateSession.begin_startup), never to a return from a fight/hangar/settings.
		var up: Updater = get_tree().root.get_node_or_null("Updater") as Updater
		if up == null:
			up = Updater.new() # CI rolling/official builds only; frees itself otherwise
			up.name = "Updater" # found again by later menus and by CONFIGURATION > CHECK FOR UPDATE
			up.hold = true # ASK mode and manual checks wait for UPDATE NOW on the update screen
			up.auto_check = UpdateSession.begin_startup(int(Time.get_unix_time_from_system()),
					UpdateLogic.test_override(UpdateLogic.build_info(), OS.get_cmdline_user_args()) != "")
			_upd_startup = up.auto_check # visible CHECKING screen once the menu is idle (see _poll_update_prompt)
			get_tree().root.add_child.call_deferred(up)
		up.idle_check = _menu_idle
		up.progress_changed.connect(_on_update_progress)
		_updater = up
	if _upd_startup:
		_intro_pending = true # owner: the update check runs BEFORE the intro screens (see _poll_update_prompt)
	else:
		_start_intro()
	CodexEvents.apply_dev_flags(OS.get_cmdline_user_args())
	CodexToast.show_pending(self) # discoveries made during the last match
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--update-screen="): # dev: fake-data update screen (=checking|available|downloading|...; --progress=0.42)
			open_update_screen(true)
		elif a.begins_with("--config-menu"): # dev: open CONFIGURATION directly (=video|graphics|audio)
			_open_config(a.get_slice("=", 1) if "=" in a else "video")
		elif a.begins_with("--story="): # dev: play a story directly (--story-page=N, 1-based)
			var pg: int = 0
			for b: String in OS.get_cmdline_user_args():
				if b.begins_with("--story-page="):
					pg = maxi(0, b.get_slice("=", 1).to_int() - 1)
			StoryPlayer.play(self, a.get_slice("=", 1), Callable(), pg)
		elif a.begins_with("--codex") and not a.begins_with("--codex-help") and not a.begins_with("--codex-emit") and not a.begins_with("--codex-tab") and a != "--codex-unlock-all": # dev: --codex or --codex-har=<name> [--codex-help]
			_open_codex(a.get_slice("=", 1) if "=" in a else "", "--codex-help" in OS.get_cmdline_user_args())


var _config: ConfigMenu
var _codex: Codex
var _updater: Updater
var _upd_screen: UpdateScreen
var _upd_later: bool = false ## LATER pressed: no more auto-prompts this session
var _upd_pending: bool = false
var _upd_startup: bool = false
var _intro_pending: bool = false ## intro waits for the startup update screen to close


## Credits + lightning logo (or straight to the menu when the intro is off). Called from _ready, or after
## the startup update check when one runs (owner: updater BEFORE the intro screens).
func _start_intro() -> void:
	_intro_pending = false
	if IntroOverlay.should_show():
		var intro: IntroOverlay = IntroOverlay.new() # own credits + lightning logo
		intro.logo_struck.connect(_play_music) # owner: the theme starts with the first lightning on the logo
		intro.finished.connect(_play_music) # skipped intro: start it with the menu (no restart if playing)
		intro.finished.connect(_start_har_pose) # the HAR strikes its victory pose once the menu is visible
		add_child(intro)
	else:
		_play_music()
		_start_har_pose()


## Opens the update screen. `fake` = dev preview with fake data (--update-screen=); otherwise it shows the
## real Updater (CONFIGURATION > CHECK FOR UPDATE starts a manual check and lands here; local builds
## without an updater get the DISABLED screen).
func open_update_screen(fake: bool = false, manual: bool = false) -> void:
	if _upd_screen != null:
		return
	_upd_screen = UpdateScreen.new()
	if not fake:
		if _updater != null:
			_upd_screen.bind(_updater)
		else:
			_upd_screen.prog = UpdateView.fake("local")
	_upd_screen.closed.connect(_on_update_closed)
	add_child(_upd_screen)
	if manual and _updater != null:
		_updater.check_now()


func _on_update_closed(later: bool) -> void:
	_upd_screen = null
	_upd_later = _upd_later or later
	if later and _updater != null:
		UpdateSession.mark_shown(_updater.prog.new_version)
	if _intro_pending:
		_start_intro()


## Auto-prompt: a found update opens the screen once the menu is idle (never over the intro); LATER or
## CLOSE silences it for the session. Silent failures at startup never open it.
func _on_update_progress(p: UpdateProgress) -> void:
	if p.state == UpdateProgress.S.AVAILABLE and _updater != null and _updater.state == Updater.St.OFFER and not _upd_later \
			and UpdateSession.should_show_available(p.new_version):
		_upd_pending = true


func _poll_update_prompt() -> void:
	if _upd_startup and _upd_screen == null and _menu_idle():
		_upd_startup = false
		var up_ok: bool = is_instance_valid(_updater)
		if up_ok and (_updater.state != Updater.St.IDLE or _updater.prog.state in [UpdateProgress.S.UP_TO_DATE, UpdateProgress.S.ERROR]):
			open_update_screen()
			if _upd_screen != null:
				_upd_screen.startup = true
				if _updater.prog.state == UpdateProgress.S.AVAILABLE:
					UpdateSession.mark_shown(_updater.prog.new_version)
				return
		if _intro_pending: # no startup check (updates OFF / check at start disabled): intro right away
			_start_intro()
		return
	if _upd_pending and _upd_screen == null and _menu_idle():
		_upd_pending = false
		if is_instance_valid(_updater):
			UpdateSession.mark_shown(_updater.prog.new_version) # an auto-shown version is not shown again this session
		open_update_screen()


func _open_codex(har_name: String = "", with_help: bool = false) -> void:
	_codex = (load("res://scenes/ui/codex.tscn") as PackedScene).instantiate() as Codex
	add_child(_codex)
	_codex.open(har_name, with_help)
	_codex.closed.connect(func() -> void: _codex = null)


## True when nothing but the plain main menu is up (no intro, config, story or submenu): the updater
## may then ask/count down and install.
func _menu_idle() -> bool:
	if _config != null or _codex != null or not main_items.is_empty():
		return false
	for c: Node in get_children():
		if c is IntroOverlay or c is StoryPlayer:
			return false
	return true


func _open_config(page: String = "video") -> void:
	_config = ConfigMenu.new()
	add_child(_config)
	_config.open_section(page)
	_config.closed.connect(func() -> void: _config = null)


func _set_3d(on: bool) -> void:
	use_3d = on
	for it: Array in items:
		if it[2] == "codex":
			it[1] = on # the CODEX is an HD screen: disabled in the 2D fallback menu
	if on and city == null:
		# kept alive across scene changes: rebuilding it costs ~0.5 s, freeing ~0.1 s
		city = MenuCity3D.shared()
		add_child(city)
		city.cam.make_current()
	elif not on and city != null:
		remove_child(city)
		city = null
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if on else CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()


func _exit_tree() -> void:
	if is_instance_valid(_updater):
		if _updater.progress_changed.is_connected(_on_update_progress):
			_updater.progress_changed.disconnect(_on_update_progress)
		_updater.idle_check = Callable() # no countdown/install while another scene is up
	if city != null:
		remove_child(city)
		city = null


func _load_colors() -> void:
	var p: String = LOCAL_UI + "main/menu_colors.json"
	if not FileAccess.file_exists(p):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	if d is Dictionary:
		col_inactive = Color(d.get("0xFE", "#ffc779"))
		col_border = col_inactive
		col_active = Color(d.get("0xFF", "#ffffff"))
		col_disabled = Color(d.get("0xC0", "#796945"))
		col_shadow = col_disabled


func _start_har_pose() -> void:
	if city != null:
		city.start_pose_sequence()


func _play_music() -> void:
	Music.play(MUSIC_ORIGINAL if ResourceLoader.exists(MUSIC_ORIGINAL) else MUSIC_FALLBACK, 0.0)

static var _dev_reloads_done: int = 0


func _process(delta: float) -> void:
	_t += delta
	_poll_update_prompt()
	_dev_menu_reload()
	queue_redraw()


## Dev: `--dev-menu-reloads=N` reloads this scene N times, 2 s apart (what returning from a fight/hangar does),
## to prove the updater's startup check does not run again (fake server request count).
func _dev_menu_reload() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--dev-menu-reloads=") and _t > 2.0 and _dev_reloads_done < a.get_slice("=", 1).to_int():
			_dev_reloads_done += 1
			print("dev: menu reload ", _dev_reloads_done)
			get_tree().change_scene_to_file.call_deferred(scene_file_path)
			set_process(false)


func _unhandled_input(event: InputEvent) -> void:
	if _config != null or _codex != null:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F4:
		_set_3d(not use_3d)
		return
	if event is InputEventMouseMotion and use_3d:
		var h: int = hud.item_at(event.position)
		if h >= 0 and h < items.size() and items[h][1] and h != selected:
			selected = h
			Sfx.play_simple(19)
		return
	if event.is_action_pressed("ui_down"):
		_move(1)
	elif event.is_action_pressed("ui_up"):
		_move(-1)
	elif event.is_action_pressed("ui_accept"):
		_activate()
	elif event.is_action_pressed("ui_cancel") and not main_items.is_empty():
		_close_submenu()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var i: int = _item_at(event.position)
		if i >= 0 and i < items.size() and items[i][1]:
			selected = i
			_activate()
	elif event is InputEventScreenTouch and event.pressed:
		var i: int = _item_at(event.position)
		if i >= 0 and i < items.size() and items[i][1]:
			selected = i
			_activate()


func _move(dir: int) -> void:
	var n: int = items.size()
	var old: int = selected
	for step: int in n:
		selected = (selected + dir + n) % n
		if items[selected][1]:
			break
	if selected != old:
		Sfx.play_simple(19) # menu.c: menu move sound


## VERSUS submenu (OMF:2100 test mode entry): replaces the item list in place, ESC/BACK returns.
var main_items: Array[Array] = []
const CAMPAIGN_ITEMS: Array[Array] = [
	["NEW CAMPAIGN", true, "campaign_new"],
	["LOAD CAMPAIGN", true, "campaign_load"],
	["DELETE CAMPAIGN", true, "campaign_delete"],
	["BACK", true, "back"],
]
const VERSUS_ITEMS: Array[Array] = [
	["1 PLAYER VS CPU", true, "vs_cpu"],
	["2 PLAYERS", true, "vs_2p"],
	["CPU VS CPU (DEMO)", true, "vs_demo"],
	["BACK", true, "back"],
]


func _open_submenu(sub: Array[Array]) -> void:
	main_items = items
	items = sub
	selected = 0


func _close_submenu() -> void:
	Sfx.play_simple(20)
	items = main_items
	main_items = []
	selected = 0
	queue_redraw()


func _activate() -> void:
	Sfx.play_simple(20) # button.c: button activate sound
	var action: String = items[selected][2]
	if action == "config":
		_open_config()
		return
	if action == "gameplay": # original GAMEPLAY entry opens the same panel on its GAMEPLAY tab
		_open_config("gameplay")
		return
	if action == "campaign":
		var choices: Array[Array] = CAMPAIGN_ITEMS.duplicate()
		if not CampaignRun.list_saves().is_empty():
			choices.push_front(["RESUME CAMPAIGN", true, "campaign_resume"])
		_open_submenu(choices)
		return
	if action == "versus":
		_open_submenu(VERSUS_ITEMS)
		return
	if action == "codex":
		_open_codex()
		return
	if action == "story": # THE STORY SO FAR: prologue slideshow over the menu, menu music keeps playing
		StoryPlayer.play(self, "prologue")
		return
	if action == "back":
		items = main_items
		main_items = []
		selected = 0
		return
	# mainmenu.c cleanups: reset single player data, leave any tournament session
	ArcadeRun.stop()
	TournamentRun.leave()
	MatchSetup.configured = false
	MatchSetup.wins = [0, 0]
	MatchSetup.reset_stats()
	match action:
		"vs_cpu":
			MatchSetup.mode = MatchSetup.MODE_VS_CPU
			get_tree().change_scene_to_file(MELEE_SCENE)
		"vs_2p":
			MatchSetup.mode = MatchSetup.MODE_TWO_PLAYERS
			get_tree().change_scene_to_file(MELEE_SCENE)
		"vs_demo":
			var rng: RandomNumberGenerator = RandomNumberGenerator.new()
			rng.randomize()
			MatchSetup.mode = MatchSetup.MODE_DEMO
			MatchSetup.pilot_ids = [rng.randi_range(0, 9), rng.randi_range(0, 9)]
			MatchSetup.har_ids = [rng.randi_range(0, 9), rng.randi_range(0, 9)]
			MatchSetup.arena = rng.randi_range(0, 4)
			MatchSetup.start_fight = true
			get_tree().change_scene_to_file(VERSUS_SCENE)
		"arcade":
			ArcadeRun.start(int(Time.get_ticks_usec()) & 0x7FFFFFFF)
			get_tree().change_scene_to_file(MELEE_SCENE)
		"two_players":
			MatchSetup.mode = MatchSetup.MODE_TWO_PLAYERS
			get_tree().change_scene_to_file(MELEE_SCENE)
		"training":
			MatchSetup.mode = MatchSetup.MODE_TRAINING
			get_tree().change_scene_to_file(MELEE_SCENE)
		"campaign_resume", "campaign_new", "campaign_load", "campaign_delete":
			CampaignRun.resuming = action == "campaign_resume"
			CampaignRun.deleting = action == "campaign_delete"
			CampaignRun.loading = action != "campaign_new"
			get_tree().change_scene_to_file.call_deferred("res://scenes/campaign/entry.tscn")
		"tournament":
			get_tree().change_scene_to_file(MECHLAB_SCENE)
		"quit":
			get_tree().quit()


func _scale() -> float:
	return minf(size.x / BASE.x, size.y / BASE.y)


func _origin() -> Vector2:
	return (size - BASE * _scale()) * 0.5


func _to_base(p: Vector2) -> Vector2:
	return (p - _origin()) / _scale()


func _item_y(i: int) -> float:
	return FRAME.position.y + 8.0 + i * 10.0


func _item_at(p: Vector2) -> int:
	if use_3d:
		return hud.item_at(p)
	p = _to_base(p)
	if not FRAME.has_point(p):
		return -1
	for i: int in items.size():
		if p.y >= _item_y(i) - 1 and p.y < _item_y(i) + 9:
			return i
	return -1


func _draw() -> void:
	if (_config != null or _codex != null) and use_3d:
		return # the CONFIGURATION panel replaces the menu HUD over the 3D city
	if use_3d:
		var title: String = "CAMPAIGN MODE" if items[0][2] in ["campaign_new", "campaign_resume"] else "MAIN MENU"
		hud.draw(self, size, title, items, selected, _t, main_items.is_empty())
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	draw_set_transform(_origin(), 0.0, Vector2(_scale(), _scale()))
	if bg:
		draw_texture(bg, Vector2.ZERO)
	else:
		draw_rect(Rect2(Vector2.ZERO, BASE), Color(0.05, 0.05, 0.15))
	# Frame: darkened area + 1px border (OpenOMF draws bg with a darkening remap).
	var fr: Rect2 = Rect2(FRAME.position, Vector2(FRAME.size.x, minf(FRAME.size.y, items.size() * 10.0 + 14.0)))
	draw_rect(fr, Color(0, 0, 0, 0.55))
	draw_rect(fr, col_border, false, 1.0)
	var pulse: float = 0.6 + 0.4 * absf(sin(_t * 4.0))
	for i: int in items.size():
		var label: String = items[i][0]
		var enabled: bool = items[i][1]
		var c: Color = col_disabled
		if enabled:
			c = col_active.lerp(col_inactive, 1.0 - pulse) if i == selected else col_inactive
		var y: float = _item_y(i)
		if font:
			var x: float = FRAME.position.x + (FRAME.size.x - font.text_width(label)) * 0.5
			font.draw(self, Vector2(x + 1, y + 1), label, col_shadow)
			font.draw(self, Vector2(x, y), label, c)
		else:
			var df: Font = ThemeDB.fallback_font
			var w: float = df.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			draw_string(df, Vector2(FRAME.position.x + (FRAME.size.x - w) * 0.5, y + 7), label,
					HORIZONTAL_ALIGNMENT_LEFT, -1, 8, c)
	var note: String = "OMF:2100 PROTOTYPE - NOT FINAL"
	if small_font:
		small_font.draw(self, Vector2(4, 192), note, col_disabled)
	draw_set_transform(Vector2.ZERO)
