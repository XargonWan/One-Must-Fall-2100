## AiController (port of ai_controller.c): pure helpers run without data; a CPU match needs FIGHTR*.AF.
extends TestBase
const A = preload("res://src/simulation/arena_const.gd")


func test_char_to_act_merges_buttons() -> void:
	var ai := AiController.new(1, 1, 0, 5)
	# "P63" newest-first: last char pressed first; at pos 1 ('6') the preceding 'P' merges in
	ai.move_str_pos = 1
	var act: int = ai.char_to_act("P63", A.FACE_RIGHT)
	assert_eq(act, A.ACT_RIGHT | A.ACT_PUNCH, "6+P facing right")
	assert_eq(ai.move_str_pos, 0, "lookahead consumed P")
	ai.move_str_pos = 2
	assert_eq(ai.char_to_act("P63", A.FACE_LEFT), A.ACT_DOWN | A.ACT_LEFT, "3 mirrored facing left")


func test_personality_table_and_difficulty() -> void:
	var ai := AiController.new(1, 0, 4, 1) # Shirro, settings difficulty 0
	assert_eq(ai.difficulty, 1, "difficulty + 1")
	assert_eq(ai.pilot["ap_throw"], 75, "shirro throw ability")
	assert_eq(ai.pilot["learning"], 200, "learning 2.0 in hundredths")
	assert_eq(ai.smart_usually(), false, "punching bag is never smart")
	var hard := AiController.new(1, 5, 10, 1)
	var smart: int = 0
	for i: int in 1000:
		if hard.smart_usually():
			smart += 1
	assert_eq(smart > 850, true, "difficulty 6 is smart ~92%% (%d/1000)" % smart)


func test_cpu_uses_specials() -> void:
	var af0: AfFile = OriginalData.load_af(0)
	if af0 == null:
		print("     (skipped: FIGHTR0.AF not available)")
		return
	var pil: Dictionary = {"power": 10, "agility": 10, "endurance_level": 10}
	var sim: MatchSim = MatchSim.new([af0, af0], [0, 0], [pil, pil], 9)
	var ais: Array = [AiController.new(0, 5, 0, 3), AiController.new(1, 5, 9, 4)]
	ais[0].attach(sim)
	ais[1].attach(sim)
	var moves: Dictionary = {}
	var t: int = 0
	while t < 20000 and not sim.finished:
		sim.step([ais[0].poll(sim), ais[1].poll(sim)])
		for h: Har in sim.hars:
			if h.executing_move:
				moves[h.anim_id] = true
		t += 1
	print("     distinct attack animations: ", moves.size())
	assert_eq(sim.finished, true, "match finished")
	assert_eq(moves.size() >= 6, true, "varied moveset")
