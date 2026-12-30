## Back + KICK must give each HAR's back-kick move (move string K4) for both facings, both
## players and every timing where the direction is held on/before the kick tick. Kick strictly
## before the direction (or direction released first) gives the plain K, exactly as upstream har_act.
extends TestBase
const A = preload("res://src/simulation/arena_const.gd")
func _run(a, pl, swap, pre, kind):
	# pl: player index of tested har; swap: put tested har on right side (faces left)
	var af = OriginalData.load_af(a)
	var pil = {"power": 10, "agility": 10, "endurance_level": 10}
	var afs = [af, OriginalData.load_af(0)] if pl == 0 else [OriginalData.load_af(0), af]
	var ids = [a, 0] if pl == 0 else [0, a]
	var sim = MatchSim.new(afs, ids, [pil, pil], 5)
	var cs = [InputController.new(), InputController.new()]
	var t = 0
	while sim.arena_state != MatchSim.ARENA_FIGHTING and t < 2000:
		sim.step([cs[0].poll(0), cs[1].poll(0)]); t += 1
	for k in 20: sim.step([cs[0].poll(0), cs[1].poll(0)])
	var me = sim.hars[pl]; var en = sim.hars[1-pl]
	var cx = Fixedpt.from_int(160)  # place
	if swap:
		me.pos_x = Fixedpt.from_int(220); en.pos_x = Fixedpt.from_int(100)
	else:
		me.pos_x = Fixedpt.from_int(100); en.pos_x = Fixedpt.from_int(220)
	for k in 5: sim.step([cs[0].poll(0), cs[1].poll(0)])
	me.direction = A.FACE_LEFT if swap else A.FACE_RIGHT
	var back = A.ACT_RIGHT if swap else A.ACT_LEFT
	# schedule: array of held per tick
	var seq = []
	match kind:
		"before": 
			for i in pre: seq.append(back)
			seq.append(back | A.ACT_KICK); seq.append(back | A.ACT_KICK); seq.append(back)
		"after":  # kick first, back `pre` frames later (pre>=1)
			seq.append(A.ACT_KICK)
			for i in pre-1: seq.append(0)
			seq.append(back | A.ACT_KICK); seq.append(back)
		"released": # back held 6 frames, released `pre` frames, then kick alone
			for i in 6: seq.append(back)
			for i in pre: seq.append(0)
			seq.append(A.ACT_KICK); seq.append(A.ACT_KICK)
		"kickthenback_hold": # kick pressed alone 1 frame then back+kick held
			pass
	var got = -1
	for h in seq:
		var inp = [0,0]; inp[pl] = h
		var c0 = cs[0].poll(inp[0]); var c1 = cs[1].poll(inp[1])
		sim.step([c0, c1])
		if got < 0 and me.anim_id >= 15 and me.anim_id < 70 and me.executing_move: got = me.anim_id
	for k in 3:
		sim.step([cs[0].poll(0), cs[1].poll(0)])
		if got < 0 and me.executing_move and me.anim_id >= 15: got = me.anim_id
	return got

func _back_kick_id(af: AfFile) -> int:
	for mid: int in range(15, 70):
		var m: AfFile.AfMove = af.get_move(mid)
		if m != null and m.move_string == "K4":
			return mid
	return -1


func test_back_kick_all_hars_all_facings() -> void:
	if OriginalData.load_af(0) == null:
		print("     (skipped: FIGHTR*.AF not available)")
		return
	var wrong: Array = []
	var n: int = 0
	for a: int in 11:
		var af: AfFile = OriginalData.load_af(a)
		var bk: int = _back_kick_id(af)
		assert_true(bk > 0, "HAR %d has K4" % a)
		for pl: int in 2:
			for swap: bool in [false, true]:
				for pre: int in [0, 1, 2, 3, 5, 10]:
					n += 1
					var g: int = _run(a, pl, swap, pre, "before")
					if g != bk:
						wrong.append("har%d p%d swap%s pre%d -> %d" % [a, pl, swap, pre, g])
	assert_eq(wrong.size(), 0, "back+kick wrong in %d/%d: %s" % [wrong.size(), n, str(wrong.slice(0, 5))])


func test_kick_before_back_is_plain_kick_like_upstream() -> void:
	if OriginalData.load_af(0) == null:
		return
	# Jaguar: KICK one tick before BACK registers K (id 41), the upstream behaviour.
	assert_eq(_run(0, 0, false, 1, "after"), 41, "kick first -> plain K")
	assert_eq(_run(0, 1, true, 1, "after"), 41, "kick first -> plain K (P2 facing left)")
