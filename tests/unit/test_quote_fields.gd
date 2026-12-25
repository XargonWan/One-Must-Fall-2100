extends TestBase
## Pre-fight quote fields: one shared layout (HoloUi.quote_layout/quote_reveal) serves
## ARCADE, VERSUS, TRAINING and TOURNAMENT on the VS screen.

const Prefight = preload("res://src/modes/prefight_lines.gd")


func test_layout_boxes_inside_rect_no_tag_overlap() -> void:
	for s: float in [0.71, 1.0, 1.42]:
		var r: Rect2 = Rect2(100, 300, 600, 170 * s)
		var b: Array = HoloUi.quote_layout(r, s)
		assert_eq(b.size(), 2, "two fields")
		for k: int in 2:
			assert_true(r.encloses(b[k]), "field %d inside rect (s=%s)" % [k, s])
			# tab (name tag, 11*s above the box) stays inside r too
			assert_true((b[k] as Rect2).position.y - 11.0 * s >= r.position.y, "tag inside rect")
		assert_true((b[0] as Rect2).end.y + 11.0 * s <= (b[1] as Rect2).position.y, "P2 tag below P1 box")
		assert_true((b[0] as Rect2).position.x <= (b[1] as Rect2).position.x, "P1 left, P2 right")


func test_reveal_p1_then_p2() -> void:
	var lines: Array = ["abcd", "xy"]
	assert_eq(HoloUi.quote_reveal(lines, 0.0), [0, 0], "start")
	assert_eq(HoloUi.quote_reveal(lines, 0.1), [4, 0], "P1 done, P2 waits")
	assert_eq(HoloUi.quote_reveal(lines, 5.0), [4, 2], "both done")


func test_training_and_versus_use_same_fields_and_labels() -> void:
	assert_eq(MatchSetup.side_label(1, MatchSetup.MODE_TRAINING), "DUMMY", "dummy tag")
	assert_eq(MatchSetup.side_label(1, MatchSetup.MODE_TWO_PLAYERS), "PLAYER 2", "versus tag")
	assert_eq(MatchSetup.side_label(0, MatchSetup.MODE_TRAINING), "PLAYER 1", "player tag")
	# training quotes = the chosen pilots' own lines (same source as versus)
	var lines: Array = Prefight.for_pilots(0, 5, 3)
	assert_true(String(lines[0]) != "" and String(lines[1]) != "", "quotes for the training pilots")
