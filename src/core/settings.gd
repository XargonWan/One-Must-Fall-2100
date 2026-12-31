## Player settings (autoload "Settings"): VIDEO / GRAPHICS / AUDIO options, persisted to
## user://settings.cfg and applied at boot. OPTIONS is the single schema used by the
## CONFIGURATION menu (scenes/ui/config_menu.gd); docs/design/SETTINGS.md lists every option.
## Option list follows OpenOMF's settings menus (menu_video.c / menu_audio.c: music/sound volume,
## stereo reversed, vsync, fullscreen, screen shakes) plus OMF:2100 3D quality options.
## Headless-safe: window/display calls are skipped without a display.
extends Node

signal changed

const PATH: String = "user://settings.cfg"
const ARENA3D_MARKER_SECTION: String = "meta"
const ARENA3D_MARKER_KEY: String = "arena3d_default_on"
const BUS_MUSIC: String = "Music"
const BUS_SFX: String = "SFX"
const BUS_CROWD: String = "Crowd" # child of Master: crowd cheer (own volume row + gameplay/crowd_cheering toggle)

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1366, 768), Vector2i(1440, 900),
	Vector2i(1600, 900), Vector2i(1680, 1050), Vector2i(1920, 1080), Vector2i(1920, 1200),
	Vector2i(2560, 1440), Vector2i(2560, 1600), Vector2i(3840, 2160),
]
const GRAPHICS_PRESET_KEYS: Array[String] = [
	"graphics/shadows", "graphics/glow", "graphics/glow_intensity", "graphics/msaa", "graphics/fxaa",
	"graphics/fog", "graphics/city_detail", "graphics/particles", "graphics/anisotropic",
]
## LOW is tuned for Android / Steam Deck (no MSAA, no glow, no shadows, sparse city).
const PRESETS: Dictionary = {
	0: {"graphics/shadows": 0, "graphics/glow": false, "graphics/glow_intensity": 100, "graphics/msaa": 0,
		"graphics/fxaa": true, "graphics/fog": true, "graphics/city_detail": 0, "graphics/particles": 1,
		"graphics/anisotropic": 0},
	1: {"graphics/shadows": 1, "graphics/glow": true, "graphics/glow_intensity": 100, "graphics/msaa": 1,
		"graphics/fxaa": false, "graphics/fog": true, "graphics/city_detail": 1, "graphics/particles": 2,
		"graphics/anisotropic": 4},
	2: {"graphics/shadows": 2, "graphics/glow": true, "graphics/glow_intensity": 100, "graphics/msaa": 2,
		"graphics/fxaa": false, "graphics/fog": true, "graphics/city_detail": 2, "graphics/particles": 2,
		"graphics/anisotropic": 16},
}
const PRESET_CUSTOM: int = 3

## key, label, values, labels, active (false = COMING SOON), hint
const OPTIONS: Array[Dictionary] = [
	{"key": "video/display_mode", "label": "DISPLAY MODE", "values": [0, 1, 2],
		"labels": ["WINDOWED", "FULLSCREEN", "BORDERLESS"], "active": true},
	{"key": "video/resolution", "label": "RESOLUTION", "values": [], "labels": [], "active": true},
	{"key": "video/vsync", "label": "VSYNC", "values": [false, true], "labels": ["OFF", "ON"], "active": true},
	{"key": "video/max_fps", "label": "MAX FPS", "values": [30, 60, 120, 144, 0],
		"labels": ["30", "60", "120", "144", "UNLIMITED"], "active": true},
	{"key": "video/render_scale", "label": "3D RENDER SCALE", "values": [50, 60, 70, 75, 80, 90, 100],
		"labels": ["50%", "60%", "70%", "75%", "80%", "90%", "100%"], "active": true},
	{"key": "video/pixel_filter", "label": "PIXEL FILTER", "values": [0, 1], "labels": ["SHARP", "SMOOTH"], "active": true},
	{"key": "video/ui_scale", "label": "UI SCALE", "values": [100], "labels": ["AUTO"], "active": false},
	{"key": "graphics/preset", "label": "QUALITY PRESET", "values": [0, 1, 2, 3],
		"labels": ["LOW", "MEDIUM", "HIGH", "CUSTOM"], "active": true},
	{"key": "graphics/shadows", "label": "SHADOWS", "values": [0, 1, 2], "labels": ["OFF", "LOW", "HIGH"], "active": true},
	{"key": "graphics/glow", "label": "GLOW / BLOOM", "values": [false, true], "labels": ["OFF", "ON"], "active": true},
	{"key": "graphics/glow_intensity", "label": "GLOW INTENSITY", "values": [50, 75, 100, 125, 150],
		"labels": ["50%", "75%", "100%", "125%", "150%"], "active": true},
	{"key": "graphics/msaa", "label": "MSAA", "values": [0, 1, 2], "labels": ["OFF", "2X", "4X"], "active": true},
	{"key": "graphics/fxaa", "label": "FXAA", "values": [false, true], "labels": ["OFF", "ON"], "active": true},
	{"key": "graphics/ssao", "label": "AMBIENT OCCLUSION", "values": [false], "labels": ["OFF"], "active": false},
	{"key": "graphics/fog", "label": "CITY FOG", "values": [false, true], "labels": ["OFF", "ON"], "active": true},
	{"key": "graphics/city_detail", "label": "BACKGROUND DETAIL", "values": [0, 1, 2], "labels": ["LOW", "MEDIUM", "HIGH"], "active": true},
	{"key": "graphics/particles", "label": "EFFECTS / SPARKS", "values": [0, 1, 2], "labels": ["OFF", "LOW", "HIGH"], "active": true},
	{"key": "graphics/screen_shake", "label": "SCREEN SHAKES", "values": [false, true], "labels": ["OFF", "ON"], "active": true},
	{"key": "graphics/har_shadows", "label": "HAR SHADOWS", "values": [false, true], "labels": ["OFF", "ON"], "active": true},
	{"key": "graphics/har_materials", "label": "HAR MATERIALS", "values": [false, true], "labels": ["OFF", "ON"], "active": true},
	{"key": "graphics/arena3d", "label": "ARENA 3D", "values": [false, true], "labels": ["OFF", "ON"], "active": true},
	{"key": "graphics/bay3d", "label": "BAY 3D", "values": [false, true], "labels": ["OFF", "ON"], "active": true},
	{"key": "graphics/anisotropic", "label": "ANISOTROPIC FILTER", "values": [0, 2, 4, 8, 16],
		"labels": ["OFF", "2X", "4X", "8X", "16X"], "active": true},
	{"key": "graphics/brightness", "label": "BRIGHTNESS", "values": [70, 80, 90, 100, 110, 120, 130],
		"labels": ["70%", "80%", "90%", "100%", "110%", "120%", "130%"], "active": true},
	{"key": "audio/master", "label": "MASTER VOLUME", "values": [], "labels": [], "active": true},
	{"key": "audio/music", "label": "MUSIC VOLUME", "values": [], "labels": [], "active": true},
	{"key": "audio/sfx", "label": "EFFECTS VOLUME", "values": [], "labels": [], "active": true},
	{"key": "audio/crowd", "label": "CROWD CHEER VOLUME", "values": [], "labels": [], "active": true},
	{"key": "audio/stereo_reversed", "label": "STEREO REVERSED", "values": [false, true], "labels": ["OFF", "ON"], "active": true},
	{"key": "audio/mute_unfocused", "label": "MUTE WHEN UNFOCUSED", "values": [false, true], "labels": ["OFF", "ON"], "active": true},
	# GAMEPLAY (menu_gameplay.c + settings.c defaults; names from common_defines.c)
	# TOUCH (on-screen controls overlay, src/input/touch_controls.gd; AUTO = only without a gamepad)
	{"key": "touch/mode", "label": "ON-SCREEN CONTROLS", "values": [0, 1, 2], "labels": ["AUTO", "ALWAYS", "OFF"], "active": true},
	{"key": "touch/opacity", "label": "CONTROLS OPACITY", "values": [20, 30, 45, 60, 80], "labels": ["20%", "30%", "45%", "60%", "80%"], "active": true},
	{"key": "touch/size", "label": "CONTROLS SIZE", "values": [70, 85, 100, 120, 140], "labels": ["70%", "85%", "100%", "120%", "140%"], "active": true},
	{"key": "touch/left_handed", "label": "LEFT-HANDED LAYOUT", "values": [false, true], "labels": ["OFF", "ON"], "active": true},
	# UPDATES (src/updater; rows only exist in CI-built rolling/official builds, see UpdateLogic.available)
	{"key": "gameplay/updates", "label": "UPDATES", "values": [0, 1, 2], "labels": ["AUTO", "ASK", "OFF"], "active": true},
	{"key": "gameplay/update_at_start", "label": "CHECK FOR UPDATES AT START", "values": [true, false], "labels": ["ON", "OFF"], "active": true},
	{"key": "gameplay/update_channel", "label": "UPDATE CHANNEL", "values": [0], "labels": ["ROLLING"], "active": true},
	{"key": "gameplay/update_check", "label": "CHECK FOR UPDATE", "values": [0], "labels": ["CHECK NOW"], "active": true},
	{"key": "gameplay/speed", "label": "SPEED", "values": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
		"labels": ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "10"], "active": true},
	{"key": "gameplay/fight_mode", "label": "FIGHT MODE", "values": [0, 1], "labels": ["NORMAL", "HYPER"], "active": true},
	{"key": "gameplay/power1", "label": "POWER 1", "values": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
		"labels": ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "10"], "active": true},
	{"key": "gameplay/power2", "label": "POWER 2", "values": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
		"labels": ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "10"], "active": true},
	{"key": "gameplay/hazards", "label": "HAZARDS", "values": [false, true], "labels": ["OFF", "ON"], "active": false},
	{"key": "gameplay/difficulty", "label": "CPU", "values": [0, 1, 2, 3, 4, 5, 6],
		"labels": ["PUNCHING BAG", "ROOKIE", "VETERAN", "WORLD CLASS", "CHAMPION", "DEADLY", "ULTIMATE"], "active": true},
	{"key": "gameplay/rounds", "label": "ROUNDS", "values": [0, 1, 2, 3],
		"labels": ["ONE ROUND", "BEST 2 OF 3", "BEST 3 OF 5", "BEST 4 OF 7"], "active": true},
	{"key": "gameplay/dynamic_camera", "label": "DYNAMIC CAMERA", "values": [false, true], "labels": ["OFF", "ON"], "active": true},
	{"key": "gameplay/crowd_cheering", "label": "CROWD CHEERING", "values": [false, true], "labels": ["OFF", "ON"], "active": true},
	{"key": "gameplay/camera_speed", "label": "CAMERA SPEED", "values": [0, 1, 2], "labels": ["CALM", "NORMAL", "LIVELY"], "active": true},
]
const VOLUME_STEPS: Array = [0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100]

var values: Dictionary = {}
var path: String = PATH
var _focused: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	values = defaults()
	load_from(path)
	apply()


## Low-end targets (Android/iOS/Web/Steam Deck) start on the LOW preset, everything else HIGH.
static func low_end_device() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web") or OS.get_environment("SteamDeck") == "1"


static func defaults(low_end: bool = low_end_device()) -> Dictionary:
	var d: Dictionary = {
		"video/display_mode": 0, "video/resolution": "1280x720", "video/vsync": true, "video/max_fps": 0,
		"video/render_scale": 100, "video/pixel_filter": 1, "video/ui_scale": 100,
		"graphics/preset": 0 if low_end else 2, "graphics/ssao": false, "graphics/screen_shake": true,
		"graphics/fighters_3d": true, "graphics/brightness": 100, "graphics/har_materials": false,
		"graphics/har_shadows": not low_end,
		"audio/master": 100, "audio/music": 80, "audio/sfx": 100, "audio/crowd": 30, "audio/stereo_reversed": false,
		"audio/mute_unfocused": false,
		"gameplay/speed": 5, "gameplay/fight_mode": 0, "gameplay/power1": 5, "gameplay/power2": 5,
		"touch/mode": 0, "touch/opacity": 45, "touch/size": 100, "touch/left_handed": false, "graphics/arena3d": true, "graphics/bay3d": true,
		"gameplay/updates": 1, "gameplay/update_at_start": true, "gameplay/update_channel": 0, "gameplay/update_check": 0, "gameplay/hazards": true, "gameplay/difficulty": 1, "gameplay/rounds": 1, "gameplay/dynamic_camera": true, "gameplay/camera_speed": 0, "gameplay/crowd_cheering": true,
	}
	if low_end:
		d["video/render_scale"] = 75
	d.merge(PRESETS[d["graphics/preset"]], true)
	return d


static func option(key: String) -> Dictionary:
	for o: Dictionary in OPTIONS:
		if o.key == key:
			return o
	return {}


static func section_options(section: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for o: Dictionary in OPTIONS:
		if (o.key as String).begins_with(section + "/"):
			if (o.key as String).begins_with("gameplay/update") and not UpdateLogic.available(UpdateLogic.build_info()):
				continue # local/dev builds have no updater at all
			out.append(o)
	return out


## Common 16:9 / 16:10 window sizes up to the screen size, plus the native size.
static func resolutions(screen: Vector2i) -> Array[String]:
	var out: Array[String] = []
	for r: Vector2i in RESOLUTIONS:
		if r.x <= screen.x and r.y <= screen.y:
			out.append("%dx%d" % [r.x, r.y])
	var native: String = "%dx%d" % [screen.x, screen.y]
	if screen.x > 0 and not native in out:
		out.append(native)
	if out.is_empty():
		out.append("1280x720")
	return out


static func parse_resolution(s: String) -> Vector2i:
	var p: PackedStringArray = s.split("x")
	if p.size() != 2 or p[0].to_int() <= 0 or p[1].to_int() <= 0:
		return Vector2i(1280, 720)
	return Vector2i(p[0].to_int(), p[1].to_int())


func _screen_size() -> Vector2i:
	if DisplayServer.get_name() == "headless":
		return Vector2i(1920, 1080)
	return DisplayServer.screen_get_size()


## Allowed values for an option (resolution and volumes are generated).
func values_for(key: String) -> Array:
	if key == "video/resolution":
		return resolutions(_screen_size())
	if key.begins_with("audio/") and option(key).values.is_empty():
		return VOLUME_STEPS
	return option(key).get("values", [])


func label_for(key: String, v: Variant) -> String:
	var o: Dictionary = option(key)
	var vals: Array = o.get("values", [])
	var i: int = vals.find(v)
	if i >= 0 and i < (o.labels as Array).size():
		return o.labels[i]
	if key.begins_with("audio/") and vals.is_empty():
		return "%d" % int(v)
	return str(v)


## Whether the menu can change the option now (COMING SOON or not applicable in this state).
func is_editable(key: String) -> bool:
	if not option(key).get("active", false):
		return false
	if key == "video/resolution":
		return int(values.get("video/display_mode", 0)) == 0
	if key == "gameplay/camera_speed":
		return bool(values.get("gameplay/dynamic_camera", true))
	if key == "graphics/glow_intensity":
		return bool(values.get("graphics/glow", true))
	return true


## MatchSim match_settings for a non-tournament fight from the GAMEPLAY page.
func match_settings() -> Dictionary:
	return {"rounds": int(get_value("gameplay/rounds")), "power1": int(get_value("gameplay/power1")),
		"power2": int(get_value("gameplay/power2")), "fight_mode": int(get_value("gameplay/fight_mode")) == 1,
		"hazards": bool(get_value("gameplay/hazards"))}


func get_value(key: String) -> Variant:
	if values.has(key):
		return values[key]
	return defaults().get(key)


## Sets one option; graphics options switch the preset to CUSTOM, the preset fills its options.
func set_value(key: String, v: Variant) -> void:
	values[key] = v
	if key == "graphics/preset":
		if PRESETS.has(int(v)):
			values.merge(PRESETS[int(v)], true)
	elif key in GRAPHICS_PRESET_KEYS:
		values["graphics/preset"] = matching_preset(values)


static func matching_preset(vals: Dictionary) -> int:
	for p: int in PRESETS:
		var ok: bool = true
		for k: String in PRESETS[p]:
			if vals.get(k) != PRESETS[p][k]:
				ok = false
				break
		if ok:
			return p
	return PRESET_CUSTOM


## Steps an option by dir through its allowed values (wraps).
func step(key: String, dir: int) -> void:
	var vals: Array = values_for(key)
	if vals.is_empty():
		return
	var i: int = vals.find(get_value(key))
	i = 0 if i < 0 else posmod(i + dir, vals.size())
	set_value(key, vals[i])


func load_from(p: String) -> bool:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(p) != OK:
		return false
	var d: Dictionary = defaults()
	for k: String in d:
		var parts: PackedStringArray = k.split("/")
		var v: Variant = cfg.get_value(parts[0], parts[1], d[k])
		if typeof(v) != typeof(d[k]):
			v = d[k]
		values[k] = v
	# one-shot migration: older files stored the former default ARENA 3D = OFF for every user (save_to writes all keys);
	# files without the marker get the new default ON once, afterwards the user's own choice persists
	if not cfg.has_section_key(ARENA3D_MARKER_SECTION, ARENA3D_MARKER_KEY):
		values["graphics/arena3d"] = true
	return true


func save_to(p: String = "") -> Error:
	var cfg: ConfigFile = ConfigFile.new()
	for k: String in values:
		var parts: PackedStringArray = k.split("/")
		cfg.set_value(parts[0], parts[1], values[k])
	cfg.set_value(ARENA3D_MARKER_SECTION, ARENA3D_MARKER_KEY, true)
	return cfg.save(path if p.is_empty() else p)


# ---- apply ------------------------------------------------------------------------

func apply() -> void:
	_apply_audio()
	if is_inside_tree():
		_apply_video()
		configure_viewport(get_tree().root)
	changed.emit()


func _apply_video() -> void:
	Engine.max_fps = int(get_value("video/max_fps"))
	get_tree().root.canvas_item_default_texture_filter = (Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
			if int(get_value("video/pixel_filter")) == 1 else Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST)
	if DisplayServer.get_name() == "headless" or OS.has_feature("mobile") or OS.has_feature("web"):
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if get_value("video/vsync") else DisplayServer.VSYNC_DISABLED)
	var mode: int = int(get_value("video/display_mode"))
	var want: DisplayServer.WindowMode = [DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN,
			DisplayServer.WINDOW_MODE_FULLSCREEN][clampi(mode, 0, 2)]
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)
	if mode == 0:
		var sz: Vector2i = parse_resolution(str(get_value("video/resolution")))
		if DisplayServer.window_get_size() != sz:
			DisplayServer.window_set_size(sz)
			var scr: Rect2i = DisplayServer.screen_get_usable_rect()
			DisplayServer.window_set_position(scr.position + (scr.size - sz) / 2)


## MSAA / FXAA / 3D render scale / anisotropic filtering for the root and every 3D SubViewport.
func configure_viewport(vp: Viewport) -> void:
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(int(get_value("graphics/msaa")), 0, 2)]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if get_value("graphics/fxaa") else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_scale = clampf(int(get_value("video/render_scale")) / 100.0, 0.25, 1.0)
	var aniso: int = int(get_value("graphics/anisotropic"))
	vp.anisotropic_filtering_level = {0: Viewport.ANISOTROPY_DISABLED, 2: Viewport.ANISOTROPY_2X, 4: Viewport.ANISOTROPY_4X,
			8: Viewport.ANISOTROPY_8X, 16: Viewport.ANISOTROPY_16X}.get(aniso, Viewport.ANISOTROPY_DISABLED)


## Glow (on/off + intensity relative to the scene's own base value), brightness and
## optional fog. Base values are kept as metadata so re-applying never compounds.
func configure_environment(env: Environment, has_fog: bool = false) -> void:
	if not env.has_meta("base_glow"):
		env.set_meta("base_glow", env.glow_intensity)
		env.set_meta("base_glow_enabled", env.glow_enabled)
	env.glow_enabled = bool(env.get_meta("base_glow_enabled")) and bool(get_value("graphics/glow"))
	env.glow_intensity = float(env.get_meta("base_glow")) * int(get_value("graphics/glow_intensity")) / 100.0
	var b: float = int(get_value("graphics/brightness")) / 100.0
	env.adjustment_enabled = not is_equal_approx(b, 1.0)
	env.adjustment_brightness = b
	if has_fog:
		env.fog_enabled = bool(get_value("graphics/fog"))


func configure_light(l: DirectionalLight3D) -> void:
	var q: int = int(get_value("graphics/shadows"))
	l.shadow_enabled = q > 0
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if q == 1 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if is_inside_tree():
		RenderingServer.directional_shadow_atlas_set_size(2048 if q == 1 else 4096, true)


func _apply_audio() -> void:
	_ensure_bus(BUS_MUSIC)
	_ensure_bus(BUS_SFX)
	_ensure_bus(BUS_CROWD)
	_set_bus_volume("Master", int(get_value("audio/master")))
	_set_bus_volume(BUS_MUSIC, int(get_value("audio/music")))
	_set_bus_volume(BUS_SFX, int(get_value("audio/sfx")))
	_set_bus_volume(BUS_CROWD, int(get_value("audio/crowd")))
	var ci: int = AudioServer.get_bus_index(BUS_CROWD)
	if ci >= 0 and not bool(get_value("gameplay/crowd_cheering")):
		AudioServer.set_bus_mute(ci, true) # toggle OFF: bus muted (crowd.gd also stops its players)
	AudioServer.set_bus_mute(0, bool(get_value("audio/mute_unfocused")) and not _focused)


static func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	var i: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, bus_name)
	AudioServer.set_bus_send(i, "Master")


static func volume_db(percent: int) -> float:
	return linear_to_db(clampi(percent, 0, 100) / 100.0) if percent > 0 else -80.0


static func _set_bus_volume(bus_name: String, percent: int) -> void:
	var i: int = AudioServer.get_bus_index(bus_name)
	if i < 0:
		return
	AudioServer.set_bus_volume_db(i, volume_db(percent))
	if i != 0: # Master mute belongs to mute-when-unfocused
		AudioServer.set_bus_mute(i, percent <= 0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = what == NOTIFICATION_APPLICATION_FOCUS_IN
		_apply_audio()
