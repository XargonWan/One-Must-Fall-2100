extends TestBase

## Tournament rosters: Imani champions the Desert Storm Championship and climbs the circuit, Akari
## is a mid-rank pilot of Nara Open and Katushai, every opponent is valid (docs/design/TOURNAMENT_ROSTER.md).
## The built-table checks need the original TRN files (git-ignored) and are skipped without them.

## Original TRN pilots the owner has not drawn yet (no art_source/portraits file).
const NO_ART: PackedStringArray = ["Veronica"]


func _ranked(t: Dictionary) -> Array:
	return (t.enemies as Array).filter(func(e: Dictionary) -> bool: return int(e.secret) == 0)


func _total(e: Dictionary) -> int:
	return int(e.power) + int(e.agility) + int(e.endurance_level)


func _find(t: Dictionary, n: String) -> int:
	for i: int in (t.enemies as Array).size():
		if String(t.enemies[i].name) == n:
			return i
	return -1


func _by_id(built: Array, id: String) -> Dictionary:
	for t: Dictionary in built:
		if String(t.circuit.id) == id:
			return t
	return {}


func test_circuit_data_declares_identities_and_edits() -> void:
	var c: Dictionary = TournamentRun.circuit()
	for n: String in ["Imani", "Akari"]:
		var id: Dictionary = c.identity[n]
		assert_eq(int(id.har_id) >= 0 and int(id.har_id) < 11, true, n + " HAR")
		assert_eq((id.colors as Array).size(), 3, n + " colours")
	var has_akari: Array = []
	for ct: Dictionary in c.tournaments:
		for ed: Dictionary in ct.get("edits", []):
			if String(ed.name) == "Akari":
				has_akari.append(String(ct.id))
	assert_eq(has_akari, ["nara_open", "katushai_challenge"], "Akari edits: Nara Open and Katushai only")


func test_akari_and_jacob_have_pilot_data_lines_and_portraits() -> void:
	var found: Dictionary = {}
	for e: Dictionary in MatchSetup.extra_pilots():
		if String(e.name) == "Akari":
			found = e
	assert_eq(found.is_empty(), false, "Akari in omf2100_pilots.json")
	assert_eq(int(found.id), 26, "Akari id")
	assert_eq(MatchSetup.roster().has(26), false, "Akari is an opponent, not melee roster")
	assert_eq(load("res://src/modes/prefight_lines.gd").data().pilots.has("akari"), true, "Akari pre-fight lines")
	for s: String in ["akari", "jacob"]:
		assert_eq(ResourceLoader.exists("res://assets/pilots/portraits/%s_vs.png" % s), true, s + " vs portrait")


func test_every_built_tournament_is_valid() -> void:
	var built: Array = TournamentRun.list_tournaments()
	if built.is_empty():
		return
	for t: Dictionary in built:
		var seen: Dictionary = {}
		for e: Dictionary in t.enemies:
			var n: String = String(e.name)
			assert_eq(seen.has(n), false, "%s: %s appears once" % [t.title, n])
			seen[n] = true
			var har: int = int(e.har_id)
			assert_eq((har >= 0 and har < 11) or har == 255, true, "%s: %s HAR" % [t.title, n])
			assert_eq(_total(e) > 0, true, "%s: %s has stats" % [t.title, n])
			if int(e.secret) == 0 and not (n in NO_ART):
				assert_eq(PilotPortraits.for_tournament(e, false) != null, true, "%s: %s portrait" % [t.title, n])
		assert_eq(_ranked(t).size(), int(t.circuit.competitors), "ranked count " + String(t.title))


func test_imani_champions_the_desert_and_climbs_the_circuit() -> void:
	var built: Array = TournamentRun.list_tournaments()
	if built.is_empty():
		return
	var desert: Dictionary = _by_id(built, "desert_storm")
	var champ: Dictionary = _ranked(desert)[0]
	assert_eq(String(champ.name), "Imani", "Imani is rank 1 of the Desert Storm Championship")
	for e: Dictionary in _ranked(desert):
		if e != champ:
			assert_eq(_total(champ) > _total(e), true, "Imani out-stats %s in the desert" % e.name)
	# Nara Open champion also has the highest total
	var nara: Dictionary = _by_id(built, "nara_open")
	for e: Dictionary in _ranked(nara):
		assert_eq(_total(_ranked(nara)[0]) >= _total(e), true, "Nara champion total vs " + String(e.name))
	assert_eq(_find(nara, "Imani"), -1, "the desert champion does not fight in the lower Nara Open")
	var prev: int = _total(champ)
	for id: String in ["las_vegas_royale", "katushai_challenge", "war_invitational", "world_championship"]:
		var t: Dictionary = _by_id(built, id)
		var i: int = _find(t, "Imani")
		assert_eq(i >= 0, true, "Imani is in " + id)
		assert_eq(int(t.enemies[i].secret), 0, "Imani is a ranked opponent in " + id)
		assert_eq(int(t.enemies[i].har_id), 8, "Imani flies her Gargoyle in " + id)
		assert_eq(_total(t.enemies[i]) >= prev, true, "Imani's stats do not drop in " + id)
		prev = _total(t.enemies[i])
		assert_eq(i > 0, true, "Imani is not the champion of " + id)


func test_akari_is_a_mid_rank_pilot_of_nara_and_katushai() -> void:
	var built: Array = TournamentRun.list_tournaments()
	if built.is_empty():
		return
	for id: String in ["nara_open", "katushai_challenge"]:
		var t: Dictionary = _by_id(built, id)
		var i: int = _find(t, "Akari")
		assert_eq(i >= 0, true, "Akari is in " + id)
		var n: int = _ranked(t).size()
		assert_eq(int(t.enemies[i].secret), 0, "Akari is ranked in " + id)
		assert_eq(i > 0 and i < n - 1, true, "Akari is mid-rank in %s (index %d of %d)" % [id, i, n])
		assert_eq(int(t.enemies[i].har_id), 3, "Akari HAR in " + id)
	for id: String in ["desert_storm", "las_vegas_royale", "war_invitational", "world_championship"]:
		assert_eq(_find(_by_id(built, id), "Akari"), -1, "Akari is not in " + id)
