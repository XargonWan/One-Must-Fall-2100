extends TestBase


func test_view_basis_turns_front_toward_camera() -> void:
	# models face +X, camera looks along -Z: a yawed fighter shows its front (+Z component > 0)
	var r: Vector3 = HarView3D.view_basis(45.0, true) * Vector3(1, 0, 0)
	assert_eq(r.z > 0.6 and r.x > 0.6, true, "right-facing front turned toward camera")
	var l: Vector3 = HarView3D.view_basis(45.0, false) * Vector3(1, 0, 0)
	assert_eq(l.z > 0.6 and l.x < -0.6, true, "left-facing (mirrored) front turned toward camera")
	assert_eq(HarView3D.view_basis(0.0, true).is_equal_approx(Basis()), true, "yaw 0 = side profile")
	assert_eq((HarView3D.view_basis(30.0, true) * Vector3.UP).is_equal_approx(Vector3.UP), true, "feet stay on ground")


func test_library_yaw_only_for_format_2() -> void:
	assert_eq(HarView3D.library_yaw({"yaw_deg": 40.0}), 0.0, "format 1 ignores yaw")
	assert_eq(HarView3D.library_yaw({"format": 2, "yaw_deg": 40.0}), 40.0, "format 2 yaw")


func test_every_har_has_view_and_poses() -> void:
	for har: String in ["jaguar", "shadow", "thorn", "pyros", "electra", "katana", "shredder", "flail",
			"gargoyle", "chronos", "nova"]:
		var p: String = "res://data/hars/%s/view.json" % har
		assert_eq(FileAccess.file_exists(p), true, p)
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
		assert_eq(v is Dictionary and float(v.get("yaw_deg", -1)) >= 0.0, true, "%s yaw" % har)
		assert_eq(HarView3D.load_poses(har).size() > 0, true, "%s poses" % har)
