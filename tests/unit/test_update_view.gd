## UpdateView: pure view-model of the update screen (buttons per state, texts, notes excerpt, focus, fakes).
extends TestBase

const S = UpdateProgress.S


func test_buttons_per_state() -> void:
	assert_eq(UpdateView.buttons(S.AVAILABLE).map(func(b: Array) -> String: return b[1]), ["UPDATE NOW", "LATER"], "available")
	assert_eq(UpdateView.buttons(S.DOWNLOADING).map(func(b: Array) -> String: return b[1]), ["CANCEL"], "downloading")
	assert_eq(UpdateView.buttons(S.ERROR).map(func(b: Array) -> String: return b[1]), ["RETRY", "CLOSE"], "error")
	assert_eq(UpdateView.buttons(S.UP_TO_DATE).map(func(b: Array) -> String: return b[1]), ["CLOSE"], "up to date")
	assert_eq(UpdateView.buttons(S.DISABLED_LOCAL).map(func(b: Array) -> String: return b[1]), ["CLOSE"], "local")
	assert_true(UpdateView.buttons(S.VERIFYING).is_empty() and UpdateView.buttons(S.INSTALLING).is_empty(), "no buttons while busy")
	assert_eq(UpdateView.buttons(S.VERIFYING, true)[0][0], UpdateView.B_INSTALL, "ready file offers install")


func test_cancel_action() -> void:
	assert_eq(UpdateView.cancel_action(S.DOWNLOADING), UpdateView.B_CANCEL, "B cancels the download")
	assert_eq(UpdateView.cancel_action(S.AVAILABLE), UpdateView.B_LATER, "B = later")
	assert_eq(UpdateView.cancel_action(S.ERROR), UpdateView.B_CLOSE, "B closes errors")
	assert_eq(UpdateView.cancel_action(S.INSTALLING), "", "installing cannot be interrupted")


func test_download_texts() -> void:
	var p: UpdateProgress = UpdateView.fake("downloading", 0.42)
	var t: Dictionary = UpdateView.download_texts(p)
	assert_eq(t.pct, "42%", "percent")
	assert_eq(t.size, "16.8 MB / 40.0 MB", "size")
	assert_eq(t.speed, "2.0 MB/s", "speed")
	assert_eq(t.eta, "0:12", "eta")
	var u: UpdateProgress = UpdateProgress.new()
	u.begin_download()
	u.on_progress(1048576, 0, 100)
	var ut: Dictionary = UpdateView.download_texts(u)
	assert_eq(ut.pct, "...", "unknown total is indeterminate")
	assert_true(float(ut.ratio) < 0.0, "ratio -1")
	assert_eq(ut.size, "1.0 MB", "no total in size text")


func test_notes_excerpt() -> void:
	var n: String = UpdateView.notes_excerpt("## What's new\n- **Bold** item\n\n* [link](http://x) text\n`code`")
	assert_eq(n, "What's new\n- Bold item\n- link text\ncode", "markdown stripped")
	var long: String = ""
	for i: int in 20:
		long += "line %d\n" % i
	var cut: PackedStringArray = UpdateView.notes_excerpt(long, 6).split("\n")
	assert_eq(cut.size(), 7, "6 lines + ellipsis")
	assert_eq(cut[6], "...", "ellipsis")


func test_nav_wraps_and_errors() -> void:
	assert_eq(UpdateView.nav(0, 2, 1), 1, "right")
	assert_eq(UpdateView.nav(1, 2, 1), 0, "wrap")
	assert_eq(UpdateView.nav(0, 2, -1), 1, "wrap back")
	assert_eq(UpdateView.nav(0, 0, 1), 0, "no buttons")
	assert_true(UpdateView.error_text("check failed 2/0").begins_with("Could not reach"), "friendly check error")
	assert_true(UpdateView.error_text("verification failed").contains("checksum"), "friendly verify error")


func test_fake_states() -> void:
	for n: String in UpdateView.STATE_NAMES:
		var p: UpdateProgress = UpdateView.fake(n)
		assert_eq(p.state, UpdateView.STATE_NAMES[n], "fake " + n)
	assert_eq(UpdateView.fake("error").error, "download failed", "error text")
