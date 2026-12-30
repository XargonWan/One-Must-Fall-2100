## Shadow Grab (D,D+P, AF move 16 -> objects 37/39/40/50): the shadow image drops behind the
## opponent and its object 50 carries the `ua` tag, which must hold the enemy in the damage
## animation (sim_object player_run_apply). Regression: `ua` used to run only for HAR objects.
extends TestBase
const A = preload("res://src/simulation/arena_const.gd")


func test_shadow_grab_holds_opponent_both_facings() -> void:
	if OriginalData.load_af(1) == null:
		print("     (skipped: FIGHTR*.AF not available)")
		return
	var pil: Dictionary = {"power": 10, "agility": 10, "endurance_level": 10}
	for flip: int in 2:
		var sim: MatchSim = MatchSim.new([OriginalData.load_af(1), OriginalData.load_af(0)], [1, 0], [pil, pil], 5)
		var c: InputController = InputController.new()
		var c2: InputController = InputController.new()
		var t: int = 0
		while sim.arena_state != MatchSim.ARENA_FIGHTING and t < 2000:
			sim.step([c.poll(0), c2.poll(0)]); t += 1
		var sx: int = 100 if flip == 0 else 220
		var ox: int = 180 if flip == 0 else 140
		sim.hars[0].pos_x = Fixedpt.from_int(sx)
		sim.hars[1].pos_x = Fixedpt.from_int(ox)
		for k: int in 3:
			sim.step([c.poll(0), c2.poll(0)])
		for h: int in [A.ACT_DOWN, A.ACT_DOWN, 0, A.ACT_DOWN, A.ACT_DOWN | A.ACT_PUNCH]:
			sim.step([c.poll(h), c2.poll(0)])
		var held: bool = false
		var behind: bool = false
		for k: int in 200:
			sim.step([c.poll(0), c2.poll(0)])
			for o: SimObject in sim.objects:
				if o is Har or o.anim_id != 50:
					continue
				# behind the opponent, on the far side from Shadow
				behind = behind or (o.px() - ox) * (ox - sx) > 0
				held = held or sim.hars[1].anim_id == Har.ANIM_DAMAGE
		assert_eq(behind, true, "shadow image lands behind the opponent (flip %d)" % flip)
		assert_eq(held, true, "grab object 50 holds the opponent in damage anim (flip %d)" % flip)
