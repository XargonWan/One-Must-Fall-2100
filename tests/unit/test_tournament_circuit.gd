extends TestBase

const ORDER: PackedStringArray = ["Nara Open", "Desert Storm Championship", "Las Vegas Royale",
	"Katushai Challenge", "WAR Invitational", "World Championship"]


func test_circuit_data_has_six_tournaments_in_order() -> void:
	var ts: Array = TournamentRun.circuit().get("tournaments", [])
	assert_eq(ts.size(), 6, "six tournaments")
	var prev_fee: int = -1
	for i: int in mini(ts.size(), ORDER.size()):
		var t: Dictionary = ts[i]
		assert_eq(String(t.name), ORDER[i], "order %d" % i)
		assert_eq(int(t.fee) > prev_fee, true, "fee grows at %s" % t.name)
		prev_fee = int(t.fee)
		assert_eq(int(t.competitors) > 0, true, "competitors " + String(t.name))
		assert_eq(int(t.difficulty), i + 1, "difficulty " + String(t.name))
		assert_eq(String(t.difficulty_label) != "" and String(t.winnings) != "", true, "labels " + String(t.name))
		assert_eq(String(t.trn) in TournamentRun.TRN_FILES, true, "base TRN " + String(t.name))
		if String(t.logo) != "":
			assert_eq(ResourceLoader.exists(String(t.logo)), true, "logo " + String(t.logo))
		else:
			assert_eq(String(t.id), "war_invitational", "only WAR uses the original logo fallback")
		if t.opponents is Array:
			var listed: Dictionary = {}
			for o: Dictionary in t.opponents:
				listed[String(o.get("as", o.name))] = true
			var added: int = 0 # OMF:2100 pilots inserted by `edits` (template = new opponent)
			for ed: Dictionary in t.get("edits", []):
				if ed.has("template") and not listed.has(String(ed.name)):
					added += 1
			assert_eq((t.opponents as Array).size() + added, int(t.competitors), "opponent list " + String(t.name))
	assert_eq(int(ts[0].fee), 0, "Nara Open is free")


## Needs the original TRN files (git-ignored); skipped without them.
func test_built_tournaments_match_data() -> void:
	var built: Array = TournamentRun.list_tournaments()
	if built.is_empty():
		return
	assert_eq(built.size(), 6, "six built tournaments")
	for t: Dictionary in built:
		var ranked: int = 0
		for e: Dictionary in t.enemies:
			assert_eq(String(e.name) != "Dr. Lynn Yarr", true, "Lynn is not an opponent in " + String(t.title))
			if int(e.secret) == 0:
				ranked += 1
		assert_eq(ranked, int(t.circuit.competitors), "ranked competitors " + String(t.title))
		assert_eq(int(t.registration_fee), int(t.circuit.fee), "fee " + String(t.title))
	var desert_names: Array = (built[1].enemies as Array).map(func(e: Dictionary) -> String: return String(e.name))
	assert_eq("Imani" in desert_names, true, "Imani fights in the Desert Storm Championship")
	for mood: String in ["happy", "neutral", "unimpressed"]:
		assert_eq(ResourceLoader.exists("res://assets/tournament/lynn/lynn_%s.png" % mood), true, "Lynn " + mood)
	assert_eq(TournamentRun.mechanic_mood(TournamentRun.PLUG_WIN_BIG), "happy", "big win")
	assert_eq(TournamentRun.mechanic_mood(TournamentRun.PLUG_WIN), "neutral", "narrow win")
	assert_eq(TournamentRun.mechanic_mood(TournamentRun.PLUG_LOSE), "unimpressed", "loss")
