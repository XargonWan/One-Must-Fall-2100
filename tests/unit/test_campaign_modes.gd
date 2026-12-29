## Arcade progression (ArcadeRun), tournament economy / TRN / PIC parsing / CHR rules (TournamentRun).
## Data-dependent parts skip without the original *.TRN / *.PIC files (CI).
extends TestBase

const Prefight = preload("res://src/modes/prefight_lines.gd")


func test_arcade_opponents_then_final() -> void:
	ArcadeRun.start(42)
	MatchSetup.pilot_ids = [3, 0]
	var seen: Dictionary = {}
	for fight: int in 9:
		ArcadeRun.pick_opponent()
		var opp: int = MatchSetup.pilot_ids[1]
		assert_eq(opp != 3 and opp < 10, true, "opponent is another regular pilot")
		assert_eq(seen.has(opp), false, "never the same opponent twice (%d)" % opp)
		seen[opp] = true
		ArcadeRun.record_result(0, 80)
		assert_eq(ArcadeRun.player_won_last(), true, "won")
	ArcadeRun.pick_opponent()
	assert_eq(MatchSetup.pilot_ids[1], ArcadeRun.FINAL_PILOT, "final placeholder (Jester) after the other nine")
	assert_eq(MatchSetup.har_ids[1], MatchSetup.HAR_NOVA, "on Nova")
	assert_eq(ArcadeRun.game_won(), false, "not yet won")
	ArcadeRun.record_result(1, 10)
	assert_eq(ArcadeRun.player_won_last(), false, "lost to Kreissack")
	ArcadeRun.continue_after_loss()
	ArcadeRun.record_result(0, 50)
	assert_eq(ArcadeRun.game_won(), true, "game won after 10 victories")
	ArcadeRun.stop()


## Whole ladder for every selectable player pilot (originals AND OMF:2100 pilots): each stage has a valid
## pilot, HAR, VS portrait and a prefight line; the loop ends (the old picker spun forever for a player
## pilot outside 0..9 after the 10th win = the "freeze after the newsroom" bug).
func test_arcade_full_ladder_never_stalls() -> void:
	var roster: Array[int] = MatchSetup.roster()
	assert_eq(MatchSetup.is_valid_pilot(ArcadeRun.FINAL_PILOT), true, "final-stage pilot exists")
	assert_eq(MatchSetup.roster().has(ArcadeRun.FINAL_PILOT), false, "placeholder not selectable")
	for own: int in roster:
		ArcadeRun.start(7 + own)
		MatchSetup.pilot_ids = [own, 0]
		var seen: Dictionary = {}
		var stages: int = 0
		while not ArcadeRun.game_won() and stages < 20:
			ArcadeRun.pick_opponent()
			stages += 1
			var opp: int = MatchSetup.pilot_ids[1]
			var tag: String = "own %d stage %d opp %d" % [own, stages, opp]
			assert_eq(opp != own and MatchSetup.is_valid_pilot(opp), true, "valid opponent: " + tag)
			assert_eq(seen.has(opp), false, "no repeat: " + tag)
			seen[opp] = true
			assert_eq(MatchSetup.har_ids[1] >= 0 and MatchSetup.har_ids[1] <= MatchSetup.HAR_NOVA, true, "HAR: " + tag)
			assert_eq(PilotPortraits.by_slug(MatchSetup.portrait_slug(opp), "vs") != null, true, "VS portrait: " + tag)
			var lines: Array = Prefight.for_pilots(own, opp, 1)
			assert_eq(String(lines[0]) != "" and String(lines[1]) != "", true, "prefight line: " + tag)
			ArcadeRun.record_result(0, 50)
		assert_eq(ArcadeRun.game_won(), true, "ladder finished for own %d" % own)
		assert_eq(stages == (10 if own >= 10 else 9) + 1, true, "stage count own %d: %d" % [own, stages])
		assert_eq(MatchSetup.pilot_ids[1], ArcadeRun.FINAL_PILOT, "last stage is the placeholder")
		assert_eq(MatchSetup.har_ids[1], MatchSetup.HAR_NOVA, "on Nova")
	ArcadeRun.stop()
	var l: Array = Prefight.for_pilots(0, ArcadeRun.FINAL_PILOT, 3)
	assert_eq(String(l[1]), "Don't mind me, I am a placeholder... For now!", "Jester placeholder line")


func test_newsroom_capitalization() -> void:
	assert_eq(OmfLanguage.capitalize_fixup("crystal wins.  she is good"), "Crystal wins.  She is good", "first + after double space")


func test_economy_prices() -> void:
	var p: Dictionary = TrnFormats.new_pilot()
	p.har_id = 0
	p.power = 0
	p.money = 2000
	assert_eq(HarEconomy.upgrade_price(p, HarEconomy.ARM_POWER), 760, "jaguar arm power L1 = 380*1*2")
	HarEconomy.buy(p, HarEconomy.ARM_POWER)
	assert_eq(p.money, 1240, "paid")
	assert_eq(HarEconomy.upgrade_price(p, HarEconomy.ARM_POWER), 2280, "L2 = 380*3*2")
	HarEconomy.sell(p, HarEconomy.ARM_POWER)
	assert_eq(p.money, 1240 + 532, "sold for 70%")
	assert_eq(HarEconomy.calculate_trade_value(p), 17000, "85% of 20000")
	assert_eq(HarEconomy.training_price(p, "power"), 50, "training level 1")
	p.armor = 5
	assert_eq(HarEconomy.can_buy(p, HarEconomy.ARMOR), false, "jaguar armor max 5")
	assert_eq(HarEconomy.calculate_repair_cost(p, 0), 0, "no damage no cost")


func test_tournament_from_trn() -> void:
	var path: String = OriginalData.find("NORTH_AM.TRN")
	if path.is_empty():
		print("     (skipped: NORTH_AM.TRN not available)")
		return
	var trn: Dictionary = TrnFormats.load_trn(path)
	assert_eq(int(trn.enemy_count), 14, "14 enemies")
	assert_eq(int(trn.registration_fee), 1500, "fee")
	var pic: Array = TrnFormats.load_pic(OriginalData.find(String(trn.pic_file).to_upper()))
	assert_eq(pic.size(), 14, "one photo per enemy")
	TournamentRun.settings_path = "user://test_tournament.cfg"
	var p: Dictionary = TournamentRun.new_pilot("TESTPILOT", 0, 0)
	TournamentRun.start_tournament(p, trn)
	var tp: Dictionary = TournamentRun.pilot()
	assert_eq(int(tp.money), 500, "2000 - 1500 fee")
	assert_eq(int(tp.rank), int(tp.enemies_ex_unranked) + 1, "starts last")
	var ranks: Dictionary = {}
	for e: Dictionary in TournamentRun.enemies():
		if int(e.rank) > 0:
			ranks[int(e.rank)] = true
	assert_eq(ranks.size(), int(tp.enemies_ex_unranked), "unique ranks")
	var start_rank: int = int(tp.rank)
	var opp: int = TournamentRun.next_opponent()
	assert_eq(int(TournamentRun.enemies()[opp].rank), start_rank - 1, "next opponent is one rank up")
	TournamentRun.prepare_fight(opp)
	TournamentRun.record_result(0, [100, 0], [200, 200], [0, 0], [0, 0])
	assert_eq(int(TournamentRun.pilot().rank), start_rank - 1, "win moves up one rank")
	assert_eq(int(TournamentRun.pilot().wins), 1, "win counted")
	assert_eq(int(TournamentRun.fight.winnings) > 0, true, "winnings paid (%d)" % int(TournamentRun.fight.winnings))
	ranks.clear()
	for e: Dictionary in TournamentRun.enemies():
		if int(e.rank) > 0:
			assert_eq(int(e.rank) != int(TournamentRun.pilot().rank), true, "no enemy shares the player's rank")
	# save / load roundtrip
	var name: String = String(TournamentRun.pilot().name)
	var money: int = int(TournamentRun.pilot().money)
	TournamentRun.active = false
	TournamentRun.chr = {}
	assert_eq(TournamentRun.load_last(), true, "last pilot reloads")
	assert_eq(String(TournamentRun.pilot().name), name, "name")
	assert_eq(int(TournamentRun.pilot().money), money, "money")
	assert_eq(TournamentRun.pilot().money is int, true, "ints stay ints")
	TournamentRun.delete_save(name)
	DirAccess.remove_absolute(TournamentRun.settings_path)
	TournamentRun.settings_path = TournamentRun.SETTINGS_PATH
	TournamentRun.leave()


func test_tournament_fight_uses_tournament_formulas() -> void:
	var af0: AfFile = OriginalData.load_af(0)
	if af0 == null:
		print("     (skipped: FIGHTR0.AF not available)")
		return
	var weak: Dictionary = TrnFormats.new_pilot()
	var strong: Dictionary = TrnFormats.new_pilot()
	for k: String in ["power", "agility", "endurance_level"]:
		weak[k] = 5
		strong[k] = 5
	strong.armor = 5
	strong.stun_resistance = 5
	var sim: MatchSim = MatchSim.new([af0, af0], [0, 0], [weak, strong], 3, {"tournament": true, "rounds": 0})
	assert_eq(sim.hars[0].tournament, true, "tournament flag reaches the HAR")
	assert_eq(sim.hars[1].endurance_max > sim.hars[0].endurance_max, true, "stun resistance raises the stun cap")
	var normal: MatchSim = MatchSim.new([af0, af0], [0, 0], [weak, weak], 3)
	assert_eq(sim.hars[0].health_max > normal.hars[0].health_max, true, "tournament HP multiplier 1.5 vs 1.1")
