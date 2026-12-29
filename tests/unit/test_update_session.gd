## UpdateSession: the updater's startup check runs once per process, honours the 30 min rate limit, remembers
## shown/dismissed versions; a manual check is not covered by any of it (owner bug: "every time I go back to
## the menu the updater starts").
extends TestBase

const S = preload("res://src/updater/update_session.gd")
const T0: int = 1_800_000_000


func _fresh() -> void:
	S.reset()
	S.path = "user://test_update_state.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(S.path))


func test_first_menu_triggers_second_does_not() -> void:
	_fresh()
	assert_true(S.begin_startup(T0), "first main menu of the process runs the startup check")
	assert_true(not S.begin_startup(T0 + 5), "return from a fight: no check")
	assert_true(not S.begin_startup(T0 + 3600), "return from settings an hour later: still no check")
	assert_true(not S.begin_startup(T0 + 99999), "never again in this process")
	assert_eq(S.auto_checks_started, 1, "exactly one automatic check")
	S.reset()


func test_rate_limit_window() -> void:
	assert_true(S.window_open(T0, 0), "never checked: open")
	assert_true(not S.window_open(T0 + 1799, T0), "29:59 after the last check: closed")
	assert_true(S.window_open(T0 + 1800, T0), "30:00: open")
	assert_true(S.window_open(T0 - 10, T0), "clock went backwards: open")


func test_restart_inside_window_is_skipped_and_persisted() -> void:
	_fresh()
	assert_true(S.begin_startup(T0), "first start checks")
	# app restart: in-memory state gone, the file remains
	S.startup_done = false
	S.last_check_unix = -1
	assert_true(not S.begin_startup(T0 + 600), "restart 10 min later: rate limited")
	assert_true(S.startup_done, "the decision still counts as the session's startup")
	assert_true(not S.begin_startup(T0 + 700), "and nothing later in the session")
	S.startup_done = false
	S.last_check_unix = -1
	assert_true(S.begin_startup(T0 + 1900), "restart after 31 min: checks again")
	assert_eq(S.auto_checks_started, 2, "two checks in total")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(S.path))
	S.reset()


func test_rate_limit_not_applied_to_dev_override() -> void:
	_fresh()
	S.record_check(T0)
	assert_true(S.begin_startup(T0 + 1, true), "ignore_rate_limit (dev override) still runs the first check")
	S.reset()


func test_manual_check_records_time_but_is_never_blocked() -> void:
	_fresh()
	assert_true(S.begin_startup(T0), "startup")
	# manual path = Updater.check_now -> no gate in UpdateSession at all; it only refreshes the clock
	S.record_check(T0 + 10)
	assert_eq(S.last_check(), T0 + 10, "manual check refreshes the persisted time")
	assert_true(not S.begin_startup(T0 + 20), "and does not re-arm the startup check")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(S.path))
	S.reset()


func test_available_later_not_reshown() -> void:
	_fresh()
	assert_true(S.should_show_available("0.4.0-alpha.99"), "new version is shown")
	S.mark_shown("0.4.0-alpha.99") # LATER pressed, or auto-shown once
	assert_true(not S.should_show_available("0.4.0-alpha.99"), "same version not shown again this session")
	assert_true(S.should_show_available("0.4.0-alpha.100"), "a newer version is shown")
	S.mark_shown("0.4.0-alpha.99")
	assert_eq(S.seen_versions.size(), 1, "no duplicate entries")
	S.reset()


func test_state_file_keeps_other_keys() -> void:
	_fresh()
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("other", "k", 7)
	cfg.save(S.path)
	S.record_check(T0)
	var back: ConfigFile = ConfigFile.new()
	back.load(S.path)
	assert_eq(int(back.get_value("other", "k", 0)), 7, "unrelated keys survive")
	assert_eq(int(back.get_value("updater", "last_check_unix", 0)), T0, "time stored")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(S.path))
	S.reset()


func test_pending_update_ignores_rate_limit_on_next_start() -> void:
	_fresh()
	assert_true(S.begin_startup(T0), "first start checks")
	S.set_pending("0.4.0-alpha.9")
	S.reset()
	S.path = "user://test_update_state.cfg"
	assert_true(S.begin_startup(T0 + 60), "restart inside the window: an update left uninstalled is checked again")
	S.set_pending("")
	S.reset()
	S.path = "user://test_update_state.cfg"
	assert_true(not S.begin_startup(T0 + 120), "no pending update: rate limit applies again")
	S.reset()
