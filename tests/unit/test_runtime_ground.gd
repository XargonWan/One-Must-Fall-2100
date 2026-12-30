extends TestBase

const Probe = preload("res://tools/dev/runtime_ground.gd")


func test_lower_arm_does_not_count_as_support() -> void:
	var bottoms := {&"foot_l": 2.0, &"foot_r": 4.0, &"forearm_r": 9.0}
	assert_eq(Probe.support(bottoms), 4.0)
	bottoms.erase(&"foot_l")
	assert_true(not is_finite(Probe.support(bottoms)))


func test_independent_tracks_do_not_inherit_idle_release() -> void:
	var view := HarView3D.new()
	view._anim[1] = Har.ANIM_IDLE
	view._last_key[1] = "11:0"
	view._idle_support[1] = 0.0
	view._release_from[1] = 2.0
	Probe.reset_track(view, 1)
	assert_eq(view._anim[1], -1)
	assert_eq(view._last_key[1], "")
	assert_true(is_nan(view._idle_support[1]) and is_nan(view._release_from[1]))


func test_large_idle_blend_excursion_stays_planted_but_attack_can_lift() -> void:
	var view := HarView3D.new()
	var sk := Skeleton3D.new()
	sk.add_bone("foot_l")
	view.models.append(sk)
	view.skeletons.append(sk)
	view.support_bones[0] = [&"foot_l"]
	view._feet[0][0] = PackedVector3Array([Vector3.DOWN * 14.37 * HarView3D.PX])
	view._contact[0] = Vector2(4, 4)
	view._anim[0] = Har.ANIM_IDLE
	view._register_feet(0)
	assert_true(is_equal_approx(view._idle_support[0], 4.0))
	view._anim[0] = 41
	sk.set_bone_pose_position(0, Vector3.UP * 21.0 * HarView3D.PX)
	view._register_feet(0)
	assert_true(is_equal_approx(sk.position.y, (200 - ArenaConst.FLOOR) * HarView3D.PX))
	sk.free()


func test_single_rigid_support_is_explicit() -> void:
	var bottoms := {&"pelvis": -0.5, &"hand_l": 6.0}
	assert_true(not is_finite(Probe.support(bottoms)))
	assert_eq(Probe.support(bottoms, [&"pelvis"]), -0.5)
	assert_true(not is_finite(Probe.support(bottoms, [&"missing"])))


func test_residual_excludes_reference_offset_but_retains_drift() -> void:
	var band := Vector2(2, 3)
	assert_eq(Probe.residual(2.5, band), 0.0)
	assert_eq(Probe.residual(1.25, band), -0.75)
	assert_eq(Probe.residual(4, band), 1.0)
	assert_true(not is_finite(Probe.residual(4, Vector2.INF)))
