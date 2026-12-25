extends TestBase

const LINES: PackedStringArray = [
	"Hi.",
	"A win is a win! A long night for the actuators, but worth it.",
	"Your HAR took a beating, but the frame held. Rest up, study the replay, and we'll go again together.",
	"That was... rough. I suggest you spend some more time in the simulator before the next match. Leave the hardware to my team, and let me know if I can help.",
]


func test_box_grows_with_text_and_stays_clamped() -> void:
	var last: Vector2 = Vector2.ZERO
	for s: String in LINES:
		var d: Dictionary = HoloLayout.dialogue_size(s, 6.0, 6.0, 200.0)
		var sz: Vector2 = d.size
		assert_eq(sz.x <= 200.0, true, "width clamped to max_w")
		assert_eq(sz.x * sz.y >= last.x * last.y, true, "area monotonic with text length")
		last = sz
	# prefixes of the longest line: area never shrinks as text is added
	var long: String = LINES[3]
	var prev: float = 0.0
	for n: int in range(1, long.length() + 1):
		var sz2: Vector2 = HoloLayout.dialogue_size(long.substr(0, n), 6.0, 6.0, 200.0).size
		assert_eq(sz2.x * sz2.y >= prev - 0.001, true, "prefix %d area monotonic" % n)
		prev = sz2.x * sz2.y


func test_short_text_gives_small_box_and_narrow_screen_clamps() -> void:
	var small: Vector2 = HoloLayout.dialogue_size("Hi.", 6.0, 6.0, 200.0).size
	var big: Vector2 = HoloLayout.dialogue_size(LINES[3], 6.0, 6.0, 200.0).size
	assert_eq(small.y < big.y and small.x < big.x * 0.4, true, "short line -> small box")
	var narrow: Dictionary = HoloLayout.dialogue_size(LINES[3], 6.0, 6.0, 90.0)
	assert_eq((narrow.size as Vector2).x <= 90.0, true, "clamped to a narrow screen")
	assert_eq(int(narrow.rows) > int(HoloLayout.dialogue_size(LINES[3], 6.0, 6.0, 200.0).rows), true, "narrower -> more rows")


func test_reflow_never_taller_than_needed() -> void:
	for s: String in LINES:
		var d: Dictionary = HoloLayout.dialogue_size(s, 6.0, 6.0, 200.0)
		var rows_at_max: int = HoloLayout.wrap_lines(s, int((200.0 - 10.0) / 6.0)).size()
		assert_eq(int(d.rows), rows_at_max, "same row count as the widest wrap")
