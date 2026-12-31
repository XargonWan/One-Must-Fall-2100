extends TestBase
## HAR material classes (docs/design/HAR_MATERIALS.md): flag parsing, default off, shader parameter plumbing,
## channel -> class mapping and the Jaguar prototype rules.


func test_flag_parsing() -> void:
	assert_eq(HarMaterials.parse_flag(PackedStringArray(["--har-materials=on"])), 1, "on")
	assert_eq(HarMaterials.parse_flag(PackedStringArray(["--x", "--har-materials=OFF"])), 0, "off, case-insensitive")
	assert_eq(HarMaterials.parse_flag(PackedStringArray(["--har-materials=maybe"])), -1, "unknown ignored")
	assert_eq(HarMaterials.parse_flag(PackedStringArray()), -1, "absent")


func test_default_is_off() -> void:
	HarMaterials.set_override(-1)
	assert_eq(HarMaterials.quality(), 0, "default OFF until the owner approves")
	var mat: ShaderMaterial = HarView3D.make_material(PackedColorArray(), 0, "")
	assert_eq(float(mat.get_shader_parameter("material_quality")), 0.0, "material_quality 0 by default")


func test_override_plumbs_into_material() -> void:
	HarMaterials.set_override(1)
	var mat: ShaderMaterial = HarView3D.make_material(PackedColorArray(), 0, "")
	assert_eq(float(mat.get_shader_parameter("material_quality")), 1.0, "on -> 1")
	HarMaterials.set_override(-1)


func test_shader_declares_uniforms() -> void:
	var src: String = FileAccess.get_file_as_string("res://src/presentation/har_recolor.gdshader")
	for u: String in ["material_quality", "mat_paint", "mat_steel", "mat_rubber", "mat_emissive", "detail_scale", "env_ground"]:
		assert_eq(src.contains("uniform") and src.contains(u), true, u)
	assert_eq(src.contains("material_quality : hint_range(0.0, 1.0) = 0.0"), true, "shader default 0")


func test_channel_classification() -> void:
	assert_eq(HarMaterials.channel_of(Color(1, 0, 0)), "P", "red")
	assert_eq(HarMaterials.channel_of(Color(0, 1, 0)), "S", "green")
	assert_eq(HarMaterials.channel_of(Color(0, 0, 1)), "T", "blue")
	assert_eq(HarMaterials.channel_of(Color(1, 1, 1)), "W", "white")
	assert_eq(HarMaterials.channel_of(Color(0.34, 0.34, 0.34)), "STEEL", "grey steel")
	assert_eq(HarMaterials.channel_of(Color(0.1, 0.1, 0.1)), "BORE", "dark grey")
	assert_eq(HarMaterials.channel_of(Color(0, 0, 0)), "BLACK", "black")
	assert_eq(HarMaterials.channel_of(Color(0.34, 0, 0)), "RED", "fixed red")
	assert_eq(HarMaterials.channel_of(Color(0, 0, 0.34)), "NAVY", "fixed navy")
	assert_eq(HarMaterials.channel_of(Color(0.22, 1, 0)), "GLOW", "glow")


func test_default_classes_and_jaguar_rules() -> void:
	assert_eq(HarMaterials.class_for("katana", "chest", "T"), 2, "paint by default")
	assert_eq(HarMaterials.class_for("katana", "head", "W"), 5, "eyes emissive")
	assert_eq(HarMaterials.class_for("katana", "arm", "STEEL"), 3, "steel")
	assert_eq(HarMaterials.class_for("katana", "arm", "BLACK"), 4, "rubber")
	assert_eq(HarMaterials.class_for("katana", "arm", "GLOW"), 0, "glow untouched")
	assert_eq(HarMaterials.class_for("jaguar", "forearm_l", "P"), 3, "jaguar joint channel on limb bones = steel")
	assert_eq(HarMaterials.class_for("jaguar", "chest", "T"), 2, "jaguar armour = paint")


func test_settings_row_default_off_and_persisted() -> void:
	var S: GDScript = load("res://src/core/settings.gd")
	var opt: Dictionary = S.option("graphics/har_materials")
	assert_eq(opt.get("label", ""), "HAR MATERIALS", "row label")
	assert_eq(S.defaults(false).get("graphics/har_materials"), false, "default OFF")
	assert_eq(S.defaults(true).get("graphics/har_materials"), false, "default OFF on low-end too")
	var st: Node = load("res://src/core/settings.gd").new()
	st.path = "user://test_har_materials_settings.cfg"
	st.values = S.defaults(false)
	st.values["graphics/har_materials"] = true
	st.save_to(st.path)
	var st2: Node = load("res://src/core/settings.gd").new()
	st2.values = S.defaults(false)
	st2.load_from("user://test_har_materials_settings.cfg")
	assert_eq(st2.values["graphics/har_materials"], true, "persisted in the settings file")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_har_materials_settings.cfg"))
	st.free()
	st2.free()


func test_setting_drives_quality_unless_flag() -> void:
	HarMaterials.set_override(-1)
	assert_eq(HarMaterials.quality(), 0, "setting off -> 0")


func test_part_tags_resolve_for_all_robots() -> void:
	var hars: PackedStringArray = ["jaguar", "shadow", "thorn", "pyros", "flail", "gargoyle", "katana", "chronos", "electra", "shredder", "nova"]
	for h: String in hars:
		var names: Dictionary = HarMaterials.part_names(h)
		assert_eq(names.size() > 10, true, h + " has a part table")
		assert_eq(names.size() <= 250, true, h + " part ids fit the alpha byte")
		var tagged: int = 0
		for id: int in names:
			if HarMaterials.part_class(h, String(names[id]), "P") > 0 or HarMaterials.part_class(h, String(names[id]), "STEEL") > 0:
				tagged += 1
		assert_eq(tagged > 0, true, h + " has part rules that match its parts")


func test_part_rules_glob_and_conn_ignored() -> void:
	assert_eq(HarMaterials.part_class("pyros", "nozzle_r", "P"), 7, "nozzle -> TINTED_METAL")
	assert_eq(HarMaterials.part_class("pyros", "rod_r", "P"), 3, "rod -> JOINT_STEEL")
	assert_eq(HarMaterials.part_class("pyros", "blade1_l", "P"), 6, "blade -> BRIGHT_STEEL")
	assert_eq(HarMaterials.part_class("pyros", "conn_nozzle_lower_rod_r", "P"), 0, "conn_* ignored")
	assert_eq(HarMaterials.part_class("flail", "drum_r", "P"), 4, "flail wheel -> rubber")
	assert_eq(HarMaterials.part_class("katana", "blade_r", "T"), 6, "katana blade bright steel")
	assert_eq(HarMaterials.part_class("jaguar", "nothing", "P"), 0, "no match")
	assert_eq(HarMaterials.class_for("pyros", "head", "GLOW", "blade0_r"), 0, "GLOW channel stays on the shader glow branch")


func test_part_id_alpha() -> void:
	assert_eq(HarMaterials.part_id_of(1.0), 0, "alpha 1.0 = untagged")
	assert_eq(HarMaterials.part_id_of(12.0 / 255.0), 12, "id round trip")
