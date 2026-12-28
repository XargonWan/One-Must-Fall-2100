## Pure state machine of the Android install (docs/design/UPDATER.md, 'Android install path').
## Driven by Updater (frames + app pause/resume notifications); all platform calls go through an
## AndroidInstallBridge, so tests inject a fake. Invariant: every state either has a way out (button,
## pause/resume event) or a timeout to ERROR, so the screen can never sit on INSTALLING forever.
class_name AndroidInstall
extends RefCounted

enum S { IDLE, NEED_PERMISSION, PREPARING, LAUNCHED, CONFIRM, ERROR }

## The installer must take the foreground (our app gets paused) within this time after the intent.
const LAUNCH_TIMEOUT_S: float = 20.0
## Copying the APK to Downloads must finish within this time (it is synchronous; guards a stuck advance()).
const PREPARE_TIMEOUT_S: float = 120.0

var bridge: AndroidInstallBridge
var state: int = S.IDLE
var error: String = ""
## True when ERROR means "the user left the installer without confirming" (RETRY, no scary text).
var declined: bool = false
var path: String = ""
var _t0: float = 0.0


func _init(b: AndroidInstallBridge = null) -> void:
	bridge = b if b != null else AndroidInstallBridge.new()


func begin(apk_path: String, now: float) -> void:
	path = apk_path
	error = ""
	declined = false
	_t0 = now
	if not bridge.can_install():
		state = S.NEED_PERMISSION
		print("[updater] android install: permission missing")
	else:
		state = S.PREPARING
		print("[updater] android install: permission ok, preparing")


## OPEN SETTINGS button.
func open_settings() -> void:
	if state != S.NEED_PERMISSION:
		return
	var err: String = bridge.open_settings()
	if err != "":
		_fail("COULD NOT OPEN THE SETTINGS: " + err)


## Called every frame in PREPARING (after the UI had a frame to show it): copies + fires the intent.
func advance(now: float) -> void:
	if state != S.PREPARING:
		return
	var err: String = bridge.start_install(path)
	if err != "":
		_fail("COULD NOT START THE INSTALLER: " + err)
		return
	state = S.LAUNCHED
	_t0 = now
	print("[updater] android install: intent fired, waiting for the installer")


func on_pause() -> void:
	if state == S.LAUNCHED:
		state = S.CONFIRM
		print("[updater] android install: installer opened, waiting for the user")


func on_resume(now: float) -> void:
	match state:
		S.NEED_PERMISSION:
			if bridge.can_install():
				state = S.PREPARING
				_t0 = now
				print("[updater] android install: permission granted, continuing")
		S.CONFIRM:
			declined = true
			_fail("THE INSTALL WAS NOT CONFIRMED")
		S.LAUNCHED:
			pass # resumed before the installer paused us: the timeout decides


func tick(now: float) -> void:
	if state == S.LAUNCHED and now - _t0 >= LAUNCH_TIMEOUT_S:
		_fail("COULD NOT START THE INSTALLER: IT DID NOT OPEN WITHIN %d s" % int(LAUNCH_TIMEOUT_S))
	elif state == S.PREPARING and now - _t0 >= PREPARE_TIMEOUT_S:
		_fail("COULD NOT START THE INSTALLER: PREPARING THE FILE TOOK TOO LONG")


func abort() -> void:
	state = S.IDLE


func open_download_folder() -> String:
	return bridge.open_download_folder()


func _fail(why: String) -> void:
	error = why
	state = S.ERROR
	print("[updater] android install ERROR: " + why)
