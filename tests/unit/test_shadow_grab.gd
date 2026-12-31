## Shadow Grab (D,D+P, AF move 16 -> objects 37/39/40/50): the shadow image drops behind the
## opponent and its object 50 carries the `ua` tag, which must hold the enemy in the damage
## animation (sim_object player_run_apply). Regression: `ua` used to run only for HAR objects.
extends TestBase
const A = preload("res://src/simulation/arena_const.gd")


func test_shadow_grab_timeout_and_punch_release_both_facings() -> void:
	if OriginalData.load_af(1) == null:
		print("     (skipped: FIGHTR*.AF not available)")
		return
	for flip: int in 2:
		var timeout := _grab(flip, false)
		var punch := _grab(flip, true)
		assert_eq(timeout, [50, 127, 135, 0], "natural hold, release, idle, damage (flip %d)" % flip)
		assert_eq(punch, [50, 63, 78, 23], "punch breaks hold before timeout (flip %d)" % flip)


# Zero-based steps after D+P. Both runs walk into range; only the punch differs.
func _grab(flip: int, punch: bool) -> Array:
	var pil: Dictionary = {"power": 10, "agility": 10, "endurance_level": 10}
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
	var victim: Har = sim.hars[1]
	var hp := victim.health
	var start := -1
	var release := -1
	var idle := -1
	var behind := false
	for k: int in 160:
		var action := 0
		if k >= 51 and k < 61:
			action = A.ACT_RIGHT if flip == 0 else A.ACT_LEFT
		elif punch and k == 62:
			action = A.ACT_PUNCH
		sim.step([c.poll(action), c2.poll(0)])
		var holding := false
		for o: SimObject in sim.objects:
			if not o is Projectile:
				continue
			if o.anim_id == 50 and victim.anim_id == Har.ANIM_DAMAGE:
				holding = true
				behind = behind or (o.px() - ox) * (ox - sx) > 0
				if start < 0:
					start = k
			elif o.anim_id == 51 and release < 0:
				release = k
				assert_eq(hp - victim.health, 23 if punch else 0, "damage at release")
		if start >= 0 and release < 0:
			assert_eq(holding and victim.health == hp, true, "unbroken hold before release at step %d" % k)
		if start >= 0 and idle < 0 and victim.anim_id == Har.ANIM_IDLE:
			idle = k
	assert_eq(behind, true, "shadow image lands behind the opponent (flip %d)" % flip)
	assert_eq(victim.state, Har.STATE_STANDING, "victim recovers after release")
	return [start, release, idle, hp - victim.health]
