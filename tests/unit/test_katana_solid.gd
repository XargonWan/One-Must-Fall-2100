extends TestBase

## Katana torso/waist are solid (docs/comparison/KATANA_DETAILS.md): closed T cores sit behind and between the banded
## plates, and the joints overlap their neighbours.

func test_katana_has_solid_cores_and_joint_overlaps() -> void:
	var f: FileAccess = FileAccess.open("res://tools/blender/hars/katana_parts.py", FileAccess.READ)
	assert_true(f != null, "katana_parts.py readable")
	if f == null:
		return
	var txt: String = f.get_as_text()
	for n: String in ["\"torso_core\"", "\"waist_core\"", "FC(47.5), rect(FR(22.0)", "FR(65.5)", "FR(80.0)", "FC(11.5)", "hl=5.3"]:
		assert_true(txt.find(n) >= 0, "katana_parts.py has " + n)
	var g: FileAccess = FileAccess.open("res://assets/hars/katana/models/katana.glb", FileAccess.READ)
	assert_true(g != null and g.get_length() > 214000, "katana.glb rebuilt with the cores")
