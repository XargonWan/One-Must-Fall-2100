extends TestBase

## New-pilot flow ends on a TOURNAMENT step that starts on NO TOURNAMENT and needs an explicit
## choice; a pilot without a tournament saves as `tournament = none` and every reader copes.
## docs/design/NEW_PILOT.md

const DIR: String = "user://test_saves_none/"


func _setup() -> Array:
	var keep: Array = [TournamentRun.chr, TournamentRun.active, TournamentRun.save_dir]
	TournamentRun.save_dir = DIR
	TournamentRun.settings_path = "user://test_new_pilot_none.cfg"
	return keep


func _teardown(keep: Array) -> void:
	var d: DirAccess = DirAccess.open(DIR)
	if d != null:
		for f: String in d.get_files():
			d.remove(f)
	DirAccess.remove_absolute(DIR)
	DirAccess.remove_absolute(TournamentRun.settings_path)
	TournamentRun.settings_path = TournamentRun.SETTINGS_PATH
	TournamentRun.chr = keep[0]
	TournamentRun.active = keep[1]
	TournamentRun.save_dir = keep[2]


func test_flow_order_and_end_state() -> void:
	var s: int = NewPilotFlow.first()
	assert_eq(s, NewPilotFlow.PHOTO, "character first")
	s = NewPilotFlow.next(s)
	assert_eq(s, NewPilotFlow.NAME, "then name")
	s = NewPilotFlow.next(s)
	assert_eq(s, NewPilotFlow.DIFFICULTY)
	s = NewPilotFlow.next(s)
	assert_eq(s, NewPilotFlow.TOURNAMENT, "ends on the tournament step")
	assert_eq(NewPilotFlow.initial_selection(), NewPilotFlow.SEL_NONE, "NO TOURNAMENT selected")
	assert_eq(NewPilotFlow.tournament_index(NewPilotFlow.initial_selection()), -1)


func test_confirming_earlier_steps_commits_no_tournament() -> void:
	# the difficulty/name confirms only advance; nothing but confirm_tournament names a tournament
	assert_eq(NewPilotFlow.next(NewPilotFlow.DIFFICULTY), NewPilotFlow.TOURNAMENT)
	assert_eq(NewPilotFlow.confirm_tournament(NewPilotFlow.initial_selection(), 6).tournament, -1)


func test_selection_requires_explicit_move() -> void:
	var sel: int = NewPilotFlow.initial_selection()
	assert_eq(NewPilotFlow.entry_count(6), 7)
	sel = NewPilotFlow.move_selection(sel, 1, 6)
	assert_eq(NewPilotFlow.confirm_tournament(sel, 6).tournament, 0, "first real tournament after one step")
	sel = NewPilotFlow.move_selection(NewPilotFlow.SEL_NONE, -1, 6)
	assert_eq(NewPilotFlow.confirm_tournament(sel, 6).tournament, 5, "wraps to the last tournament")
	assert_eq(NewPilotFlow.move_selection(6, 1, 6), 0, "wraps back to NO TOURNAMENT")


func test_none_entry_is_drawable() -> void:
	var e: Dictionary = TournamentRun.none_entry()
	assert_true(bool(e.none))
	assert_eq((e.pal as PackedColorArray).size(), 40)
	assert_true(String(e.title).contains("NO TOURNAMENT"))
	assert_true(not (e.get("logo_tex") != null))


func test_pilot_without_tournament_roundtrip_and_readers() -> void:
	var keep: Array = _setup()
	TournamentRun.start_without_tournament(TournamentRun.new_pilot("TEST NONE", 2, 1))
	assert_true(TournamentRun.active)
	assert_true(not TournamentRun.has_tournament(), "no tournament")
	assert_eq(int(TournamentRun.pilot().rank), 0)
	# every reader copes
	assert_eq(TournamentRun.next_opponent(), -1)
	assert_eq(TournamentRun.enemies().size(), 0)
	assert_eq(TournamentRun.standings().size(), 0)
	assert_true(TournamentRun.plug_text().length() >= 0)
	# save file says tournament = none
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "TEST_NONE.json"))
	assert_eq(String(raw.tournament), "none")
	# load back
	var loaded: Array = TournamentRun.list_saves()
	assert_eq(loaded.size(), 1)
	var c: Dictionary = loaded[0]
	assert_eq(String(c.pilot.name), "TEST NONE")
	assert_eq(int(c.pilot.photo_id), 2)
	assert_eq(String(c.tournament), "none")
	TournamentRun.load_chr(c)
	assert_true(not TournamentRun.has_tournament())
	assert_eq(TournamentRun.next_opponent(), -1)
	_teardown(keep)


func test_old_save_keeps_its_tournament() -> void:
	var trns: Array = TournamentRun.list_tournaments()
	if trns.is_empty():
		print("     (skipped: tournament data not available)")
		return
	var keep: Array = _setup()
	TournamentRun.start_tournament(TournamentRun.new_pilot("TEST KEEP", 1, 1), trns[0])
	assert_true(TournamentRun.has_tournament())
	var c: Dictionary = TournamentRun.list_saves()[0]
	TournamentRun.load_chr(c)
	assert_true(TournamentRun.has_tournament(), "a pilot with a tournament stays in it")
	assert_eq(String(TournamentRun.pilot().trn_name), String(trns[0].filename))
	assert_true(TournamentRun.enemies().size() > 0)
	_teardown(keep)


func test_pre_none_save_with_empty_tournament_loads_as_none() -> void:
	var keep: Array = _setup()
	var p: Dictionary = TournamentRun.new_pilot("TEST EMPTY", 0, 0)
	var c: Dictionary = TournamentRun.from_slim({"version": 2, "tournament": "", "cutscene_har": 0, "pilot": {"name": "TEST EMPTY"}})
	assert_true(c.has("pilot"))
	TournamentRun.load_chr(c)
	assert_true(not TournamentRun.has_tournament())
	assert_true(p.has("name"))
	_teardown(keep)
