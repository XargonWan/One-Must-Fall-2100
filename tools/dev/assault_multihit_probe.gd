## Dev probe: every move of every HAR against three standing enemies in a row; prints how many were damaged.
## godot --headless --path . -s tools/dev/assault_multihit_probe.gd -- [--har=N] [--layout=close|path]
extends SceneTree
const A = preload("res://src/simulation/arena_const.gd")

func _init() -> void:
	var only := -1
	var layout := "both"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--har="): only = a.get_slice("=", 1).to_int()
		if a.begins_with("--layout="): layout = a.get_slice("=", 1)
	var m := AssaultMission.load_mission()
	m["first_wave_x"] = 999999
	for hid: int in 11:
		if only >= 0 and hid != only: continue
		var af := OriginalData.load_af(hid)
		var groups := MoveList.build(af)
		for mv: Dictionary in MoveList.flatten(groups):
			if int(mv.group) in [MoveList.G_SCRAP, MoveList.G_DESTRUCTION] if "G_DESTRUCTION" in MoveList else int(mv.group) == MoveList.G_SCRAP:
				continue
			var line := "%s %-14s id=%d cat=%d ms=%s dmg=%d" % [MatchSetup.HAR_NAMES[hid], str(mv.get("name", "?")), int(mv.id), int(mv.cat), str(mv.ms), int(mv.dmg)]
			for lay: String in (["stack", "path"] if layout == "both" else [layout]):
				line += "  %s=%s" % [lay, _run(hid, af, mv, m, lay)]
			print(line)
	quit()

func _run(hid: int, af: AfFile, mv: Dictionary, m: Dictionary, lay: String) -> String:
	var pp := AssaultMission.player_pilot()
	pp.har_id = hid
	var sim := AssaultSim.new(af, hid, pp, m, [], func(id: int) -> AfFile: return OriginalData.load_af(id), 3)
	sim.multi_hit = not ("--legacy" in OS.get_cmdline_user_args())
	var me: Har = sim.hars[0]
	var x0 := 300
	var travel := 0
	var trace: bool = ("--trace=" + str(mv.id)) in OS.get_cmdline_user_args() and lay == "path"
	me.pos_x = Fixedpt.from_int(300)
	sim.cam_x = 200
	var offs: Array = [36, 37, 38] if lay == "stack" else ([36, 48, 60] if lay == "close" else [40, 70, 100])
	var entry := AssaultMission.generic_entry(m.generic, OmfRandom.new(1), -1)
	var foes: Array[Har] = []
	for k in 3:
		var e := Har.new(sim, OriginalData.load_af(0), A.FACE_LEFT, 0, 1 + k, AssaultMission.enemy_pilot(entry, m, 1), 300 + offs[k], A.FLOOR)
		e.lane = me.lane
		sim.hars.append(e); sim.objects.append(e); sim.god_mode.append(false); sim.entries[1 + k] = {"name": "T"}
		foes.append(e)
	var hp0: Array = foes.map(func(e: Har) -> int: return e.health)
	var seq: Array[int] = MoveList.demo_actions(mv)
	var c := InputController.new()
	for t in 150:
		for k in 3:
			if foes[k].health >= 0 and t < 60:
				foes[k].pos_x = Fixedpt.from_int(300 + offs[k]); foes[k].pos_y = Fixedpt.from_int(A.FLOOR)
		sim.step([c.poll(seq[t] if t < seq.size() else 0)])
		travel = maxi(travel, absi(me.px() - x0))
		if trace and t >= 20 and t <= 30 and t % 2 == 0:
			var mvv: AfFile.AfMove = me.af.get_move(me.anim_id)
			print("   DBG t=%d x=%d range3=%s hit3=%s inv3=%s sets=%s foe3.st=%s rehit=%s dist=%d succ=%d next=%d" % [t, me.px(), me.is_in_range(foes[2], mvv) if mvv != null else "n/a", str(Intersect.har_sprite_hitpoint(me, foes[2])), foes[2].is_invincible(mvv) if mvv != null else "n/a", str(sim._hit_sets.get(0, {})), foes[2].st_name(), foes[2].rehit_combo, me.distance_to(foes[2]) / 256, mvv.successor_id if mvv != null else -1, mvv.next_move if mvv != null else -1])
		if trace and t >= 19 and t <= 28:
			print("   HP t=%d f2=%s f3=%s me.dir=%d f.dir=%d lanes %d %d %d" % [t, str(Intersect.har_sprite_hitpoint(me, foes[1])), str(Intersect.har_sprite_hitpoint(me, foes[2])), me.direction, foes[1].direction, me.lane, foes[1].lane, foes[2].lane])
		if trace and t % 3 == 0 and t < 120:
			print("  t=%d me x=%d anim=%d spr=%d coords=%d dd=%s ch=%s hpd=%s sprw=%d st=%s | %s" % [t, me.px(), me.anim_id, me.cur_sprite_id, me.anim.coords.filter(func(cc: Array) -> bool: return cc[2] == me.cur_sprite_id).size() if me.anim != null else -1, me.damage_done, me.can_hit, me.hit_pixels_disabled, me.current_sprite().w if me.current_sprite() != null else 0, me.st_name(), " | ".join(foes.map(func(e: Har) -> String: return "x%d hp%d %s a%d" % [e.px(), e.health, e.st_name(), e.anim_id]))])
	var hit := 0
	for k in 3:
		if foes[k].health < hp0[k]: hit += 1
	return "%d/3(move %dpx)" % [hit, travel]
