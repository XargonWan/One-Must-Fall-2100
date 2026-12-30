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
