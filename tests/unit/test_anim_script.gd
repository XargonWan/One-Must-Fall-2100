extends TestBase
const T = preload("res://src/simulation/script_tag.gd")


func test_simple_frames() -> void:
	var s: AnimScript = AnimScript.parse("A5-B4-jn15C4-jgjn15D4")
	assert_eq(s.frame_count(), 4, "frames")
	assert_eq(s.total_ticks(), 17, "ticks")
	assert_eq(s.get_frame(2).sprite, 2, "sprite C")
	assert_eq(s.get_frame(2).get_value(T.JN), 15, "jn15")
	assert_eq(s.get_frame(3).has(T.JG), true, "jg")
	assert_eq(s.frame_index_at(9), 2, "tick 9 -> frame 2")
	assert_eq(s.frame_index_at(17), -1, "past end")


func test_x_minus_and_longest_match() -> void:
	var s: AnimScript = AnimScript.parse("x-5A3-x-3B2-hx+1zzcps20l45sp9B1")
	assert_eq(s.get_frame(0).get_value(T.X_MINUS), 5, "x-5")
	assert_eq(s.get_frame(2).has(T.H), true, "h")
	assert_eq(s.get_frame(2).get_value(T.X_PLUS), 1, "x+1")
	assert_eq(s.get_frame(2).has(T.ZZ), true, "zz")
	assert_eq(s.get_frame(2).has(T.CP), true, "cp")
	assert_eq(s.get_frame(2).get_value(T.S), 20, "s20")
	assert_eq(s.get_frame(2).get_value(T.SP), 9, "sp9")


func test_param_tag_vs_plain() -> void:
	# 'bpd183' is the 3-char tag, 'bs255' 2-char, 'b' stays plain only without digits
	var s: AnimScript = AnimScript.parse("rhunbps1bpd183bpn254bpp10byump15B1-bf0bs255U40")
	var f: AnimScript.Frame = s.get_frame(0)
	assert_eq(f.get_value(T.BPS), 1, "bps")
	assert_eq(f.get_value(T.BPD), 183, "bpd")
	assert_eq(f.get_value(T.BPN), 254, "bpn")
	assert_eq(f.has(T.BY), true, "by")
	assert_eq(f.get_value(T.MP), 15, "mp")
	assert_eq(s.get_frame(1).get_value(T.BS), 255, "bs")


func test_roundtrip_encode() -> void:
	var src: String = "sp7sf-22l52s5A1-B2-cpC2-cpD2-cpE3-F3-G3-H3"
	assert_eq(AnimScript.parse(src).encode(), src, "encode")


func test_negative_d_and_invalid() -> void:
	var s: AnimScript = AnimScript.parse("A5-d-3B2-oC1")
	assert_eq(s.get_frame(1).get_value(T.D), -3, "d-3")
	assert_eq(s.get_frame(2).has(T.INVALID), true, "invalid 'o' kept")
