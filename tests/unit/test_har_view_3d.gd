extends TestBase


func test_view_basis_turns_front_toward_camera() -> void:
	# models face +X, camera looks along -Z: a yawed fighter shows its front (+Z component > 0)
	var r: Vector3 = HarView3D.view_basis(45.0, true) * Vector3(1, 0, 0)
	assert_eq(r.z > 0.6 and r.x > 0.6, true, "right-facing front turned toward camera")
	var l: Vector3 = HarView3D.view_basis(45.0, false) * Vector3(1, 0, 0)
	assert_eq(l.z > 0.6 and l.x < -0.6, true, "left-facing (mirrored) front turned toward camera")
	assert_eq(HarView3D.view_basis(0.0, true).is_equal_approx(Basis()), true, "yaw 0 = side profile")
	assert_eq((HarView3D.view_basis(30.0, true) * Vector3.UP).is_equal_approx(Vector3.UP), true, "feet stay on ground")


func test_library_yaw_only_for_format_2() -> void:
	assert_eq(HarView3D.library_yaw({"yaw_deg": 40.0}), 0.0, "format 1 ignores yaw")
	assert_eq(HarView3D.library_yaw({"format": 2, "yaw_deg": 40.0}), 40.0, "format 2 yaw")


func test_every_har_has_view_and_poses() -> void:
	for har: String in ["jaguar", "shadow", "thorn", "pyros", "electra", "katana", "shredder", "flail",
			"gargoyle", "chronos", "nova"]:
		var p: String = "res://data/hars/%s/view.json" % har
		assert_eq(FileAccess.file_exists(p), true, p)
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
		assert_eq(v is Dictionary and float(v.get("yaw_deg", -1)) >= 0.0, true, "%s yaw" % har)
		assert_eq(HarView3D.load_poses(har).size() > 0, true, "%s poses" % har)


func test_idle_plants_soles_despite_lower_arm_and_releases_on_exit() -> void:
	var id := MatchSetup.HAR_NAMES.find("THORN")
	var af := OriginalData.load_af(id)
	if af == null:
		return
	var sim := MatchSim.new([af, af], [id, id], [{}, {}])
	var h: Har = sim.hars[0]
	h.set_ani(Har.ANIM_IDLE, true)
	var view := HarView3D.new()
	var sc := SpriteCache.new()
	sc.setup(PackedColorArray(), SpriteCache.load_altpal(), [[16, 16, 16], [16, 16, 16]])
	var parent := Node.new()
	view.setup(parent, ["thorn", "thorn"], sc.base_palette, "")
	var floor_y := (200 - ArenaConst.FLOOR) * HarView3D.PX
	for i: int in 2:
		view.update(i, 100, ArenaConst.FLOOR, i == 0, h.anim_id, 0, true, 0, false, 1, 0, h)
		assert_true(absf(_support(view, i) - 4.0) < 0.001, "idle sole, not arm")
		h.set_ani(41, false)
		view.update(i, 100, ArenaConst.FLOOR, i == 0, h.anim_id, 0, true, 0, false, 1, 0, h)
		assert_true(absf(_support(view, i) - 4.0) < 0.1, "no step on stance exit")
		view._blend_t0[i] = Time.get_ticks_usec() - 25000
		view._step_blend(i)
		assert_true(absf(_support(view, i) - 3.0) < 0.1, "continuous release")
		view._blend_t0[i] -= 25000
		view._step_blend(i)
		assert_true(is_equal_approx(snappedf((floor_y - view.models[i].position.y) / HarView3D.PX, 0.25), 2.75), "hover to +2 edge")
		view.update(i, 100, ArenaConst.FLOOR - 10, i == 0, h.anim_id, 0, true, 0, false, 1, 0, h)
		assert_true(is_equal_approx(view.models[i].position.y, floor_y + 10 * HarView3D.PX), "air")
		h.set_ani(Har.ANIM_IDLE, true)
	parent.free()
	for obj: SimObject in sim.objects:
		obj.enemy = null
		obj.world = null


func test_rigid_base_stays_planted_through_attack_blend() -> void:
	var id := MatchSetup.HAR_NAMES.find("PYROS")
	var af := OriginalData.load_af(id)
	if af == null:
		return
	var sim := MatchSim.new([af, af], [id, id], [{}, {}])
	var view := HarView3D.new()
	var parent := Node.new()
	view.setup(parent, ["pyros", "pyros"], PackedColorArray(), "")
	for i: int in 2:
		var h: Har = sim.hars[i]
		h.set_ani(27, false)
		for f: int in [2, 3]:
			view.update(i, 100, ArenaConst.FLOOR, i == 0, 27, f, true, 0, false, 1, 0, h)
		view._blend_t0[i] = Time.get_ticks_usec() - 16000
		view._step_blend(i)
		assert_true(absf(_support(view, i)) < 0.1, "rigid hem at grounded blend")
		view.update(i, 100, ArenaConst.FLOOR - 12, i == 0, 27, 3, true, 0, false, 1, 0, h)
		assert_true(is_equal_approx(view.models[i].position.y, (212 - ArenaConst.FLOOR) * HarView3D.PX), "airborne base uncorrected")
	parent.free()
	for obj: SimObject in sim.objects:
		obj.enemy = null
		obj.world = null


func _support(view: HarView3D, i: int) -> float:
	var bottom := -INF
	for index: int in view._feet[i]:
		var pose := view.models[i].transform * HarView3D._current_pose(view.skeletons[i], index)
		for point: Vector3 in view._feet[i][index]:
			bottom = maxf(bottom, 200 - ArenaConst.FLOOR - (pose * point).y / HarView3D.PX)
	return bottom


func test_contact_band_uses_opaque_rows_and_skips_lifts() -> void:
	var move := AfFile.AfMove.new()
	move.category = Har.CAT_HIGH
	for y: int in [1, 2]:
		var sprite := AfFile.AfSprite.new()
		sprite.y = y
		sprite.w = 1
		sprite.h = 2
		sprite.pixels = PackedByteArray([1, 0])
		move.sprites.append(sprite)
	assert_eq(HarView3D.contact_band(move), Vector2(2, 3))
	move.category = Har.CAT_JUMPING
	assert_eq(HarView3D.contact_band(move), Vector2.INF)
	move.category = Har.CAT_HIGH
	move.sprites[0].y = -2
	assert_eq(HarView3D.contact_band(move), Vector2.INF)
	move.sprites[0].y = 0
	assert_eq(HarView3D.contact_band(move), Vector2.INF)


func test_walk_accepts_rolling_contact_but_not_air_or_wide_travel() -> void:
	var move := AfFile.AfMove.new()
	move.id = Har.ANIM_WALKING
	for edge: int in [2, 4, 5, 4, 2]:
		var sprite := AfFile.AfSprite.new()
		sprite.y = edge - 1
		sprite.w = 1
		sprite.h = 1
		sprite.pixels = PackedByteArray([1])
		move.sprites.append(sprite)
	assert_eq(HarView3D.contact_band(move), Vector2(2, 5))
	move.sprites[0].y = 0
	assert_eq(HarView3D.contact_band(move), Vector2.INF)
	move.sprites[0].y = -2
	assert_eq(HarView3D.contact_band(move), Vector2.INF)


func test_idle_accepts_deeper_rolling_contact_without_relaxing_attacks() -> void:
	var move := AfFile.AfMove.new()
	move.id = Har.ANIM_IDLE
	for edge: int in [5, 6, 7]:
		var sprite := AfFile.AfSprite.new()
		sprite.y = edge - 1
		sprite.w = 1
		sprite.h = 1
		sprite.pixels = PackedByteArray([1])
		move.sprites.append(sprite)
	assert_eq(HarView3D.contact_band(move), Vector2(5, 7))
	move.id = 41
	move.category = Har.CAT_HIGH
	assert_eq(HarView3D.contact_band(move), Vector2.INF)
	move.id = Har.ANIM_IDLE
	move.sprites[0].y = 3
	assert_eq(HarView3D.contact_band(move), Vector2.INF)
	move.sprites[0].y = 7
	assert_eq(HarView3D.contact_band(move), Vector2.INF)


func _leg_skeleton() -> Skeleton3D:
	var sk: Skeleton3D = Skeleton3D.new()
	for nm: String in ["thigh_r", "shin_r", "foot_r"]:
		sk.add_bone(nm)
	sk.set_bone_parent(1, 0)
	sk.set_bone_parent(2, 1)
	sk.set_bone_rest(0, Transform3D(Basis(), Vector3(0, 2, 0)))
	sk.set_bone_rest(1, Transform3D(Basis(), Vector3(0, -1, 0)))
	sk.set_bone_rest(2, Transform3D(Basis(), Vector3(0, -1, 0)))
	return sk


func test_pose_scale_stretches_limb_and_keeps_children_size() -> void:
	var sk: Skeleton3D = _leg_skeleton()
	var rest: Array = HarView3D.rest_of(sk)
	var base: Array = HarView3D.pose_globals(sk, rest, {"b": {}})
	var same: Array = HarView3D.pose_globals(sk, rest, {"b": {}, "scale": {"thigh_r": 1.0}})
	assert_eq((same[2] as Transform3D).is_equal_approx(base[2]), true, "scale 1 = no-op")
	var pose: Dictionary = {"b": {}, "scale": {"thigh_r": 1.5, "shin_r": 2.0}}
	var g: Array = HarView3D.pose_globals(sk, rest, pose)
	assert_eq(is_equal_approx((g[1] as Transform3D).origin.y, 2.0 - 1.5), true, "shin joint moves 1.5x down")
	assert_eq(is_equal_approx((g[2] as Transform3D).origin.y, 2.0 - 1.5 - 2.0), true, "foot joint: +shin 2x")
	assert_eq(is_equal_approx((g[0] as Transform3D).basis.y.length(), 1.5), true, "thigh basis stretched along its axis")
	assert_eq(is_equal_approx((g[0] as Transform3D).basis.x.length(), 1.0), true, "thigh width unchanged")
	assert_eq((g[2] as Transform3D).basis.is_equal_approx(Basis()), true, "foot block keeps its size")
	# rotated thigh: stretch follows the posed axis
	var rot: Quaternion = Quaternion(Vector3(0, 0, 1), PI / 2.0)
	var pr: Dictionary = {"b": {"thigh_r": [rot.x, rot.y, rot.z, rot.w, 0, 0, 0]}, "scale": {"thigh_r": 2.0}}
	var gr: Array = HarView3D.pose_globals(sk, rest, pr)
	var unstretched: Array = HarView3D.pose_globals(sk, rest, {"b": pr["b"]})
	var dd: Vector3 = (gr[1] as Transform3D).origin - (unstretched[1] as Transform3D).origin
	assert_eq(is_equal_approx(dd.length(), 1.0), true, "rotated: shin shifted by one extra bone length")
	sk.free()
