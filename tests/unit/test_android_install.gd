## Android install state machine with a fake bridge (no JNI): permission flow, resume, failure, timeouts.
extends TestBase

const AI = preload("res://src/updater/android_install.gd")
const Bridge = preload("res://src/updater/android_install_bridge.gd")


class FakeBridge extends Bridge:
	var allowed: bool = false
	var settings_err: String = ""
	var start_err: String = ""
	var calls: Array[String] = []

	func can_install() -> bool:
		calls.append("can")
		return allowed

	func open_settings() -> String:
		calls.append("settings")
		return settings_err

	func start_install(_p: String) -> String:
		calls.append("start")
		return start_err

	func open_download_folder() -> String:
		calls.append("folder")
		return ""


func _mk(allowed: bool) -> Array:
	var b: FakeBridge = FakeBridge.new()
	b.allowed = allowed
	var m = AI.new(b)
	return [m, b]


func test_permission_missing_then_granted_after_resume() -> void:
	var r: Array = _mk(false)
	var m = r[0]
	var b: FakeBridge = r[1]
	m.begin("/x.apk", 0.0)
	assert_eq(m.state, AI.S.NEED_PERMISSION, "permission missing -> NEED_PERMISSION")
	assert_true(not (b.calls.has("start")), "no install before permission")
	m.open_settings()
	assert_true(b.calls.has("settings"), "settings opened")
	m.on_pause()
	m.on_resume(1.0) # still not allowed
	assert_eq(m.state, AI.S.NEED_PERMISSION, "still waiting")
	b.allowed = true
	m.on_resume(2.0)
	assert_eq(m.state, AI.S.PREPARING, "granted -> continues by itself")
	m.advance(2.1)
	assert_eq(m.state, AI.S.LAUNCHED, "intent fired")
	assert_true(b.calls.has("start"), "install started")


func test_install_flow_confirm_and_cancel() -> void:
	var r: Array = _mk(true)
	var m = r[0]
	m.begin("/x.apk", 0.0)
	assert_eq(m.state, AI.S.PREPARING, "allowed -> PREPARING")
	m.advance(0.1)
	m.on_pause() # the Android installer took the foreground
	assert_eq(m.state, AI.S.CONFIRM, "installer open -> CONFIRM")
	m.tick(500.0) # the user takes his time: no timeout while the dialog is up
	assert_eq(m.state, AI.S.CONFIRM, "no timeout in the dialog")
	m.on_resume(501.0) # back in the game and not replaced = cancelled
	assert_eq(m.state, AI.S.ERROR, "cancelled -> ERROR with RETRY")
	assert_true(m.declined, "marked declined")


func test_start_failure_goes_to_error() -> void:
	var r: Array = _mk(true)
	var m = r[0]
	var b: FakeBridge = r[1]
	b.start_err = "MediaStore refused the file"
	m.begin("/x.apk", 0.0)
	m.advance(0.1)
	assert_eq(m.state, AI.S.ERROR, "start failure -> ERROR")
	assert_true(m.error.begins_with("COULD NOT START THE INSTALLER: "), "reason text")
	assert_true(m.error.contains("MediaStore"), "reason kept")


func test_settings_failure_goes_to_error() -> void:
	var r: Array = _mk(false)
	var m = r[0]
	var b: FakeBridge = r[1]
	b.settings_err = "no activity"
	m.begin("/x.apk", 0.0)
	m.open_settings()
	assert_eq(m.state, AI.S.ERROR, "settings failure -> ERROR")


func test_installer_never_opens_times_out() -> void:
	var r: Array = _mk(true)
	var m = r[0]
	m.begin("/x.apk", 0.0)
	m.advance(1.0)
	m.tick(1.0 + AI.LAUNCH_TIMEOUT_S - 0.5)
	assert_eq(m.state, AI.S.LAUNCHED, "still waiting before the timeout")
	m.tick(1.0 + AI.LAUNCH_TIMEOUT_S + 0.1)
	assert_eq(m.state, AI.S.ERROR, "timeout -> ERROR (no endless INSTALLING)")
	assert_true(m.error.contains("DID NOT OPEN"), "reason: " + m.error)


func test_no_state_without_exit() -> void:
	# every non-idle state has a way out within bounded time or an explicit user event
	var r: Array = _mk(true)
	var m = r[0]
	m.begin("/x.apk", 0.0)
	m.tick(AI.PREPARE_TIMEOUT_S + 1.0) # advance never ran: the guard still ends it
	assert_eq(m.state, AI.S.ERROR, "stuck PREPARING ends in ERROR")
	m.abort()
	assert_eq(m.state, AI.S.IDLE, "abort leaves")


func test_view_states_and_buttons() -> void:
	var S = UpdateProgress.S
	assert_eq(UpdateView.buttons(S.NEED_INSTALL_PERMISSION).map(func(b: Array) -> String: return b[1]), ["OPEN SETTINGS", "CANCEL"], "permission buttons")
	assert_eq(UpdateView.title(S.NEED_INSTALL_PERMISSION), "ALLOW INSTALLING APPS FROM THIS GAME", "permission title")
	assert_eq(UpdateView.title(S.CONFIRM_ANDROID), "CONFIRM THE INSTALL IN THE ANDROID DIALOG", "confirm title")
	assert_true(not (UpdateView.buttons(S.CONFIRM_ANDROID).is_empty()), "confirm is never a trap")
	assert_eq(UpdateView.buttons(S.ERROR, false, true).map(func(b: Array) -> String: return b[1]), ["RETRY", "OPEN DOWNLOAD FOLDER", "CLOSE"], "android error buttons")
	var p: UpdateProgress = UpdateView.fake("androiderror")
	assert_true(p.state == S.ERROR and p.android and p.install_error, "fake android error")
	var q: UpdateProgress = UpdateProgress.new()
	q.begin_install()
	q.fail_install("x", false)
	assert_true(q.state == S.ERROR, "install failure leaves INSTALLING")
