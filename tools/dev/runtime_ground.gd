## Opt-in check for moves expected to stay planted (not jumps, throws or full combat).
## godot --headless -s tools/dev/runtime_ground.gd -- --har=thorn --moves=41,11,24 [--limit=0.5] [--dump]
## Rigid vertex bottoms in sprite pixels below floor (+ down). Requires AF and imported rigs.
## Exit 0: no scored failures; 1: outside AF band or idle residual drift exceeds limit;
## 2: incomplete. INFO = no reliable AF contact band. --unregistered reproduces pre-b7b85c3.
extends "res://tools/dev/pose_ground.gd"

const A = preload("res://src/simulation/arena_const.gd")
var registered := true
var geometry: Array[Dictionary] = [{}, {}]
const BLEND_MS := roundi(HarView3D.BLEND_S * 1000)
var limit := 0.5
var har_id := -1


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--har="):
			har_id = MatchSetup.HAR_NAMES.find(arg.substr(6).to_upper()) if arg == arg.to_lower() else -1
		elif arg.begins_with("--limit=") and arg.substr(8).is_valid_float():
			limit = arg.substr(8).to_float()
		elif arg == "--unregistered":
			registered = false
		elif not arg.begins_with("--moves=") and arg != "--dump":
			printerr("Invalid option: ", arg)
			quit(2)
			return
	if har_id < 0 or limit < 0 or not is_finite(limit):
		printerr("Requires --har=<name> --moves=<ids> and nonnegative --limit=<px>")
		quit(2)
		return
	super._initialize()


func _run() -> void:
	var af := OriginalData.load_af(har_id)
	if af == null or moves.is_empty():
		printerr("Missing AF data or --moves for ", har)
		quit(2)
		return
	view.blend_enabled = true
	for i: int in 2:
		if view.skeletons[i] == null:
			quit(2)
			return
		for bone: int in view.skeletons[i].get_bone_count():
			geometry[i][bone] = PackedVector3Array()
		HarStage3D.rest_points(view.models[i], geometry[i])
	var status := 0
	for key: String in moves:
		if not key.is_valid_int() or af.get_move(int(key)) == null or not view.poses[0].has(key):
			printerr("Missing move or poses: ", har, " ", key)
			quit(2)
			return
		var sim := MatchSim.new([af, af], [har_id, har_id], [{}, {}])
		var result := _measure(sim, int(key))
		# Break RefCounted cycles, including any objects spawned by AF tags.
		for obj: SimObject in sim.objects:
			obj.enemy = null
			obj.world = null
		if result == 2:
			printerr("Incomplete measurement: ", har, " move=", key)
			quit(2)
			return
		status = maxi(status, result)
	quit(status)


## Each measurement starts a fresh match. Keep geometry, not the last move's stance exit.
static func reset_track(renderer: HarView3D, i: int) -> void:
	renderer._last_key[i] = ""
	renderer._anim[i] = -1
	renderer._idle_support[i] = NAN
	renderer._release_from[i] = NAN


static func start_move(sim: MatchSim, move: int) -> void:
	var idle := move == Har.ANIM_IDLE
	var h: Har = sim.hars[0]
	var category := h.af.get_move(move).category
	# Measure the move itself, not the BM approach. Use the same resume guard
	# as Har on arrival; the other fighter must remain available for victim tags.
	var finisher := category in [Har.CAT_SCRAP, Har.CAT_DESTRUCTION]
	if finisher:
		h.walk_done_anim = move
	h.set_ani(move, idle)
	h.executing_move = not idle
	if finisher:
		h.walk_done_anim = 0
		h.state = Har.STATE_SCRAP if category == Har.CAT_SCRAP else Har.STATE_DESTRUCTION


func _measure(sim: MatchSim, move: int) -> int:
	var idle := move == Har.ANIM_IDLE
	var dt := sim.ms_per_tick()
	for i: int in 2:
		reset_track(view, i)
	start_move(sim, move)
	var p: Har = sim.hars[0]
	var band := HarView3D.contact_band(p.anim)
	var ticks := p.ascript.total_ticks()
	if ticks <= 0:
		return 2
	var last := -1
	var age := 0
	var samples: Array[Array] = [[], []]
	var times: Array[int] = []
	# Include the idle loop seam and ten more ticks, as in the playback probe.
	for tick: int in range(ticks + (10 if idle else 0)):
		if p.anim_id != move:
			return 2
		if p.cur_sprite_id != last:
			last = p.cur_sprite_id
			age = 0
		for i: int in 2:
			if not _show(i, p):
				return 2
		for sub: int in range(0, dt, 2):
			if sub > 0 and age + sub > BLEND_MS:
				break
			# Drive the fight's blend clock independently of measurement time.
			for i: int in 2:
				view._blend_t0[i] = Time.get_ticks_usec() - (age + sub) * 1000
				view._step_blend(i)
			times.append(tick * dt + sub)
			for i: int in 2:
				var bottoms := _bottoms(i)
				var bottom := support(bottoms, view.support_bones[i])
				if not is_finite(bottom):
					return 2
				samples[i].append(bottom)
				if dump:
					var lowest: float = bottoms.values().max()
					print("DATA ", JSON.stringify([move, last, times.back(), age + sub, i,
						p.py(), p.o_correction_y, bottoms.get(view.support_bones[i][0]), bottoms.get(&"foot_r"),
						bottoms.find_key(lowest), lowest]))
		age += dt
		p.dynamic_tick()
	var status := 0
	for i: int in 2:
		var low: float = samples[i].min()
		var high: float = samples[i].max()
		var label := "%s move=%d facing=%s samples=%d sole=[%.4f,%.4f] travel=%.4f" % [
			har, move, "right" if i == 0 else "left", times.size(), low, high, high - low]
		if not band.is_finite():
			print("INFO ", label, " no stable AF band; residual unknown")
			continue
		var lo := residual(low, band)
		var hi := residual(high, band)
		var failed := maxf(-lo, hi) > limit or (idle and hi - lo > limit)
		if failed:
			status = 1
		print("%s %s AF=%s residual=[%.4f@%dms,%.4f@%dms] drift=%.4f limit=%.2f" % [
			"FAIL" if failed else "PASS", label, band, lo, times[samples[i].find(low)],
			hi, times[samples[i].find(high)], hi - lo, limit])
	return status


func _show(i: int, h: Har) -> bool:
	var sprite := h.current_sprite()
	if sprite == null:
		return false
	# Project the same attacker twice, never the opponent's reaction pose.
	var right := i == 0
	var x := 40 + 240 * i + h.o_correction_x * (1 if right else -1)
	var y := h.py() + h.o_correction_y
	if not view.update(i, x, y, right != ((h.flipmode & A.FLIP_HORIZONTAL) != 0), h.anim_id,
			h.cur_sprite_id, true, 0, (h.flipmode & A.FLIP_VERTICAL) != 0, h.y_percent / 100.0,
			y + sprite.y, h if registered else null):
		return false
	return true


func _bottoms(i: int) -> Dictionary:
	var sk := view.skeletons[i]
	var bottoms := {}
	for bone: int in geometry[i]:
		var name := sk.get_bone_name(bone)
		if not dump and name not in view.support_bones[i]:
			continue
		var points: PackedVector3Array = geometry[i][bone]
		if points.is_empty():
			continue
		var pose := view.models[i].transform * HarView3D._current_pose(sk, bone)
		var y := INF
		for point: Vector3 in pose * points:
			y = minf(y, point.y)
		bottoms[name] = 200.0 - A.FLOOR - y / HarView3D.PX
	return bottoms


static func support(bottoms: Dictionary, names: Array = [&"foot_l", &"foot_r"]) -> float:
	var bottom := -INF
	for name: StringName in names:
		if not bottoms.has(name):
			return NAN
		bottom = maxf(bottom, bottoms[name])
	return bottom


static func residual(bottom: float, band: Vector2) -> float:
	return bottom - clampf(bottom, band.x, band.y) if band.is_finite() else NAN
