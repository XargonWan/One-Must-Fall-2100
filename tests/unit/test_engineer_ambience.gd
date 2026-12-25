## EngineerAmbience: bursts are scheduled at 1.2-4 s, cycle the weld samples, stay on the SFX bus.
extends TestBase


func test_schedules_bursts() -> void:
	var e: EngineerAmbience = EngineerAmbience.new()
	for i: int in 2000: # 20 s at 10 ms
		e.step(0.01)
	assert_eq(e.played.size() >= 5 and e.played.size() <= 18, true, "5-18 bursts in 20 s, got %d" % e.played.size())
	assert_eq(e.played[0][0], 0, "first sample")
	assert_eq(e.played[1][0], 1, "cycles samples")
	e.free()


func test_samples_exist() -> void:
	for i: int in EngineerAmbience.SAMPLES:
		assert_eq(ResourceLoader.exists(EngineerAmbience.PATH % i), true, "weld_%d" % i)
