## Pure view-model helpers for the update screen (scenes/ui/update_screen.gd): button sets per state,
## texts, release-notes excerpt, focus navigation and fake data for the dev flags. No nodes, no drawing.
class_name UpdateView
extends RefCounted

const S = UpdateProgress.S

## Button ids.
const B_UPDATE: String = "update"
const B_LATER: String = "later"
const B_CANCEL: String = "cancel"
const B_RETRY: String = "retry"
const B_CLOSE: String = "close"
const B_INSTALL: String = "install"

const STATE_NAMES: Dictionary = {
	"checking": S.CHECKING, "uptodate": S.UP_TO_DATE, "available": S.AVAILABLE, "downloading": S.DOWNLOADING,
	"verifying": S.VERIFYING, "installing": S.INSTALLING, "error": S.ERROR, "cancelled": S.CANCELLED, "local": S.DISABLED_LOCAL,
}


## Buttons per state as [[id, label], ...] in focus order (first = default focus). `ready` = the file is
## downloaded and waiting for the install decision (updater READY/COUNTDOWN).
static func buttons(state: int, ready: bool = false) -> Array:
	if ready:
		return [[B_INSTALL, "INSTALL NOW"], [B_LATER, "LATER"]]
	match state:
		S.AVAILABLE:
			return [[B_UPDATE, "UPDATE NOW"], [B_LATER, "LATER"]]
		S.DOWNLOADING:
			return [[B_CANCEL, "CANCEL"]]
		S.ERROR, S.CANCELLED:
			return [[B_RETRY, "RETRY"], [B_CLOSE, "CLOSE"]]
		S.VERIFYING, S.INSTALLING:
			return []
	return [[B_CLOSE, "CLOSE"]]


## What B / ESC does in this state ("" = nothing, the step cannot be interrupted).
static func cancel_action(state: int, ready: bool = false) -> String:
	if ready:
		return B_LATER
	match state:
		S.AVAILABLE:
			return B_LATER
		S.DOWNLOADING:
			return B_CANCEL
		S.VERIFYING, S.INSTALLING:
			return ""
	return B_CLOSE


static func title(state: int, ready: bool = false) -> String:
	if ready:
		return "UPDATE READY"
	match state:
		S.CHECKING: return "CHECKING FOR UPDATES"
		S.UP_TO_DATE: return "YOU ARE UP TO DATE"
		S.AVAILABLE: return "UPDATE AVAILABLE"
		S.DOWNLOADING: return "DOWNLOADING UPDATE"
		S.VERIFYING: return "VERIFYING DOWNLOAD"
		S.INSTALLING: return "INSTALLING / RESTARTING"
		S.ERROR: return "UPDATE FAILED"
		S.CANCELLED: return "DOWNLOAD CANCELLED"
		S.DISABLED_LOCAL: return "UPDATER DISABLED IN LOCAL BUILDS"
	return "UPDATE"


## Prose under the title (normal case).
static func message(state: int, ready: bool = false) -> String:
	if ready:
		return "The update has been downloaded and checked. The game restarts to finish the installation."
	match state:
		S.CHECKING: return "Contacting the release server..."
		S.UP_TO_DATE: return "This is the latest build for your channel."
		S.AVAILABLE: return "A newer build is available."
		S.VERIFYING: return "Checking the file size and its SHA-256 checksum."
		S.INSTALLING: return "Do not close the game. It restarts by itself."
		S.CANCELLED: return "The partial file has been deleted."
		S.DISABLED_LOCAL: return "This binary was built locally, so it never updates itself. Official builds from GitHub do."
	return ""


## Friendly one-liner for the raw updater error strings.
static func error_text(raw: String) -> String:
	if raw.begins_with("check failed"):
		return "Could not reach the update server (%s). Check your connection and try again." % raw.trim_prefix("check failed ")
	if raw == "download failed":
		return "The download was interrupted. Nothing was installed."
	if raw == "verification failed":
		return "The downloaded file did not pass the checksum test and was deleted. Nothing was installed."
	return raw if raw != "" else "Something went wrong."


## Download numbers as display strings: {pct, size, speed, eta, ratio (0..1 or -1)}.
static func download_texts(p: UpdateProgress) -> Dictionary:
	var pct: float = p.percent()
	var size_s: String = UpdateProgress.format_bytes(float(p.downloaded))
	if p.total > 0:
		size_s += " / " + UpdateProgress.format_bytes(float(p.total))
	return {
		"pct": "%d%%" % int(floor(pct)) if pct >= 0.0 else "...",
		"size": size_s,
		"speed": UpdateProgress.format_speed(p.speed_bps),
		"eta": UpdateProgress.format_eta(p.eta_seconds()),
		"ratio": pct / 100.0 if pct >= 0.0 else -1.0,
	}


## Markdown-light release notes to plain lines: drops headings marks, bold, links, bullets; capped.
static func notes_excerpt(notes: String, max_lines: int = 6, max_chars: int = 400) -> String:
	var out: PackedStringArray = []
	var used: int = 0
	for raw: String in notes.replace("\r", "").split("\n"):
		var l: String = raw.strip_edges()
		while l.begins_with("#"):
			l = l.substr(1)
		l = l.strip_edges().replace("**", "").replace("`", "")
		if l.begins_with("- ") or l.begins_with("* "):
			l = "- " + l.substr(2)
		var rx: RegEx = RegEx.create_from_string("\\[([^\\]]*)\\]\\([^)]*\\)")
		l = rx.sub(l, "$1", true)
		if l.is_empty():
			continue
		if out.size() >= max_lines or used + l.length() > max_chars:
			out.append("...")
			break
		out.append(l)
		used += l.length()
	return "\n".join(out)


## Focus movement over `count` buttons (wraps): dir -1 / +1.
static func nav(focus: int, count: int, dir: int) -> int:
	if count <= 0:
		return 0
	return posmod(focus + dir, count)


## Fake progress for `--update-screen=<state> [--progress=0.42]` (no network).
static func fake(state_name: String, ratio: float = 0.42) -> UpdateProgress:
	var p: UpdateProgress = UpdateProgress.new()
	var st: int = int(STATE_NAMES.get(state_name, S.CHECKING))
	p.set_available("0.4.0-alpha.41", "0.4.0-alpha.57", "rolling", 41943040,
			"## What's new\n- **Update screen** with a progress bar\n- Pilot portraits fill every frame\n- Fixed the crowd chant dropping out between rounds\n- See [the changelog](https://example.invalid) for the rest")
	match st:
		S.CHECKING:
			p.begin_check()
		S.UP_TO_DATE:
			p.set_up_to_date()
		S.DOWNLOADING, S.VERIFYING, S.INSTALLING, S.ERROR, S.CANCELLED:
			p.begin_download()
			p.total = p.size_bytes
			p.downloaded = roundi(float(p.size_bytes) * clampf(ratio, 0.0, 1.0))
			p.speed_bps = 2097152.0
			match st:
				S.VERIFYING:
					p.downloaded = p.total
					p.begin_verify()
				S.INSTALLING:
					p.downloaded = p.total
					p.begin_install()
				S.ERROR:
					p.fail("download failed")
				S.CANCELLED:
					p.cancel()
		S.DISABLED_LOCAL:
			p.set_disabled_local()
	return p
