## TRAINING MODE: dummy behaviours (input injection), options rows, training sim flow, move list.
extends TestBase

const A = preload("res://src/simulation/arena_const.gd")


func _sim() -> MatchSim:
	var pil: Dictionary = {"power": 10, "agility": 10, "endurance_level": 10}
	var af: AfFile = OriginalData.load_af(0)
	var sim: MatchSim = MatchSim.new([af, af], [0, 0], [pil, pil], 5)
	sim.training = true
	return sim


func _run(sim: MatchSim, t: TrainingSession, ticks: int, p1: int = A.ACT_STOP) -> void:
	for i: int in ticks:
		sim.events.clear()
		var a1: int = p1
		t.before_step(sim, a1, 0)
		sim.step([a1, t.dummy_action(sim)])
		t.after_step(sim)


func test_dummy_names_cover_requested_behaviours() -> void:
	for n: String in ["STAND", "CROUCH", "JUMP", "BLOCK ALL", "BLOCK AFTER FIRST HIT", "RANDOM BLOCK", "CPU", "RECORD / PLAYBACK"]:
		assert_true(TrainingSession.DUMMY_NAMES.has(n), n)


func test_simple_dummies() -> void:
	if OriginalData.load_af(0) == null:
		return
	var sim: MatchSim = _sim()
	var t: TrainingSession = TrainingSession.new()
	t.dummy = TrainingSession.D_STAND
	assert_eq(t.dummy_action(sim), A.ACT_STOP, "stand")
	t.dummy = TrainingSession.D_CROUCH
	assert_eq(t.dummy_action(sim), A.ACT_DOWN, "crouch")
	t.dummy = TrainingSession.D_JUMP
	assert_eq(t.dummy_action(sim), A.ACT_UP, "jump")


func test_block_holds_back_away_from_enemy() -> void:
	if OriginalData.load_af(0) == null:
		return
	var sim: MatchSim = _sim()
	# P2 faces left, so back is RIGHT; grounded enemy -> crouching block
	assert_eq(TrainingSession.block_action(sim), A.ACT_RIGHT | A.ACT_DOWN, "crouch block")
	sim.hars[1].direction = A.FACE_RIGHT
	assert_eq(TrainingSession.block_action(sim), A.ACT_LEFT | A.ACT_DOWN, "mirrored")


func test_block_all_blocks_a_punch() -> void:
	if OriginalData.load_af(0) == null:
		return
	var sim: MatchSim = _sim()
	var t: TrainingSession = TrainingSession.new()
	t.dummy = TrainingSession.D_BLOCK_ALL
	t.player_infinite = false
	_run(sim, t, 120) # announcement + fight start
	sim.hars[0].pos_x = sim.hars[1].pos_x - Fixedpt.from_int(45)
	var health: int = sim.hars[1].health
	_run(sim, t, 5)
	for k: int in 6:
		_run(sim, t, 1, A.ACT_PUNCH)
		_run(sim, t, 40)
	assert_eq(sim.hars[1].health, health, "block-all dummy takes no damage")


func test_block_after_first_hit_arms_on_hit() -> void:
	if OriginalData.load_af(0) == null:
		return
	var sim: MatchSim = _sim()
	var t: TrainingSession = TrainingSession.new()
	t.dummy = TrainingSession.D_BLOCK_FIRST
	assert_eq(t.dummy_action(sim), A.ACT_STOP, "not armed: stands")
	sim.events = [{"type": "hit", "player": 1, "damage": 7, "x": 0, "y": 0}]
	sim.tick = 100
	t.after_step(sim)
	assert_eq(t.dummy_action(sim), TrainingSession.block_action(sim), "armed after the first hit")
	sim.events = []
	sim.tick = 100 + TrainingSession.BLOCK_FIRST_RELAX_TICKS + 5
	t.after_step(sim)
	assert_eq(t.dummy_action(sim), A.ACT_STOP, "disarms after the exchange ends")


func test_random_block_is_deterministic() -> void:
	if OriginalData.load_af(0) == null:
		return
	var seqs: Array = []
	for k: int in 2:
		var sim: MatchSim = _sim()
		var t: TrainingSession = TrainingSession.new()
		t.dummy = TrainingSession.D_BLOCK_RANDOM
		var acts: Array = []
		for i: int in 400:
			sim.tick = i
			acts.append(t.dummy_action(sim))
		seqs.append(acts)
	assert_eq(seqs[0], seqs[1], "same seed, same decisions")
	assert_true((seqs[0] as Array).has(A.ACT_STOP) and (seqs[0] as Array).size() > 0, "mixes block and no block")


func test_record_and_playback_mirror_for_the_dummy() -> void:
	if OriginalData.load_af(0) == null:
		return
	var sim: MatchSim = _sim()
	var t: TrainingSession = TrainingSession.new()
	t.start_recording()
	assert_eq(t.dummy_action(sim), A.ACT_STOP, "dummy waits while recording")
	t.before_step(sim, A.ACT_RIGHT, A.ACT_RIGHT) # P1 faces right: forward = RIGHT
	t.before_step(sim, A.ACT_PUNCH, A.ACT_PUNCH)
	t.stop_recording()
	assert_eq(t.sequence.size(), 2, "two ticks recorded")
	assert_eq(t.dummy_action(sim), A.ACT_LEFT, "dummy faces left: forward = LEFT")
	assert_eq(t.dummy_action(sim), A.ACT_PUNCH, "punch")
	assert_eq(t.dummy_action(sim), A.ACT_LEFT, "loops")


func test_infinite_health_and_refill() -> void:
	if OriginalData.load_af(0) == null:
		return
	var sim: MatchSim = _sim()
	var t: TrainingSession = TrainingSession.new()
	t.player_infinite = true
	t.dummy_health = TrainingSession.H_INFINITE
	t.apply_health(sim)
	assert_true(sim.god_mode[0] and sim.god_mode[1], "god mode both")
	t.dummy_health = TrainingSession.H_REFILL
	t.refill_secs = 2
	t.apply_health(sim)
	assert_true(sim.god_mode[0] and not sim.god_mode[1], "refill: dummy can lose health")
	sim.hars[1].health = 10
	sim.tick = 5000
	t.last_hit_tick = 0
	t.apply_health(sim)
	assert_eq(sim.hars[1].health, sim.hars[1].health_max, "refilled after N seconds")


func test_combo_and_stats() -> void:
	if OriginalData.load_af(0) == null:
		return
	var sim: MatchSim = _sim()
	var t: TrainingSession = TrainingSession.new()
	for k: int in 3:
		sim.tick = 100 + k * 10
		sim.events = [{"type": "hit", "player": 1, "damage": 5 + k, "x": 0, "y": 0}]
		t.after_step(sim)
	assert_eq(t.combo, 3, "combo")
	assert_eq(t.hits, 3, "hits")
	assert_eq(t.last_damage, 7, "last")
	assert_eq(t.total_damage, 18, "total")
	sim.tick = 1000
	sim.events = [{"type": "hit", "player": 1, "damage": 4, "x": 0, "y": 0}]
	t.after_step(sim)
	assert_eq(t.combo, 1, "new combo after a gap")
	assert_eq(t.best_combo, 3, "best")


func test_input_history_scrolls_and_caps() -> void:
	var t: TrainingSession = TrainingSession.new()
	var sim: MatchSim = null
	for i: int in 50:
		t.history_push_for_test(A.ACT_RIGHT if i % 2 == 0 else 0)
	assert_eq(t.history.size(), TrainingSession.HISTORY_MAX, "capped at 20")
	t.history_push_for_test(0)
	assert_eq(int(t.history[0][1]), 2 if int(t.history[1][0]) != 0 else 1, "frame counter on repeats")


func test_option_rows_and_menu_wiring() -> void:
	var t: TrainingSession = TrainingSession.new()
	TrainingSession.saved = {}
	t.change_row(TrainingSession.R_DUMMY, 1)
	assert_eq(t.dummy, TrainingSession.D_CROUCH, "dummy cycles")
	t.change_row(TrainingSession.R_DUMMY, -2)
	assert_eq(t.dummy, TrainingSession.D_PLAYBACK, "wraps")
	t.change_row(TrainingSession.R_INPUT, 1)
	assert_true(not t.input_display, "toggle input display")
	assert_eq(t.option_rows().size(), TrainingSession.R_BACK + 1, "row count = enum")
	assert_eq(TrainingSession.new().dummy, TrainingSession.D_PLAYBACK, "options persist across reloads")
	TrainingSession.saved = {}
	var src: String = FileAccess.get_file_as_string("res://scenes/modes/pause_menu.gd")
	assert_true(src.contains("if training != null:\n\t\to.append(ROW_TRAIN)"), "training options only in training")
	assert_true(src.contains("o.append_array([ROW_MOVES, ROW_CONFIG"), "MOVE LIST in every mode")


func test_training_sim_has_infinite_rounds() -> void:
	if OriginalData.load_af(0) == null:
		return
	var sim: MatchSim = _sim()
	var t: TrainingSession = TrainingSession.new()
	t.player_infinite = false
	_run(sim, t, 120)
	sim.hars[1].health = 1
	sim.hars[0].pos_x = sim.hars[1].pos_x - Fixedpt.from_int(45)
	var round0: int = sim.round_no
	for i: int in 3000:
		_run(sim, t, 1, A.ACT_PUNCH if i % 20 == 0 else A.ACT_STOP)
		if sim.round_no > round0:
			break
	assert_true(sim.round_no > round0, "a KO starts the next round")
	assert_true(not sim.over and not sim.finished, "match never ends in training")
	sim.reset_positions()
	assert_eq(sim.arena_state, MatchSim.ARENA_FIGHTING, "reset goes straight to the fight")
	assert_eq(sim.hars[1].health, sim.hars[1].health_max, "reset refills")


func test_move_list_from_af_table() -> void:
	if OriginalData.load_af(0) == null:
		return
	var groups: Array = MoveList.build(OriginalData.load_af(0))
	var titles: PackedStringArray = []
	for g: Dictionary in groups:
		titles.append(g.title)
	for need: String in ["SPECIALS", "THROWS", "BASIC MOVES"]:
		assert_true(titles.has(need), need)
	var p: Dictionary = MoveList.parse("P63")
	assert_eq(p.dirs, [3, 6], "newest-first string reverses to execution order")
	assert_eq(MoveList.notation(p), "DOWN-FORWARD, FORWARD, PUNCH", "notation")
	assert_eq(MoveList.parse("K").dirs.size(), 0, "plain kick")
	assert_true(MoveList.parse("!").is_empty() and MoveList.parse("0").is_empty() and MoveList.parse("n").is_empty(), "non inputs skipped")
	for mv: Dictionary in MoveList.flatten(groups):
		assert_true(OriginalData.load_af(0).get_move(mv.id).move_string == mv.ms, "id %d" % mv.id)


func test_demo_actions_perform_the_move() -> void:
	if OriginalData.load_af(0) == null:
		return
	# every special of Jaguar, fed as controller input to a fresh HAR, must start that very move
	var af: AfFile = OriginalData.load_af(0)
	var tried: int = 0
	for mv: Dictionary in MoveList.flatten(MoveList.build(af)):
		if mv.group != MoveList.G_SPECIAL or int(af.get_move(mv.id).category) == Har.CAT_JUMPING:
			continue # air moves need a jump first
		var sim: MatchSim = _sim()
		var t: TrainingSession = TrainingSession.new()
		_run(sim, t, 120)
		sim.hars[1].pos_x = sim.hars[0].pos_x + Fixedpt.from_int(90)
		var h: Har = sim.hars[0]
		var seen: bool = false
		for a: int in MoveList.demo_actions(mv):
			sim.events.clear()
			sim.step([a, A.ACT_STOP])
			if h.anim_id == mv.id:
				seen = true
				break
		tried += 1
		assert_true(seen, "move %d %s starts from its demo input" % [mv.id, mv.notation])
	assert_true(tried > 0, "specials exist")


func test_mirror() -> void:
	assert_eq(MoveList.mirror(A.ACT_RIGHT | A.ACT_DOWN), A.ACT_LEFT | A.ACT_DOWN, "mirror")
	assert_eq(MoveList.mirror(A.ACT_PUNCH), A.ACT_PUNCH, "buttons untouched")
	assert_eq(MoveList.mirror(A.ACT_STOP), A.ACT_STOP, "stop")


func test_menu_names_renamed() -> void:
	var src: String = FileAccess.get_file_as_string("res://scenes/ui/main_menu.gd")
	for old: String in ["ONE PLAYER GAME", "TWO PLAYER GAME"]:
		assert_true(not src.contains('["' + old), old)
	for n: String in ["ARCADE MODE", "VERSUS MODE", "TRAINING MODE"]:
		assert_true(src.contains('["' + n + '"'), n)


## Drives the REAL controller path of versus_proto (TrainingSession.actions: edge-triggered InputController).
func _run_real(sim: MatchSim, t: TrainingSession, ctrl: InputController, ticks: int, held: int = 0) -> void:
	for i: int in ticks:
		sim.events.clear()
		var acts: Array = t.actions(sim, ctrl, held)
		sim.step(acts)
		t.after_step(sim)


func test_player_punch_hurts_dummy_default_stand() -> void:
	# Regression: versus_proto polled P1's edge-triggered controller twice per tick in training, so the
	# punch press was swallowed and P1 could never attack.
	if OriginalData.load_af(0) == null:
		return
	var sim: MatchSim = _sim()
	var t: TrainingSession = TrainingSession.new()
	t.dummy = TrainingSession.D_STAND
	t.dummy_health = TrainingSession.H_NORMAL
	t.player_infinite = false
	var c: InputController = InputController.new()
	_run_real(sim, t, c, 120)
	sim.hars[0].pos_x = sim.hars[1].pos_x - Fixedpt.from_int(45)
	_run_real(sim, t, c, 5)
	var health: int = sim.hars[1].health
	for k: int in 6:
		_run_real(sim, t, c, 1, A.ACT_PUNCH)
		_run_real(sim, t, c, 40)
	assert_true(sim.hars[1].health < health, "punch reduces dummy health")
	assert_true(t.hits > 0, "hit registered")


func test_infinite_dummy_health_still_counts_hits() -> void:
	if OriginalData.load_af(0) == null:
		return
	var sim: MatchSim = _sim()
	var t: TrainingSession = TrainingSession.new()
	t.dummy_health = TrainingSession.H_INFINITE
	var c: InputController = InputController.new()
	_run_real(sim, t, c, 120)
	sim.hars[0].pos_x = sim.hars[1].pos_x - Fixedpt.from_int(45)
	_run_real(sim, t, c, 5)
	var health: int = sim.hars[1].health
	for k: int in 6:
		_run_real(sim, t, c, 1, A.ACT_PUNCH)
		_run_real(sim, t, c, 40)
	assert_eq(sim.hars[1].health, health, "infinite health keeps HP")
	assert_true(t.hits > 0, "hits counted")
	assert_true(t.total_damage > 0, "damage numbers shown")


func test_special_move_raises_banner_and_highlights_history() -> void:
	if OriginalData.load_af(0) == null:
		return
	var sim: MatchSim = _sim()
	var t: TrainingSession = TrainingSession.new()
	var c: InputController = InputController.new()
	_run_real(sim, t, c, 120)
	var specials: Array = []
	for mv: Dictionary in MoveList.flatten(MoveList.build(sim.hars[0].af)):
		if int(mv.group) == MoveList.G_SPECIAL and (mv.dirs as Array).size() == 2:
			specials.append(mv)
	assert_true(not specials.is_empty(), "jaguar has specials")
	var mv: Dictionary = specials[0]
	var seq: Array[int] = MoveList.demo_actions(mv)
	for a: int in seq:
		_run_real(sim, t, c, 1, a if a != A.ACT_STOP else 0)
		if t.banner_alive(0, sim.tick):
			break
	assert_true(t.banner_alive(0, sim.tick), "banner raised for " + mv.name)
	assert_eq(String(t.move_banner[0].name), String(mv.name), "banner names the move")
	assert_eq(String(t.move_banner[0].notation), String(mv.notation), "banner has notation")
	var marked: int = 0
	for e: Array in t.history:
		if e.size() > 2 and bool(e[2]):
			marked += 1
	assert_true(marked >= 2, "history rows highlighted (%d)" % marked)
	_run_real(sim, t, c, 100)
	assert_true(not t.banner_alive(0, sim.tick), "banner expires after ~1.5 s")


func test_move_list_has_no_duplicate_rows_in_any_har() -> void:
	var checked: int = 0
	for har: int in 11:
		var af: AfFile = OriginalData.load_af(har)
		if af == null:
			continue
		checked += 1
		var labels: Dictionary = {}
		var rows: Dictionary = {}
		for mv: Dictionary in MoveList.flatten(MoveList.build(af)):
			assert_true(not labels.has(mv.name), "har %d unique label %s" % [har, mv.name])
			labels[mv.name] = true
			var key: String = "%s|%s|%s" % [mv.name, mv.notation, mv.desc]
			assert_true(not rows.has(key), "har %d unique row %s" % [har, key])
			rows[key] = true
	if checked == 0:
		return
	var jag: Array = MoveList.build(OriginalData.load_af(0))
	assert_eq(jag[0].title, "BASIC MOVES", "basic moves listed first")
	var names: PackedStringArray = []
	for mv: Dictionary in jag[0].moves:
		names.append(mv.name)
	assert_true(names.has("STANDING PUNCH") and names.has("JUMPING KICK"), "stance labels: %s" % [names])


func _hold_inputs(sim: MatchSim, t: TrainingSession, acts: Array[int]) -> void:
	for a: int in acts:
		sim.events.clear()
		sim.step([a, A.ACT_STOP])
		t.after_step(sim)


func test_always_scrap_option_row_and_default_off() -> void:
	var t: TrainingSession = TrainingSession.new()
	assert_true(not t.always_scrap, "default off")
	var rows: Array = t.option_rows()
	assert_eq(rows[TrainingSession.R_SCRAP][0], "ALWAYS ALLOW SCRAP", "row label")
	assert_eq(rows[TrainingSession.R_SCRAP][1], "OFF", "off")
	t.change_row(TrainingSession.R_SCRAP, 1)
	assert_true(t.always_scrap, "toggled")
	assert_eq(t.option_rows()[TrainingSession.R_SCRAP][1], "ON", "on")
	TrainingSession.saved.clear()


func test_dummy_scrap_resumes_after_walking_to_defeated_opponent() -> void:
	var id := MatchSetup.HAR_NAMES.find("SHREDDER")
	var af := OriginalData.load_af(id)
	if af == null:
		return
	var sim := MatchSim.new([af, af], [id, id], [{}, {}])
	sim.training = true
	var t := TrainingSession.new()
	t.always_scrap = true
	var ctrl := InputController.new()
	_run_real(sim, t, ctrl, 120)
	for mv: Dictionary in MoveList.flatten(MoveList.build(af)):
		if mv.id == 34:
			t.send_move(mv)
			break
	var dummy: Har = sim.hars[1]
	var approached := false
	var resumed := false
	for tick: int in 55:
		_run_real(sim, t, ctrl, 1)
		approached = approached or dummy.walk_done_anim == 34
		if dummy.anim_id == 34 and dummy.cur_sprite_id == 1:
			resumed = true
			break
	assert_true(approached, "P2 entered the scripted approach")
	assert_true(resumed, "P2 continued past the approach frame instead of returning to idle")
	for obj: SimObject in sim.objects:
		obj.enemy = null
		obj.world = null


func test_training_finisher_respects_chain_windows() -> void:
	var id := MatchSetup.HAR_NAMES.find("PYROS")
	var af := OriginalData.load_af(id)
	if af == null:
		return
	var sim := MatchSim.new([af, af], [id, id], [{}, {}])
	sim.training = true
	sim.scrap_anytime = true
	var h: Har = sim.hars[0]
	for tick: int in 100:
		sim.step([A.ACT_STOP, A.ACT_STOP])
	assert_true(not h.is_move_chain_allowed(af.get_move(37)), "chain-only scrap is not an opener")
	assert_true(not h.is_move_chain_allowed(af.get_move(38)), "second link cannot start from idle")
	h.state = Har.STATE_SCRAP
	h.set_ani(37, false)
	for tick: int in 40:
		if h.frame_isset(ScriptTag.JN):
			break
		sim.step([A.ACT_STOP, A.ACT_STOP])
	assert_true(h.is_move_chain_allowed(af.get_move(38)), "explicit JN survives training override")
	sim.step([A.ACT_UP | A.ACT_PUNCH, A.ACT_STOP])
	assert_eq(h.anim_id, 38, "take scrap follow-up")
	for obj: SimObject in sim.objects:
		obj.enemy = null
		obj.world = null


func test_scrap_blocked_by_default_and_allowed_with_option() -> void:
	var af: AfFile = OriginalData.load_af(0)
	if af == null:
		return
	var scrap: Dictionary = {}
	for mv: Dictionary in MoveList.flatten(MoveList.build(af)):
		if int(mv.group) == MoveList.G_SCRAP:
			scrap = mv
			break
	if scrap.is_empty():
		return
	# default: a fresh MatchSim never has the bypass, other modes are unchanged
	assert_true(not MatchSim.new([af, af], [0, 0], [{}, {}]).scrap_anytime, "bypass off by default")
	var sim: MatchSim = _sim()
	var t: TrainingSession = TrainingSession.new()
	_run(sim, t, 120)
	sim.hars[1].pos_x = sim.hars[0].pos_x + Fixedpt.from_int(90)
	_hold_inputs(sim, t, MoveList.demo_actions(scrap))
	assert_true(sim.hars[0].state != Har.STATE_SCRAP, "scrap refused while the opponent is not defeated")
	# option on: same inputs start the scrap and the dummy is put into the defeated state
	sim = _sim()
	t = TrainingSession.new()
	t.always_scrap = true
	_run(sim, t, 120)
	sim.hars[1].pos_x = sim.hars[0].pos_x + Fixedpt.from_int(90)
	var started: bool = false
	for a: int in MoveList.demo_actions(scrap):
		sim.events.clear()
		sim.step([a, A.ACT_STOP])
		t.after_step(sim)
		if sim.hars[0].state == Har.STATE_SCRAP:
			started = true
			break
	assert_true(started, "scrap performed with the option on")
	assert_eq(sim.hars[1].state, Har.STATE_DEFEAT, "dummy put into the defeated state")
	assert_true(not sim.over and sim.arena_state == MatchSim.ARENA_FIGHTING, "no KO/round event raised")
	# afterwards the session resets positions
	var reset_seen: bool = false
	for i: int in 2000:
		sim.events.clear()
		sim.step([A.ACT_STOP, A.ACT_STOP])
		t.after_step(sim)
		if sim.hars[1].state != Har.STATE_DEFEAT and sim.hars[0].state != Har.STATE_DONE and sim.hars[0].state != Har.STATE_SCRAP:
			reset_seen = true
			break
	assert_true(reset_seen, "dummy resets after the scrap")
	TrainingSession.saved.clear()
