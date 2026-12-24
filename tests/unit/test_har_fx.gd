extends TestBase

const HarFx = preload("res://src/presentation/har_fx.gd")
const HARS: Array[String] = ["jaguar", "shadow", "thorn", "pyros", "electra", "katana", "shredder", "flail",
	"gargoyle", "chronos", "nova"]


func test_effects_mapping_is_valid() -> void:
	var d: Dictionary = HarFx.load_data()
	assert_eq(d.is_empty(), false, "effects.json loads")
	assert_eq(Array(HarFx.validate(d)), [], "no unknown presets/keys")
	for har: String in (d.get("objects", {}) as Dictionary).keys() + (d.get("body", {}) as Dictionary).keys():
		assert_eq(har in HARS, true, "known HAR %s" % har)


func test_priority_effects_are_mapped() -> void:
	var d: Dictionary = HarFx.load_data()
	assert_eq(HarFx.object_preset(d, "electra", 33), "electric_ball", "Electra ball lightning")
	assert_eq(HarFx.body_preset(d, "electra", 34) != "", true, "Electra electric body move")
	assert_eq(HarFx.body_preset(d, "pyros", 25), "pyros_thrust", "Pyros tube nozzle thrust")
	assert_eq(HarFx.object_preset(d, "shadow", 22), "shadow_clone", "Shadow image = 3D shadow copy")
	assert_eq(str((d.victim as Dictionary).electra.preset), "shock_victim", "Electra shock on the victim")
	assert_eq(str(d.get("ko", "")), "ko_wreck", "KO wreck smoke")
	assert_eq(HarFx.object_preset(d, "jaguar", 38), "laser_beam", "Jaguar concussion beam")
	assert_eq(HarFx.object_preset(d, "chronos", 38), "stasis_orb", "Chronos stasis projectile")
	assert_eq(HarFx.body_preset(d, "chronos", 20), "teleport_shimmer", "Chronos teleport")
	assert_eq(str(d.get("stasis", "")), "stasis_field", "stasis on the victim")
	assert_eq(HarFx.object_preset(d, "jaguar", 11), "", "unmapped = sprite fallback")
	assert_eq(HarFx.object_preset(d, "nobody", 38), "", "unknown HAR")


func test_validate_reports_bad_mapping() -> void:
	var bad: Dictionary = {"presets": {"a": {"glow": {}, "bogus": 1}}, "objects": {"jaguar": {"x": "a", "5": "missing"}}}
	var errs: PackedStringArray = HarFx.validate(bad)
	assert_eq(errs.size(), 3, "unknown key, bad id, unknown preset: %s" % str(errs))


func test_player_colour_spec() -> void:
	var fx: HarFx = HarFx.new()
	var pal: PackedColorArray = []
	pal.resize(96)
	pal[48 + 16 + 13] = Color.RED # player 2, channel 2, bright shade
	fx.palette = pal
	assert_eq(fx.color("p2", 1), Color.RED, "pN = owner's HAR colour channel")
	assert_eq(fx.color("#00ff00", 0), Color(0, 1, 0), "hex colour")
