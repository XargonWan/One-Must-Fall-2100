extends TestBase

const Probe = preload("res://tools/dev/runtime_ground.gd")


func test_lower_arm_does_not_count_as_support() -> void:
	var bottoms := {&"foot_l": 2.0, &"foot_r": 4.0, &"forearm_r": 9.0}
	assert_eq(Probe.support(bottoms), 4.0)
	bottoms.erase(&"foot_l")
	assert_true(not is_finite(Probe.support(bottoms)))


func test_residual_excludes_reference_offset_but_retains_drift() -> void:
	var band := Vector2(2, 3)
	assert_eq(Probe.residual(2.5, band), 0.0)
	assert_eq(Probe.residual(1.25, band), -0.75)
	assert_eq(Probe.residual(4, band), 1.0)
	assert_true(not is_finite(Probe.residual(4, Vector2.INF)))
