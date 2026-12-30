## Opt-in check for moves expected to stay planted (not jumps, throws or full combat).
## godot --path . -s tools/dev/runtime_ground.gd -- --har=thorn --moves=41,11,24 [--limit=0.5] [--dump]
## Requires original AF data, imported rigs and a rendering display. Both facings at 4x.
## Exit 0: within limit; 1: hover, sink or idle peak-to-peak drift exceeds limit
## (sprite pixels); 2: invalid input or incomplete measurement. --dump prints samples.
extends "res://tools/dev/pose_ground.gd"

const A = preload("res://src/simulation/arena_const.gd")
const CAMERA_TOP := 40
const BLEND_MS := roundi(HarView3D.BLEND_S * 1000)
var limit := 0.5
var har_id := -1


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--har="):
			har_id = MatchSetup.HAR_NAMES.find(arg.substr(6).to_upper()) if arg == arg.to_lower() else -1
		elif arg.begins_with("--limit=") and arg.substr(8).is_valid_float():
			limit = arg.substr(8).to_float()
		elif not arg.begins_with("--moves=") and arg != "--dump":
			printerr("Invalid option: ", arg)
			quit(2)
			return
	if har_id < 0 or limit < 0 or not is_finite(limit) or DisplayServer.get_name() == "headless":
		printerr("Requires a display, --har=<name> --moves=<ids> and nonnegative --limit=<px>")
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
	# Leave room for extended limbs without crossing into the other facing.
	view.resize(Vector2i(480, 200) * 4)
	view.set_view(Rect2(-80, CAMERA_TOP, 480, 200))
	var status := 0
	for key: String in moves:
		if not key.is_valid_int() or af.get_move(int(key)) == null or not view.poses[0].has(key):
			printerr("Missing move or poses: ", har, " ", key)
			quit(2)
			return
		var sim := MatchSim.new([af, af], [har_id, har_id], [{}, {}])
		var result := await _measure(sim, int(key))
		# Break RefCounted cycles, including any objects spawned by AF tags.
		for obj: SimObject in sim.objects:
			obj.enemy = null
			obj.world = null
		if result == 2:
			printerr("Incomplete render: ", har, " move=", key)
			quit(2)
			return
		status = maxi(status, result)
	quit(status)


func _measure(sim: MatchSim, move: int) -> int:
	var idle := move == Har.ANIM_IDLE
	var dt := sim.ms_per_tick()
	for i: int in 2:
		view._last_key[i] = ""
		view._anim[i] = -1
		var h: Har = sim.hars[i]
		h.set_ani(move, idle)
		h.executing_move = not idle
	var p: Har = sim.hars[0]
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
			if not _show(i, sim.hars[i]):
				return 2
		for sub: int in range(0, dt, 2):
			if sub > 0 and age + sub > BLEND_MS:
				break
			# Drive the fight's blend clock independently of GPU readback time.
			for i: int in 2:
				view._blend_t0[i] = Time.get_ticks_usec() - (age + sub) * 1000
				view._step_blend(i)
			await RenderingServer.frame_post_draw
			var image := view.viewport.get_texture().get_image()
			times.append(tick * dt + sub)
			for i: int in 2:
				var bottom := _bottom(image, i)
				if not is_finite(bottom):
					return 2
				samples[i].append(bottom)
			if dump:
				print("DATA ", JSON.stringify([move, last, times.back(), age + sub, p.py(),
					p.o_correction_y, samples[0].back(), samples[1].back()]))
		age += dt
		for h: Har in sim.hars:
			h.dynamic_tick()
	var status := 0
	for i: int in 2:
		var low: float = samples[i].min()
		var high: float = samples[i].max()
		var hover := maxf(0, A.FLOOR - low)
		var sink := maxf(0, high - A.FLOOR)
		var failed := maxf(hover, sink) > limit or (idle and high - low > limit)
		if failed:
			status = 1
		print("%s %s move=%d facing=%s samples=%d hover=%.2f@%dms sink=%.2f@%dms drift=%.2f limit=%.2f" % [
			"FAIL" if failed else "PASS", har, move, "right" if i == 0 else "left", times.size(),
			hover, times[samples[i].find(low)], sink, times[samples[i].find(high)], high - low, limit])
	return status


func _show(i: int, h: Har) -> bool:
	var sprite := h.current_sprite()
	if sprite == null:
		return false
	var right := h.direction == A.FACE_RIGHT
	var x := 40 + 240 * i + h.o_correction_x * (1 if right else -1)
	var y := h.py() + h.o_correction_y
	if not view.update(i, x, y, right != ((h.flipmode & A.FLIP_HORIZONTAL) != 0), h.anim_id,
			h.cur_sprite_id, true, 0, (h.flipmode & A.FLIP_VERTICAL) != 0, h.y_percent / 100.0, y + sprite.y, h):
		return false
	for shadow: Node3D in [view.blobs[i], view.floor_sh[i]]:
		if shadow != null:
			shadow.visible = false
	return true


func _bottom(image: Image, i: int) -> float:
	var width := image.get_width() / 2
	var half := image.get_region(Rect2i(i * width, 0, width, image.get_height()))
	var box := half.get_used_rect()
	if not box.has_area() or box.end.y == half.get_height() or box.position.x == 0 or box.end.x == width:
		return NAN
	var row := lowest_row(half.get_region(box))
	if row < 0:
		return NAN
	return CAMERA_TOP + (box.position.y + row + 1.0) * 200 / image.get_height()
