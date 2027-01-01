extends TestBase

const HarFx = preload("res://src/presentation/har_fx.gd")
const HARS: Array[String] = ["jaguar", "shadow", "thorn", "pyros", "electra", "katana", "shredder", "flail",
	"gargoyle", "chronos", "nova"]


class NozzlePair extends HarFx:
	func bone_xf(_i: int, b: int) -> Transform3D:
		return Transform3D(Basis.IDENTITY, Vector3.RIGHT * b * PX)


class MovingPair extends NozzlePair:
	var offset := Vector3.ZERO
	func bone_ids(_i: int, _names: Array) -> Array[int]:
		return [0, 1]
	func bone_xf(i: int, b: int) -> Transform3D:
		return super.bone_xf(i, b).translated(offset)


func test_bone_arcs_follow_between_refreshes() -> void:
	var fx := MovingPair.new()
	var sk := Skeleton3D.new()
	sk.add_bone("left")
	sk.add_bone("right")
	var em := HarFx.Emitter.new(fx, "pair", {"bone_arcs": {"refresh": 0.08}}, 0, 0)
	em._build_bone_arcs(sk, 0.0, 0.016)
	var before := em.bone_arc_mesh.get_aabb().get_center()
	var state := em.rng.state
	fx.offset = Vector3.RIGHT
	em._build_bone_arcs(sk, 0.0, 0.016)
	assert_eq(em.rng.state, state, "do not reroll lightning between flashes")
	assert_eq(em.bone_arc_mesh.get_aabb().get_center().is_equal_approx(before + fx.offset), true, "arcs follow bones between flashes")
	em.free()
	sk.free()


func test_particle_offset_does_not_change_nozzle_selection() -> void:
	var fx := NozzlePair.new()
	var em := HarFx.Emitter.new(fx, "pair", {}, 0, 0)
	for pick: String in ["front", "rear"]:
		for along: float in [1.0, 29.8]:
			var cfg := {"pick": pick, "along": along}
			var pair := [[null, cfg, 0], [null, cfg, 1]]
			for right: bool in [true, false]:
				em.face_right = right
				for b: int in 2:
					var selected := em._picked(pair[b], pair, fx.bone_xf(0, b))
					assert_eq(selected, (b == int(right)) == (pick == "front"), "pick by bone, not particle offset")
	em.free()


## The attacker's ua footer runs on the victim, using the victim's AF and FX.
func test_jaguar_victim_blasts_after_shadow_ko() -> void:
	_check_footer_blasts(1, 0, [56, 56, 56, 56, 56, 56, 55])


func test_pyros_victim_blast_after_scrap_chain() -> void:
	var id := MatchSetup.HAR_NAMES.find("PYROS")
	_check_footer_blasts(id, id, [57])


func test_katana_victim_blasts_after_pyros_and_shadow_finishers() -> void:
	_check_footer_blasts(3, 5, [57])
	_check_footer_blasts(1, 5, [56, 56, 56, 56, 56, 56, 55])


func test_gargoyle_victim_blasts_after_pyros_and_shadow_finishers() -> void:
	_check_footer_blasts(3, 8, [57])
	_check_footer_blasts(1, 8, [56, 56, 56, 56, 56, 56, 55])


func test_nova_victim_blasts_after_pyros_and_shadow_finishers() -> void:
	_check_footer_blasts(3, 10, [57])
	_check_footer_blasts(1, 10, [56, 56, 56, 56, 56, 56, 55])


func test_kick_surface_gap_uses_edges_and_rejects_overlap() -> void:
	var toe := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.UP])
	var body := PackedVector2Array([Vector2(3, -2), Vector2(3, 2), Vector2(5, 0)])
	assert_eq(HarFx._surface_gap(toe, body), PackedVector2Array([Vector2.RIGHT, Vector2(3, 0)]))
	assert_eq(HarFx._surface_gap(toe, toe).is_empty(), true)
	var inner := PackedVector2Array([Vector2(3.2, 0), Vector2(4, 0), Vector2(3.5, 0.2)])
	assert_eq(HarFx._surface_gap(inner, body).is_empty(), true)
	assert_eq(HarFx._surface_gap(body, inner).is_empty(), true)


class KickProbe extends HarFx:
	var gap := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT])
	func _contact_points(_att: int) -> PackedVector2Array:
		return gap


func test_kick_bridge_requires_hit_and_clears_without_fade() -> void:
	var af := OriginalData.load_af(4)
	if af == null:
		return
	for victim: int in 2:
		var sim := MatchSim.new([af, af], [4, 4], [{}, {}])
		sim.hars[1 - victim].set_ani(41, false)
		sim.hit_pause = 4
		var fx := KickProbe.new()
		fx.root = Node3D.new()
		fx.data = HarFx.load_data()
		fx.har_names.assign(["electra", "electra"])
		var event := {"type": "block", "player": victim, "move": 41, "damage": 12}
		fx.confirm_contact(sim, event)
		fx._update_contact(sim, 0.016)
		assert_eq(fx.root.get_child_count(), 0)
		event.type = "hit"
		fx.confirm_contact(sim, event)
		fx._update_contact(sim, 0.016)
		assert_eq(fx.root.get_child_count(), 1, "confirmed separated kick")
		if fx.root.get_child_count():
			var mesh: ImmediateMesh = fx.root.get_child(0).bone_arc_mesh
			assert_eq(mesh.get_surface_count(), 1)
			fx.gap.clear()
			fx._update_contact(sim, 0.016)
			assert_eq(mesh.get_surface_count(), 0, "overlap during pause")
			fx.gap = PackedVector2Array([Vector2.ZERO, Vector2.LEFT])
			sim.hit_pause = 0
			fx._update_contact(sim, 0.016)
			assert_eq(mesh.get_surface_count(), 0, "release")
		fx.root.free()
		for obj: SimObject in sim.objects:
			obj.enemy = null
			obj.world = null


func test_electra_close_shock_tracks_hold_before_delayed_damage() -> void:
	var af := OriginalData.load_af(4)
	if af == null:
		return
	var fx := HarFx.new()
	fx.data = HarFx.load_data()
	fx.har_names.assign(["electra", "electra"])
	assert_eq(HarFx.body_preset(fx.data, "electra", 42), "electra_sparks")
	for p: int in 2:
		var sim := MatchSim.new([af, af], [4, 4], [{}, {}])
		var victim: Har = sim.hars[p]
		var attacker: Har = sim.hars[1 - p]
		attacker.set_ani(42, false)
		assert_eq(fx._victim_state(sim, victim, p, 0.016), "")
		victim.throw_duration = 2
		assert_eq(fx._victim_state(sim, victim, p, 0.016), "shock_victim")
		victim.throw_duration = 0
		victim.is_grabbed = true # last hold tick: damage has just been applied
		victim.health -= 1
		assert_eq(fx._victim_state(sim, victim, p, 0.016), "shock_victim")
		victim.is_grabbed = false
		assert_eq(fx._victim_state(sim, victim, p, 0.016), "")
		for obj: SimObject in sim.objects:
			obj.enemy = null
			obj.world = null


func test_electra_storm_as_attacker_and_victim() -> void:
	_check_footer_blasts(4, 4, [56, 55, 55, 55])
	_check_footer_blasts(3, 4, [57])


func _check_footer_blasts(attacker_id: int, victim_id: int, expected: Array) -> void:
	var electra := attacker_id == 4
	var finishers := [27, 28] if electra else [61, 64]
	var attack_af := OriginalData.load_af(attacker_id)
	var victim_af := OriginalData.load_af(victim_id)
	if attack_af == null or victim_af == null:
		return
	var pyros := MatchSetup.HAR_NAMES[attacker_id] == "PYROS"
	for attacker: int in 2:
		var victim := 1 - attacker
		var pilots := [{"power": 10, "agility": 10, "endurance_level": 10},
			{"power": 10, "agility": 10, "endurance_level": 10}]
		pilots[victim].starting_hp_percent = 1
		var afs := [victim_af, victim_af]
		afs[attacker] = attack_af
		var ids := [victim_id, victim_id]
		ids[attacker] = attacker_id
		var sim := MatchSim.new(afs, ids, pilots, 5, {"rounds": 0})
		if pyros or electra:
			sim.hars[0].pos_x = Fixedpt.from_int(139)
			sim.hars[1].pos_x = Fixedpt.from_int(181)
		var h: Har = sim.hars[attacker]
		var controllers := [InputController.new(), InputController.new()]
		var fx := HarFx.new()
		fx.data = HarFx.load_data()
		for id: int in ids:
			fx.har_names.append(MatchSetup.HAR_NAMES[id].to_lower())
		fx.quality = 2
		var actions: Array[int] = []
		var stage := 0
		var seen := {}
		var blasts := []
		var storm_frames := {}
		fx.root = Node3D.new()
		var tick := 0
		for step: int in 750:
			if sim.finished:
				break
			var mask := 0
			if sim.arena_state == MatchSim.ARENA_FIGHTING:
				if pyros or electra:
					mask = ArenaConst.ACT_PUNCH if tick == 0 else 0
				elif tick < 35:
					mask = ArenaConst.ACT_RIGHT
				elif tick == 35:
					mask = ArenaConst.ACT_KICK
				tick += 1
			elif sim.arena_state == MatchSim.ARENA_ENDING:
				if pyros and stage in [1, 2] and h.frame_isset(ScriptTag.JN):
					mask = ArenaConst.ACT_PUNCH | (ArenaConst.ACT_UP if stage == 1 else ArenaConst.ACT_DOWN)
					stage += 1
				elif (stage == 0 and h.frame_isset(ScriptTag.JF)) or (not pyros and stage == 1 and h.frame_isset(ScriptTag.JF2)):
					var move := h.af.get_move(35 if pyros else finishers[stage])
					actions = MoveList.demo_actions(MoveList.parse(move.move_string))
					stage += 1
				if not actions.is_empty():
					mask = actions.pop_front()
			sim.step([controllers[0].poll(mask if attacker == 0 else 0),
				controllers[1].poll(MoveList.mirror(mask) if attacker == 1 else 0)])
			for obj: SimObject in sim.objects:
				if obj is Projectile and obj.anim_id in [29, 58] and victim_id == 4:
					var owner := attacker if electra else victim
					assert_eq(obj.owner_har(), sim.hars[owner])
					assert_eq(obj.anim_id, 29 if electra else 58)
					assert_eq(HarFx.object_preset(fx.data, fx.har_names[owner], obj.anim_id), "electric_storm")
					var sid := obj.cur_sprite_id
					storm_frames[sid] = storm_frames.get(sid, 0) + 1
					fx.update(sim, func(o: SimObject): return Rect2() if o.cur_sprite_id < 0 else Rect2(0, 0, 100, 100),
						func(o: SimObject): return owner if o == obj else -1, [0, 0], 0.01)
					assert_eq(fx._live.has("o%d" % obj.get_instance_id()), sid >= 0, "storm on visible frames only")
				if not obj is Projectile or obj.anim_id not in [55, 56, 57] or seen.has(obj.get_instance_id()):
					continue
				seen[obj.get_instance_id()] = true
				assert_eq(obj.owner_har(), sim.hars[victim])
				if pyros:
					assert_eq(h.anim_id, 39)
					assert_eq(obj.direction, ArenaConst.FACE_LEFT if victim == 1 else ArenaConst.FACE_RIGHT)
				else:
					assert_eq(h.anim_id, finishers[0 if obj.anim_id == 56 else 1])
				assert_eq(HarFx.object_preset(fx.data, fx.har_names[victim], obj.anim_id), "explosion")
				assert_true(fx.covers(obj, victim))
				blasts.append(obj.anim_id)
		fx.root.free()
		if victim_id == 4:
			assert_true(storm_frames.has(0) and storm_frames.has(1), str(storm_frames))
			if electra:
				assert_eq(storm_frames.get(-1), 35, "storm dark ticks")
		assert_eq(sim.winner, attacker)
		assert_true(sim.finished)
		assert_eq(blasts, expected, "%s attacking from slot %d" % [fx.har_names[attacker], attacker])
		for obj: SimObject in sim.objects:
			obj.enemy = null
			obj.world = null


func test_effects_mapping_is_valid() -> void:
	var d: Dictionary = HarFx.load_data()
	assert_eq(d.is_empty(), false, "effects.json loads")
	assert_eq(Array(HarFx.validate(d)), [], "no unknown presets/keys")
	for har: String in (d.get("objects", {}) as Dictionary).keys() + (d.get("body", {}) as Dictionary).keys():
		assert_eq(har in HARS, true, "known HAR %s" % har)


func test_shredder_head_and_victim_blast_are_object_effects() -> void:
	var d := HarFx.load_data()
	assert_eq(HarFx.object_preset(d, "shredder", 38), "spin_head_object")
	assert_eq(HarFx.body_preset(d, "shredder", 22), "spin_trail")
	assert_eq(HarFx.object_preset(d, "shredder", 57), "explosion")


func test_flail_victim_footer_blast_variants_are_object_effects() -> void:
	var d := HarFx.load_data()
	for id: int in [55, 56, 57]:
		assert_eq(HarFx.object_preset(d, "flail", id), "explosion")
		assert_eq(HarFx.body_preset(d, "flail", id), "")


func test_chronos_victim_footer_blast_is_covered() -> void:
	assert_eq(HarFx.object_preset(HarFx.load_data(), "chronos", 57), "explosion")


func test_fighter_frame_fade_updates_and_resets_on_same_pose() -> void:
	var af := OriginalData.load_af(9)
	if af == null:
		return
	var sim := MatchSim.new([af, af], [9, 9], [{}, {}])
	var h: Har = sim.hars[0]
	var view := HarView3D.new()
	var host := Node.new()
	view.setup(host, ["chronos", "chronos"], PackedColorArray(), "")
	h.sprite_duration = 4
	h.sprite_timer = 2
	h.blend_finish = 51
	for expected: float in [0.6, 1.0]:
		assert_true(view.update(0, 100, 190, true, 20, 0, true, 0, false, 1, 0, h))
		var value: Variant = view.materials[0].get_shader_parameter("frame_opacity")
		assert_true(value != null and is_equal_approx(value, expected), "frame opacity %s" % expected)
		h.blend_finish = 255
	host.free()
	for o: SimObject in sim.objects:
		o.enemy = null
		o.world = null


func test_priority_effects_are_mapped() -> void:
	var d: Dictionary = HarFx.load_data()
	assert_eq(HarFx.object_preset(d, "electra", 33), "electric_ball", "Electra ball lightning")
	assert_eq(HarFx.body_preset(d, "electra", 34) != "", true, "Electra electric body move")
	assert_eq(HarFx.body_preset(d, "pyros", 25), "pyros_thrust", "Pyros tube nozzle thrust")
	assert_eq(HarFx.object_preset(d, "shadow", 22), "shadow_clone", "Shadow image = 3D shadow copy")
	assert_eq(str((d.victim as Dictionary).electra.preset), "shock_victim", "Electra shock on the victim")
	assert_eq(str(d.get("ko", "")), "ko_wreck", "KO wreck smoke")
	assert_eq(HarFx.object_preset(d, "jaguar", 38), "laser_beam", "Jaguar concussion beam")
	assert_eq(HarFx.object_preset(d, "chronos", 38), "stasis_orb", "Chronos stasis projectile")
	assert_eq(HarFx.body_preset(d, "chronos", 20), "teleport_shimmer", "Chronos teleport")
	assert_eq(str(d.get("stasis", "")), "stasis_field", "stasis on the victim")
	assert_eq(HarFx.object_preset(d, "jaguar", 11), "", "unmapped = sprite fallback")
	assert_eq(HarFx.object_preset(d, "nobody", 38), "", "unknown HAR")


func test_validate_reports_bad_mapping() -> void:
	var bad: Dictionary = {"presets": {"a": {"glow": {}, "bogus": 1}}, "objects": {"jaguar": {"x": "a", "5": "missing"}}}
	var errs: PackedStringArray = HarFx.validate(bad)
	assert_eq(errs.size(), 3, "unknown key, bad id, unknown preset: %s" % str(errs))


func test_player_colour_spec() -> void:
	var fx: HarFx = HarFx.new()
	var pal: PackedColorArray = []
	pal.resize(96)
	pal[48 + 16 + 13] = Color.RED # player 2, channel 2, bright shade
	fx.palette = pal
	assert_eq(fx.color("p2", 1), Color.RED, "pN = owner's HAR colour channel")
	assert_eq(fx.color("#00ff00", 0), Color(0, 1, 0), "hex colour")


## Bone names a preset attaches emitters to must exist in the HAR's current GLB (a rig rebuild once
## renamed them and silently disabled Pyros' flames). Same lookup as HarFx.bone_ids: name, name_l, name_r.
func _glb_bones(har: String) -> PackedStringArray:
	var ps: PackedScene = load("res://assets/hars/%s/models/%s.glb" % [har, har]) as PackedScene
	if ps == null:
		return PackedStringArray()
	var root: Node = ps.instantiate()
	var out: PackedStringArray = []
	for n: Node in root.find_children("*", "Skeleton3D", true, false):
		var sk: Skeleton3D = n as Skeleton3D
		for i: int in sk.get_bone_count():
			out.append(sk.get_bone_name(i))
	root.free()
	return out


func test_pyros_nozzle_bones_resolve_in_glb() -> void:
	var d: Dictionary = HarFx.load_data()
	var bones: PackedStringArray = _glb_bones("pyros")
	assert_eq(bones.size() > 0, true, "pyros.glb has a skeleton")
	var presets: Dictionary = {}
	for k: String in (d.body as Dictionary).pyros.keys():
		presets[str((d.body as Dictionary).pyros[k])] = true
	assert_eq(presets.size() > 0, true, "pyros has body presets")
	for pn: String in presets.keys():
		var cfg: Dictionary = (d.presets as Dictionary)[pn]
		var emitters: int = 0
		for key: String in HarFx.PART_KEYS:
			if not cfg.has(key) or not (cfg[key] as Dictionary).has("bones"):
				continue
			var found: int = 0
			for b: Variant in (cfg[key] as Dictionary).bones:
				for cand: String in [str(b), str(b) + "_l", str(b) + "_r"]:
					if cand in bones:
						found += 1
			assert_eq(found >= 2, true, "%s.%s resolves both tube nozzle bones (found %d)" % [pn, key, found])
			emitters += found
		assert_eq(emitters > 0, true, "%s has bone emitters" % pn)


## v4: the continuous flame tongues ("jets") must also resolve their nozzle bones, one jet layer set per tube.
func test_pyros_jets_resolve_and_have_layers() -> void:
	var d: Dictionary = HarFx.load_data()
	var bones: PackedStringArray = _glb_bones("pyros")
	for pn: String in ["pyros_jets", "pyros_thrust", "pyros_hand_flame"]:
		var jc: Dictionary = ((d.presets as Dictionary)[pn] as Dictionary).get("jets", {})
		assert_eq(jc.is_empty(), false, "%s has jets" % pn)
		assert_eq((jc.get("layers", []) as Array).size() >= 3, true, "%s: outer/mid/core layers" % pn)
		var found: int = 0
		for b: Variant in jc.get("bones", []):
			for cand: String in [str(b), str(b) + "_l", str(b) + "_r"]:
				if cand in bones:
					found += 1
		assert_eq(found >= 2, true, "%s jets resolve both nozzle/hand bones (found %d)" % [pn, found])


func test_bone_emitter_presets_resolve_for_every_har() -> void:
	var d: Dictionary = HarFx.load_data()
	for har: String in (d.get("body", {}) as Dictionary).keys():
		var bones: PackedStringArray = _glb_bones(har)
		if bones.is_empty():
			continue
		for k: String in (d.body as Dictionary)[har].keys():
			var pv: Variant = (d.body as Dictionary)[har][k]
			var pn: String = str((pv as Dictionary).get("preset", "")) if pv is Dictionary else str(pv)
			var cfg: Dictionary = (d.presets as Dictionary).get(pn, {})
			for key: String in HarFx.PART_KEYS:
				if not cfg.has(key) or not (cfg[key] as Dictionary).has("bones"):
					continue
				var found: int = 0
				for b: Variant in (cfg[key] as Dictionary).bones:
					for cand: String in [str(b), str(b) + "_l", str(b) + "_r"]:
						if cand in bones:
							found += 1
				assert_eq(found > 0, true, "%s/%s: %s.%s bones %s exist in the GLB" % [har, k, pn, key, str((cfg[key] as Dictionary).bones)])


class LaunchFx extends HarFx:
	# Model tip beyond the old 16 px proximity threshold, as on Nova 22:1.
	func launch_point(_i: int, face_right: bool, _lc: Dictionary) -> Vector2:
		return Vector2(179 if face_right else 140, 135)


func test_nova_missile_launch_timing() -> void:
	_check_nova_launch(22, 35)
	_check_nova_launch(40, 36)


func _check_nova_launch(move: int, missile: int) -> void:
	var af := OriginalData.load_af(10)
	if af == null:
		return
	for p: int in 2:
		var sim := MatchSim.new([af, af], [10, 10], [{}, {}])
		var arena := Node3D.new()
		var fx := LaunchFx.new()
		fx.setup(arena, ["nova", "nova"], PackedColorArray(), 2)
		var controller := InputController.new()
		var actions := MoveList.demo_actions(MoveList.parse(af.get_move(move).move_string))
		var tick := 0
		var seen := {}
		for step: int in 300:
			var mask := 0
			if sim.arena_state == MatchSim.ARENA_FIGHTING:
				if tick == 0 and move == 40:
					mask = ArenaConst.ACT_UP
				elif tick >= 2 and not actions.is_empty():
					mask = actions.pop_front()
				tick += 1
			var input := controller.poll(mask if p == 0 else MoveList.mirror(mask))
			sim.step([input, []] if p == 0 else [[], input])
			for o: SimObject in sim.objects:
				if not o is Projectile or o.anim_id != missile:
					continue
				var visible := o.cur_sprite_id >= 0
				seen[visible] = true
				fx.update(sim, func(_obj): return Rect2(), func(obj): return p if obj == o else -1, [0, 0], 0.014)
				assert_eq(fx._live.has("o%d" % o.get_instance_id()), visible, "no detached pre-launch glow")
				var offset := fx.launch_offset(o, p, sim.tick)
				assert_eq(fx.launch_offset(o, p, sim.tick), offset, "same offset for sprite and FX")
				assert_eq(fx._dying.size(), int(visible), "one muzzle flash from first visible tick")
			if tick > 45:
				break
		assert_true(seen.has(false) and seen.has(true), str(seen))
		arena.free()
		for obj: SimObject in sim.objects:
			obj.enemy = null
			obj.world = null


## Nova's missiles launch visually from the model's arm cannons (hand bones), not the simulated spawn point.
func test_nova_missile_launch_bones_resolve_in_glb() -> void:
	var d: Dictionary = HarFx.load_data()
	var bones: PackedStringArray = _glb_bones("nova")
	for anim: int in [35, 36]:
		var pn: String = HarFx.object_preset(d, "nova", anim)
		var lc: Dictionary = (d.presets[pn] as Dictionary).get("launch", {})
		assert_eq(lc.is_empty(), false, "nova anim %d preset %s has a launch config" % [anim, pn])
		var found: int = 0
		for b: Variant in lc.get("bones", []):
			for cand: String in [str(b), str(b) + "_l", str(b) + "_r"]:
				if cand in bones:
					found += 1
		assert_eq(found >= 2, true, "nova launch bones resolve both arms (found %d)" % found)
		assert_eq((d.presets as Dictionary).has(str(lc.get("flash", ""))), true, "launch flash preset exists")


## Owner FX bugs (ROADMAP 2026-12-27): Electra jump + victory discharge, Chronos grab (AF move 22 throw).
func test_electra_chronos_fx_pass_mapping_and_bones() -> void:
	var d: Dictionary = HarFx.load_data()
	assert_eq(HarFx.body_preset(d, "electra", 1), "electra_hand_sparks", "Electra jump (ANIM_JUMPING 1) hand sparks")
	assert_eq(HarFx.body_preset(d, "electra", 48), "electra_discharge", "Electra victory (ANIM_VICTORY 48) discharge")
	assert_eq(HarFx.body_preset(d, "chronos", 22), "chronos_grip", "Chronos grab (throw move 22)")
	assert_eq(str(((d.victim as Dictionary).chronos as Dictionary).preset), "chronos_grip_victim", "Chronos grip victim preset")
	for pair: Array in [["electra", "electra_hand_sparks"], ["electra", "electra_discharge"], ["chronos", "chronos_grip"]]:
		var bones: PackedStringArray = _glb_bones(str(pair[0]))
		if bones.is_empty():
			continue
		var ba: Dictionary = ((d.presets as Dictionary)[pair[1]] as Dictionary).bone_arcs
		var found: int = 0
		for b: Variant in ba.bones:
			for cand: String in [str(b), str(b) + "_l", str(b) + "_r"]:
				if cand in bones:
					found += 1
		assert_eq(found >= 2, true, "%s bone_arcs bones resolve in the GLB (found %d)" % [pair[1], found])


## Incandescence (effects.json "heat") and the projected floor shadow (HarView3D).
func test_pyros_heat_data_and_floor_shadow() -> void:
	var d: Dictionary = HarFx.load_data()
	var heat: Dictionary = (d.get("heat", {}) as Dictionary).get("pyros", {})
	assert_eq(heat.is_empty(), false, "Pyros heat config")
	var parts: Dictionary = HarMaterials.part_names("pyros")
	for id: Variant in heat.get("parts", []):
		var nm: String = str(parts.get(int(id), ""))
		assert_eq(nm.begins_with("nozzle_"), true, "heat part %s is a nozzle (%s)" % [str(id), nm])
	assert_eq(float(heat.get("peak", 0.0)) > float(((heat.idle) as Dictionary).base), true, "attack glow above idle")
	assert_eq(((d.body as Dictionary).pyros as Dictionary).has("25"), true, "fire move 25 drives the glow")
	var b: Basis = HarView3D.floor_shadow_basis(Basis.IDENTITY)
	assert_eq(is_equal_approx(b.y.y, HarView3D.FLOOR_SH_FLAT), true, "floor shadow is flattened")
	assert_eq(b.y.x > 0.0, true, "floor shadow leans away from the key light")
	HarView3D.floor_override = 0
	assert_eq(HarView3D.har_shadows_on(), false, "override off")
	HarView3D.floor_override = 1
	assert_eq(HarView3D.har_shadows_on(), true, "override on")
	HarView3D.floor_override = -1
	var S: GDScript = load("res://src/core/settings.gd")
	assert_eq(S.defaults(false).get("graphics/har_shadows"), true, "HAR SHADOWS default ON")
	assert_eq(S.defaults(true).get("graphics/har_shadows"), false, "HAR SHADOWS off on low-end")
