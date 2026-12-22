extends TestBase

# Reference values computed from OpenOMF's C implementation semantics
# (LCG 1664525/1013904223, fixedpt 24.8).


func test_rng_matches_openomf_lcg() -> void:
	var r: OmfRandom = OmfRandom.new(1)
	assert_eq(r.next_u32(), 1015568748, "first from seed 1") # 1*1664525+1013904223
	assert_eq(r.next_u32(), (1015568748 * 1664525 + 1013904223) & 0xFFFFFFFF, "second")


func test_rng_roundtrip() -> void:
	var a: OmfRandom = OmfRandom.new(42)
	a.next_u32()
	var b: OmfRandom = OmfRandom.new()
	b.deserialize(a.serialize())
	assert_eq(b.next_u32(), a.next_u32(), "restored stream")


func test_fixedpt_basics() -> void:
	assert_eq(Fixedpt.from_int(8), 0x800, "8.0")
	assert_eq(Fixedpt.mul(0x800, 0x200), 0x1000, "8*2")
	assert_eq(Fixedpt.div(0x1000, 0x200), 0x800, "16/2")
	assert_eq(Fixedpt.to_int(-0x180), -1, "trunc(-1.5), fixedpt_toint is C division")


func test_clock_decouples_from_framerate() -> void:
	var c: SimClock = SimClock.new()
	c.ms_per_tick = 10.0
	var total: int = 0
	for i: int in 100:
		total += c.advance(16.0) # 60 fps-ish frames
	assert_eq(total, 160, "1600ms / 10ms")
