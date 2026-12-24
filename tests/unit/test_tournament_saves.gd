extends TestBase

## Slim tournament saves (docs/design/SAVES.md): save -> load reproduces the exact in-memory state,
## the file holds no static text, and old fat saves migrate. Needs the original TRN files (git-ignored).

const DIR: String = "user://test_saves_slim/"


func _setup() -> Array:
	var keep: Array = [TournamentRun.chr, TournamentRun.active, TournamentRun.save_dir]
	TournamentRun.save_dir = DIR
	TournamentRun.settings_path = "user://test_tournament_saves.cfg"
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


static func _state(c: Dictionary) -> String:
	var d: Dictionary = c.duplicate(true)
	d.erase("tournament")
	d.erase("cutscene_har")
	return JSON.stringify(d, "", true)


func _play(n: int) -> void:
	for i: int in n:
		var opp: int = TournamentRun.next_opponent()
		if opp < 0:
			break
		TournamentRun.prepare_fight(opp)
		TournamentRun.record_result(0 if i % 3 != 2 else 1, [120, 0], [200, 200], [3, 1], [5, 4])


func test_slim_roundtrip_every_tournament() -> void:
	var trns: Array = TournamentRun.list_tournaments()
	if trns.is_empty():
		print("     (skipped: original TRN data not available)")
		return
	var keep: Array = _setup()
	var raw: Dictionary = TrnFormats.load_trn(OriginalData.find("NORTH_AM.TRN"))
	for t: Dictionary in trns + [raw]:
		TournamentRun.start_tournament(TournamentRun.new_pilot("TEST SLIM", 1, 1), t)
		_play(5)
		TournamentRun.save()
		var before: String = _state(TournamentRun.chr)
		var path: String = DIR + "TEST_SLIM.json"
		var txt: String = FileAccess.get_file_as_string(path)
		var raw_save: Dictionary = JSON.parse_string(txt)
		assert_eq(int(raw_save.version), TournamentRun.SAVE_VERSION, "version " + String(t.filename))
		for k: String in ["end_texts", "cutscene_text", "bk_name", "rank_to_index", "winnings_multiplier", "quotes", "trn_desc", "trn_image"]:
			assert_eq(txt.contains("\"%s\"" % k), false, "%s not saved (%s)" % [k, t.filename])
		for e: Dictionary in raw_save.enemies:
			assert_eq(e.has("name") or e.has("quotes"), false, "no static enemy data")
		TournamentRun.chr = {}
		TournamentRun.active = false
		TournamentRun.load_chr(TournamentRun._read(path))
		assert_eq(_state(TournamentRun.chr), before, "same state after load " + String(t.filename))
		# deterministic continuation: the next result is identical
		_play(2)
	_teardown(keep)


func test_old_fat_save_migrates() -> void:
	var trns: Array = TournamentRun.list_tournaments()
	if trns.is_empty():
		print("     (skipped: original TRN data not available)")
		return
	var keep: Array = _setup()
	TournamentRun.start_tournament(TournamentRun.new_pilot("TEST FAT", 2, 0), trns[0])
	_play(4)
	var before: String = _state(TournamentRun.chr)
	# old format = the whole in-memory dict without version/tournament/cutscene_har
	var fat: Dictionary = TournamentRun.chr.duplicate(true)
	fat.erase("tournament")
	fat.erase("cutscene_har")
	var path: String = DIR + "TEST_FAT.json"
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(fat))
	f.close()
	var fat_size: int = FileAccess.get_file_as_string(path).length()
	TournamentRun.chr = {}
	TournamentRun.load_chr(TournamentRun._read(path))
	assert_eq(_state(TournamentRun.chr), before, "fat save loads to the same state")
	TournamentRun.save()
	var txt: String = FileAccess.get_file_as_string(path)
	assert_eq(txt.contains("\"version\""), true, "next save is slim")
	assert_eq(txt.length() < fat_size / 2, true, "slim smaller (%d vs %d)" % [txt.length(), fat_size])
	_teardown(keep)
