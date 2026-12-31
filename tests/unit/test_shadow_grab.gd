## Shadow Grab (D,D+P, AF move 16 -> objects 37/39/40/50): the shadow image drops behind the
## opponent and its object 50 carries the `ua` tag, which must hold the enemy in the damage
## animation (sim_object player_run_apply). Regression: `ua` used to run only for HAR objects.
extends TestBase
const A = preload("res://src/simulation/arena_const.gd")
const HarFx = preload("res://src/presentation/har_fx.gd")


func test_clone_lifts_and_restores_contact_shadow() -> void:
	var host := Node.new()
	var view := HarView3D.new()
	view.setup(host, ["shadow", "shadow"], PackedColorArray(), "")
	if view.blobs[0] != null:
		var mat: ShaderMaterial = view.blobs[0].material_override
		for hide: float in [1.0, 0.5, 0.0]:
			view.blob_hide[0] = hide
			view.update(0, 60, A.FLOOR, true, Har.ANIM_IDLE, 0, true, 0)
			assert_eq(mat.get_shader_parameter("opacity"), 1.0 - hide)
	host.free()


func test_shadow_air_and_finisher_clones() -> void:
	if OriginalData.load_af(1) == null or OriginalData.load_af(0) == null:
		return
	var fx := HarFx.new()
	fx.data = HarFx.load_data()
	fx.har_names.append("shadow")
	fx.view = HarView3D.new()
	fx.view.poses.append(HarView3D.load_poses("shadow"))
	for dir: int in [1, -1]:
		for mid: int in [44, 61, 64]:
			_check_clones(fx, mid, dir)


func _check_clones(fx: HarFx, mid: int, dir: int) -> void:
	var af := OriginalData.load_af(1)
	var pil := {"power": 10, "agility": 10, "endurance_level": 10}
	var sim := MatchSim.new([af, OriginalData.load_af(0)], [1, 0], [pil, pil], 5)
	var c := InputController.new()
	var d := InputController.new()
	for t in 2000:
		if sim.arena_state == MatchSim.ARENA_FIGHTING:
			break
		sim.step([c.poll(0), d.poll(0)])
	sim.scrap_anytime = mid != 44 # training finishers only
	var h: Har = sim.hars[0]
	var v: Har = sim.hars[1]
	var hp := v.health
	h.pos_x = Fixedpt.from_int(160 - dir * 100)
	v.pos_x = Fixedpt.from_int(160 + dir * 100)
	var actions: Array[int] = [0, 0, 0]
	if mid == 44:
		actions.append(A.ACT_UP)
	actions.append_array(MoveList.demo_actions(MoveList.parse(af.moves[mid].move_string)))
	var seen := {}
	var started := false
	var reacted := false
	for t in 120:
		var mask := actions[t] if t < actions.size() else 0
		sim.step([c.poll(mask if dir == 1 else MoveList.mirror(mask)), d.poll(0)])
		started = started or h.anim_id == mid
		reacted = reacted or v.anim_id == Har.ANIM_DAMAGE
		for o: SimObject in sim.objects:
			if not o is Projectile or o.anim_id not in [34, 35, 62, 63, 65]:
				continue
			if o.cur_sprite_id < 0:
				assert_true(not fx.covers(o, 0), "no replacement without a pose")
				if o.anim_id == 34:
					assert_eq([(o.px() - h.px()) * dir, o.py()], [39, 81], "air clone spawn")
				continue
			if not seen.has(o.anim_id):
				seen[o.anim_id] = [o.direction * dir, (o.px() - h.px()) * dir, o.py()]
				fx.quality = 0
				assert_true(not fx.covers(o, 0), "FX off preserves sprite")
				fx.quality = 2
				assert_true(fx.covers(o, 0), "clone %d replaces sprite" % o.anim_id)
				var view: Object = fx.view
				fx.view = null
				assert_true(not fx.covers(o, 0), "no model view preserves sprite")
				fx.view = view
			assert_true(fx.view.has_pose(0, o.anim_id, o.cur_sprite_id), "visible clone pose")
	assert_true(started and reacted, "move %d and victim reaction" % mid)
	assert_eq(hp - v.health, 31 if mid == 44 else 0)
	match mid:
		44:
			# First visible frame is one velocity step beyond the spawn point.
			assert_eq(seen.get(34), [1, 52, 86])
			assert_eq(seen.get(35), [1, 169, 131])
			assert_eq(h.anim_id, Har.ANIM_IDLE)
		61:
			assert_eq(seen.get(62), [1, 148, 190])
			assert_eq(seen.get(63), [-1, 237, 190])
		64:
			assert_eq(seen.get(65), [1, 200, 190])
	for o: SimObject in sim.objects:
		o.enemy = null
		o.world = null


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
