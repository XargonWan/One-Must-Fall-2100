## Pure state machine for the updater's progress (no nodes, no network, no UI): states, download
## percent/speed/ETA from (bytes, total, msec) samples, and text formatters. Driven by updater.gd.
class_name UpdateProgress
extends RefCounted

enum S { CHECKING, UP_TO_DATE, AVAILABLE, DOWNLOADING, VERIFYING, INSTALLING, ERROR, CANCELLED, DISABLED_LOCAL, NEED_INSTALL_PERMISSION, CONFIRM_ANDROID }

## Time constant of the speed moving average (ms): roughly "the last 3 seconds".
const SPEED_TAU_MS: float = 3000.0

var state: int = S.CHECKING
var current: String = ""
var new_version: String = ""
var channel: String = ""
var size_bytes: int = 0
var notes: String = ""
var error: String = ""
## ERROR came from the install step (not the check/download); `android` adds OPEN DOWNLOAD FOLDER.
var install_error: bool = false
var android: bool = false
var downloaded: int = 0
var total: int = -1
var speed_bps: float = 0.0
var _last_msec: int = -1
var _last_bytes: int = 0


func begin_check() -> void:
	_reset_download()
	error = ""
	state = S.CHECKING


func set_up_to_date() -> void:
	state = S.UP_TO_DATE


func set_disabled_local() -> void:
	state = S.DISABLED_LOCAL


func set_available(cur: String, new: String, chan: String, size: int, note_text: String) -> void:
	current = cur
	new_version = new
	channel = chan
	size_bytes = size
	notes = note_text
	state = S.AVAILABLE


func begin_download() -> void:
	_reset_download()
	total = size_bytes if size_bytes > 0 else -1
	state = S.DOWNLOADING


## Feeds one sample; returns the percent 0..100, or -1 while the total is unknown (indeterminate).
func on_progress(downloaded_bytes: int, total_bytes: int, now_msec: int) -> float:
	if total_bytes > 0:
		total = total_bytes
	elif total_bytes == 0 and size_bytes <= 0:
		total = -1
	downloaded = maxi(downloaded_bytes, 0)
	if _last_msec >= 0 and now_msec > _last_msec:
		var dt: float = float(now_msec - _last_msec)
		var inst: float = float(downloaded - _last_bytes) * 1000.0 / dt
		if _first_sample:
			speed_bps = inst
		else:
			var a: float = 1.0 - exp(-dt / SPEED_TAU_MS)
			speed_bps += (inst - speed_bps) * a
		_first_sample = false
	_last_msec = now_msec
	_last_bytes = downloaded
	return percent()


var _first_sample: bool = true


func percent() -> float:
	if total <= 0:
		return -1.0
	return clampf(float(downloaded) * 100.0 / float(total), 0.0, 100.0)


## Seconds left at the smoothed speed, -1 when unknown.
func eta_seconds() -> float:
	if total <= 0 or speed_bps < 1.0:
		return -1.0
	return maxf(float(total - downloaded), 0.0) / speed_bps


func begin_verify() -> void:
	state = S.VERIFYING


func begin_install() -> void:
	state = S.INSTALLING


func fail(msg: String) -> void:
	error = msg
	install_error = false
	android = false
	state = S.ERROR


## The install step failed (the verified file is still on disk: RETRY re-installs it).
func fail_install(msg: String, on_android: bool = false) -> void:
	fail(msg)
	install_error = true
	android = on_android


func set_need_permission() -> void:
	state = S.NEED_INSTALL_PERMISSION


func set_confirm_android() -> void:
	state = S.CONFIRM_ANDROID


func cancel() -> void:
	state = S.CANCELLED


## From ERROR/CANCELLED: back to AVAILABLE when a release is known, otherwise to CHECKING.
func retry() -> void:
	if state != S.ERROR and state != S.CANCELLED:
		return
	error = ""
	_reset_download()
	state = S.AVAILABLE if new_version != "" else S.CHECKING


func _reset_download() -> void:
	downloaded = 0
	total = -1
	speed_bps = 0.0
	_last_msec = -1
	_last_bytes = 0
	_first_sample = true


static func format_bytes(n: float) -> String:
	if n < 1024.0:
		return "%d B" % int(n)
	var units: Array[String] = ["KB", "MB", "GB", "TB"]
	var v: float = n
	var i: int = -1
	while v >= 1024.0 and i < units.size() - 1:
		v /= 1024.0
		i += 1
	return "%.1f %s" % [v, units[i]]


static func format_speed(bps: float) -> String:
	return "--" if bps < 1.0 else format_bytes(bps) + "/s"


## m:ss or h:mm:ss; negative/unknown = '--:--'.
static func format_eta(sec: float) -> String:
	if sec < 0.0 or is_nan(sec) or is_inf(sec):
		return "--:--"
	var s: int = int(ceil(sec))
	if s >= 3600:
		return "%d:%02d:%02d" % [s / 3600, (s % 3600) / 60, s % 60]
	return "%d:%02d" % [s / 60, s % 60]
