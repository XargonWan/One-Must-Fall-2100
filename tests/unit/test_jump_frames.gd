## Jumps never vanish or sink: every jump sprite has a pose, the 3D model's lowest point follows the sprite
## (AfFile shifts the jump sprites up by JUMP_COORD_ADJUSTMENT, the pose library is unshifted: the view applies it),
## never dips more than 4 px below the floor line, and the neutral jump lasts as many ticks as the port's
## upstream-identical sim gives (pinned; any frame-duration/speed regression changes it).
extends TestBase

const A = preload("res://src/simulation/arena_const.gd")
const NAMES: Array = ["jaguar", "shadow", "thorn", "pyros", "electra", "katana", "shredder", "flail", "gargoyle", "chronos", "nova"]
## ticks of a neutral jump (agility 10, default settings) from the HAR's first anim-1 tick to landing
const NEUTRAL_TICKS: Array = [22, 24, 22, 25, 21, 24, 23, 24, 27, 21, 23]


func _jump(af: AfFile, id: int, dirbit: int) -> Array:
	var pil: Dictionary = {"power": 10, "agility": 10, "endurance_level": 10}
	var sim := MatchSim.new([af, af], [id, id], [pil, pil], 5)
	var c := InputController.new()
	var c2 := InputController.new()
	var t := 0
	while sim.arena_state != MatchSim.ARENA_FIGHTING and t < 3000:
		sim.step([c.poll(0), c2.poll(0)])
		t += 1
	return [sim, c, c2]


func test_every_jump_sprite_has_a_pose() -> void:
	for i: int in 11:
		var af := OriginalData.load_af(i)
		if af == null:
			return
		var poses: Dictionary = HarView3D.load_poses(NAMES[i]).get("1", {})
		for s: int in af.get_move(Har.ANIM_JUMPING).sprites.size():
			assert_eq(poses.has(str(s)), true, "%s jump sprite %d has a pose" % [NAMES[i], s])


func test_neutral_jump_ticks_and_model_stays_above_floor() -> void:
	var sc := SpriteCache.new()
	sc.setup(PackedColorArray(), SpriteCache.load_altpal(), [[16, 16, 16], [16, 16, 16]])
	for id: int in 11:
		var af := OriginalData.load_af(id)
		if af == null:
			return
		var r: Array = _jump(af, id, 0)
		var sim: MatchSim = r[0]
		var h: Har = sim.hars[0]
		var view := HarView3D.new()
		var parent := Node.new()
		view.setup(parent, [NAMES[id], NAMES[id]], sc.base_palette, "")
		view.blend_enabled = false
		var geo: Dictionary = {}
		var sk := view.skeletons[0]
		for b: int in sk.get_bone_count():
			geo[b] = PackedVector3Array()
		HarStage3D.rest_points(view.models[0], geo)
		var ticks := 0
		var started := false
		var worst_low := -INF
		var worst_gap := 0.0
		for n: int in 300:
			sim.step([(r[1] as InputController).poll(A.ACT_UP if n < 2 else 0), (r[2] as InputController).poll(0)])
			if h.anim_id != Har.ANIM_JUMPING:
				if started:
					break
				continue
			started = true
			ticks += 1
			var sp := h.current_sprite()
			view._last_key[0] = ""
			view._anim[0] = -1
			var shown := view.update(0, 160.0, h.py() + h.o_correction_y, true, h.anim_id, h.cur_sprite_id, true, 0.0, false, h.y_percent / 100.0, h.py() + sp.y + h.o_correction_y, h)
			assert_eq(shown, true, "%s jump tick %d model visible" % [NAMES[id], ticks])
			var low := -INF
			for b: int in geo:
				var pts: PackedVector3Array = geo[b]
				if pts.is_empty():
					continue
				var pose := view.models[0].transform * HarView3D._current_pose(sk, b)
				for p: Vector3 in pose * pts:
					low = maxf(low, 200.0 - A.FLOOR - p.y / HarView3D.PX)
			var sprite_bottom := float(h.py() + h.o_correction_y - A.FLOOR + sp.y + sp.h)
			worst_low = maxf(worst_low, low)
			worst_gap = maxf(worst_gap, absf(low - sprite_bottom))
		print("     jump %s ticks=%d lowest=%.1f gap=%.1f" % [NAMES[id], ticks, worst_low, worst_gap])
		assert_eq(ticks, NEUTRAL_TICKS[id], "%s neutral jump ticks" % NAMES[id])
		assert_eq(worst_low <= 4.0, true, "%s lowest point %.1f px vs floor (<= 4)" % [NAMES[id], worst_low])
		# before the fix the gap was 53..62 px for every HAR; remaining spread is pose-fit error (gargoyle wings 26)
		assert_eq(worst_gap <= 30.0, true, "%s model vs sprite bottom %.1f px (<= 30)" % [NAMES[id], worst_gap])
		parent.free()
		for obj: SimObject in sim.objects:
			obj.enemy = null
			obj.world = null
