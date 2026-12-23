extends TestBase

const KINDS: PackedStringArray = ["big", "thumb", "vs", "hd", "cell"]


func test_roster_has_18_pilots_with_data_and_portraits() -> void:
	var r: Array[int] = MatchSetup.roster()
	assert_eq(r.size(), 18, "roster size (10 originals + Nick/Annabelle/Marcus/Maya + 3 synths + Imani)")
	var names: Dictionary = {}
	for pid: int in r:
		assert_eq(MatchSetup.is_valid_pilot(pid), true, "valid pilot %d" % pid)
		var info: Array = MatchSetup.pilot_info(pid)
		assert_eq(info.size(), 7, "info row %d" % pid)
		for k: int in 3:
			assert_eq(int(info[k]) >= 1 and int(info[k]) <= 20, true, "stat %d of %d in 1..20" % [k, pid])
			assert_eq(int(info[3 + k]) >= 0 and int(info[3 + k]) < 16, true, "colour %d of %d" % [k, pid])
		assert_eq(MatchSetup.pilot_name(pid) != "" and MatchSetup.pilot_name(pid) != "?", true, "name %d" % pid)
		names[MatchSetup.pilot_name(pid)] = true
		if MatchSetup.is_extra(pid):
			assert_eq(MatchSetup.pilot_bio(pid) != "", true, "bio %d" % pid)
			var prof: int = MatchSetup.ai_profile(pid)
			assert_eq(prof >= 0 and prof < AiController.PERSONALITY.size(), true, "ai profile %d" % pid)
			var har: int = MatchSetup.default_har(pid)
			assert_eq(har >= 0 and har < 10, true, "default har %d" % pid)
		for kind: String in KINDS:
			var path: String = "res://assets/pilots/portraits/%s_%s.png" % [MatchSetup.portrait_slug(pid), kind]
			assert_eq(ResourceLoader.exists(path), true, "portrait " + path)
	assert_eq(names.size(), 18, "unique names")
	for n: String in ["NICK", "ANNABELLE", "MARCUS", "MAYA", "REKKU", "ZERO", "REI", "IMANI"]:
		assert_eq(names.has(n), true, "roster has " + n)
	for n: String in ["P1", "P2", "P3", "P4", "P5", "P6"]:
		assert_eq(names.has(n), false, n + " is Tournament-only")
	assert_eq(MatchSetup.pilot_bio(15).begins_with("The first SyntH to pilot a HAR"), true, "Rekku bio")


func test_ai_uses_fallback_personality_for_new_pilots() -> void:
	var ai: AiController = AiController.new(1, 1, 15, 1234)
	var ref: AiController = AiController.new(1, 1, MatchSetup.ai_profile(15), 1234)
	assert_eq(ai.pilot, ref.pilot, "Rekku reuses its ai_profile personality")


func test_tournament_offers_six_owner_photos() -> void:
	assert_eq(PilotPortraits.player_photo_count(true), 6, "HD photo select offers P1-P6")
	assert_eq(PilotPortraits.player_photo_count(false), -1, "2D path keeps PLAYERS.PIC")
	for i: int in 6:
		assert_eq(PilotPortraits.for_tournament({"photo_id": i}, true) != null, true, "photo %d -> p%d" % [i, i + 1])
