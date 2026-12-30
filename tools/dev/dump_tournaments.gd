extends SceneTree
## Dev: prints every built tournament (ordered opponents, HAR, stats, secret flag).
func _init() -> void:
	for t: Dictionary in TournamentRun.list_tournaments():
		print("== %s (%s) enemies=%d" % [t.title, t.circuit.trn, (t.enemies as Array).size()])
		var i: int = 0
		for e: Dictionary in t.enemies:
			i += 1
			print("  %2d %-12s har=%3d pow=%2d agi=%2d end=%2d tot=%2d secret=%d money=%d" % [i, e.name, int(e.har_id), int(e.power), int(e.agility), int(e.endurance_level), int(e.power) + int(e.agility) + int(e.endurance_level), int(e.secret), int(e.money)])
	quit()
