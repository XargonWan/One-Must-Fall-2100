## ASSAULT mode (docs/design/ASSAULT.md): roster rules, 1/3 scaling, lanes, waves, win/lose, determinism,
## and the Campaign MISSIONS entry. Sim tests skip without the original FIGHTR*.AF data (CI).
extends TestBase
const A = preload("res://src/simulation/arena_const.gd")


func _loader(id: int) -> AfFile:
	return OriginalData.load_af(id)


func _sim(seed: int = 5, mission_over: Dictionary = {}) -> AssaultSim:
	var m: Dictionary = AssaultMission.load_mission()
	for k: String in mission_over:
		m[k] = mission_over[k]
	var waves: Array = AssaultMission.build(m, 7)
	return AssaultSim.new(OriginalData.load_af(0), 0, AssaultMission.player_pilot(), m, waves, _loader, seed)


func test_mission_name_and_asteroid() -> void:
	var m: Dictionary = AssaultMission.load_mission()
	assert_eq(m.title, "Assault on Mining Spot 2034 VF9", "title")
	assert_true(String(m.asteroid).length() > 4, "asteroid designation")
	assert_true(int(m.length) >= 5000, "very long map")


func test_named_pilots_never_repeat_generic_do() -> void:
	var m: Dictionary = AssaultMission.load_mission()
	for seed: int in 12:
		var named: Dictionary = {}
		var generic: Dictionary = {}
		for w: Dictionary in AssaultMission.build(m, seed):
			for e: Dictionary in w.enemies:
				if e.generic:
					generic[e.faction] = int(generic.get(e.faction, 0)) + 1
				else:
					assert_true(not named.has(e.pilot_id), "named pilot %s twice (seed %d)" % [e.name, seed])
					named[e.pilot_id] = true
		for f: String in generic:
			assert_true(["pirate", "hydra", "war"].has(f), "faction " + f)
		assert_true(generic.values().any(func(n: int) -> bool: return n > 1), "a generic faction repeats (seed %d)" % seed)


func test_enemy_colours_are_the_pilots_colours() -> void:
	var m: Dictionary = AssaultMission.load_mission()
	for w: Dictionary in AssaultMission.build(m, 3):
		for e: Dictionary in w.enemies:
			var cols: Array = e.colors
			assert_eq(e.pilot.colors, [cols[0] % 16, cols[1] % 16, cols[2] % 16], "sim colours " + e.name)
			if not e.generic:
				var info: Array = MatchSetup.pilot_info(int(e.pilot_id))
				assert_eq(cols, [info[3], info[4], info[5]], "pilot colours " + e.name)
			else:
				assert_eq(cols, (m.generic[e.faction].colors as Array).map(func(c: Variant) -> int: return int(c)), "faction colours " + e.name)


func test_enemy_stats_are_one_third() -> void:
	var m: Dictionary = AssaultMission.load_mission()
	for w: Dictionary in AssaultMission.build(m, 4):
		for e: Dictionary in w.enemies:
			var base: Array = e.stats if not (e.stats as Array).is_empty() else m.generic_stats
			for k: int in 3:
				var key: String = ["power", "agility", "endurance_level"][k]
				assert_eq(int(e.pilot[key]), maxi(1, int(base[k]) / 3), "%s %s" % [e.name, key])
			assert_eq(int(e.pilot.vitality_percent), 33, "hp share")


func test_enemy_hp_is_a_third_of_a_normal_har() -> void:
	if OriginalData.load_af(0) == null:
		print("     (skipped: FIGHTR*.AF not available)")
		return
	var m: Dictionary = AssaultMission.load_mission()
	var entry: Dictionary = AssaultMission.generic_entry(m.generic, OmfRandom.new(1), -1)
	var af: AfFile = OriginalData.load_af(int(entry.har_id))
	var ms: Dictionary = {"tournament": true, "rounds": 0, "power1": 5, "power2": 5, "vitality": 100}
	var full_p: Dictionary = AssaultMission.enemy_pilot(entry, m, 1)
	var third_p: Dictionary = AssaultMission.enemy_pilot(entry, m, 3)
	var full: MatchSim = MatchSim.new([af, af], [entry.har_id, entry.har_id], [full_p, full_p], 1, ms)
	var third: MatchSim = MatchSim.new([af, af], [entry.har_id, entry.har_id], [third_p, third_p], 1, ms)
	assert_true(third.hars[0].health_max * 3 <= full.hars[0].health_max + 6, "hp is about 1/3")
	assert_true(third.hars[0].health_max * 4 > full.hars[0].health_max, "hp is not less than 1/4")


func test_jump_has_its_own_button() -> void:
	InputSetup.ensure()
	assert_true(InputMap.has_action("p1_jump"), "p1_jump action")
	var key: bool = false
	for ev: InputEvent in InputMap.action_get_events("p1_jump"):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == KEY_D:
			key = true
	assert_true(key, "D jumps")
	Input.action_press("p1_up")
	var h: Dictionary = InputSetup.held_assault(0)
	Input.action_release("p1_up")
	assert_eq(int(h.act) & A.ACT_UP, 0, "up is not a jump")
	assert_eq(int(h.lane), -1, "up walks to the far lane")
	Input.action_press("p1_jump")
	h = InputSetup.held_assault(0)
	Input.action_release("p1_jump")
	assert_eq(int(h.act) & A.ACT_UP, A.ACT_UP, "jump button -> ACT_UP")


func test_lanes_and_walls() -> void:
	if OriginalData.load_af(0) == null:
		print("     (skipped: FIGHTR*.AF not available)")
		return
	var sim: AssaultSim = _sim(5, {"first_wave_x": 99999})
	var p: Har = sim.hars[0]
	var c: InputController = InputController.new()
	for t: int in 200:
		sim.lane_input = -1
		sim.step([c.poll(0)])
	assert_eq(p.lane, 0, "far lane limit")
	assert_eq(p.px(), 70, "walking up/down keeps the x")
	for t: int in 200:
		sim.lane_input = 1
		sim.step([c.poll(0)])
	assert_eq(p.lane, AssaultSim.LANE_MAX, "near lane limit")
	for t: int in 300:
		sim.step([c.poll(A.ACT_LEFT)])
	assert_true(p.px() >= sim.cam_x + AssaultSim.SCREEN_MARGIN, "cannot leave the screen to the left")
	assert_eq(sim.wall_right, sim.length - 20, "walls are the whole map")


func test_jump_leaves_the_floor_and_keeps_lane() -> void:
	if OriginalData.load_af(0) == null:
		print("     (skipped: FIGHTR*.AF not available)")
		return
	var sim: AssaultSim = _sim(5, {"first_wave_x": 99999})
	var c: InputController = InputController.new()
	var lane: int = sim.hars[0].lane
	var high: bool = false
	for t: int in 60:
		sim.step([c.poll(A.ACT_UP if t < 3 else 0)])
		if sim.hars[0].py() < A.FLOOR - 10:
			high = true
	assert_true(high, "jumped")
	assert_eq(sim.hars[0].lane, lane, "lane unchanged by a jump")


func test_enemies_enter_from_both_sides_and_hit() -> void:
	if OriginalData.load_af(0) == null:
		print("     (skipped: FIGHTR*.AF not available)")
		return
	var sim: AssaultSim = _sim()
	var c: InputController = InputController.new()
	var sides: Dictionary = {}
	var start_hp: int = sim.hars[0].health
	var spawned_ids: Dictionary = {}
	for t: int in 900:
		sim.step([c.poll(A.ACT_RIGHT if t < 150 else 0)])
		for e: Dictionary in sim.events:
			if e.type == "spawn":
				var h: Har = sim.hars[int(e.player)]
				sides[1 if h.px() > sim.cam_x + sim.view_w / 2 else 0] = true
				spawned_ids[e.player] = true
		sim.events.clear()
	assert_true(spawned_ids.size() >= 2, "wave spawned")
	assert_eq(sides.size(), 2, "enemies come from the left AND the right")
	assert_true(sim.hars[0].health < start_hp, "enemies land hits on an idle player")
	assert_true(sim.living_enemies().size() <= sim.max_alive, "alive cap")


func test_player_kills_and_screen_locks() -> void:
	if OriginalData.load_af(0) == null:
		print("     (skipped: FIGHTR*.AF not available)")
		return
	var sim: AssaultSim = _sim()
	sim.god_mode[0] = true # the scripted bot only has to prove kills, locks and removal
	var c: InputController = InputController.new()
	var locked_seen: bool = false
	for t: int in 1800:
		var p: Har = sim.hars[0]
		var held: int = A.ACT_RIGHT
		sim.lane_input = 0
		var en: Array[Har] = sim.living_enemies()
		if not en.is_empty():
			var tg: Har = en[0]
			for e: Har in en:
				if absi(e.px() - p.px()) < absi(tg.px() - p.px()):
					tg = e
			var dx: int = tg.px() - p.px()
			sim.lane_input = signi(tg.lane - p.lane) if absi(tg.lane - p.lane) > 2 else 0
			held = (A.ACT_RIGHT if dx > 0 else A.ACT_LEFT) if absi(dx) > 40 else (A.ACT_PUNCH if t % 12 < 6 else A.ACT_KICK)
		sim.step([c.poll(held)])
		sim.events.clear()
		locked_seen = locked_seen or sim.locked
		if sim.locked:
			assert_true(p.px() <= sim.cam_x + sim.view_w, "locked screen keeps the player inside")
	assert_true(sim.kills >= 2, "the player defeats enemies (kills=%d hp=%d wave=%d)" % [sim.kills, sim.hars[0].health, sim.next_wave])
	assert_true(locked_seen, "a wave locks the screen")
	assert_true(sim.removed.size() >= 1, "defeated enemies leave the world")


func test_reaching_the_right_end_wins() -> void:
	if OriginalData.load_af(0) == null:
		print("     (skipped: FIGHTR*.AF not available)")
		return
	var sim: AssaultSim = _sim(5, {"first_wave_x": 99999})
	var c: InputController = InputController.new()
	sim.hars[0].pos_x = Fixedpt.from_int(sim.length - AssaultSim.GOAL_MARGIN - 30)
	sim.cam_x = sim.length - sim.view_w
	for t: int in 400:
		sim.step([c.poll(A.ACT_RIGHT)])
		if sim.finished:
			break
	assert_eq(sim.result, "won", "reaching the GO >> sign wins")
	assert_true(sim.finished, "finished after the victory pose")


func test_player_ko_loses() -> void:
	if OriginalData.load_af(0) == null:
		print("     (skipped: FIGHTR*.AF not available)")
		return
	var sim: AssaultSim = _sim()
	var c: InputController = InputController.new()
	sim.hars[0].health = 3
	for t: int in 1500:
		sim.step([c.poll(A.ACT_RIGHT if t < 120 else 0)])
		if sim.finished:
			break
	assert_eq(sim.result, "lost", "KO loses")
	assert_true(sim.finished, "finished")


func test_deterministic() -> void:
	if OriginalData.load_af(0) == null:
		print("     (skipped: FIGHTR*.AF not available)")
		return
	var hashes: Array = []
	for run: int in 2:
		var sim: AssaultSim = _sim(9)
		var c: InputController = InputController.new()
		for t: int in 500:
			sim.lane_input = 1 if t % 90 < 30 else 0
			sim.step([c.poll(A.ACT_RIGHT if t % 40 < 20 else A.ACT_PUNCH)])
		hashes.append(sim.state_hash())
	assert_eq(hashes[0], hashes[1], "same inputs -> same state")


func _camp() -> Dictionary:
	var s: Dictionary = {"name": "TEST MISSION", "photo": 0, "seed": 1, "time": 0, "location": "earth"}
	CampaignFleet.init(s)
	CampaignNav.init(s)
	return s


func test_mission_route_only_exists_while_active() -> void:
	var s: Dictionary = _camp()
	var vis: Callable = func(d: Dictionary) -> Array: return CampaignNav.map_data(d).locations.map(func(l: Dictionary) -> String: return l.id)
	assert_true(not ("vf9" in vis.call(s)), "asteroid hidden before accepting")
	assert_true(not CampaignNav.flights(s).any(func(r: Dictionary) -> bool: return r.action == "fly:vf9_run"), "no route before accepting")
	assert_true(not CampaignNav.map_data(s).routes.any(func(r: Dictionary) -> bool: return r.id == "vf9_run"), "route not drawn")
	assert_eq(CampaignNav.map_data(s).locations.size(), 15, "the normal chart is unchanged")
	assert_true(not CampaignNav.options(s, "reputation").any(func(r: Dictionary) -> bool: return r.label.begins_with("2034")), "no reputation row")
	var rows: Array = AssaultRun.rows(s)
	assert_eq(rows.size(), 1, "one accept row")
	assert_eq(rows[0].action, "mission:accept:2034vf9", "accept, not start")
	assert_true(not AssaultRun.begin_row(s).size() > 0, "nothing to begin yet")
	AssaultRun.apply(s, "accept", "2034vf9")
	assert_true("vf9" in vis.call(s), "asteroid appears")
	assert_true(CampaignNav.flights(s).any(func(r: Dictionary) -> bool: return r.action == "fly:vf9_run" and r.destination == "vf9"), "route offered from Earth")
	assert_true(CampaignNav.map_data(s).routes.any(func(r: Dictionary) -> bool: return r.id == "vf9_run"), "route drawn")
	assert_eq(CampaignNav.mission_location(s), "vf9", "mission place")
	assert_true(AssaultRun.begin_row(s).is_empty(), "cannot begin from Earth")
	assert_eq(AssaultRun.rows(s)[0].action, "mission:show:2034vf9", "active row")
	assert_eq(AssaultRun.rows(s)[1].action, "mission:abandon:2034vf9", "abandon row")
	AssaultRun.apply(s, "abandon", "2034vf9")
	assert_true(not ("vf9" in vis.call(s)), "abandoning removes the route")


func test_fly_to_the_asteroid_then_begin_and_fly_back() -> void:
	var s: Dictionary = _camp()
	s.npcs = []
	AssaultRun.apply(s, "accept", "2034vf9")
	CampaignNav.depart(s, "fly:vf9_run")
	assert_true(not s.travel.is_empty(), "left Earth")
	CampaignNav.advance(s, 500)
	assert_eq(s.location, "vf9", "docked at the asteroid")
	var begin: Dictionary = AssaultRun.begin_row(s)
	assert_eq(begin.action, "mission:start:2034vf9", "BEGIN offered at the place")
	assert_true(CampaignNav.flights(s)[0].action == begin.action, "BEGIN is the first navigation row")
	# winning completes the mission, the way home stays open
	s.erase("mission")
	assert_true(AssaultRun.begin_row(s).is_empty(), "nothing to begin once completed")
	assert_true(CampaignNav.flights(s).any(func(r: Dictionary) -> bool: return r.action == "fly:vf9_run" and r.destination == "earth"), "can always fly back")
	CampaignNav.depart(s, "fly:vf9_run")
	CampaignNav.advance(s, 500)
	assert_eq(s.location, "earth", "back at Earth")
	assert_true(not ("vf9" in CampaignNav.map_data(s).locations.map(func(l: Dictionary) -> String: return l.id)), "hidden again")


func test_cockpit_wires_missions() -> void:
	# campaign.gd cannot compile under -s (autoloads), so check the source
	var src: String = FileAccess.get_file_as_string("res://scenes/campaign/campaign.gd")
	assert_true(not ('PAGES[i] == "missions": return false' in src), "MISSIONS tab is open")
	assert_true('AssaultRun.rows(state)' in src and 'action.begins_with("mission:")' in src, "cockpit wires the mission rows")
	assert_true('verb == "start"' in src, "only the start verb launches the scene")


func test_campaign_profile_provides_the_players_har() -> void:
	var old_dir: String = CampaignRun.save_dir
	var old_s: Dictionary = CampaignRun.s
	CampaignRun.save_dir = "user://test_assault_campaign/"
	DirAccess.make_dir_recursive_absolute(CampaignRun.save_dir)
	DirAccess.remove_absolute(CampaignRun.path_for("TESTPILOT"))
	var made: bool = CampaignRun.create("TESTPILOT", 0)
	assert_true(made, "scratch profile")
	if made:
		var p: Dictionary = AssaultMission.player_pilot(CampaignRun.s)
		assert_true(not p.is_empty(), "pilot built from the active HAR")
		assert_eq(p.colors.size(), 3, "HAR colours")
		assert_eq(int(p.starting_hp_percent), 100, "undamaged HAR enters at 100%")
		assert_eq(p.name, "TESTPILOT", "pilot name")
	DirAccess.remove_absolute(CampaignRun.path_for("TESTPILOT"))
	CampaignRun.save_dir = old_dir
	CampaignRun.s = old_s


func _back_kick(assault: bool, pre_forward: bool) -> int:
	var af: AfFile = OriginalData.load_af(0)
	var sim: MatchSim
	var c: InputController = InputController.new()
	var m: Dictionary = AssaultMission.load_mission()
	if assault:
		sim = _sim(5, {"first_wave_x": 99999})
		var e: Har = Har.new(sim, af, A.FACE_LEFT, 0, 1, AssaultMission.enemy_pilot(AssaultMission.generic_entry(m.generic, OmfRandom.new(1), -1), m, 3), 200, A.FLOOR)
		e.lane = sim.hars[0].lane
		sim.hars.append(e)
		sim.objects.append(e)
		sim.god_mode.append(false)
		sim.entries[1] = {"name": "T"}
	else:
		var pil: Dictionary = AssaultMission.player_pilot()
		sim = MatchSim.new([af, af], [0, 0], [pil, pil], 5, {"tournament": true, "rounds": 0})
		while sim.arena_state != MatchSim.ARENA_FIGHTING:
			sim.step([c.poll(0), 0])
	var foe: Har = sim.hars[1]
	var me: Har = sim.hars[0]
	var kicked: int = -1
	for t: int in 60:
		foe.pos_x = me.pos_x + Fixedpt.from_int(130)
		foe.pos_y = Fixedpt.from_int(A.FLOOR)
		var held: int = 0
		if pre_forward and t < 20:
			held = A.ACT_RIGHT
		elif t >= 20 and t < 40:
			held = A.ACT_LEFT | (A.ACT_KICK if t == 23 else 0) # the resolved input: back + kick
		var act: int = c.poll(held)
		if assault:
			sim.step([act])
			assert_eq(me.direction, A.FACE_RIGHT, "never turns away from the enemy by pressing back")
		else:
			sim.step([act, 0])
		if me.executing_move and kicked < 0 and t >= 20:
			kicked = me.anim_id
	return kicked


func test_back_kick_works_facing_the_enemy() -> void:
	if OriginalData.load_af(0) == null:
		print("     (skipped: FIGHTR*.AF not available)")
		return
	var ref: int = _back_kick(false, false)
	assert_true(ref > 0, "reference back kick found")
	assert_eq(_back_kick(true, false), ref, "back+kick = the 1v1 move")
	assert_eq(_back_kick(true, true), _back_kick(false, true), "after walking forward too")


func test_latest_direction_wins_so_back_kick_works_while_holding_forward() -> void:
	InputSetup.ensure()
	InputSetup._prev_held.clear()
	InputSetup._recent.clear()
	Input.action_press("p1_right")
	var h: Dictionary = InputSetup.held_assault(0)
	assert_eq(int(h.act) & A.ACT_MASK_DIRS, A.ACT_RIGHT, "walking forward")
	Input.action_press("p1_left")
	Input.action_press("p1_kick")
	h = InputSetup.held_assault(0)
	assert_eq(int(h.act) & A.ACT_MASK_DIRS, A.ACT_LEFT, "back pressed last wins while forward is still held")
	assert_true((int(h.act) & A.ACT_KICK) != 0, "kick comes through on the same tick")
	var c: InputController = InputController.new()
	var out: int = c.poll(int(h.act))
	assert_eq(out & (A.ACT_LEFT | A.ACT_RIGHT | A.ACT_KICK), A.ACT_LEFT | A.ACT_KICK, "controller output is back+kick, not a plain kick")
	Input.action_release("p1_kick")
	h = InputSetup.held_assault(0)
	assert_eq(int(h.act) & A.ACT_MASK_DIRS, A.ACT_LEFT, "still back while both are held")
	Input.action_release("p1_left")
	h = InputSetup.held_assault(0)
	assert_eq(int(h.act) & A.ACT_MASK_DIRS, A.ACT_RIGHT, "releasing back returns to forward")
	Input.action_release("p1_right")
	InputSetup._prev_held.clear()
	InputSetup._recent.clear()


func _scratch_profile() -> bool:
	CampaignRun.save_dir = "user://test_assault_campaign/"
	DirAccess.make_dir_recursive_absolute(CampaignRun.save_dir)
	DirAccess.remove_absolute(CampaignRun.path_for("TESTPILOT"))
	return CampaignRun.create("TESTPILOT", 0)


func test_har_enters_with_its_current_health_and_keeps_the_damage() -> void:
	if OriginalData.load_af(0) == null:
		print("     (skipped: FIGHTR*.AF not available)")
		return
	var old_dir: String = CampaignRun.save_dir
	var old_s: Dictionary = CampaignRun.s
	if _scratch_profile():
		var st: Dictionary = CampaignRun.s
		st.hars[0].integrity = 40
		var m: Dictionary = AssaultMission.load_mission()
		var pp: Dictionary = AssaultMission.player_pilot(st)
		assert_eq(int(pp.starting_hp_percent), 40, "pilot carries the integrity")
		var sim: AssaultSim = AssaultSim.new(OriginalData.load_af(int(pp.har_id)), int(pp.har_id), pp, m, AssaultMission.build(m, 1), _loader, 3)
		var p: Har = sim.hars[0]
		assert_true(absi(p.health * 100 / p.health_max - 40) <= 1, "enters with 40%% of its HP (%d/%d)" % [p.health, p.health_max])
		# half of the bar lost in the mission -> 15 structural points (CampaignFight.damage), kept in the profile
		AssaultRun.active = true
		AssaultRun.state = st
		AssaultRun.har_uid = String(st.hars[0].id)
		AssaultRun.mission_id = String(m.id)
		st.mission = String(m.id)
		p.health = p.starting_health() / 2
		sim.finished = true
		AssaultRun.finish(sim)
		assert_true(int(st.hars[0].integrity) < 40, "damage taken is kept (%d)" % int(st.hars[0].integrity))
		assert_true(st.has("mission"), "a forfeit/loss keeps the mission active")
		AssaultRun.clear()
	DirAccess.remove_absolute(CampaignRun.path_for("TESTPILOT"))
	CampaignRun.save_dir = old_dir
	CampaignRun.s = old_s


func test_ko_on_the_asteroid_tows_the_ship_to_a_port() -> void:
	if OriginalData.load_af(0) == null:
		print("     (skipped: FIGHTR*.AF not available)")
		return
	var old_dir: String = CampaignRun.save_dir
	var old_s: Dictionary = CampaignRun.s
	if _scratch_profile():
		var st: Dictionary = CampaignRun.s
		var m: Dictionary = AssaultMission.load_mission()
		st.mission = String(m.id)
		st.location = "vf9"
		var pp: Dictionary = AssaultMission.player_pilot(st)
		var sim: AssaultSim = AssaultSim.new(OriginalData.load_af(int(pp.har_id)), int(pp.har_id), pp, m, AssaultMission.build(m, 1), _loader, 3)
		AssaultRun.active = true
		AssaultRun.state = st
		AssaultRun.har_uid = String(st.hars[0].id)
		sim.hars[0].health = -1
		sim.result = "lost"
		sim.finished = true
		AssaultRun.finish(sim)
		assert_eq(int(st.hars[0].integrity), 0, "KO destroys the HAR's integrity")
		assert_eq(st.location, "earth", "towed to the nearest serviced port, not stranded at the asteroid")
		assert_true(st.has("retreat"), "repairs open")
		assert_true(st.has("mission"), "the mission stays active for another try")
		AssaultRun.clear()
	DirAccess.remove_absolute(CampaignRun.path_for("TESTPILOT"))
	CampaignRun.save_dir = old_dir
	CampaignRun.s = old_s


## Runs one move of HAR `hid` (AF move id `mid`) against three standing enemies at x offsets `offs`;
## returns how many lost health. `multi` false = plain OMF (one victim per hit window).
func _hits(hid: int, mid: int, offs: Array, multi: bool) -> int:
	var af: AfFile = OriginalData.load_af(hid)
	var m: Dictionary = AssaultMission.load_mission()
	var pp: Dictionary = AssaultMission.player_pilot()
	pp.har_id = hid
	var sim: AssaultSim = AssaultSim.new(af, hid, pp, m, [], _loader, 3)
	sim.multi_hit = multi
	var me: Har = sim.hars[0]
	me.pos_x = Fixedpt.from_int(300)
	sim.cam_x = 200
	var entry: Dictionary = AssaultMission.generic_entry(m.generic, OmfRandom.new(1), -1)
	var foes: Array[Har] = []
	for k: int in 3:
		var e: Har = Har.new(sim, OriginalData.load_af(0), A.FACE_LEFT, 0, 1 + k, AssaultMission.enemy_pilot(entry, m, 1), 300 + int(offs[k]), A.FLOOR)
		e.lane = me.lane
		sim.hars.append(e)
		sim.objects.append(e)
		sim.god_mode.append(false)
		sim.entries[1 + k] = {"name": "T"}
		foes.append(e)
	var hp0: Array = foes.map(func(e: Har) -> int: return e.health)
	var seq: Array[int] = []
	for g: Dictionary in MoveList.build(af):
		for mv: Dictionary in g.moves:
			if int(mv.id) == mid:
				seq = MoveList.demo_actions(mv)
	var c: InputController = InputController.new()
	for t: int in 120:
		for k: int in 3:
			if foes[k].health >= 0 and t < 60:
				foes[k].pos_x = Fixedpt.from_int(300 + int(offs[k]))
				foes[k].pos_y = Fixedpt.from_int(A.FLOOR)
		sim.step([c.poll(seq[t] if t < seq.size() else 0)])
	var n: int = 0
	for k: int in 3:
		if foes[k].health < hp0[k]:
			n += 1
	return n


func test_one_kick_hits_every_enemy_in_front_but_a_grab_holds_one() -> void:
	if OriginalData.load_af(0) == null:
		print("     (skipped: FIGHTR*.AF not available)")
		return
	# Jaguar (har 0): move 41 = standing kick, 15 = leap special, THROW = the throw
	assert_eq(_hits(0, 41, [36, 48, 60], false), 1, "plain OMF: a kick hits only the first enemy")
	assert_eq(_hits(0, 41, [36, 48, 60], true), 3, "ASSAULT: the same kick hits all three")
	assert_eq(_hits(0, 41, [36, 37, 38], true), 3, "even when they overlap")
	# a throw stays single (find the Jaguar's first CAT_CLOSE move)
	var af: AfFile = OriginalData.load_af(0)
	var throw_id: int = -1
	for mid: int in range(15, 70):
		var mv: AfFile.AfMove = af.get_move(mid)
		if mv != null and mv.category == Har.CAT_CLOSE and mv.move_string != "" and mv.move_string != "!":
			throw_id = mid
			break
	assert_true(throw_id > 0, "Jaguar has a throw")
	assert_eq(_hits(0, throw_id, [36, 37, 38], true), 1, "a throw only ever takes one enemy")


func test_movement_moves_damage_everything_they_touch() -> void:
	if OriginalData.load_af(0) == null:
		print("     (skipped: FIGHTR*.AF not available)")
		return
	# Jaguar leap (15), Pyros charge (har 3, move 20 "P65656"), Thorn rush (har 2, move 16), Katana dash (har 5, move 22)
	for c: Array in [[0, 15, "Jaguar leap"], [3, 20, "Pyros charge"], [2, 16, "Thorn rush"], [5, 22, "Katana dash"]]:
		assert_eq(_hits(int(c[0]), int(c[1]), [40, 70, 100], true), 3, c[2] + " hits all three on its way")
	assert_true(_hits(0, 15, [40, 70, 100], false) < 3, "plain OMF would have stopped at the first")
