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


func _leg_skeleton() -> Skeleton3D:
	var sk: Skeleton3D = Skeleton3D.new()
	for nm: String in ["thigh_r", "shin_r", "foot_r"]:
		sk.add_bone(nm)
	sk.set_bone_parent(1, 0)
	sk.set_bone_parent(2, 1)
	sk.set_bone_rest(0, Transform3D(Basis(), Vector3(0, 2, 0)))
	sk.set_bone_rest(1, Transform3D(Basis(), Vector3(0, -1, 0)))
	sk.set_bone_rest(2, Transform3D(Basis(), Vector3(0, -1, 0)))
	return sk


func test_pose_scale_stretches_limb_and_keeps_children_size() -> void:
	var sk: Skeleton3D = _leg_skeleton()
	var rest: Array = HarView3D.rest_of(sk)
	var base: Array = HarView3D.pose_globals(sk, rest, {"b": {}})
	var same: Array = HarView3D.pose_globals(sk, rest, {"b": {}, "scale": {"thigh_r": 1.0}})
	assert_eq((same[2] as Transform3D).is_equal_approx(base[2]), true, "scale 1 = no-op")
	var pose: Dictionary = {"b": {}, "scale": {"thigh_r": 1.5, "shin_r": 2.0}}
	var g: Array = HarView3D.pose_globals(sk, rest, pose)
	assert_eq(is_equal_approx((g[1] as Transform3D).origin.y, 2.0 - 1.5), true, "shin joint moves 1.5x down")
	assert_eq(is_equal_approx((g[2] as Transform3D).origin.y, 2.0 - 1.5 - 2.0), true, "foot joint: +shin 2x")
	assert_eq(is_equal_approx((g[0] as Transform3D).basis.y.length(), 1.5), true, "thigh basis stretched along its axis")
	assert_eq(is_equal_approx((g[0] as Transform3D).basis.x.length(), 1.0), true, "thigh width unchanged")
	assert_eq((g[2] as Transform3D).basis.is_equal_approx(Basis()), true, "foot block keeps its size")
	# rotated thigh: stretch follows the posed axis
	var rot: Quaternion = Quaternion(Vector3(0, 0, 1), PI / 2.0)
	var pr: Dictionary = {"b": {"thigh_r": [rot.x, rot.y, rot.z, rot.w, 0, 0, 0]}, "scale": {"thigh_r": 2.0}}
	var gr: Array = HarView3D.pose_globals(sk, rest, pr)
	var unstretched: Array = HarView3D.pose_globals(sk, rest, {"b": pr["b"]})
	var dd: Vector3 = (gr[1] as Transform3D).origin - (unstretched[1] as Transform3D).origin
	assert_eq(is_equal_approx(dd.length(), 1.0), true, "rotated: shin shifted by one extra bone length")
	sk.free()
