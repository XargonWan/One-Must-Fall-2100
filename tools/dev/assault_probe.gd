## Dev probe: runs an AssaultSim headless with a scripted player and prints what happens.
## godot --headless --path . -s tools/dev/assault_probe.gd -- [--ticks=N] [--mode=idle|fight|run]
extends SceneTree
const A = preload("res://src/simulation/arena_const.gd")

func _init() -> void:
	var ticks := 1500
	var mode := "fight"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--ticks="): ticks = a.get_slice("=", 1).to_int()
		if a.begins_with("--mode="): mode = a.get_slice("=", 1)
	var mission := AssaultMission.load_mission()
	var waves := AssaultMission.build(mission, 7)
	var n := 0
	for w: Dictionary in waves: n += (w.enemies as Array).size()
	print("waves=%d enemies=%d" % [waves.size(), n])
	var pp := AssaultMission.player_pilot()
	var sim := AssaultSim.new(OriginalData.load_af(0), 0, pp, mission, waves, func(id: int) -> AfFile: return OriginalData.load_af(id), 5)
	print("player hp=%d" % sim.hars[0].health_max)
	var c := InputController.new()
	if "--god" in OS.get_cmdline_user_args(): sim.god_mode[0] = true
	var hit_by := 0
	var last_hp := sim.hars[0].health
	for t: int in ticks:
		var held := 0
		sim.lane_input = 0
		if mode == "fight":
			var en := sim.living_enemies()
			if not en.is_empty():
				var tg: Har = en[0]
				for e: Har in en:
					if absi(e.px() - sim.hars[0].px()) < absi(tg.px() - sim.hars[0].px()): tg = e
				var dx := tg.px() - sim.hars[0].px()
				sim.lane_input = signi(tg.lane - sim.hars[0].lane) if absi(tg.lane - sim.hars[0].lane) > 2 else 0
				if absi(dx) > 40: held = A.ACT_RIGHT if dx > 0 else A.ACT_LEFT
				elif t % 12 == 0: held = A.ACT_PUNCH
				elif t % 12 == 6: held = A.ACT_KICK
			else:
				held = A.ACT_RIGHT
		elif mode == "run":
			held = A.ACT_RIGHT
		sim.step([c.poll(held)])
		sim.events.clear() if false else null
		if sim.hars[0].health != last_hp:
			hit_by += 1
			last_hp = sim.hars[0].health
		if t % 150 == 0 or (mode == "fight" and "--v" in OS.get_cmdline_user_args() and t < 400 and t % 10 == 0):
			var en := sim.living_enemies()
			print("t=%d p.anim=%d x=%d lane=%d hp=%d/%d cam=%d locked=%s wave=%d alive=%d kills=%d result=%s" % [t, sim.hars[0].anim_id, sim.hars[0].px(), sim.hars[0].lane, sim.hars[0].health, sim.hars[0].health_max, sim.cam_x, sim.locked, sim.next_wave, en.size(), sim.kills, sim.result])
		if sim.finished: break
	print("END t=%d kills=%d hits_taken=%d result=%s x=%d" % [sim.tick, sim.kills, hit_by, sim.result, sim.hars[0].px()])
	for h: Har in sim.enemies():
		print(" enemy %d %s har=%d hp=%d/%d x=%d lane=%d" % [h.player_id, sim.entries[h.player_id].name, h.har_id, h.health, h.health_max, h.px(), h.lane])
	quit()
