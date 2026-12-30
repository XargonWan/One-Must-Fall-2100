## Fight score + flying score texts as in OMF 2097 (score.c / arena.c); docs/design/SCORE_TEXT.md.
extends TestBase


func _k(diff: int = 4) -> ScoreKeeper:
	var k: ScoreKeeper = ScoreKeeper.new()
	k.difficulty = diff
	return k


func test_format_commas() -> void:
	assert_eq(ScoreKeeper.format(0), "0")
	assert_eq(ScoreKeeper.format(1200), "1,200")
	assert_eq(ScoreKeeper.format(1234567), "1,234,567")
	assert_eq(ScoreKeeper.format(-1500), "-1,500")


func test_hit_scales_by_difficulty_and_secret() -> void:
	var k: ScoreKeeper = _k(2) # veteran 0.6
	k.hit(1000)
	assert_eq(k.score, 600)
	k.secret_multiplier = 5
	k.hit(1000)
	assert_eq(k.score, 600 + 3000)
	var t: ScoreKeeper = _k(5)
	t.tournament = true # steel 1.5
	t.hit(1000)
	assert_eq(t.score, 1500)


func test_consecutive_hits_text_needs_more_than_three() -> void:
	var k: ScoreKeeper = _k()
	for i: int in 3:
		k.hit(100)
	assert_true(not k.interrupt(80))
	assert_eq(k.texts.size(), 0)
	for i: int in 4:
		k.hit(100)
	assert_true(k.interrupt(80))
	assert_eq(String(k.texts[0].text), "4 CONSECUTIVE HITS 400")
	assert_eq(k.texts[0].start, Vector2i(80, 130))
	assert_eq(k.consecutive_hits, 0)


func test_combo_text_is_four_times_points() -> void:
	var k: ScoreKeeper = _k()
	k.hit(100)
	assert_true(not k.end_combo(50)) # a single hit is no combo
	k.hit(100)
	k.hit(100)
	assert_true(k.end_combo(50))
	assert_eq(String(k.texts[0].text), "2 HIT COMBO 800")
	assert_eq(int(k.texts[0].points), 800)


func test_zero_point_hits_show_text_without_number() -> void:
	var k: ScoreKeeper = _k()
	for i: int in 5:
		k.hit(0)
	k.interrupt(10)
	assert_eq(String(k.texts[0].text), "5 CONSECUTIVE HITS")


func test_bonus_texts() -> void:
	var k: ScoreKeeper = _k(4)
	k.on_scrap()
	k.on_done()
	assert_eq(String(k.texts[0].text), "SCRAP BONUS 100,000")
	var d: ScoreKeeper = _k(4)
	d.on_scrap()
	d.on_destruction()
	d.on_done()
	assert_eq(String(d.texts[0].text), "DESTRUCTION BONUS 200,000")
	d.on_done() # only once
	assert_eq(d.texts.size(), 1)
	var v: ScoreKeeper = _k(4)
	v.victory(100)
	assert_eq(String(v.texts[0].text), "PERFECT ROUND 200,000")
	assert_eq(String(v.texts[1].text), "VITALITY 200,000")
	var v2: ScoreKeeper = _k(4)
	v2.victory(50)
	assert_eq(v2.texts.size(), 1)
	assert_eq(String(v2.texts[0].text), "VITALITY 100,000")
	assert_eq(v2.texts[0].start, Vector2i(160, 100))


func test_text_flies_after_hang_time_and_pays_out() -> void:
	var k: ScoreKeeper = _k()
	k.add("X", 700, Vector2i(160, 100))
	for i: int in 26:
		k.tick()
	assert_eq(float(k.texts[0].position), 1.0) # still hanging (age <= 25 while ticking)
	for i: int in 200:
		k.tick()
	assert_eq(k.texts.size(), 0)
	assert_eq(k.score, 700)


func test_second_text_waits_for_first() -> void:
	var k: ScoreKeeper = _k()
	k.add("A", 1, Vector2i(160, 100))
	k.add("B", 1, Vector2i(160, 100))
	assert_eq(k.visible_texts().size(), 2) # both age 0: score.c only gates once lastage > 0
	k.tick()
	assert_eq(k.visible_texts().size(), 1) # the first moved on, the second queues behind it
	for i: int in 60:
		k.tick()
	assert_eq(k.visible_texts().size(), 2)


func test_positions() -> void:
	var k: ScoreKeeper = _k()
	var t: Dictionary = {"start": Vector2i(160, 100), "position": 1.0}
	assert_eq(k.text_pos(t, 40.0), Vector2(140, 100))
	t.position = 0.0
	assert_eq(k.text_pos(t, 40.0), Vector2(4, 32))
	k.right_side = true
	assert_eq(k.text_pos(t, 40.0), Vector2(276, 32))


func test_match_sim_scores_hits_and_round_win() -> void:
	var af: AfFile = OriginalData.load_af(0)
	if af == null:
		return
	var pil: Dictionary = {"power": 10, "agility": 10, "endurance_level": 10}
	var sim: MatchSim = MatchSim.new([af, af], [0, 0], [pil, pil], 5)
	sim.player_is_ai = [false, true]
	sim.scores[0].selectable = true
	sim.scores[1].selectable = false
	var mv: AfFile.AfMove = AfFile.AfMove.new()
	mv.points = 400
	sim.on_har_event(sim.hars[1], Har.EV_TAKE_HIT, mv, 0)
	assert_eq(sim.scores[0].score, 400) # human attacker scores
	sim.on_har_event(sim.hars[0], Har.EV_TAKE_HIT, mv, 0)
	assert_eq(sim.scores[1].score, 0) # AI attacker: points hidden
	assert_eq(sim.scores[1].combo_hits, 0 + 1)
	sim.training = true
	sim.on_har_event(sim.hars[1], Har.EV_TAKE_HIT, mv, 0)
	assert_eq(sim.scores[0].score, 400) # training: no scoring
