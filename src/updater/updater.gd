## Launch-time auto-updater for CI rolling builds (docs/design/UPDATER.md). Added once by the main menu.
## Checks GitHub (async, silent when offline), downloads + verifies the asset for this platform into
## user://updates/ and installs it when the main menu is idle (AUTO: 5 s cancellable countdown, ASK: prompt).
## Linux AppImage: in-place atomic swap + relaunch; Windows: detached batch helper; Android: system installer.
## Pure rules live in UpdateLogic. Never active for local/dev builds (the caller checks, _ready re-checks).
class_name Updater
extends Control

signal progress_changed(prog: UpdateProgress)

enum St { IDLE, CHECKING, DOWNLOADING, READY, COUNTDOWN, INSTALLING, DONE, OFFER }

## Revs the player postponed with LATER this session (the update screen never re-prompts for them).
static var declined: Array[String] = []

const DIR: String = "user://updates"
const TIMEOUT_S: float = 8.0
const CHUNK_BYTES: int = 65536
## Linux/Windows: the game must have quit and relaunched by then, else the screen shows an error.
const INSTALL_TIMEOUT_S: float = 20.0

var android_bridge: AndroidInstallBridge = null
var _ai: AndroidInstall = null
var _prep_frames: int = 0
var _install_t: float = 0.0

## Set by the main menu: true when nothing else is on screen (no intro, config, story, submenu).
var idle_check: Callable = Callable()
var state: int = St.IDLE
var release: Dictionary = {}
var info: Dictionary = {}
var override_url: String = ""
var progress: float = 0.0
## Progress state machine (docs/design/UPDATER.md); UI binds to progress_changed.
var prog: UpdateProgress = UpdateProgress.new()
var note: String = ""
var _http: HTTPRequest
var _file: String = ""
var _sha: String = ""
var _left: float = 0.0
var _show_t: float = 0.0
var _manual: bool = false
## Set by the main menu when an update screen exists: ASK mode / manual checks wait in OFFER for UPDATE NOW.
var hold: bool = false
## Set by the main menu from UpdateSession.begin_startup: only the first menu of the process starts the automatic check.
var auto_check: bool = false


func _ready() -> void:
	name = "Updater"
	info = UpdateLogic.build_info()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	override_url = UpdateLogic.test_override(info, args)
	if override_url != "":
		info["rev"] = _arg(args, "--update-fake-rev=", "0000000")
		info["version"] = _arg(args, "--update-fake-version=", "0.4.0-alpha.1") # older than the fake release
		info["kind"] = "rolling"
		info["built_at"] = 0
	elif not UpdateLogic.enabled(info, args, OS.get_environment("OMF_NO_UPDATE"), DisplayServer.get_name() == "headless") \
			and not (UpdateLogic.available(info) and not ("--no-update" in args or OS.get_environment("OMF_NO_UPDATE") == "1")):
		queue_free()
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 100
	if auto_check and _mode() != "OFF" and bool(Settings.values.get("gameplay/update_at_start", true)) and UpdateLogic.channel_tag(String(info.kind)) != "":
		_check.call_deferred()


static func _arg(args: PackedStringArray, prefix: String, dflt: String) -> String:
	for a: String in args:
		if a.begins_with(prefix):
			return a.get_slice("=", 1)
	return dflt


func _mode() -> String:
	if override_url != "": # dev/test override only: --update-mode=auto|ask|off
		var m: String = _arg(OS.get_cmdline_user_args(), "--update-mode=", "").to_upper()
		if m in UpdateLogic.MODES:
			return m
	return UpdateLogic.MODES[clampi(int(Settings.values.get("gameplay/updates", 1)), 0, 2)]


## CONFIGURATION > CHECK NOW.
func check_now() -> void:
	if state in [St.IDLE, St.DONE, St.OFFER]:
		_manual = true
		_check()


func _api_url() -> String:
	if override_url != "":
		return override_url.path_join("release.json")
	return UpdateLogic.api_url(String(info.kind))


func _fetch(url: String, to_file: String = "") -> void:
	if _http != null:
		_http.queue_free()
	_http = HTTPRequest.new()
	_http.timeout = TIMEOUT_S if to_file == "" else 0.0
	_http.download_file = to_file
	_http.use_threads = true
	if to_file != "":
		_http.download_chunk_size = CHUNK_BYTES
	add_child(_http)
	if to_file == "":
		_http.request_completed.connect(_on_text)
	else:
		_http.request_completed.connect(_on_file)
	var hdr: PackedStringArray = ["User-Agent: OMF2100-updater", "Accept: application/vnd.github+json"]
	if _http.request(url, hdr) != OK:
		_fail("request failed")


func _check() -> void:
	UpdateSession.record_check(int(Time.get_unix_time_from_system())) # rate-limit clock (startup, manual and retry)
	state = St.CHECKING
	prog.begin_check()
	progress_changed.emit(prog)
	note = ""
	_fetch(_api_url())
	_pending = "release"


var _pending: String = ""


func _on_text(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200: # the update screen shows the reason
		_fail(UpdateLogic.fail_reason(result, code))
		return
	var text: String = body.get_string_from_utf8()
	if _pending == "release":
		release = UpdateLogic.parse_release(text, OS.get_name(), override_url)
		var rev: String = String(info.rev)
		if release.is_empty():
			_fail("NO ASSET FOR %s IN THE %s RELEASE" % [OS.get_name().to_upper(), UpdateLogic.channel_tag(String(info.kind)).to_upper()])
			return
		if not UpdateLogic.is_newer(rev, int(info.built_at), release, String(info.version)):
			state = St.IDLE
			prog.set_up_to_date()
			UpdateSession.set_pending("")
			progress_changed.emit(prog)
			note = "UP TO DATE" if _manual else ""
			return
		if UpdateLogic.attempted(DIR, String(release.rev), rev):
			state = St.IDLE
			if _manual:
				prog.fail("this update was already tried from this build")
				progress_changed.emit(prog)
			return # this rev was already tried from this build: never loop
		UpdateSession.set_pending(String(release.get("version", release.get("rev", ""))))
		prog.set_available(String(info.version), String(release.get("version", release.get("rev", ""))), UpdateLogic.channel_tag(String(info.kind)), int(release.get("size", 0)), String(release.get("notes", "")))
		progress_changed.emit(prog)
		_show_t = 6.0
		if hold and (_manual or (_mode() == "ASK" and not declined.has(String(release.rev)))):
			state = St.OFFER # the update screen asks UPDATE NOW / LATER
			progress_changed.emit(prog)
			return
		_begin_fetch()
	else:
		_sha = UpdateLogic.hash_from_sums(text, String(release.name))
		_download()


func _begin_fetch() -> void:
	_sha = ""
	if String(release.sums_url) != "":
		_pending = "sums"
		_fetch(String(release.sums_url))
	else:
		_download()


## UPDATE NOW on the update screen.
func accept_update() -> void:
	if state in [St.OFFER, St.IDLE] and not release.is_empty():
		_begin_fetch()


## LATER: remember the rev for this session and forget the offer.
func decline() -> void:
	if state == St.OFFER:
		declined.append(String(release.get("rev", "")))
		state = St.IDLE


## RETRY after an error or a cancel: re-download a known release, else check again.
func retry() -> void:
	prog.retry()
	if release.is_empty() or prog.state == UpdateProgress.S.CHECKING:
		_manual = true
		_check()
	else:
		state = St.IDLE
		progress_changed.emit(prog)
		accept_update()


## INSTALL NOW on the update screen (verified file ready).
func install_now() -> void:
	if state in [St.READY, St.COUNTDOWN]:
		install()


## Seconds left in the AUTO countdown (-1 when none).
func countdown_left() -> float:
	return _left if state == St.COUNTDOWN and _mode() == "AUTO" else -1.0


func _download() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	UpdateLogic.clean_dir(DIR)
	_file = DIR.path_join(String(release.name))
	state = St.DOWNLOADING
	progress = 0.0
	prog.begin_download()
	progress_changed.emit(prog)
	_pending = "file"
	_fetch(String(release.url), ProjectSettings.globalize_path(_file + ".part"))


func _on_file(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	var part: String = ProjectSettings.globalize_path(_file + ".part")
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		DirAccess.remove_absolute(part)
		_fail("download failed")
		return
	prog.begin_verify()
	progress_changed.emit(prog)
	if not UpdateLogic.verify_file(part, int(release.size), _sha):
		DirAccess.remove_absolute(part)
		_fail("verification failed")
		return
	DirAccess.rename_absolute(part, ProjectSettings.globalize_path(_file))
	state = St.READY
	progress = 1.0
	progress_changed.emit(prog)


## Aborts a running download and deletes the partial file.
func cancel() -> void:
	if state != St.DOWNLOADING:
		return
	if _http != null:
		_http.cancel_request()
		_http.queue_free()
		_http = null
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_file + ".part"))
	state = St.IDLE
	prog.cancel()
	progress_changed.emit(prog)


func _fail(why: String) -> void:
	prog.fail(why)
	progress_changed.emit(prog)
	state = St.IDLE
	note = "UPDATE CHECK FAILED"
	push_warning("updater: " + why)


func _process(delta: float) -> void:
	_tick_install(delta)
	_show_t = maxf(0.0, _show_t - delta)
	if state == St.DOWNLOADING and _http != null and _http.get_body_size() > 0:
		progress = float(_http.get_downloaded_bytes()) / float(_http.get_body_size())
	elif state == St.DOWNLOADING and int(release.get("size", 0)) > 0 and _http != null:
		progress = float(_http.get_downloaded_bytes()) / float(release.size)
	if state == St.DOWNLOADING and _http != null:
		prog.on_progress(_http.get_downloaded_bytes(), _http.get_body_size(), Time.get_ticks_msec())
		progress_changed.emit(prog)
	var idle: bool = idle_check.is_valid() and idle_check.call()
	if state == St.READY and UpdateLogic.should_apply(_mode() if _mode() != "OFF" or _manual else "OFF", true, idle, false, false):
		var cd: int = UpdateLogic.countdown_for(_mode())
		state = St.COUNTDOWN
		_left = float(cd)
	elif state == St.COUNTDOWN:
		if not idle:
			state = St.READY # something opened: never interrupt
		elif _mode() == "AUTO":
			_left -= delta
			if _left <= 0.0:
				install()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if state != St.COUNTDOWN:
		return
	if event.is_action_pressed("ui_cancel"):
		state = St.DONE # postponed until the next launch
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") and _mode() == "ASK":
		install()
		get_viewport().set_input_as_handled()


## Applies the verified download. Returns "" on success (the game quits/relaunches), else an error.
func install() -> String:
	state = St.INSTALLING
	prog.begin_install()
	progress_changed.emit(prog)
	# The never-loop guard is for builds that replace themselves and may crash on start. On Android the user
	# confirms in the system installer and may cancel: that must not stop the update from being offered again.
	if OS.get_name() != "Android":
		UpdateLogic.record_attempt(DIR, String(release.rev), String(info.rev))
	var path: String = ProjectSettings.globalize_path(_file)
	var err: String = ""
	match OS.get_name():
		"Linux":
			err = _install_linux(path)
		"Windows":
			err = _install_windows(path)
		"Android":
			err = _install_android(path)
		_:
			err = "unsupported platform"
	print("[updater] install on %s -> '%s' state=%d" % [OS.get_name(), err, state])
	_install_t = 0.0
	if err != "":
		_fail_install(err)
	elif state == St.DONE and note != "":
		# not replaced in place (not an AppImage, or the dev override): the screen must not stay on INSTALLING
		_fail_install(note)
	return err


## Install step failed: ERROR screen with the reason (RETRY re-installs the verified file), never INSTALLING forever.
func _fail_install(why: String) -> void:
	_ai = null
	note = why
	state = St.IDLE
	prog.fail_install(why, OS.get_name() == "Android")
	progress_changed.emit(prog)
	push_warning("updater: " + why)
	print("[updater] install failed: " + why)


## RETRY after an install error: install the verified file again (download again when it is gone).
func retry_install() -> void:
	if _file != "" and FileAccess.file_exists(_file) and not release.is_empty():
		prog.error = ""
		install()
	else:
		retry()


func abort_install() -> void:
	_ai = null
	if state == St.INSTALLING:
		state = St.DONE
		note = ""
		prog.state = UpdateProgress.S.AVAILABLE


func _install_linux(path: String) -> String:
	var target: String = _arg(OS.get_cmdline_user_args(), "--update-target=", "") if override_url != "" else OS.get_environment("APPIMAGE")
	if target == "" or not FileAccess.file_exists(target):
		return _save_copy(path)
	var err: String = UpdateLogic.replace_file(path, target)
	if err != "":
		return _save_copy(path) if _save_copy(path) == "" else err
	if override_url != "":
		note = "REPLACED " + target
		state = St.DONE
		return ""
	OS.create_process(target, OS.get_cmdline_args())
	get_tree().quit()
	return ""


## Not an AppImage or not writable: keep the verified file in Downloads (or the data dir).
func _save_copy(path: String) -> String:
	var dl: String = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if dl == "":
		dl = OS.get_user_data_dir()
	var dest: String = dl.path_join(path.get_file())
	if DirAccess.copy_absolute(path, dest) != OK:
		return "cannot save the update"
	FileAccess.set_unix_permissions(dest, 493)
	note = "SAVED " + dest
	state = St.DONE
	return ""


func _install_windows(path: String) -> String:
	var exe: String = OS.get_executable_path()
	var bat: String = ProjectSettings.globalize_path(DIR.path_join("apply_update.bat"))
	var f: FileAccess = FileAccess.open(bat, FileAccess.WRITE)
	if f == null:
		return "cannot write helper"
	f.store_string(UpdateLogic.windows_script(OS.get_process_id(), path, exe))
	f = null
	if OS.create_process("cmd.exe", ["/c", bat]) < 0:
		return "cannot start helper"
	get_tree().quit()
	return ""


## Android cannot self-update silently: permission check -> copy to Downloads via MediaStore -> ACTION_VIEW
## with a content:// URI (docs/design/UPDATER.md, 'Android install path'). Runs as a state machine
## (AndroidInstall) driven from _process and the app pause/resume notifications; never blocks, never hangs.
func _install_android(path: String) -> String:
	if android_bridge == null:
		android_bridge = AndroidInstallBridge.new()
	_ai = AndroidInstall.new(android_bridge)
	_ai.begin(path, _now())
	_prep_frames = 0
	_sync_android()
	return ""


func _now() -> float:
	return float(Time.get_ticks_msec()) / 1000.0


func android_open_settings() -> void:
	if _ai != null:
		_ai.open_settings()
		_sync_android()


func android_open_folder() -> void:
	var err: String = AndroidInstall.new(android_bridge if android_bridge != null else AndroidInstallBridge.new()).open_download_folder()
	if err != "":
		print("[updater] open download folder failed: " + err)


## Mirrors the AndroidInstall state into the UI progress state.
func _sync_android() -> void:
	if _ai == null:
		return
	match _ai.state:
		AndroidInstall.S.NEED_PERMISSION:
			prog.set_need_permission()
		AndroidInstall.S.PREPARING:
			prog.begin_install()
		AndroidInstall.S.LAUNCHED:
			prog.begin_install()
		AndroidInstall.S.CONFIRM:
			prog.set_confirm_android()
		AndroidInstall.S.ERROR:
			_fail_install(_ai.error)
			return
	progress_changed.emit(prog)


func _notification(what: int) -> void:
	if _ai == null:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_ai.on_pause()
		_sync_android()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_ai.on_resume(_now())
		_sync_android()


func _tick_install(delta: float) -> void:
	if _ai != null:
		if _ai.state == AndroidInstall.S.PREPARING:
			_prep_frames += 1
			if _prep_frames == 3: # the screen had frames to show PREPARING before the (blocking) copy
				_ai.advance(_now())
				_sync_android()
		_ai.tick(_now())
		_sync_android()
	elif state == St.INSTALLING:
		_install_t += delta
		if _install_t >= INSTALL_TIMEOUT_S: # the quit/relaunch never happened
			_fail_install("THE INSTALL DID NOT FINISH WITHIN %d s" % int(INSTALL_TIMEOUT_S))


func _status_line() -> String:
	var r: String = "%s -> %s" % [String(info.rev), String(release.get("rev", ""))]
	match state:
		St.DOWNLOADING:
			return "DOWNLOADING %d%%" % int(progress * 100.0)
		St.READY:
			return "UPDATE AVAILABLE " + r
		St.COUNTDOWN:
			return ("INSTALLING IN %d  (ESC = LATER)" % int(ceil(_left))) if _mode() == "AUTO" else "ENTER = INSTALL  ESC = LATER"
		St.INSTALLING:
			return "INSTALLING / RESTARTING"
	return note


func _draw() -> void:
	if state in [St.IDLE, St.CHECKING] and note == "":
		return
	var line: String = _status_line()
	if line == "" or (state == St.DONE and note == ""):
		return
	var s: float = HoloUi.scale(size)
	var w: float = minf(size.x * 0.42, 420.0 * s)
	var r: Rect2 = Rect2(size.x - w - 12.0 * s, size.y - 74.0 * s - 12.0 * s, w, 74.0 * s)
	var f: Font = HoloUi.font()
	HoloUi.panel(self, r, s, "UPDATE")
	var px: int = TextFit.fit_px(f, line, int(14.0 * s), r.size.x - 24.0 * s)
	HoloUi.text(self, r.position + Vector2(12.0 * s, 36.0 * s), line, px, MenuHud.GREEN, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24.0 * s)
	if state == St.DOWNLOADING:
		HoloUi.bar(self, Rect2(r.position + Vector2(12.0 * s, 48.0 * s), Vector2(r.size.x - 24.0 * s, 9.0 * s)), progress, 1.0)
