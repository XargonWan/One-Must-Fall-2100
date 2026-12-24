## Crowd cheering intensity state machine (src/audio/crowd_state.gd).
extends TestBase

const CS = preload("res://src/audio/crowd_state.gd")


func _run(c: RefCounted, secs: float) -> void:
	for i: int in int(secs / 0.05):
		c.step(0.05)


func test_flow() -> void:
	var c: RefCounted = CS.new()
	_run(c, 3.0)
	assert_eq(c.state, CS.QUIET, "start quiet")
	assert_eq(is_equal_approx(c.bed, CS.BED[CS.QUIET]), true, "quiet bed level")
	assert_eq(c.on_hit(2, 200), false, "small hit no surge")
	assert_eq(c.state, CS.ENGAGED, "first hit swells")
	_run(c, 3.0)
	assert_eq(is_equal_approx(c.bed, CS.BED[CS.ENGAGED]), true, "stays up")
	assert_eq(c.on_hit(30, 200), true, "big hit surge")
	assert_eq(c.target_bed() > CS.BED[CS.ENGAGED], true, "surge target")
	_run(c, 3.0)
	assert_eq(is_equal_approx(c.target_bed(), CS.BED[CS.ENGAGED]), true, "surge is brief")
	c.on_health(0.8, 0.5)
	assert_eq(c.state, CS.ENGAGED, "no chant at 50%")
	c.on_health(0.8, 0.2)
	assert_eq(c.state, CS.LOW_HEALTH_CHANT, "chant under 25%")
	_run(c, 3.0)
	assert_eq(c.chant > 0.5, true, "chant crossfaded in")
	c.on_ko()
	_run(c, 3.0)
	assert_eq(is_equal_approx(c.bed, 1.0), true, "KO loudest")
	c.on_round_start()
	assert_eq(c.state, CS.LOW_HEALTH_CHANT, "new round keeps the chant: the crowd never regresses")
	c.stop()
	_run(c, 1.0)
	assert_eq(c.bed == 0.0 and c.chant == 0.0, true, "fade out")


func test_ramps_are_smooth() -> void:
	var c: RefCounted = CS.new()
	c.on_ko()
	var prev: float = c.bed
	for i: int in 100:
		c.step(0.016)
		assert_eq(c.bed - prev <= CS.RAMP * 0.016 + 0.0001, true, "ramp capped")
		prev = c.bed
