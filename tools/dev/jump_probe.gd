## Headless jump probe: real MatchSim, each HAR does neutral/forward/backward jumps; per tick prints
## py, anim, sprite, pose present, model lowest point vs floor (px, + below). Prints one JSON line per jump.
##   godot --headless -s tools/dev/jump_probe.gd -- --har=jaguar
extends "res://tools/dev/runtime_ground.gd"

const DIRS: Array = [0, 6, 4]  # neutral, forward, back (by facing)

func _run() -> void:
	view.blend_enabled = false
	for i: int in 2:
		for bone: int in view.skeletons[i].get_bone_count():
			geometry[i][bone] = PackedVector3Array()
		HarStage3D.rest_points(view.models[i], geometry[i])
	var af := OriginalData.load_af(har_id)
	var pil: Dictionary = {"power": 10, "agility": 10, "endurance_level": 10}
	for kind: int in 3:
		var sim := MatchSim.new([af, af], [har_id, har_id], [pil, pil], 5)
		var c := InputController.new()
		var c2 := InputController.new()
		var t := 0
		while sim.arena_state != MatchSim.ARENA_FIGHTING and t < 3000:
			sim.step([c.poll(0), c2.poll(0)]); t += 1
		var h: Har = sim.hars[0]
		var dirbit := 0
		if kind == 1: dirbit = A.ACT_RIGHT
		elif kind == 2: dirbit = A.ACT_LEFT
		var rows: Array = []
		var started := false
		var bad_missing := 0
		var below := 0.0
		var ticks := 0
		for n: int in 400:
			var inp := (A.ACT_UP | dirbit) if n < 2 else 0
			sim.step([c.poll(inp), c2.poll(0)])
			if h.anim_id == 1:
				started = true
				ticks += 1
				reset_track(view, 0)
				var ok := _show(0, h)
				_show(1, sim.hars[1])
				var low := NAN
				if ok:
					var b := _bottoms(0)
					low = -INF
					for k: Variant in b: low = maxf(low, float(b[k]))
					# real foot contact only matters on the ground; lowest vertex anywhere counts here
					below = maxf(below, low - 0.0)
				else:
					bad_missing += 1
				var sp := h.current_sprite()
				var sb: float = float(h.py() + h.o_correction_y - A.FLOOR + sp.y + sp.h)
				if (h.flipmode & A.FLIP_VERTICAL) != 0: sb = float(h.py() - A.FLOOR - sp.y - 120)
				var fl: int = h.flipmode
				rows.append([n, h.py(), h.cur_sprite_id, ok, snappedf(low, 0.1), snappedf(sb, 0.1), fl])
			elif started:
				break
		print("JUMP ", JSON.stringify({"har": har, "kind": kind, "ticks": ticks, "missing": bad_missing, "maxbelow": snappedf(below, 0.1), "rows": rows}))
	quit(0)


## Same placement as versus_proto._update_3d (flipped jump frames sit 2*JUMP_COORD_ADJUSTMENT higher).
func _show(i: int, h: Har) -> bool:
	var sprite := h.current_sprite()
	if sprite == null:
		return false
	var right := h.direction == A.FACE_RIGHT
	var x := 40 + 240 * i + h.o_correction_x * (1 if right else -1)
	var y := float(h.py() + h.o_correction_y)
	var flip_v := (h.flipmode & A.FLIP_VERTICAL) != 0
	return view.update(i, x, y, right != ((h.flipmode & A.FLIP_HORIZONTAL) != 0), h.anim_id, h.cur_sprite_id, true, 0.0,
			flip_v, h.y_percent / 100.0, h.py() + sprite.y + h.o_correction_y, h)
