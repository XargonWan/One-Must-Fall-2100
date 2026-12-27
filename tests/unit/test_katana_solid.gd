extends TestBase

## Katana torso/waist are solid (docs/comparison/KATANA_DETAILS.md): closed T cores sit behind and between the banded
## plates, and the joints overlap their neighbours.

func test_katana_has_solid_cores_and_joint_overlaps() -> void:
	var f: FileAccess = FileAccess.open("res://tools/blender/hars/katana_parts.py", FileAccess.READ)
	assert_true(f != null, "katana_parts.py readable")
	if f == null:
		return
	var txt: String = f.get_as_text()
	for n: String in ["\"torso_core\"", "\"waist_core\"", "conn_sho_ball_chest_up", "conn_shin_thigh", "conn_foot_shin", "conn_hilt_wrist_pin"]:
		assert_true(txt.find(n) >= 0, "katana_parts.py has " + n)
	# round joints stay round: the shoulder ball is not stretched into the chest again (clipping audit of 2148a01)
	assert_true(txt.find("hl=5.3") < 0 and txt.find("hl=3.2") >= 0, "shoulder ball keeps its round shape")
	var g: FileAccess = FileAccess.open("res://assets/hars/katana/models/katana.glb", FileAccess.READ)
	assert_true(g != null and g.get_length() > 214000, "katana.glb rebuilt with the cores")
