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
	assert_eq(HarMaterials.channel_of(Color(0.22, 1, 0)), "GLOW", "glow")


func test_default_classes_and_jaguar_rules() -> void:
	assert_eq(HarMaterials.class_for("katana", "chest", "T"), 2, "paint by default")
	assert_eq(HarMaterials.class_for("katana", "head", "W"), 5, "eyes emissive")
	assert_eq(HarMaterials.class_for("katana", "arm", "STEEL"), 3, "steel")
	assert_eq(HarMaterials.class_for("katana", "arm", "BLACK"), 4, "rubber")
	assert_eq(HarMaterials.class_for("katana", "arm", "GLOW"), 0, "glow untouched")
	assert_eq(HarMaterials.class_for("jaguar", "forearm_l", "P"), 3, "jaguar joint channel on limb bones = steel")
	assert_eq(HarMaterials.class_for("jaguar", "chest", "T"), 2, "jaguar armour = paint")
