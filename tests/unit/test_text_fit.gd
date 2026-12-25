## TextFit: shared measure/shrink/wrap/ellipsize helper for custom-drawn menu text, plus a data
## audit that the longest pilot/HAR/tournament names can always be fitted (docs/design/UI_TEXT_FIT.md).
extends TestBase

const LONG: String = "PRACTICE AGAINST ANY ENEMY PILOT OR PLAYER IN A COMPUTER SIMULATION"


func _font() -> Font:
	return ThemeDB.fallback_font


func test_fit_px_shrinks_until_it_fits() -> void:
	var f: Font = _font()
	var px: int = TextFit.fit_px(f, LONG, 40, 300.0)
	assert_true(px < 40, "long string shrinks")
	assert_true(px >= TextFit.MIN_PX, "never below the readable minimum")
	if px > TextFit.MIN_PX:
		assert_true(TextFit.text_w(f, LONG, px) <= 300.0, "fits at the chosen size")
		assert_true(TextFit.text_w(f, LONG, px + 1) > 300.0, "largest size that fits")
	assert_eq(TextFit.fit_px(f, "OK", 20, 300.0), 20, "short string keeps its size")


func test_ellipsize_fits_width() -> void:
	var f: Font = _font()
	var e: String = TextFit.ellipsize(f, LONG, 16, 120.0)
	assert_true(e.ends_with("…"), "ellipsis added")
	assert_true(TextFit.text_w(f, e, 16) <= 120.0, "ellipsized text fits")
	assert_eq(TextFit.ellipsize(f, "HI", 16, 120.0), "HI", "short text untouched")


func test_wrap_respects_width_and_newlines() -> void:
	var f: Font = _font()
	var lines: PackedStringArray = TextFit.wrap_lines(f, LONG + "\nSECOND", 14, 200.0)
	assert_true(lines.size() >= 3, "wrapped to several lines")
	assert_eq(lines[lines.size() - 1], "SECOND", "explicit newline kept")
	for l: String in lines:
		assert_true(TextFit.text_w(f, l, 14) <= 200.0, "line fits: " + l)


func test_fit_block_fits_box_with_padding_room() -> void:
	var f: Font = _font()
	# the mechlab description bar: one long sentence in a wide, short box
	var fb: Dictionary = TextFit.fit_block(f, LONG, 22, 420.0, 44.0)
	assert_true(fb.ok, "description fits its bar")
	assert_true(fb.lines.size() * fb.line_h <= 44.0, "block height inside the box")
	for l: String in fb.lines:
		assert_true(TextFit.text_w(f, l, fb.px) <= 420.0, "line width inside the box")
	# impossible box: flagged not ok, truncated with an ellipsis, still inside the height
	var bad: Dictionary = TextFit.fit_block(f, LONG + " " + LONG, 22, 60.0, 20.0)
	assert_true(not bad.ok, "overflow reported")
	assert_eq(bad.px, TextFit.MIN_PX, "shrunk to the minimum first")
	assert_true(bad.lines.size() * bad.line_h <= 20.0 + bad.line_h, "rows cut to the height")
	assert_true(bad.lines[bad.lines.size() - 1].ends_with("…"), "last row ellipsized")


func test_audit_collects_reports() -> void:
	TextFit.audit = true
	TextFit.audit_ctx = "unit"
	TextFit.audit_reset()
	TextFit.report("clip", "X" + "Y".repeat(5), 100.0, 50.0)
	TextFit.report("clip", "X" + "Y".repeat(5), 100.0, 50.0) # duplicate ignored
	assert_eq(TextFit.reports.size(), 1, "one unique report")
	TextFit.audit = false
	TextFit.audit_reset()


func test_longest_data_names_fit_a_menu_column() -> void:
	# every pilot / HAR name must fit a 150 px (1024x768 hangar button) column at the minimum size
	var f: Font = _font()
	var names: Array[String] = []
	for n: String in MatchSetup.HAR_NAMES:
		names.append(n)
	for pid: int in MatchSetup.roster():
		names.append(MatchSetup.pilot_name(pid))
	for n: String in names:
		var px: int = TextFit.fit_px(f, n.to_upper(), 20, 150.0 * TextFit.PAD_FRAC)
		assert_true(TextFit.text_w(f, n.to_upper(), px) <= 150.0, "name fits a 150 px column: " + n)
