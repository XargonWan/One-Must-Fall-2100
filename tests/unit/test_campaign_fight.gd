extends TestBase


func _state() -> Dictionary:
	return {"name": "Test", "photo": 4, "active": "b", "seed": 31,
		"encounter": {"name": "Raider", "portrait": "pirate_f", "har_id": 2},
		"hars": [{"id": "a"}, {"id": "b", "har_id": 7, "location": "ship", "integrity": 60,
			"job": {}, "colors": [3, 5, 6], "upgrades": {"armor": 2, "leg_speed": 1}}]}


func test_campaign_override() -> void:
	var state: Dictionary = _state()
	var original: Dictionary = state.duplicate(true)
	assert_true(CampaignFight.prepare(state, 3))
	assert_eq(MatchSetup.har_ids, [7, 2])
	assert_eq(MatchSetup.mode, MatchSetup.MODE_VS_CPU)
	assert_eq(MatchSetup.ai_difficulty, 3)
	assert_eq(MatchSetup.settings.rounds, 0)
	assert_true(MatchSetup.settings.tournament)
	assert_eq(MatchSetup.pilot(0).photo_id, 4)
	assert_eq(MatchSetup.pilot(0).colors, [3, 5, 6])
	assert_eq(MatchSetup.pilot(0).armor, 2)
	assert_eq(MatchSetup.pilot(0).leg_speed, 1)
	assert_eq(MatchSetup.pilot(0).get("starting_hp_percent"), 60)
	assert_eq(MatchSetup.pilot(1).name, "Raider")
	assert_eq(MatchSetup.pilot(1).portrait, "pirate_f")
	assert_eq(state, original)
	CampaignFight.clear()
	assert_true(not CampaignFight.active and not MatchSetup.start_fight)
	assert_true(MatchSetup.settings.is_empty() and MatchSetup.override_pilots.is_empty())


func test_unavailable_har() -> void:
	for change: Dictionary in [{"location": "earth"}, {"job": {"end": 20}}, {"integrity": 0}]:
		var state: Dictionary = _state()
		state.hars[1].merge(change, true)
		assert_true(not CampaignFight.prepare(state, 1))


func test_structural_damage() -> void:
	assert_eq(CampaignFight.damage(100, 100, true), 0)
	assert_eq(CampaignFight.damage(50, 100, true), 15)
	assert_eq(CampaignFight.damage(-10, 100, false), 100)
	assert_true(CampaignFight.damage(100, 100, false) > 0, "forfeit")


func test_encounter_portraits() -> void:
	for slug: String in ["pirate_m", "pirate_f", "WAR_pilot", "gltiched"]:
		assert_true(CampaignFight.portrait(slug) != null, slug)


func test_duel_outcomes() -> void:
	var af := OriginalData.load_af(0)
	if af == null:
		return # no original data in CI
	var state := _state()
	state.hars[1].har_id = 0
	state.hars[1].integrity = 81
	state.encounter.har_id = 0
	assert_true(CampaignFight.prepare(state, 1))
	var sim := MatchSim.new([af, af], MatchSetup.har_ids, MatchSetup.override_pilots, 1, MatchSetup.settings)
	assert_eq(sim.rounds, 1)
	var expected := roundi(sim.hars[0].health_max * 0.81)
	assert_eq(sim.hars[0].health, expected)
	assert_eq(sim.hars[1].health, sim.hars[1].health_max)
	assert_eq(CampaignFight.outcome(sim), {"won": false, "damage": 10}, "early forfeit")
	sim.over = true
	sim.winner = 0
	assert_eq(CampaignFight.outcome(sim), {"won": true, "damage": 0}, "KO before end animation")
	sim.winner = 1
	sim.hars[0].health = -1
	assert_eq(CampaignFight.outcome(sim), {"won": false, "damage": 100}, "defeat")
	CampaignFight.clear()
