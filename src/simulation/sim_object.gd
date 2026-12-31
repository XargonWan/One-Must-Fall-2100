## Game object + animation player: the generic part of every simulated entity.
## Logical port of OpenOMF src/game/protos/object.c and src/game/protos/player.c
## (MIT, Copyright (C) OpenOMF Project: Tuomas Virtanen, Andrew Thompson and others).
## Integer / fixed-point (24.8) only. Subclasses (Har, Projectile) override the callbacks.
class_name SimObject
extends RefCounted

const T = preload("res://src/simulation/script_tag.gd")
const A = preload("res://src/simulation/arena_const.gd")

enum { PHASE_HOLD, PHASE_RUNNING, PHASE_FINISHED }

static var _script_cache: Dictionary = {}

var world: MatchSim
var id: int = 0
var pos_x: int = 0
var pos_y: int = 0
var start_x: int = 0
var start_y: int = 0
var vel_x: int = 0
var vel_y: int = 0
var cvel_x: int = 0
var cvel_y: int = 0
var hvm: int = Fixedpt.ONE # horizontal_velocity_modifier
var vvm: int = Fixedpt.ONE # vertical_velocity_modifier
var direction: int = A.FACE_RIGHT
var wall_collision: int = A.WALL_HIT_NONE
var group: int = A.GROUP_UNKNOWN
var layers: int = 0x01
var gravity: int = 0
var halt: bool = false
var halt_ticks: int = 0
var stride: int = 1
var cast_shadow: bool = false
var age: int = 0
var q_counter: int = 0
var q_val: int = 0
var can_hit: bool = false
var hit_pixels_disabled: bool = false
var should_hitpause: bool = false
var crossup_protection: bool = false
var object_flags: int = 0
var lane: int = 0 # AssaultSim depth lane (px); always 0 in 1v1 modes
var y_percent: int = 100 # 'y' tag, presentation only
var finished_removed: bool = false
## object_set_stl: sound translation table; empty = the owning HAR's AF table.
var stl: PackedByteArray = PackedByteArray()

# Animation
var anim: AfFile.AfMove = null
var anim_id: int = -1
var cur_sprite_id: int = -1
var sprite_override: bool = false
var ascript: AnimScript = null
var tick: int = 0
var previous_tick: int = -1
var phase: int = PHASE_HOLD
var repeat: bool = false
var reverse: bool = false
var disable_d: bool = false
var pending_apply: bool = false
var looping: bool = false
var from_spawn: bool = false
var entered_frame: bool = false
var shadow_corner_hack: bool = false
var enemy: SimObject = null
var slide_timer: int = 0
var slide_vx: int = 0
var slide_vy: int = 0

# Sprite state (player_sprite_state)
var flipmode: int = A.FLIP_NONE
var o_correction_x: int = 0
var o_correction_y: int = 0
var sprite_timer: int = 0
var sprite_duration: int = 0
var blend_start: int = 0xFF
var blend_finish: int = 0xFF
var screen_shake_vertical: int = 0
var screen_shake_horizontal: int = 0
var frame_effects: int = 0


func _init(w: MatchSim, x: int, y: int, vx: int = 0, vy: int = 0) -> void:
	world = w
	id = w.next_object_id()
	pos_x = Fixedpt.from_int(x)
	pos_y = Fixedpt.from_int(y)
	start_x = pos_x
	start_y = pos_y
	vel_x = vx
	vel_y = vy


static func script_for(text: String) -> AnimScript:
	if not _script_cache.has(text):
		_script_cache[text] = AnimScript.parse(text)
	return _script_cache[text]


# ---- position helpers -------------------------------------------------------

func px() -> int:
	return Fixedpt.to_int(pos_x)


func py() -> int:
	return Fixedpt.to_int(pos_y)


func is_airborne() -> bool:
	return pos_y < A.FLOOR_PT or vel_y < 0 or frame_isset(T.UG)


func distance_to(o: SimObject) -> int:
	# vec2pt_dist -> vec2pt_mag: fixedpt_sqrt(mul(x,x) + mul(y,y))
	var dx: int = pos_x - o.pos_x
	var dy: int = pos_y - o.pos_y
	return Fixedpt.sqrt_fp(Fixedpt.wrap32(Fixedpt.mul(dx, dx) + Fixedpt.mul(dy, dy)))


# ---- ascript reader ---------------------------------------------------------

func current_frame() -> AnimScript.Frame:
	if ascript == null:
		return null
	return ascript.frame_at(tick)


func frame_isset(tag: int) -> bool:
	var f: AnimScript.Frame = current_frame()
	return f != null and f.has(tag)


func frame_get(tag: int) -> int:
	var f: AnimScript.Frame = current_frame()
	return f.get_value(tag) if f != null else 0


func frame_changed() -> bool:
	if ascript == null or previous_tick == tick:
		return false
	return ascript.frame_index_at(previous_tick) != ascript.frame_index_at(tick)


func get_len_ticks() -> int:
	return ascript.total_ticks() if ascript != null else 0


func last_frame_letter() -> int:
	var f: AnimScript.Frame = ascript.frame_at(ascript.total_ticks() - 1)
	return 65 + f.sprite if f != null else 0


# ---- animation control (object.c) -----------------------------------------

func set_animation(m: AfFile.AfMove) -> void:
	anim = m
	anim_id = m.id if m != null else -1
	player_reload_with_str(m.anim_string if m != null else "")


func set_custom_string(s: String) -> void:
	player_reload_with_str(s)


func player_reload_with_str(s: String) -> void:
	ascript = script_for(s)
	player_reset()
	reverse = false
	slide_timer = 0
	slide_vx = 0
	slide_vy = 0
	q_counter = 0
	q_val = 0
	can_hit = false


func player_reset() -> void:
	tick = 0
	previous_tick = -1
	phase = PHASE_HOLD
	disable_d = false
	pending_apply = false


func set_tick_pos(t: int) -> void:
	if anim != null and not halt:
		previous_tick = tick
		tick = get_len_ticks() + t if t < 0 else t


func set_stride(s: int) -> void:
	stride = maxi(s, 1)


func set_playback_backwards(back: bool) -> void:
	reverse = back


func set_halt(h: bool) -> void:
	halt = h
	if not h:
		halt_ticks = 0


func set_finished(f: bool) -> void:
	if f:
		phase = PHASE_FINISHED
	elif phase == PHASE_FINISHED:
		phase = PHASE_RUNNING


func is_finished() -> bool:
	return phase == PHASE_FINISHED


func select_sprite(sid: int) -> void:
	if sprite_override:
		return
	if sid < 0 or anim == null or anim.get_sprite(sid) == null:
		cur_sprite_id = -1
	else:
		cur_sprite_id = sid
		flipmode = A.FLIP_NONE


func current_sprite() -> AfFile.AfSprite:
	if anim == null or cur_sprite_id < 0:
		return null
	return anim.get_sprite(cur_sprite_id)


func init_spawned() -> void:
	from_spawn = true
	player_reset()
	tick = 1


# ---- virtual callbacks ----------------------------------------------------

func on_dynamic_tick() -> void:
	pass


func on_move() -> void:
	pass


func on_finish() -> void:
	pass


func on_collide(_other: SimObject) -> void:
	pass


func owner_har() -> SimObject:
	return null


# ---- tick (object_dynamic_tick_advance / apply) ---------------------------

func dynamic_tick_advance() -> void:
	age += 1
	if halt_ticks > 0:
		halt_ticks -= 1
		halt = halt_ticks > 0
	if anim != null and not halt:
		player_run_advance()


func dynamic_tick_apply() -> void:
	on_dynamic_tick()
	if screen_shake_vertical > 0:
		world.screen_shake_vertical = screen_shake_vertical * 4
		screen_shake_vertical = 0
	if screen_shake_horizontal > 0:
		world.screen_shake_horizontal = screen_shake_horizontal * 4
		screen_shake_horizontal = 0
	if anim == null and ascript == null:
		return
	if phase == PHASE_HOLD and not halt and not from_spawn:
		player_run_advance()
	if pending_apply:
		player_run_apply()
		for i: int in range(1, stride):
			player_run_advance()
			if pending_apply:
				player_run_apply()


func dynamic_tick() -> void:
	dynamic_tick_advance()
	dynamic_tick_apply()


func object_move() -> void:
	on_move()


## object_apply_controllable_velocity (input pre-flipped)
func apply_controllable_velocity(is_projectile: bool, input: int) -> void:
	if frame_isset(T.CX):
		var cx: int = Fixedpt.div(Fixedpt.from_int(frame_get(T.CX)), 0xa00)
		if not is_projectile:
			cx = Fixedpt.mul(cx, hvm)
		match input:
			52: cvel_x -= cx
			54: cvel_x += cx
			51, 57: cvel_x += int(cx * 0.7)
			49, 55: cvel_x -= int(cx * 0.7)
		if frame_isset(T.CY) and is_projectile:
			var cy: int = Fixedpt.div(Fixedpt.from_int(frame_get(T.CY)), 0xa00)
			match input:
				56: cvel_y -= cy
				50: cvel_y += cy
				51, 49: cvel_y += int(cy * 0.7)
				55, 57: cvel_y -= int(cy * 0.7)
	else:
		cvel_x = 0
		cvel_y = 0


# ---- player.c --------------------------------------------------------------

func player_run_advance() -> void:
	pending_apply = false
	if phase == PHASE_FINISHED:
		return
	if phase == PHASE_HOLD:
		phase = PHASE_RUNNING
		var f0: AnimScript.Frame = current_frame()
		if f0 != null:
			select_sprite(f0.sprite)
		pending_apply = true
		return
	var frame: AnimScript.Frame = current_frame()
	previous_tick = tick
	if frame != null and frame.has(T.D) and not disable_d:
		var tv: int = frame.get_value(T.D)
		if tv >= 0:
			tick = tv + 1
			looping = true
		else:
			tick = ascript.total_ticks() + tv
	else:
		tick += -1 if reverse else 1
	frame = current_frame()
	if frame == null:
		if repeat:
			player_reset()
			phase = PHASE_RUNNING
			frame = current_frame()
		else:
			phase = PHASE_FINISHED
			on_finish()
			if phase == PHASE_FINISHED:
				cur_sprite_id = -1
			return
	if frame == null:
		return
	if frame_changed():
		select_sprite(frame.sprite)
	pending_apply = true


func _clear_frame() -> void:
	flipmode = A.FLIP_NONE
	o_correction_x = 0
	o_correction_y = 0
	sprite_timer = 0
	sprite_duration = 0
	blend_start = 0xFF
	blend_finish = 0xFF
	screen_shake_vertical = 0
	screen_shake_horizontal = 0


func player_run_apply() -> void:
	pending_apply = false
	if phase == PHASE_FINISHED:
		return
	var frame: AnimScript.Frame = current_frame()
	if frame == null:
		return
	var har: Har = self as Har
	var mp: int = frame.get_value(T.MP) if frame.has(T.MP) else 0
	if frame.has(T.E) and enemy != null and not frame.has(T.AM):
		vel_x = 0
		vel_y = 0
		pos_x = enemy.pos_x
		pos_y = enemy.pos_y
		direction = enemy.direction * -1
	if enemy != null:
		enemy.crossup_protection = frame.has(T.AG)
	if frame.has(T.AR):
		direction *= -1
	wall_collision = A.WALL_HIT_NONE
	var trans_x: int = 0
	var trans_y: int = 0
	if frame.has(T.Y_MINUS):
		trans_y = -frame.get_value(T.Y_MINUS)
	elif frame.has(T.Y_PLUS):
		trans_y = frame.get_value(T.Y_PLUS)
	if frame.has(T.X_MINUS):
		trans_x = -frame.get_value(T.X_MINUS) * direction
	elif frame.has(T.X_PLUS):
		trans_x = frame.get_value(T.X_PLUS) * direction

	entered_frame = frame_changed()
	if entered_frame:
		_clear_frame()
		if frame.has(T.AC):
			direction = A.FACE_LEFT if px() > 160 else A.FACE_RIGHT
		hit_pixels_disabled = frame.has(T.N)
		if frame.has(T.BJ) and har != null:
			var new_ani: int = frame.get_value(T.BJ)
			har.set_ani(new_ani, false)
			if new_ani == Har.ANIM_STANDUP and enemy != null:
				har.face_enemy(enemy)
			return
		if frame.has(T.MC):
			object_flags |= A.FLAG_MC
		if frame.has(T.UD):
			object_flags |= A.FLAG_NEXT_ANIM_ON_OWNER_HIT
		if frame.has(T.UZ):
			object_flags |= A.FLAG_NEXT_ANIM_ON_ENEMY_HIT
		if frame.has(T.CP) and should_hitpause:
			should_hitpause = false
			world.hit_pause_start()
		if frame.has(T.MU):
			var mm: int = 0
			for t: Array in frame.tags:
				if t[0] == T.MM:
					mm = t[1]
				elif t[0] == T.MU and mm != 0:
					if anim_id == 9 and enemy != null:
						enemy.disable_animation(mm, t[1])
					else:
						disable_animation(mm, t[1])
		if frame.has(T.BM) and enemy != null and har != null:
			var destination: int = 160
			if frame.has(T.AM) and frame.has(T.E):
				destination = enemy.px() - trans_x
				direction = A.FACE_LEFT if pos_x > enemy.pos_x else A.FACE_RIGHT
				destination = maxi(world.wall_left, mini(world.wall_right, destination))
			elif frame.has(T.CF):
				destination = world.wall_right if enemy.direction == A.FACE_RIGHT else world.wall_left
				destination += trans_x
				direction = enemy.direction
				shadow_corner_hack = true
			else:
				destination = -1
			trans_x = 0
			# set_ani processes this frame again on arrival. Collision separation may
			# have shifted the target; a second walk would lose its resume state.
			if har.walk_done_anim != anim_id and frame.get_value(T.BM) == 10 and destination > 0 and absi(pos_x - Fixedpt.from_int(destination)) > 0x500:
				har.walk_to(destination)
				phase = PHASE_HOLD
				return

	if frame.has(T.H):
		vel_x = 0
		vel_y = 0
		cvel_x = 0
		cvel_y = 0
	var ab_flag: bool = frame.has(T.AB)
	if frame.has(T.G):
		vel_y = 0
		pos_y = A.FLOOR_PT
	if frame.has(T.AD) and har != null:
		var new_facing: int = direction
		match har.inputs[0]:
			52, 55, 49: new_facing = A.FACE_LEFT
			54, 57, 51: new_facing = A.FACE_RIGHT
		if direction != new_facing:
			direction = new_facing
			vel_x *= -1
			trans_x *= -1
	if frame.has(T.AT) and enemy != null and har != null:
		match har.inputs[0]:
			54: pos_x = world.wall_right_pt() - Fixedpt.from_int(world.rand.next_int(30))
			52: pos_x = world.wall_left_pt() + Fixedpt.from_int(world.rand.next_int(30))
			_:
				if pos_x > enemy.pos_x:
					pos_x = enemy.pos_x - 0x2800
				else:
					pos_x = enemy.pos_x + 0x2800
	if trans_x != 0 or trans_y != 0:
		var sx: int = trans_x * (-1 if (mp & 0x20) != 0 else 1)
		if frame.has(T.V):
			vel_x = Fixedpt.mul(Fixedpt.from_int(sx), hvm)
			vel_y = Fixedpt.mul(Fixedpt.from_int(trans_y), hvm)
		else:
			pos_x += Fixedpt.from_int(sx)
			if not ab_flag:
				if pos_x < world.wall_left_pt() and group == A.GROUP_HAR:
					if frame.has(T.E) and enemy != null:
						enemy.pos_x += world.wall_left_pt() - pos_x
					wall_collision = A.WALL_HIT_LEFT
				elif pos_x > world.wall_right_pt() and group == A.GROUP_HAR:
					if frame.has(T.E) and enemy != null:
						enemy.pos_x -= pos_x - world.wall_right_pt()
					wall_collision = A.WALL_HIT_RIGHT
			pos_y += Fixedpt.from_int(trans_y)
	if slide_timer > 0:
		pos_x += slide_vx
		pos_y += slide_vy
		slide_timer -= 1
	if group == A.GROUP_HAR and enemy != null and not ab_flag:
		pos_x = clampi(pos_x, world.wall_left_pt(), world.wall_right_pt())
	if frame.has(T.Q):
		q_val = frame.get_value(T.Q)
		if q_val > q_counter or q_val == 1:
			can_hit = true

	if entered_frame:
		if mp == -1:
			pass
		elif frame.has(T.M):
			var mx: int = 0
			var my: int = 0
			var vx: int = 0
			var vy: int = 0
			var instances: int = frame.get_value(T.MI) if frame.has(T.MI) else 1
			if frame.has(T.MX):
				mx = Fixedpt.to_int(start_x) + frame.get_value(T.MX) * direction
			if frame.has(T.MY):
				my = Fixedpt.to_int(start_y) + frame.get_value(T.MY)
			if frame.has(T.MA):
				# fixedpt_cos/sin of degrees; float trig, rounded to fixedpt (documented deviation)
				var ang: float = deg_to_rad(float(frame.get_value(T.MA)))
				vx = int(cos(ang) * Fixedpt.ONE)
				vy = int(sin(ang) * Fixedpt.ONE)
			var mg: int = frame.get_value(T.MG) if frame.has(T.MG) else 0
			for i: int in instances:
				if frame.has(T.MRX):
					var mrx: int = frame.get_value(T.MRX)
					var mm2: int = frame.get_value(T.MM) if frame.has(T.MM) else mrx
					mx = world.rand.next_int(320 - 2 * mm2) + mrx
				if frame.has(T.MRY):
					var mry: int = frame.get_value(T.MRY)
					var mm3: int = frame.get_value(T.MM) if frame.has(T.MM) else mry
					my = world.rand.next_int(320 - 2 * mm3) + mry
				spawn_object(frame.get_value(T.M), mx, my, vx, vy, mp, mg)
		if frame.has(T.MD):
			destroy_spawned(frame.get_value(T.MD))
		if frame.has(T.S):
			_emit_sound(frame)
		if frame.has(T.BB):
			screen_shake_vertical = frame.get_value(T.BB)
		if frame.has(T.BF):
			blend_finish = frame.get_value(T.BF)
		if frame.has(T.BL):
			screen_shake_horizontal = frame.get_value(T.BL)
		if frame.has(T.BS):
			blend_start = frame.get_value(T.BS)
		if group == A.GROUP_HAR:
			var shadow_off: bool = frame.has(T.BY) or (frame.has(T.BO) and frame.get_value(T.BO) == 0)
			cast_shadow = not shadow_off
		else:
			if frame.has(T.BY):
				cast_shadow = false
			if frame.has(T.BW):
				cast_shadow = true
		o_correction_x = frame.get_value(T.OX) if frame.has(T.OX) else 0
		o_correction_y = frame.get_value(T.OY) if frame.has(T.OY) else 0
		# projectiles too (Shadow Grab object 50 holds the enemy), not only HARs
		if frame.has(T.UA) and enemy != null:
			var eh: Har = enemy as Har
			if eh != null:
				if enemy.anim_id != Har.ANIM_DAMAGE:
					enemy.set_animation(eh.af.get_move(Har.ANIM_DAMAGE))
					eh.state = Har.STATE_RECOIL
				enemy.set_custom_string(anim.footer_string)
				enemy.repeat = false
				enemy.set_stride(1)
				enemy.tick = tick
				var ef: AnimScript.Frame = enemy.current_frame()
				if ef != null:
					enemy.select_sprite(ef.sprite)
		if frame.has(T.Y):
			y_percent = frame.get_value(T.Y)
		if frame.has(T.X_EQ) or frame.has(T.Y_EQ):
			vel_x = 0
			vel_y = 0
		if frame.has(T.X_EQ):
			pos_x = start_x + Fixedpt.from_int(frame.get_value(T.X_EQ) * direction)
			var fid: int = ascript.next_frame_with_tag(T.X_EQ, tick)
			if fid >= 0:
				var r: int = ascript.tick_pos_at_frame(fid) - tick - frame.tick_len
				var next_x: int = Fixedpt.from_int(ascript.get_frame(fid).get_value(T.X_EQ))
				var slide: int = start_x + next_x * direction
				if slide != pos_x and frame.tick_len + r != 0:
					slide_vx = _cdiv(slide - pos_x, frame.tick_len + r)
					slide_timer = frame.tick_len + r
		if frame.has(T.Y_EQ):
			pos_y = start_y + Fixedpt.from_int(frame.get_value(T.Y_EQ))
			var fid2: int = ascript.next_frame_with_tag(T.Y_EQ, tick)
			if fid2 >= 0:
				var r2: int = ascript.tick_pos_at_frame(fid2) - tick - frame.tick_len
				var next_y: int = Fixedpt.from_int(ascript.get_frame(fid2).get_value(T.Y_EQ))
				var slide2: int = next_y + start_y
				if slide2 != pos_y and frame.tick_len + r2 != 0:
					slide_vy = _cdiv(slide2 - pos_y, frame.tick_len + r2)
					slide_timer = frame.tick_len + r2
		frame_effects = 0
		if frame.has(T.BT): frame_effects |= 1
		if frame.has(T.BR): frame_effects |= 2
		if frame.has(T.UB): frame_effects |= 4
		select_sprite(frame.sprite)
		if cur_sprite_id >= 0:
			sprite_duration = frame.tick_len
			if frame.has(T.R):
				flipmode ^= A.FLIP_HORIZONTAL
			if frame.has(T.F):
				flipmode ^= A.FLIP_VERTICAL

	if frame.has(T.BU):
		var center_x: int = 0xa000
		if vel_y < 0:
			vel_x = Fixedpt.div(center_x - pos_x, vel_y * -2)
		else:
			pos_x = center_x
	if frame.has(T.CG) and har != null:
		disable_d = pos_y < A.FLOOR_PT
		if pos_y >= A.FLOOR_PT:
			pos_y = A.FLOOR_PT
			vel_y = 0
			har.state = Har.STATE_STANDING
	if not (frame.has(T.D) and not disable_d):
		sprite_timer += 1


static func _cdiv(a: int, b: int) -> int:
	var q: int = absi(a) / absi(b)
	return -q if (a < 0) != (b < 0) else q


func _emit_sound(frame: AnimScript.Frame) -> void:
	var table: PackedByteArray = stl
	if table.is_empty():
		var o: SimObject = owner_har()
		var h: Har = (o if o != null else self) as Har
		if h == null or h.af == null:
			return
		table = h.af.sound_table
	var idx: int = frame.get_value(T.S)
	if idx < 0 or idx >= table.size():
		return
	var sound_id: int = table[idx] - 1
	if frame.has(T.T):
		var ea: int = enemy.anim_id if enemy != null else -1
		if not (ea == Har.ANIM_DAMAGE or ea == Har.ANIM_STANDING_BLOCK or ea == Har.ANIM_CROUCHING_BLOCK or world.hit_pause > 0):
			return
	var ev: Dictionary = {"type": "sound", "id": sound_id, "volume": 127, "pitch": 0, "priority": 10, "channel": -1}
	if frame.has(T.L):
		# original game: `l` is 0..63 and the driver volume is loudness*2 clamped to 127
		ev.volume = clampi(frame.get_value(T.L) * 2, 0, 127)
	if frame.has(T.SB):
		ev.pan = clampi(frame.get_value(T.SB), -100, 100)
	else:
		ev.pan = clampi((px() - 160) * 100 / 160, -100, 100)
	if frame.has(T.SF):
		ev.pitch = frame.get_value(T.SF)
	if frame.has(T.SP):
		ev.priority = frame.get_value(T.SP)
	if frame.has(T.SC):
		var sc: int = frame.get_value(T.SC)
		if sc == 0:
			ev.stop_duplicate = true
		else:
			ev.channel = clampi(sc - 1, 0, 2)
	if frame.has(T.SD):
		ev.skip_duplicate = true
	if frame.has(T.SA) or (sound_id >= 0 and sound_id < 10):
		ev.follow_object_id = id
	if frame.has(T.SL):
		ev.pan_end = clampi(frame.get_value(T.SL), -100, 100)
		ev.sweep = true
	elif frame.has(T.SE):
		ev.pan_end = clampi(frame.get_value(T.SE), -100, 100)
		ev.sweep = true
	world.events.append(ev)


## state->spawn callback: delegated to the owning HAR (cb_har_spawn_object).
func spawn_object(anim_no: int, x: int, y: int, vx: int, vy: int, mp: int, g: int) -> void:
	var h: Har = (self as Har) if self is Har else (owner_har() as Har)
	if h != null:
		h.spawn_object_from(self, anim_no, x, y, vx, vy, mp, g)


func destroy_spawned(anim_no: int) -> void:
	var h: Har = (self as Har) if self is Har else (owner_har() as Har)
	if h != null:
		h.destroy_spawned(anim_no)


func disable_animation(anim_no: int, ticks: int) -> void:
	var h: Har = (self as Har) if self is Har else (owner_har() as Har)
	if h != null:
		h.disabled_animations[anim_no] = ticks


## Compact state for hashing / debug.
func state_array() -> Array:
	return [id, pos_x, pos_y, vel_x, vel_y, direction, anim_id, tick, cur_sprite_id, phase, stride, halt]
