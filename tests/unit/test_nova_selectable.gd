extends TestBase
## Nova is a normal, selectable 11th HAR (HD melee grid 6 + 5, shop, hangar, all modes).

const A = preload("res://src/simulation/arena_const.gd")


func test_nova_is_in_the_har_roster() -> void:
	assert_eq(MatchSetup.HAR_NAMES.size(), 11, "11 HAR names")
	assert_eq(MatchSetup.HAR_NAMES[MatchSetup.HAR_NOVA], "NOVA", "Nova name at its id")
	assert_eq(HarEconomy.HAR_PRICES.size(), 11, "11 HAR prices")
	assert_eq(HarEconomy.HAR_PRICES[MatchSetup.HAR_NOVA] > 0, true, "Nova has a price")


func test_every_har_cell_is_reachable_on_the_hd_grid() -> void:
	var n: int = MatchSetup.HAR_NAMES.size()
	var seen: Dictionary = {}
	var i: int = 0
	for k: int in n:
		seen[i] = true
		i = MatchSetup.grid_move(i, n, MatchSetup.HAR_COLS, A.ACT_RIGHT)
	assert_eq(seen.size(), n, "right walks all 11 cells")
	assert_eq(i, 0, "wraps back to the first cell")
	assert_eq(MatchSetup.grid_move(0, n, MatchSetup.HAR_COLS, A.ACT_LEFT), MatchSetup.HAR_NOVA, "left from the first = Nova")
	# Nova sits on the short second row: up reaches Chronos' column neighbour, down from col 5 clamps to it
	assert_eq(MatchSetup.grid_move(MatchSetup.HAR_NOVA, n, MatchSetup.HAR_COLS, A.ACT_UP), 4, "up from Nova")
	assert_eq(MatchSetup.grid_move(5, n, MatchSetup.HAR_COLS, A.ACT_DOWN), MatchSetup.HAR_NOVA, "down from the 6th column")
	assert_eq(MatchSetup.grid_move(MatchSetup.HAR_NOVA, n, MatchSetup.HAR_COLS, A.ACT_DOWN), MatchSetup.HAR_NOVA, "down stops")


func test_arcade_opponent_rules_keep_nova_for_kreissack() -> void:
	# original melee.c: random opponent HARs are 0..9; Nova only as Kreissack's final HAR
	ArcadeRun.start(7)
	MatchSetup.pilot_ids = [0, 1]
	for k: int in 200:
		ArcadeRun.pick_opponent()
		assert_eq(MatchSetup.har_ids[1] != MatchSetup.HAR_NOVA, true, "random opponent is not Nova")
	ArcadeRun.sp_wins[0] = ArcadeRun.ALL_BUT_KREISSACK ^ (2 << 0)
	ArcadeRun.pick_opponent()
	assert_eq(MatchSetup.pilot_ids[1], MatchSetup.PILOT_KREISSACK, "final opponent Kreissack")
	assert_eq(MatchSetup.har_ids[1], MatchSetup.HAR_NOVA, "on Nova")
	ArcadeRun.stop()
