extends TestBase

## Every circuit tournament loads its full opponent list and the SIM standings list exposes all
## of them plus the player. Needs the original TRN files (git-ignored); skipped without them.
func test_every_tournament_standings_lists_all_competitors() -> void:
	var built: Array = TournamentRun.list_tournaments()
	if built.is_empty():
		return
	var saved: Dictionary = TournamentRun.chr
	var was_active: bool = TournamentRun.active
	TournamentRun.settings_path = "user://test_tournament.cfg"
	for t: Dictionary in built:
		var n: int = int(t.circuit.competitors)
		var ranked: int = (t.enemies as Array).filter(func(e: Dictionary) -> bool: return int(e.secret) == 0).size()
		assert_eq(ranked, n, "opponents loaded " + String(t.title))
		TournamentRun.start_tournament(TournamentRun.new_pilot("TEST STANDINGS", 0, 0), t)
		var st: Array = TournamentRun.standings()
		assert_eq(st.size(), n + 1, "standings size " + String(t.title))
		var ranks: Array = st.map(func(s: Dictionary) -> int: return int(s.rank))
		assert_eq(ranks, range(1, n + 2), "ranks 1..N+1 " + String(t.title))
		assert_eq(st.filter(func(s: Dictionary) -> bool: return bool(s.player)).size(), 1, "one player row " + String(t.title))
		TournamentRun.delete_save("TEST STANDINGS")
	TournamentRun.chr = saved
	TournamentRun.active = was_active
	DirAccess.remove_absolute(TournamentRun.settings_path)
	TournamentRun.settings_path = TournamentRun.SETTINGS_PATH
