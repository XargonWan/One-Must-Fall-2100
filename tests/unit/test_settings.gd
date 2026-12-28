## Settings autoload logic: defaults, presets, save/load round trip, apply (headless-safe).
## Uses its own instance and a test file, never the player's user://settings.cfg.
extends TestBase

const SettingsScript = preload("res://src/core/settings.gd")
const TEST_PATH: String = "user://test_settings_tmp.cfg"


func _fresh() -> Node:
	var s: Node = SettingsScript.new()
	s.path = TEST_PATH
	s.values = SettingsScript.defaults(false)
	return s


func test_defaults_desktop_and_low_end() -> void:
	var d: Dictionary = SettingsScript.defaults(false)
	assert_eq(d["graphics/preset"], 2, "desktop HIGH")
	assert_eq(d["graphics/msaa"], 2, "high msaa 4x")
	assert_eq(d["graphics/fighters_3d"], true, "3D fighters default")
	assert_eq(d["graphics/screen_shake"], true, "shakes default on")
	var low: Dictionary = SettingsScript.defaults(true)
	assert_eq(low["graphics/preset"], 0, "low-end LOW")
	assert_eq(low["graphics/glow"], false, "LOW no glow")
	assert_eq(low["video/render_scale"], 75, "low-end render scale")
	for o: Dictionary in SettingsScript.OPTIONS:
		assert_eq(d.has(o.key), true, "default for " + o.key)


func test_preset_and_custom() -> void:
	var s: Node = _fresh()
	s.set_value("graphics/preset", 0)
	assert_eq(s.get_value("graphics/shadows"), 0, "LOW shadows")
	assert_eq(s.get_value("graphics/city_detail"), 0, "LOW city")
	s.set_value("graphics/shadows", 2)
	assert_eq(s.get_value("graphics/preset"), SettingsScript.PRESET_CUSTOM, "edit -> CUSTOM")
	s.set_value("graphics/shadows", 0)
	assert_eq(s.get_value("graphics/preset"), 0, "back to LOW match")
	s.free()


func test_step_wraps_and_resolutions() -> void:
	var s: Node = _fresh()
	s.set_value("video/max_fps", 0)
	s.step("video/max_fps", 1)
	assert_eq(s.get_value("video/max_fps"), 30, "wrap to 30")
	s.step("audio/music", -1)
	assert_eq(s.get_value("audio/music"), 70, "volume step 10")
	var r: Array[String] = SettingsScript.resolutions(Vector2i(1920, 1080))
	assert_eq(r.has("1920x1080"), true, "fhd present")
	assert_eq(r.has("2560x1440"), false, "no larger than screen")
	assert_eq(SettingsScript.resolutions(Vector2i(2000, 1100)).back(), "2000x1100", "native appended")
	assert_eq(SettingsScript.parse_resolution("bad"), Vector2i(1280, 720), "parse fallback")
	s.free()


func test_save_load_roundtrip() -> void:
	var s: Node = _fresh()
	s.set_value("audio/master", 40)
	s.set_value("video/display_mode", 2)
	s.set_value("graphics/fog", false)
	assert_eq(s.save_to(), OK, "save")
	var t: Node = _fresh()
	assert_eq(t.load_from(TEST_PATH), true, "load")
	assert_eq(t.get_value("audio/master"), 40, "master")
	assert_eq(t.get_value("video/display_mode"), 2, "mode")
	assert_eq(t.get_value("graphics/fog"), false, "fog")
	# wrong types fall back to defaults
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("audio", "music", "loud")
	cfg.save(TEST_PATH)
	assert_eq(t.load_from(TEST_PATH), true, "load bad")
	assert_eq(t.get_value("audio/music"), 80, "type fallback")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	var m: Node = _fresh()
	assert_eq(m.load_from(TEST_PATH), false, "missing file")
	m.free()
	s.free()
	t.free()


func test_apply_buses_and_environment() -> void:
	var s: Node = _fresh()
	s.set_value("audio/music", 50)
	s.set_value("audio/sfx", 0)
	s.apply() # not in tree: audio + signal only, no window calls
	var mi: int = AudioServer.get_bus_index("Music")
	var si: int = AudioServer.get_bus_index("SFX")
	assert_eq(mi >= 0 and si >= 0, true, "buses created")
	assert_eq(absf(AudioServer.get_bus_volume_db(mi) - linear_to_db(0.5)) < 0.01, true, "music -6 dB")
	assert_eq(AudioServer.is_bus_mute(si), true, "sfx 0 = mute")
	var env: Environment = Environment.new()
	env.glow_enabled = true
	env.glow_intensity = 1.0
	s.set_value("graphics/glow_intensity", 150)
	s.set_value("graphics/fog", false)
	s.configure_environment(env, true)
	s.configure_environment(env, true)
	assert_eq(is_equal_approx(env.glow_intensity, 1.5), true, "intensity not compounded")
	assert_eq(env.fog_enabled, false, "fog off")
	s.set_value("graphics/glow", false)
	s.configure_environment(env)
	assert_eq(env.glow_enabled, false, "glow off")
	var vp: SubViewport = SubViewport.new()
	s.set_value("graphics/msaa", 1)
	s.set_value("video/render_scale", 50)
	s.configure_viewport(vp)
	assert_eq(vp.msaa_3d, Viewport.MSAA_2X, "msaa 2x")
	assert_eq(is_equal_approx(vp.scaling_3d_scale, 0.5), true, "render scale")
	var l: DirectionalLight3D = DirectionalLight3D.new()
	s.set_value("graphics/shadows", 0)
	s.configure_light(l)
	assert_eq(l.shadow_enabled, false, "shadows off")
	assert_eq(s.is_editable("graphics/ssao"), false, "ssao coming soon")
	s.set_value("video/display_mode", 1)
	assert_eq(s.is_editable("video/resolution"), false, "resolution windowed only")
	# restore defaults on the shared buses
	var z: Node = _fresh()
	z.apply()
	z.free()
	vp.free()
	l.free()
	s.free()


func test_arena3d_default_on_and_migration() -> void:
	assert_eq(SettingsScript.defaults(false)["graphics/arena3d"], true, "ARENA 3D default ON (desktop)")
	assert_eq(SettingsScript.defaults(true)["graphics/arena3d"], true, "ARENA 3D default ON (low-end/Android)")
	# an old settings file (no marker) that stored the former default OFF is switched ON once
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("graphics", "arena3d", false)
	cfg.save(TEST_PATH)
	var s: Node = _fresh()
	assert_eq(s.load_from(TEST_PATH), true, "load old file")
	assert_eq(s.get_value("graphics/arena3d"), true, "old OFF migrated to ON")
	# once saved (marker written) the player's own OFF choice persists
	s.set_value("graphics/arena3d", false)
	assert_eq(s.save_to(), OK, "save")
	var t: Node = _fresh()
	assert_eq(t.load_from(TEST_PATH), true, "reload")
	assert_eq(t.get_value("graphics/arena3d"), false, "own OFF choice kept after the migration")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	s.free()
	t.free()
