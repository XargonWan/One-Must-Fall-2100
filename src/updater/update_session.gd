## Session state of the updater (docs/design/UPDATER.md, "Startup rules"): static, so it survives the main
## menu scene being freed and rebuilt on every return from a fight/hangar/settings. Pure rules, no nodes.
##  - the automatic startup check runs ONLY for the first main menu of the process (`begin_startup`);
##  - never more often than RATE_LIMIT_S (last check time persisted in user://update_state.cfg, not in pilot saves);
##  - an AVAILABLE version that was already shown (LATER or not) is not auto-shown again this session;
##  - a manual check (CONFIGURATION > CHECK FOR UPDATE) ignores all of this.
class_name UpdateSession
extends RefCounted

const RATE_LIMIT_S: int = 1800
const STATE_PATH: String = "user://update_state.cfg"

## True once the startup check decision was taken (run or rate-limited) in this process.
static var startup_done: bool = false
## Versions already shown on the update screen this session (dismissed with LATER/CLOSE or simply seen).
static var seen_versions: Array[String] = []
static var last_check_unix: int = -1 ## -1 = not loaded yet
static var path: String = STATE_PATH ## tests redirect it
## Counts automatic startup checks started in this process (evidence for tests).
static var auto_checks_started: int = 0


## Forget the in-memory session (tests; the persisted file is untouched).
static func reset() -> void:
	startup_done = false
	seen_versions = []
	last_check_unix = -1
	auto_checks_started = 0
	path = STATE_PATH


static func last_check() -> int:
	if last_check_unix < 0:
		last_check_unix = 0
		var cfg: ConfigFile = ConfigFile.new()
		if cfg.load(path) == OK:
			last_check_unix = int(cfg.get_value("updater", "last_check_unix", 0))
	return last_check_unix


## Pure window rule: a check is allowed when none ran yet, the clock went backwards, or RATE_LIMIT_S passed.
static func window_open(now: int, last: int) -> bool:
	return last <= 0 or now < last or now - last >= RATE_LIMIT_S


## Called by the first main menu of the process (and by every later one, which gets false). True = run the
## automatic startup check now. Records the check time on success.
static func begin_startup(now: int, ignore_rate_limit: bool = false) -> bool:
	if startup_done:
		return false
	startup_done = true
	if not ignore_rate_limit and pending_version() == "" and not window_open(now, last_check()):
		return false
	record_check(now)
	auto_checks_started += 1
	return true


## Any check that really hit the network (startup or manual) refreshes the persisted time.
static func record_check(now: int) -> void:
	last_check_unix = now
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(path) # keep unknown keys
	cfg.set_value("updater", "last_check_unix", now)
	cfg.save(path)


static func should_show_available(version: String) -> bool:
	return not seen_versions.has(version)


static func mark_shown(version: String) -> void:
	if version != "" and not seen_versions.has(version):
		seen_versions.append(version)


## An update that was found but not installed stays pending across restarts: the next start checks again
## regardless of the rate limit, so declining or cancelling never means "never offered again".
static func pending_version() -> String:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(path) != OK:
		return ""
	return str(cfg.get_value("updater", "pending_version", ""))


static func set_pending(version: String) -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(path)
	cfg.set_value("updater", "pending_version", version)
	cfg.save(path)
