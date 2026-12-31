## HAR (Human Assisted Robot) fighter: state machine, input buffer, move matching,
## collisions, damage, stun, blocking, throws, projectile spawning.
## Logical port of OpenOMF src/game/objects/har.c (MIT, Copyright (C) OpenOMF Project:
## Tuomas Virtanen, Andrew Thompson and others). HAR-agnostic: driven by any AfFile;
## the only HAR-id checks are the ones upstream has (HAR_GARGOYLE jump stride, HAR_NOVA id 10).
## Cosmetic spawns (scrap, oil, dust, trails) are emitted as events instead of objects.
class_name Har
extends SimObject

const STUN_RECOVERY_CONSTANT: int = 256 * 18 / 250
const STUN_RECOVERY_BLOCKING_CONSTANT: int = 256 * 27 / 250
const HEIGHT_STANDING: int = 55
const HEIGHT_CROUCHING: int = 30
const INPUT_BUFFER_TICKS: int = 3

const HAR_GARGOYLE: int = 8 # game/common_defines.h: JAGUAR=0 .. GARGOYLE=8, CHRONOS=9, NOVA=10
const HAR_NOVA: int = 10

enum { CAT_MISC = 0, CAT_CLOSE = 2, CAT_LOW = 4, CAT_MEDIUM = 5, CAT_HIGH = 6, CAT_JUMPING = 7,
	CAT_PROJECTILE = 8, CAT_BASIC = 9, CAT_BK_HAZARD = 10, CAT_VICTORY = 11, CAT_SCRAP = 12, CAT_DESTRUCTION = 13 }

enum { STATE_NONE = 0, STATE_STANDING = 1, STATE_WALKTO, STATE_WALKFROM, STATE_CROUCHING, STATE_CROUCHBLOCK,
	STATE_JUMPING, STATE_RECOIL, STATE_STANDING_UP, STATE_STUNNED, STATE_BLOCKSTUN, STATE_VICTORY,
	STATE_DEFEAT, STATE_SCRAP, STATE_DESTRUCTION, STATE_WALLDAMAGE, STATE_DONE }

const STATE_NAMES: PackedStringArray = ["NONE", "STANDING", "WALKTO", "WALKFROM", "CROUCHING", "CROUCHBLOCK",
	"JUMPING", "RECOIL", "STANDING_UP", "STUNNED", "BLOCKSTUN", "VICTORY", "DEFEAT", "SCRAP", "DESTRUCTION",
	"WALLDAMAGE", "DONE"]

enum { EV_JUMP, EV_AIR_TURN, EV_WALK, EV_AIR_ATTACK_DONE, EV_ATTACK, EV_ENEMY_BLOCK, EV_ENEMY_BLOCK_PROJECTILE,
	EV_BLOCK, EV_BLOCK_PROJECTILE, EV_LAND_HIT, EV_LAND_HIT_PROJECTILE, EV_TAKE_HIT, EV_TAKE_HIT_PROJECTILE,
	EV_HAZARD_HIT, EV_ENEMY_HAZARD_HIT, EV_STUN, EV_ENEMY_STUN, EV_RECOVER, EV_HIT_WALL, EV_LAND, EV_DEFEAT,
	EV_SCRAP, EV_DESTRUCTION, EV_DONE }

# resources/animation.h
const ANIM_JUMPING: int = 1
const ANIM_STANDUP: int = 2
const ANIM_STUNNED: int = 3
const ANIM_CROUCHING: int = 4
const ANIM_STANDING_BLOCK: int = 5
const ANIM_CROUCHING_BLOCK: int = 6
const ANIM_BURNING_OIL: int = 7
const ANIM_BLOCKING_SCRAPE: int = 8
const ANIM_DAMAGE: int = 9
const ANIM_WALKING: int = 10
const ANIM_IDLE: int = 11
const ANIM_SCRAP_METAL: int = 12
const ANIM_BOLT: int = 13
const ANIM_SCREW: int = 14
const ANIM_VICTORY: int = 48
const ANIM_DEFEAT: int = 49

const POS_WALL: int = 0x0001
const POS_CANNOT_PERFORM: int = 0x0002
const POS_JUMP_WALL_BOUNCE: int = 0x0004
const POS_FIRE_ICE_ALLOWED: int = 0x2000
const POS_OPP_FIRE_ICE_DESTRUCT: int = 0x4000

const ESS_ARM_SPEED: int = 1
const ESS_LEG_SPEED: int = 2
const ESS_SPECIAL_ARM: int = 3
const ESS_SPECIAL_LEG: int = 4
const ESS_SPECIAL: int = 5

var af: AfFile
var har_id: int = 0
var player_id: int = 0
var pilot: Dictionary = {}
var state: int = STATE_STANDING
## is_tournament(gs): tournament formulas for HP/stun/damage, pilot upgrades (arm/leg power+speed, armor, stun resistance).
var tournament: bool = false
var executing_move: bool = false
var close: bool = false
var damage_done: bool = false
var damage_received: bool = false
var air_attacked: bool = false
var is_wallhugging: bool = false
var is_grabbed: bool = false
var jump_delay: int = 0
var last_damage_value: int = 0
var last_stun_value: int = 0
var punch_valid: int = 0
var kick_valid: int = 0
var air_stop: int = 0
var jump_speed: int = 0
var superjump_speed: int = 0
var fall_speed: int = 0
var fwd_speed: int = 0
var back_speed: int = 0
var in_stasis_ticks: int = 0
var throw_duration: int = 0
var block_duration: int = 0
var cornerpush_vel_applied: bool = false
var cornerpush_enabled: bool = false
var last_hit_raw_damage: int = 0
var height: int = HEIGHT_STANDING
var har_stride: int = 1
var stun_factor: int = 0
var health_max: int = 0
var health: int = 0
var endurance_max: int = 0
var endurance: int = 0
## 10 input chars (ASCII '1'..'9', 0 = cleared) + NUL; inputs[0] is the newest.
var inputs: PackedByteArray = PackedByteArray()
var input_change_tick: int = 0
var last_input: int = 53
var stun_timer: int = 0
var walk_destination: int = -1
var walk_done_anim: int = 0
var walk_done_tick: int = 0
var custom_defeat_animation: int = 0
var rehits: Array[int] = []
var rehit_combo: bool = false
var disabled_animations: Dictionary = {}
## Per-HAR effective move strings (har_create may disable moves by setting "!").
var move_strings: Dictionary = {}
var last_move_id: int = 0


func _init(w: MatchSim, af_data: AfFile, dir: int, p_har_id: int, p_player_id: int, p_pilot: Dictionary, x: int, y: int) -> void:
	super(w, x, y)
	af = af_data
	har_id = p_har_id
	player_id = p_player_id
	pilot = p_pilot
	tournament = bool(w.match_settings.get("tournament", false))
	_create(dir)


func owner_har() -> SimObject:
	return self


func st_name() -> String:
	return STATE_NAMES[state] if state < STATE_NAMES.size() else str(state)


# ---- har_create ------------------------------------------------------------

static func _calc_jump_speed(agility: int, af_jump_speed: int, multiplier: int, ratio: int) -> int:
	return Fixedpt.mul(Fixedpt.mul(Fixedpt.mul(Fixedpt.div(Fixedpt.from_int(agility + 35), Fixedpt.from_int(45)), af_jump_speed), multiplier), ratio)


func _create(dir: int) -> void:
	var ms: Dictionary = world.match_settings
	var power: int = ms.power2
	if player_id == 1:
		power = ms.power1
	var endl: int = int(pilot.get("endurance_level", 9))
	var agility: int = int(pilot.get("agility", 16))
	var jump_multiplier: int = Fixedpt.ONE
	var vitality_multiplier: int = Fixedpt.ONE
	var power_multiplier: int = Fixedpt.ONE
	var hp_adjust: int
	if not tournament:
		jump_multiplier = _cdiv(Fixedpt.from_int(ms.jump_height), 100)
		vitality_multiplier = _cdiv(Fixedpt.from_int(ms.vitality), 100)
		power_multiplier = 0x240 - 0x40 * power
		endurance_max = af.endurance * 36 * (endl + 16) / 23 / 10
		stun_factor = 192 * (endl + 30) / 25
		hp_adjust = 0x119
	else:
		var sr: int = int(pilot.get("stun_resistance", 0))
		endurance_max = af.endurance * 36 * (endl + 25) / 37 / 10
		endurance_max = (endurance_max * (sr + 2)) / 3
		stun_factor = (sr + 3) * 144 * (endl + 30) / 125
		hp_adjust = 0x180
		vitality_multiplier = _cdiv(Fixedpt.from_int(int(pilot.get("vitality_percent", 100))), 100)
	var base_hp: int = Fixedpt.from_int(af.health * (endl + 25) / 35)
	health_max = Fixedpt.to_int(Fixedpt.mul(Fixedpt.mul(Fixedpt.mul(base_hp, hp_adjust), power_multiplier), vitality_multiplier))
	health = starting_health()
	hvm = Fixedpt.div(Fixedpt.from_int(agility + 35), 0x2d00)
	vvm = Fixedpt.div(Fixedpt.from_int(agility + 20), 0x1e00)
	jump_speed = _calc_jump_speed(agility, af.jump_speed, jump_multiplier, 0xd8)
	superjump_speed = _calc_jump_speed(agility, af.jump_speed, jump_multiplier, 0x10a)
	var ag_mod: int = Fixedpt.div(Fixedpt.from_int(agility + 20), Fixedpt.from_int(30))
	fall_speed = Fixedpt.mul(ag_mod, af.fall_speed)
	fwd_speed = Fixedpt.mul(ag_mod, af.forward_speed)
	back_speed = Fixedpt.mul(ag_mod, af.reverse_speed)
	har_stride = (agility + 20) / 30
	state = STATE_STANDING
	group = A.GROUP_HAR
	gravity = fall_speed
	layers = A.LAYER_HAR | (A.LAYER_HAR1 if player_id == 0 else A.LAYER_HAR2)
	direction = dir
	repeat = true
	cast_shadow = true
	inputs.resize(11)
	for i: int in 10:
		inputs[i] = 53
	inputs[10] = 0
	# Per-HAR animation strings (normal fight mode, no enhancements).
	var enh: int = 0
	var enhs: Array = pilot.get("enhancements", [])
	if har_id < enhs.size():
		enh = int(enhs[har_id])
	var new_moves: Dictionary = {}
	for mid: int in af.moves:
		var src: AfFile.AfMove = af.moves[mid]
		var m: AfFile.AfMove = _clone_move(src)
		var extra_index: int = 1 if ms.fight_mode else 0
		if m.extra_strings.size() > 0 and m.extra_string_selector != ESS_ARM_SPEED and m.extra_string_selector != ESS_LEG_SPEED:
			if enh > 0:
				var es: int = mini(1 + enh, m.extra_strings.size() - 1)
				if es >= 2:
					extra_index = es
			if extra_index < m.extra_strings.size():
				var s: String = m.extra_strings[extra_index]
				if s.length() != 0 and s != "!":
					m.anim_string = s
		if tournament and m.extra_strings.size() > 0:
			if m.extra_string_selector == ESS_ARM_SPEED:
				m.anim_string = m.extra_strings[mini(int(pilot.get("arm_speed", 0)), m.extra_strings.size() - 1)]
			elif m.extra_string_selector == ESS_LEG_SPEED:
				m.anim_string = m.extra_strings[mini(int(pilot.get("leg_speed", 0)), m.extra_strings.size() - 1)]
		if m.anim_string == "A1":
			m.move_string = "!"
		new_moves[mid] = m
	var own: AfFile = AfFile.new()
	own.fighter_id = af.fighter_id
	own.endurance = af.endurance
	own.health = af.health
	own.forward_speed = af.forward_speed
	own.reverse_speed = af.reverse_speed
	own.jump_speed = af.jump_speed
	own.fall_speed = af.fall_speed
	own.sound_table = af.sound_table
	own.moves = new_moves
	af = own
	set_ani(ANIM_IDLE, true)
	set_stride(har_stride)


static func _clone_move(s: AfFile.AfMove) -> AfFile.AfMove:
	var m: AfFile.AfMove = AfFile.AfMove.new()
	m.id = s.id
	m.start_x = s.start_x
	m.start_y = s.start_y
	m.coords = s.coords
	m.anim_string = s.anim_string
	m.extra_strings = s.extra_strings
	m.sprites = s.sprites
	m.ai_flags = s.ai_flags
	m.pos_constraints = s.pos_constraints
	m.next_move = s.next_move
	m.category = s.category
	m.block_damage = s.block_damage
	m.block_stun = s.block_stun
	m.successor_id = s.successor_id
	m.damage = s.damage
	m.throw_duration = s.throw_duration
	m.extra_string_selector = s.extra_string_selector
	m.points = s.points
	m.move_string = s.move_string
	m.footer_string = s.footer_string
	return m


func starting_health() -> int:
	if not pilot.has("starting_hp_percent"): return health_max
	return clampi(roundi(health_max * int(pilot.starting_hp_percent) / 100.0), 1, health_max)


func reset_for_round() -> void:
	gravity = fall_speed
	close = false
	state = STATE_STANDING
	executing_move = false
	air_attacked = false
	is_wallhugging = false
	is_grabbed = false
	jump_delay = 0
	inputs[10] = 0
	health = starting_health()
	endurance = 0
	in_stasis_ticks = 0
	throw_duration = 0
	walk_destination = -1
	walk_done_anim = 0
	set_ani(ANIM_IDLE, true)
	set_stride(har_stride)


# ---- events ------------------------------------------------------------------

func fire(ev: int, move: AfFile.AfMove = null, value: int = 0) -> void:
	world.on_har_event(self, ev, move, value)


# ---- basic helpers -----------------------------------------------------------

func enemy_har() -> Har:
	if enemy != null:
		return enemy as Har # set by MatchSim (2 HARs) or AssaultSim (nearest target)
	if world.hars.size() < 2:
		return null # during har_create, before the opponent exists
	return world.hars[1 - player_id]


func set_ani(animation_id: int, p_repeat: bool) -> void:
	if anim != null and anim_id == ANIM_WALKING and animation_id == ANIM_WALKING:
		return
	var move: AfFile.AfMove = af.get_move(animation_id)
	if move == null:
		push_warning("HAR %d missing animation %d" % [har_id, animation_id])
		return
	set_animation(move)
	if move.category == CAT_JUMPING and state < STATE_VICTORY:
		state = STATE_JUMPING
	if move.category == CAT_LOW or animation_id == ANIM_CROUCHING or animation_id == ANIM_CROUCHING_BLOCK:
		height = HEIGHT_CROUCHING
	else:
		height = HEIGHT_STANDING
	repeat = p_repeat
	set_stride(1)
	dynamic_tick()
	start_x = pos_x
	start_y = pos_y
	damage_done = false
	damage_received = false
	executing_move = false


func is_active() -> bool:
	if state == STATE_DEFEAT:
		return true
	if state == STATE_SCRAP or state == STATE_DESTRUCTION or state == STATE_VICTORY:
		return false
	return executing_move


func walk_to(destination: int) -> void:
	var move: AfFile.AfMove = af.get_move(ANIM_WALKING)
	walk_done_anim = anim_id
	walk_done_tick = tick
	vel_x = fwd_speed * direction
	vel_y = 0
	set_animation(move)
	repeat = true
	set_stride(1)
	walk_destination = destination
	dynamic_tick()
	start_x = pos_x
	start_y = pos_y


func is_walking() -> bool:
	return state == STATE_WALKTO or state == STATE_WALKFROM


func is_idle_grounded() -> bool:
	return (anim_id == ANIM_IDLE or anim_id == ANIM_CROUCHING or anim_id == ANIM_WALKING) and world.hars_alive()


## Training scrap bypass: this HAR becomes a defeated HAR lying at rest (no KO/round event is raised).
func force_defeat() -> void:
	if state == STATE_DEFEAT or state == STATE_SCRAP or state == STATE_DESTRUCTION:
		return
	state = STATE_DEFEAT
	executing_move = false
	vel_x = 0
	vel_y = 0
	pos_y = A.FLOOR_PT
	set_ani(custom_defeat_animation if custom_defeat_animation != 0 else ANIM_DEFEAT, false)


func is_idle_air() -> bool:
	return anim_id == ANIM_JUMPING and world.hars_alive()


func is_crouching() -> bool:
	return state == STATE_CROUCHING or state == STATE_CROUCHBLOCK


static func flip_input(c: int, dir: int) -> int:
	if dir == A.FACE_LEFT:
		match c:
			55: return 57
			52: return 54
			49: return 51
			57: return 55
			54: return 52
			51: return 49
	return c


func get_last_input() -> int:
	return flip_input(inputs[0], direction)


func is_blocking(move: AfFile.AfMove) -> bool:
	if not is_idle_grounded() and anim_id != ANIM_STANDING_BLOCK and anim_id != ANIM_CROUCHING_BLOCK:
		return false
	if in_stasis_ticks != 0:
		return false
	var li: int = last_input
	if crossup_protection:
		if li == 54:
			li = 52
		elif li == 51:
			li = 49
	match move.category:
		CAT_CLOSE:
			return false
		CAT_LOW:
			return li == 49
		CAT_JUMPING:
			return li == 52
		_:
			return li == 49 or li == 52


func is_in_range(enemy_obj: SimObject, move: AfFile.AfMove) -> bool:
	var check_move: AfFile.AfMove = move
	if move.next_move != 0:
		var nm: AfFile.AfMove = af.get_move(move.next_move)
		if nm != null and nm.category == CAT_CLOSE:
			check_move = nm
	if check_move.successor_id != 0:
		var throw_range: int = _cdiv(Fixedpt.from_int(world.match_settings.throw_range), 100)
		if distance_to(enemy_obj) > Fixedpt.mul(Fixedpt.from_int(check_move.successor_id), throw_range):
			return false
	return true


func is_invincible(move: AfFile.AfMove) -> bool:
	if frame_isset(T.ZZ):
		return true
	match move.category:
		CAT_CLOSE:
			if frame_isset(T.ZG) or anim_id == ANIM_DAMAGE or anim_id == ANIM_STANDING_BLOCK or anim_id == ANIM_CROUCHING_BLOCK or anim_id == ANIM_STANDUP:
				return true
		CAT_LOW:
			return frame_isset(T.ZL)
		CAT_MEDIUM:
			return frame_isset(T.ZM)
		CAT_HIGH:
			return frame_isset(T.ZH)
		CAT_JUMPING:
			return frame_isset(T.ZJ)
		CAT_PROJECTILE:
			return frame_isset(T.ZP)
	return false


# ---- spawning (cb_har_spawn_object / cb_har_destroy_object) -----------------

func spawn_object_from(parent: SimObject, anim_no: int, x: int, y: int, vx: int, vy: int, mp: int, g: int) -> void:
	if x == 0:
		x = parent.px()
	if y == 0:
		y = parent.py()
	if anim_no == ANIM_SCRAP_METAL or anim_no == ANIM_BOLT or anim_no == ANIM_SCREW or anim_no == ANIM_BURNING_OIL:
		world.events.append({"type": "scrap", "x": x, "y": y, "amount": 12, "player": player_id})
		return
	var move: AfFile.AfMove = af.get_move(anim_no)
	if move == null:
		return
	var p: Projectile = Projectile.new(world, self, x, y, vx, vy)
	p.set_animation(move)
	p.gravity = _cdiv(Fixedpt.from_int(g), 100)
	p.layers = A.LAYER_PROJECTILE | (A.LAYER_HAR2 if player_id == 0 else A.LAYER_HAR1)
	p.group = A.GROUP_PROJECTILE
	p.repeat = false
	p.cast_shadow = false
	p.direction = parent.direction
	p.enemy = parent.enemy
	p.lane = parent.lane
	p.spawn_mp = mp
	if har_id == HAR_NOVA and anim_no >= 25 and anim_no <= 30:
		p.wall_bounce = true
		p.ground_freeze = true
	if state == STATE_SCRAP or state == STATE_DESTRUCTION:
		p.invincible = true
	p.init_spawned()
	world.add_object(p)


func destroy_spawned(anim_no: int) -> void:
	for o: SimObject in world.objects:
		var p: Projectile = o as Projectile
		if p != null and p.owner.player_id == player_id and p.anim_id == anim_no:
			p.set_finished(true)


func clear_rehits() -> void:
	rehits.clear()
	rehit_combo = false


# ---- har_move ----------------------------------------------------------------

func on_move() -> void:
	if is_grabbed or in_stasis_ticks > 0:
		return
	if air_stop != 0:
		vel_x = 0
		vel_y = 0
		if air_stop == 10:
			vel_x = 0x600 * (direction * -1)
			vel_y = -0x600
			air_stop = 0
			set_ani(ANIM_JUMPING, false)
			set_playback_backwards(true)
			set_tick_pos(-110)
			set_stride(7)
		else:
			set_halt(true)
			air_stop -= 1
			if air_stop == 0:
				set_halt(false)
		return
	var li: int = get_last_input()
	apply_controllable_velocity(false, li)
	pos_x = Fixedpt.wrap32(pos_x + vel_x + cvel_x)
	pos_y = Fixedpt.wrap32(pos_y + vel_y + cvel_y)
	var e: Har = enemy_har()
	var dest: int = Fixedpt.from_int(walk_destination)
	if dest > 0 and walk_done_anim != 0 and ((pos_x >= dest and direction == A.FACE_RIGHT) or (pos_x <= dest and direction == A.FACE_LEFT)):
		pos_x = dest
		if shadow_corner_hack:
			direction *= -1
		vel_x = 0
		vel_y = 0
		set_ani(walk_done_anim, false)
		tick = walk_done_tick
		walk_destination = -1
		walk_done_anim = 0
		walk_done_tick = 0
		return
	if px() <= world.wall_left or px() >= world.wall_right:
		is_wallhugging = true
		if frame_isset(T.CW) and frame_isset(T.D):
			disable_d = true
	else:
		is_wallhugging = false
	if pos_y >= A.FLOOR_PT and not frame_isset(T.AX):
		pos_y = A.FLOOR_PT
		if vel_y > 0 or is_idle_grounded():
			clear_rehits()
		if frame_isset(T.CL):
			var mv: AfFile.AfMove = af.get_move(anim_id)
			vel_x = 0
			vel_y = 0
			set_ani(mv.next_move, false)
			set_stride(1)
		elif (state == STATE_SCRAP or state == STATE_DESTRUCTION) and vel_y > 0:
			vel_x = 0
			vel_y = 0
			on_finish()
			_landing_fx(true)
		elif state == STATE_VICTORY and vel_y > 0:
			vel_x = 0
			vel_y = 0
			set_ani(ANIM_IDLE, true)
			set_stride(har_stride)
			fire(EV_LAND)
			_landing_fx(true)
		elif state == STATE_JUMPING and not e.is_grabbed and not frame_isset(T.CG):
			if li == 54:
				state = STATE_WALKTO
				set_ani(ANIM_WALKING, true)
				vel_x = 0
				vel_y = 0
				set_stride(har_stride)
				fire(EV_WALK, null, 1)
			elif li == 52:
				state = STATE_WALKFROM
				set_ani(ANIM_WALKING, true)
				vel_x = 0
				vel_y = 0
				set_stride(har_stride)
				fire(EV_WALK, null, -1)
			else:
				vel_x = 0
				vel_y = 0
				state = STATE_STANDING
				set_ani(ANIM_IDLE, true)
				set_stride(har_stride)
			jump_delay = 3
			fire(EV_LAND)
			_landing_fx(true)
		elif state == STATE_RECOIL:
			if vel_y > 0x600:
				_landing_fx(false)
				vel_y = -0x300
				vel_x = _cdiv(vel_x, 2)
				if har_id != HAR_NOVA:
					set_custom_string("l20s4sp13zzN3-zzM100")
					world.screen_shake_vertical = 5
				else:
					set_custom_string("l40s4sp13zzN3-zzM100")
					world.screen_shake_vertical = 15
			if vel_y >= 0 and tick > 5 and cur_sprite_id == 12 and not is_grabbed:
				vel_y = Fixedpt.ONE
			if vel_y > 0:
				vel_y = 0
				vel_x = 0
				fire(EV_LAND)
				on_finish()
		if state != STATE_SCRAP:
			if vel_x > 0:
				vel_x = 0 if vel_x <= Fixedpt.ONE else vel_x - Fixedpt.ONE
			elif vel_x < 0:
				vel_x = 0 if vel_x >= -Fixedpt.ONE else vel_x + Fixedpt.ONE
		if state == STATE_WALKTO:
			face_enemy(e)
			pos_x += fwd_speed * direction
		elif state == STATE_WALKFROM:
			face_enemy(e)
			pos_x -= back_speed * direction
	else:
		if world.hars_alive():
			vel_y += gravity
		else:
			vel_y += 0xe6
		if vel_y > 0xd00:
			vel_y = 0xd00


func _landing_fx(sound: bool) -> void:
	world.events.append({"type": "dust", "x": px(), "y": py(), "sound": sound})
	if sound:
		# har.c har_spawn_landing_dust: landing sound 56, volume 38
		world.events.append({"type": "sound", "id": 56, "volume": 38, "pitch": 0,
				"pan": clampi((px() - 160) * 100 / 160, -100, 100)})


# ---- damage -------------------------------------------------------------------

func apply_stun_damage(stun_amount: int) -> void:
	if endurance < 0:
		if state == STATE_STUNNED:
			endurance = 0
	else:
		if state == STATE_RECOIL and is_airborne():
			stun_amount = _cdiv(stun_amount, 2)
		stun_amount = (stun_amount * 2 + 12) * 256
		endurance += stun_amount


func _linked_objects() -> Array:
	var out: Array = []
	for o: SimObject in world.objects:
		var p: Projectile = o as Projectile
		if p == null:
			continue
		if p.owner.player_id == player_id and (p.object_flags & A.FLAG_NEXT_ANIM_ON_OWNER_HIT) != 0:
			out.append(p)
	for o: SimObject in world.objects:
		var p: Projectile = o as Projectile
		if p == null:
			continue
		if p.owner.player_id == absi(player_id - 1) and (p.object_flags & A.FLAG_NEXT_ANIM_ON_ENEMY_HIT) != 0:
			out.append(p)
	return out


## calc_damage_and_stun, called on the attacker. Returns [damage, stun].
func calc_damage_and_stun(move: AfFile.AfMove) -> Array:
	if move.category == CAT_BK_HAZARD:
		return [move.damage, move.damage]
	var multiplier: int = 100
	if frame_isset(T.K):
		multiplier = frame_get(T.K) + 10
	var damage: int = _cdiv(move.damage * multiplier, 100)
	if multiplier < 100:
		damage += 1
	var pw: int = int(pilot.get("power", 5))
	var stun: int
	if not tournament:
		stun = damage
		damage = _cdiv(damage * (20 + pw), 30) + 1
	else:
		stun = _cdiv(damage * (35 + pw), 45)
		damage = _cdiv(damage * (25 + pw), 35) + 1
		var leg_power: int = Fixedpt.mul(Fixedpt.from_int(int(pilot.get("leg_power", 0)) + 3), 0x31)
		var arm_power: int = Fixedpt.mul(Fixedpt.from_int(int(pilot.get("arm_power", 0)) + 3), 0x31)
		match move.extra_string_selector:
			ESS_ARM_SPEED, ESS_SPECIAL_ARM:
				damage = Fixedpt.to_int(Fixedpt.mul(Fixedpt.from_int(damage), arm_power))
			ESS_LEG_SPEED, ESS_SPECIAL_LEG:
				damage = Fixedpt.to_int(Fixedpt.mul(Fixedpt.from_int(damage), leg_power))
			ESS_SPECIAL:
				damage = Fixedpt.to_int(Fixedpt.mul(Fixedpt.from_int(damage), Fixedpt.mul(arm_power, leg_power)))
	return [damage, stun]


func take_damage(move: AfFile.AfMove) -> void:
	var other: Har = enemy_har()
	if state == STATE_VICTORY or state == STATE_DONE:
		return
	in_stasis_ticks = 1
	var ds: Array = other.calc_damage_and_stun(move)
	var damage: int = ds[0]
	var stun: int = ds[1]
	damage = _cdiv(10 * damage, 6) if rehit_combo else damage
	if tournament:
		# damage mitigated by armor: (Armor + 2.5) * 0.25
		var divisor: int = Fixedpt.mul(Fixedpt.from_int(int(pilot.get("armor", 0))) + 0x280, 0x40)
		damage = Fixedpt.to_int(Fixedpt.div(Fixedpt.from_int(damage), divisor))
	last_damage_value = damage
	last_stun_value = stun
	executing_move = false
	for p: Projectile in _linked_objects():
		if (p.object_flags & A.FLAG_MC) != 0 and (p.object_flags & A.FLAG_NEXT_ANIM_ON_OWNER_HIT) != 0:
			p.gravity = other.gravity
		var pm: AfFile.AfMove = p.owner.af.get_move(p.anim_id)
		var next_anim: int = pm.throw_duration if pm != null else 0
		if next_anim != 0 and p.owner.player_id == player_id:
			p.set_animation(p.owner.af.get_move(next_anim))
		else:
			p.on_finish()
	if not world.god_mode[player_id] and throw_duration == 0:
		health -= damage
		apply_stun_damage(stun)
	if health < 0:
		world.slowdown(12, world.speed - 10)
	var string: String = move.footer_string
	var custom: String = ""
	if string.length() > 0:
		state = STATE_RECOIL
		set_animation(af.get_move(ANIM_DAMAGE))
		repeat = false
		if health < 0:
			fire(EV_DEFEAT)
		if throw_duration != 0:
			set_stride(1)
		elif other.frame_isset(T.AI) and move.category != CAT_PROJECTILE:
			custom = "A1-s01l50B2-C2-L5-M400"
			vel_x = -0x500 * direction
			vel_y = -0x900
			set_stride(1)
		elif is_airborne():
			custom = string
			if endurance >= endurance_max or health < 0:
				custom += "-L3-M5000"
			else:
				custom += "-L2-M5-L2"
			vel_y = -Fixedpt.mul(Fixedpt.mul(Fixedpt.from_int(30 - move.damage), 0x22) + 0x680, vvm)
			vel_x = Fixedpt.mul((Fixedpt.mul(Fixedpt.from_int(move.damage), 0x2b) + 0x200) * direction * -1, hvm)
			set_stride(1)
		else:
			if health < 0 or endurance >= endurance_max or endurance < 0:
				var last_line: int = string.rfind("-")
				if last_line < 0:
					last_line = 0
				custom = string.substr(0, last_line) + "-x-20ox-20L1-ox-20L2-x-20zzs4l25sp13M1-zzM2"
		if custom.length() > 0:
			set_custom_string(custom)
		else:
			set_custom_string(string)
		if not is_airborne():
			var hit_ticks: int = get_len_ticks()
			if hit_ticks < 20:
				var push: int = Fixedpt.div(Fixedpt.from_int((hit_ticks - 3) * 20), 0x1d00) + 0x80
				if push < 0x700:
					push = 0x700
				vel_x = push * (direction * -1)
		var f0: AnimScript.Frame = ascript.get_frame(0)
		if f0 != null and f0.has(T.K):
			vel_x = -0x500 * direction
			vel_y = -0x800


func block(hit_x: int, hit_y: int, block_stun: int) -> void:
	if last_input == 49 or last_input == 51:
		set_animation(af.get_move(ANIM_CROUCHING_BLOCK))
	else:
		set_animation(af.get_move(ANIM_STANDING_BLOCK))
	set_custom_string("A1")
	repeat = false
	dynamic_tick()
	block_duration = block_stun
	state = STATE_BLOCKSTUN
	var scrape_move: AfFile.AfMove = af.get_move(ANIM_BLOCKING_SCRAPE)
	if scrape_move != null:
		var s: FxObject = FxObject.new(world, self, hit_x, hit_y)
		s.set_animation(scrape_move)
		s.direction = direction
		s.repeat = false
		s.layers = A.LAYER_SCRAP
		s.init_spawned()
		world.add_object(s)
	world.events.append({"type": "sound", "id": 3, "volume": 89, "pitch": 0, "pan": 50})
	damage_received = true


func check_closeness(b: Har) -> void:
	var soft_limit: int = 45
	close = false
	b.close = false
	var d: int = absi(px() - b.px())
	if state == STATE_WALKTO and d < soft_limit:
		if b.state == STATE_STANDING or b.state == STATE_STUNNED or b.is_walking() or b.is_crouching():
			close = true
	if b.state == STATE_WALKTO and d < soft_limit:
		if state == STATE_STANDING or state == STATE_STUNNED or is_walking() or is_crouching():
			b.close = true


func cornerpush(e: SimObject, distance: int) -> void:
	if throw_duration != 0 or (cornerpush_enabled and state == STATE_BLOCKSTUN):
		e.pos_x += distance
	elif cornerpush_enabled and state == STATE_RECOIL:
		if not is_airborne() and not e.is_airborne():
			e.pos_x += _cdiv(distance, 2) + (-0x200 if distance < 0 else 0x200)
		elif is_airborne() and not e.is_airborne() and tick <= 2 and not cornerpush_vel_applied:
			var pushvel: int = Fixedpt.div(Fixedpt.from_int(last_hit_raw_damage + 15), 0x300)
			if pushvel > 0x900:
				pushvel = 0x900
			cornerpush_vel_applied = true
			e.vel_x = (-1 if distance < 0 else 1) * pushvel


## har_collide_with_har(self = a, b). Returns 1 for a successful CAT_CLOSE hit.
func collide_with_har(b: Har, loop: int) -> int:
	var move: AfFile.AfMove = af.get_move(anim_id)
	if move == null or in_stasis_ticks != 0 or hit_pixels_disabled:
		return 0
	var air_hit: bool = b.is_airborne() or frame_isset(T.AI)
	if not b.frame_isset(T.UH):
		if b.state == STATE_WALLDAMAGE or b.state >= STATE_VICTORY or b.state == STATE_STANDING_UP:
			return 0
		if b.rehit_combo and b.in_stasis_ticks == 0:
			if not world.match_settings.rehit:
				return 0
			if b.endurance >= b.endurance_max:
				return 0
			if b.rehits.has(move.id):
				return 0
		if b.is_invincible(move):
			return 0
	if not is_in_range(b, move):
		return 0
	if can_hit:
		damage_done = false
		can_hit = false
	elif (b.anim_id == ANIM_STANDING_BLOCK or b.anim_id == ANIM_CROUCHING_BLOCK) and frame_isset(T.UR):
		b.block_duration = move.block_stun
	var hit: Array = []
	if not damage_done:
		hit = Intersect.har_sprite_hitpoint(self, b)
	if not damage_done and (not hit.is_empty() or move.category == CAT_CLOSE or (frame_isset(T.UE) and not b.is_airborne())):
		var hx: int = hit[0] if not hit.is_empty() else 0
		var hy: int = hit[1] if not hit.is_empty() else 0
		q_counter = q_val
		should_hitpause = true
		b.cornerpush_vel_applied = false
		b.last_hit_raw_damage = move.damage
		b.cornerpush_enabled = not frame_isset(T.UN)
		if b.is_blocking(move) and not frame_isset(T.BN):
			damage_done = true
			fire(EV_ENEMY_BLOCK, move)
			b.fire(EV_BLOCK, move)
			b.block(hx, hy, move.block_stun)
			if frame_isset(T.I) and move.next_move != 0:
				set_ani(move.next_move, false)
			var block_val: int = Fixedpt.from_int(move.block_stun)
			if block_val <= Fixedpt.ONE:
				block_val = 0x200
			b.vel_x = -1 * b.direction * (Fixedpt.mul(block_val, 0xbe) + Fixedpt.ONE)
			world.events.append({"type": "block", "x": hx, "y": hy, "player": b.player_id})
			return 0
		if move.category != CAT_CLOSE and not b.damage_done and loop == 0 and not Intersect.har_sprite_hitpoint(b, self).is_empty():
			if b.collide_with_har(self, 1) != 0:
				return 0
			if b.state == STATE_RECOIL or b.state == STATE_STANDING_UP or b.state == STATE_WALLDAMAGE or b.health < 0 or b.state >= STATE_VICTORY:
				return 0
		if move.category == CAT_CLOSE:
			close = false
		if (b.state == STATE_STUNNED or b.state == STATE_RECOIL) and direction == b.direction:
			b.direction = direction * -1
		b.fire(EV_TAKE_HIT, move)
		fire(EV_LAND_HIT, move)
		if is_airborne() and b.is_airborne():
			vel_x = Fixedpt.mul(vel_x, 0xb3)
		b.throw_duration = move.throw_duration
		b.direction = -direction
		var hp_before: int = b.health
		b.take_damage(move)
		world.events.append({"type": "hit", "x": hx, "y": hy, "player": b.player_id, "move": move.id, "damage": hp_before - b.health})
		if b.rehit_combo:
			b.vel_y -= 0x300
		if b.rehit_combo and (move.pos_constraints & POS_JUMP_WALL_BOUNCE) != 0 and move.category == CAT_JUMPING:
			air_stop = 10 if b.is_wallhugging else 9
		if (hx != 0 or hy != 0) and move.damage != 0:
			world.events.append({"type": "scrap", "x": hx, "y": hy, "amount": move.block_stun, "player": b.player_id})
		if air_hit:
			b.rehits.append(move.id)
		b.rehit_combo = air_hit
		if move.next_move != 0:
			set_ani(move.next_move, false)
			executing_move = true
			var retval: int = 1 if move.category == CAT_CLOSE else 0
			if loop == 0:
				retval = 1 if (collide_with_har(b, 1) != 0 or retval != 0) else 0
			return retval
		damage_done = true
		b.damage_received = true
		return 1 if move.category == CAT_CLOSE else 0
	return 0


func collide_with_projectile(p: Projectile) -> void:
	var paf: AfFile = p.owner.af
	var other: Har = enemy_har()
	if p.hit_pixels_disabled:
		return
	if state == STATE_STANDING_UP or state == STATE_WALLDAMAGE or state >= STATE_VICTORY:
		return
	var air_hit: bool = is_airborne()
	if rehit_combo:
		if not world.match_settings.rehit:
			return
		if rehits.has(p.anim_id):
			return
	if p.can_hit:
		p.has_hit = false
		p.can_hit = false
	var hit: Array = Intersect.har_sprite_hitpoint(p, self)
	if hit.is_empty():
		return
	p.q_counter = p.q_val
	cornerpush_vel_applied = false
	cornerpush_enabled = not p.frame_isset(T.UN)
	var move: AfFile.AfMove = paf.get_move(p.anim_id)
	last_hit_raw_damage = move.damage
	if is_blocking(move) and not p.frame_isset(T.BN):
		p.has_hit = true
		p.set_finished(true)
		if move.successor_id != 0 and move.category != CAT_CLOSE:
			p.set_animation(paf.get_move(move.successor_id))
			p.repeat = false
			p.set_finished(false)
		other.fire(EV_ENEMY_BLOCK_PROJECTILE, move)
		fire(EV_BLOCK_PROJECTILE, move)
		damage_received = false
		block(hit[0], hit[1], move.block_stun)
		var block_val: int = Fixedpt.from_int(move.block_stun)
		if block_val <= Fixedpt.ONE:
			block_val = 0x200
		vel_x = -1 * direction * (Fixedpt.mul(block_val, 0xbe) + Fixedpt.ONE)
		return
	if is_invincible(move):
		return
	if p.has_hit:
		return
	if p.current_frame() == null:
		return
	if move.next_move != 0:
		p.set_animation(paf.get_move(move.next_move))
		p.repeat = false
		return
	if p.frame_isset(T.AF):
		in_stasis_ticks = move.damage
	elif move.damage > 0:
		direction = -p.direction
		var hp_before: int = health
		take_damage(move)
		world.events.append({"type": "hit", "x": hit[0], "y": hit[1], "player": player_id, "move": move.id, "damage": hp_before - health})
		if air_hit:
			vel_y -= 0x300
	elif move.category == CAT_CLOSE:
		throw_duration = move.throw_duration
	p.has_hit = true
	fire(EV_TAKE_HIT_PROJECTILE, move)
	other.fire(EV_LAND_HIT_PROJECTILE, move)
	world.events.append({"type": "scrap", "x": hit[0], "y": hit[1], "amount": move.block_stun, "player": player_id})
	damage_received = true
	rehit_combo = air_hit
	rehits.append(move.id)
	if move.successor_id != 0 and move.category != CAT_CLOSE:
		p.set_animation(paf.get_move(move.successor_id))
		p.repeat = false
		p.set_finished(false)
		p.has_hit = false


func is_throwing() -> bool:
	var move: AfFile.AfMove = af.get_move(anim_id)
	if move == null or move.category != CAT_CLOSE:
		return false
	return enemy_har().throw_duration > 0


## har_collide(obj_a = self, obj_b)
func on_collide(other: SimObject) -> void:
	if is_throwing():
		return
	if (other.layers & A.LAYER_PROJECTILE) != 0 and other is Projectile:
		collide_with_projectile(other as Projectile)
		return
	var b: Har = other as Har
	if b == null:
		return
	check_closeness(b)
	if collide_with_har(b, 0) == 0:
		b.collide_with_har(self, 0)


# ---- stun / tick -----------------------------------------------------------

static func _hpfactor(ratio: int, hmax: int, h: int) -> int:
	return Fixedpt.div(Fixedpt.mul(hmax, ratio) + h, hmax)


func handle_stun() -> void:
	if health < 0:
		endurance = endurance_max - 2
	elif endurance < endurance_max:
		if endurance < 1:
			if anim_id == ANIM_STUNNED:
				endurance += stun_factor * 7 / 5
		else:
			var sf: int = Fixedpt.mul(Fixedpt.from_int(stun_factor), Fixedpt.div(Fixedpt.from_int(endurance), Fixedpt.from_int(endurance_max)))
			var hmax: int = Fixedpt.from_int(health_max)
			var hh: int = Fixedpt.from_int(health)
			if anim_id == ANIM_IDLE or anim_id == ANIM_CROUCHING or anim_id == ANIM_VICTORY:
				endurance -= Fixedpt.to_int(Fixedpt.mul(_hpfactor(0x8e, hmax, hh), sf)) + STUN_RECOVERY_CONSTANT
			elif anim_id == ANIM_CROUCHING_BLOCK or anim_id == ANIM_STANDING_BLOCK:
				endurance -= Fixedpt.to_int(Fixedpt.mul(_hpfactor(0xed, hmax, hh), sf)) + STUN_RECOVERY_BLOCKING_CONSTANT
			elif anim_id == ANIM_JUMPING:
				endurance -= Fixedpt.to_int(Fixedpt.mul(_hpfactor(0x4f, hmax, hh), sf)) + STUN_RECOVERY_CONSTANT
			elif anim_id < (ANIM_SCREW | ANIM_JUMPING):
				endurance -= Fixedpt.to_int(Fixedpt.mul(_hpfactor(0x2f, hmax, hh), sf)) + STUN_RECOVERY_CONSTANT
			if endurance < 0:
				endurance = 0
	if state == STATE_STUNNED:
		stun_timer = (stun_timer + 1) & 0xFF
		if stun_timer % 10 == 0:
			world.events.append({"type": "oil", "x": px(), "y": py() - 60, "player": player_id})
		if endurance >= 0:
			_stunned_done()


func _stunned_done() -> void:
	if state == STATE_STUNNED:
		endurance = 0
		state = STATE_STANDING
		set_ani(ANIM_IDLE, true)


func on_dynamic_tick() -> void:
	if punch_valid > 0:
		punch_valid -= 1
	if kick_valid > 0:
		kick_valid -= 1
	if in_stasis_ticks == 0 and throw_duration == 0:
		handle_stun()
	if in_stasis_ticks > 0:
		in_stasis_ticks -= 1
		if in_stasis_ticks != 0:
			set_halt(true)
		else:
			set_halt(false)
	is_grabbed = throw_duration > 0
	if throw_duration > 0:
		throw_duration -= 1
		if throw_duration == 0:
			health -= last_damage_value
			rehit_combo = true
			if endurance < 0:
				endurance = 0
			else:
				apply_stun_damage(last_stun_value)
			if health < 0:
				world.slowdown(12, world.speed - 10)
				fire(EV_DEFEAT)
	if frame_isset(T.AA):
		air_attacked = false
	var e: Har = enemy_har()
	if not frame_isset(T.AB):
		var bx: int = px()
		var left_bound: int = world.wall_left
		var right_bound: int = world.wall_right
		if py() != A.FLOOR:
			right_bound = world.wall_right - 1
		var wall_flag: bool = frame_isset(T.AW)
		var distance: int = 0
		if bx < left_bound:
			distance = Fixedpt.from_int(left_bound - bx)
			bx = left_bound
			wall_collision = A.WALL_HIT_LEFT
		elif bx > right_bound:
			distance = Fixedpt.from_int(right_bound - bx)
			bx = right_bound
			wall_collision = A.WALL_HIT_RIGHT
		if distance != 0 and e != null and (state == STATE_BLOCKSTUN or state == STATE_RECOIL):
			cornerpush(e, distance)
		var move: AfFile.AfMove = af.get_move(anim_id)
		if wall_collision != A.WALL_HIT_NONE:
			if wall_flag and move != null and move.next_move != 0:
				set_ani(move.next_move, false)
				executing_move = true
			else:
				# object_set_pos: integer position (drops the fraction on both axes)
				pos_x = Fixedpt.from_int(bx)
				pos_y = Fixedpt.from_int(py())
				fire(EV_HIT_WALL, null, wall_collision)
			wall_collision = A.WALL_HIT_NONE
	if state == STATE_WALLDAMAGE and not is_airborne():
		state = STATE_RECOIL
	if not is_airborne() and air_attacked:
		fire(EV_AIR_ATTACK_DONE)
		air_attacked = false
	var keys: Array = disabled_animations.keys()
	keys.sort()
	for k: int in keys:
		var v: int = disabled_animations[k]
		if v <= 1:
			disabled_animations.erase(k)
		else:
			disabled_animations[k] = v - 1


# ---- input and moves -------------------------------------------------------

func _add_input_to_buffer(c: int) -> bool:
	if inputs[0] == c:
		return false
	for i: int in range(9, 0, -1):
		inputs[i] = inputs[i - 1]
	inputs[0] = c
	return true


func _add_input(act_type: int) -> bool:
	if act_type == A.ACT_NONE:
		return false
	match act_type & ~(A.ACT_PUNCH | A.ACT_KICK):
		A.ACT_NONE: return _add_input_to_buffer(53)
		A.ACT_UP: return _add_input_to_buffer(56)
		A.ACT_DOWN: return _add_input_to_buffer(50)
		A.ACT_LEFT: return _add_input_to_buffer(52)
		A.ACT_RIGHT: return _add_input_to_buffer(54)
		0x48: return _add_input_to_buffer(57) # UP|RIGHT
		0x28: return _add_input_to_buffer(55) # UP|LEFT
		0x50: return _add_input_to_buffer(51) # DOWN|RIGHT
		0x30: return _add_input_to_buffer(49) # DOWN|LEFT
		A.ACT_STOP: pass
	if act_type == A.ACT_STOP:
		return _add_input_to_buffer(53)
	return false


func is_move_chain_allowed(move: AfFile.AfMove) -> bool:
	var allowed_in_idle: bool = (move.pos_constraints & POS_CANNOT_PERFORM) == 0
	if disabled_animations.has(move.id):
		return false
	if not is_wallhugging and (move.pos_constraints & POS_WALL) != 0:
		return false
	var allowed: bool = false
	if frame_isset(T.JN) and move.id == frame_get(T.JN):
		allowed = true
	else:
		match move.category:
			CAT_JUMPING:
				if frame_isset(T.JZ) or frame_isset(T.JJ) or (is_idle_air() and allowed_in_idle and not air_attacked):
					allowed = true
			CAT_CLOSE:
				if frame_isset(T.JG) or (is_idle_grounded() and allowed_in_idle):
					var e: Har = enemy_har()
					if e.pos_y == A.FLOOR_PT and not e.is_invincible(move) and is_in_range(e, move):
						allowed = true
			CAT_LOW:
				if frame_isset(T.JL) or (is_idle_grounded() and allowed_in_idle):
					allowed = true
			CAT_MEDIUM:
				if frame_isset(T.JM) or (is_idle_grounded() and allowed_in_idle):
					allowed = true
			CAT_HIGH:
				if frame_isset(T.JH) or (is_idle_grounded() and allowed_in_idle):
					allowed = true
			CAT_SCRAP:
				if frame_isset(T.JF) and state != STATE_DONE and allowed_in_idle:
					allowed = true
			CAT_DESTRUCTION:
				if frame_isset(T.JF2) and allowed_in_idle:
					allowed = true
	if world.scrap_anytime and (move.category == CAT_SCRAP or move.category == CAT_DESTRUCTION):
		# Bypass the KO gate, not the AF's chain-only restriction or explicit JN windows.
		var opener := allowed_in_idle and (is_idle_grounded() or is_idle_air() or frame_isset(T.JF) or frame_isset(T.JF2))
		allowed = (allowed or opener) and enemy_har().state not in [STATE_SCRAP, STATE_DESTRUCTION]
	elif move.category == CAT_SCRAP and world.arena_is_over() == -1:
		allowed = false
	if (move.pos_constraints & POS_FIRE_ICE_ALLOWED) != 0 and (move.pos_constraints & POS_OPP_FIRE_ICE_DESTRUCT) != 0:
		allowed = false # arena_can_perform_fire_ice: no fire/ice in versus arenas
	return allowed


static func _cstring(b: PackedByteArray) -> String:
	var s: String = ""
	for c: int in b:
		if c == 0:
			break
		s += char(c)
	return s


func match_move_prefix(prefix: String, ins: String, finishers_only: bool = false) -> AfFile.AfMove:
	for i: int in range(ANIM_SCREW + 1, 70):
		var move: AfFile.AfMove = af.get_move(i)
		if move == null:
			continue
		if finishers_only and move.category != CAT_SCRAP and move.category != CAT_DESTRUCTION:
			continue
		var ms: String = move.move_string
		var l: int = ms.length()
		if l > 0 and ms[0] == prefix and (l == 1 or ins.substr(0, l - 1) == ms.substr(1)):
			if is_move_chain_allowed(move):
				if l > 1:
					inputs[0] = 0
				return move
	return null


func match_move(ins: String) -> AfFile.AfMove:
	var move: AfFile.AfMove = null
	if world.scrap_anytime: # training: a finisher's long input also ends in a special's input: finishers win
		if punch_valid > 0:
			move = match_move_prefix("P", ins, true)
		if move == null and kick_valid > 0:
			move = match_move_prefix("K", ins, true)
	if move == null and punch_valid > 0:
		move = match_move_prefix("P", ins)
	if move == null and kick_valid > 0:
		move = match_move_prefix("K", ins)
	if move != null:
		punch_valid = 0
		kick_valid = 0
	return move


static func _maybe_change_state(oldstate: int, can_jump: bool, c: int) -> int:
	var st: int = 0
	match c:
		49: st = STATE_CROUCHBLOCK
		50, 51: st = STATE_CROUCHING
		53: st = STATE_STANDING
		52: st = STATE_WALKFROM
		54: st = STATE_WALKTO
		55, 56, 57:
			if can_jump:
				st = STATE_JUMPING
		_: st = STATE_STANDING
	return st if oldstate != st else 0


## har_act: one controller action per tick.
func act(act_type: int) -> int:
	var e: Har = enemy_har()
	if is_idle_grounded() and distance_to(e) > 0x400:
		face_enemy(e)
	var dir: int = direction
	var input_changed: bool = _add_input(act_type)
	var input_staleness: int = world.tick - input_change_tick
	if input_changed:
		input_change_tick = world.tick
		last_input = flip_input(inputs[0], direction)
	if jump_delay > 0:
		jump_delay -= 1
		input_change_tick = world.tick
	if halt:
		return 0
	if world.arena_state == MatchSim.ARENA_STARTING:
		return 0
	if (act_type & A.ACT_KICK) != 0:
		kick_valid = INPUT_BUFFER_TICKS
	elif (act_type & A.ACT_PUNCH) != 0:
		punch_valid = INPUT_BUFFER_TICKS
	if endurance < 0:
		if kick_valid > 0 or punch_valid > 0:
			endurance += 512
			kick_valid = 0
			punch_valid = 0
		return 0
	var trunc: PackedByteArray = PackedByteArray()
	if input_staleness > 9:
		trunc.append(flip_input(inputs[0], dir))
	else:
		for i: int in 11:
			trunc.append(flip_input(inputs[i], dir))
	var move: AfFile.AfMove = match_move(_cstring(trunc))
	if frame_isset(T.JN) and frame_isset(T.CW) and e.state == STATE_WALLDAMAGE:
		move = af.get_move(frame_get(T.JN))
	if move != null:
		clear_rehits()
		if state == STATE_WALKTO or state == STATE_WALKFROM:
			state = STATE_STANDING
		set_ani(move.id, false)
		executing_move = true
		last_move_id = move.id
		if world.scrap_anytime and (move.category == CAT_SCRAP or move.category == CAT_DESTRUCTION):
			vel_y = 0 # the finisher input ends with UP, which starts a jump: land first
			pos_y = A.FLOOR_PT
			e.force_defeat() # training: the victim is put into the defeated-at-rest state the original requires
		if move.category == CAT_SCRAP or move.category == CAT_DESTRUCTION:
			hvm = Fixedpt.ONE
			vvm = Fixedpt.ONE
			gravity = af.fall_speed
			e.gravity = e.af.fall_speed
		if move.category == CAT_SCRAP:
			state = STATE_SCRAP
			fire(EV_SCRAP)
		elif move.category == CAT_DESTRUCTION:
			state = STATE_DESTRUCTION
			fire(EV_DESTRUCTION)
		else:
			fire(EV_ATTACK, move)
		if state == STATE_NONE:
			if move.category == CAT_HIGH or move.category == CAT_MEDIUM or move.category == CAT_CLOSE:
				state = STATE_STANDING
			elif move.category == CAT_LOW:
				state = STATE_CROUCHING
		return 1
	if executing_move:
		if pos_y < A.FLOOR_PT and state < STATE_JUMPING:
			state = STATE_JUMPING
		return 0
	var li: int = get_last_input()
	if is_airborne():
		if state == STATE_NONE:
			state = STATE_JUMPING
		if is_idle_air():
			if li == 52 or li == 54 or li == 49 or li == 51:
				if px() > e.px():
					if dir != A.FACE_LEFT:
						face_enemy(e)
						fire(EV_AIR_TURN)
						return 1
				else:
					if dir != A.FACE_RIGHT:
						face_enemy(e)
						fire(EV_AIR_TURN)
						return 1
		return 0
	if not (is_idle_grounded() or is_idle_air()):
		return 0
	var newstate: int = _maybe_change_state(state, jump_delay == 0, li)
	if newstate != 0:
		state = newstate
		match newstate:
			STATE_CROUCHBLOCK, STATE_CROUCHING:
				set_ani(ANIM_CROUCHING, true)
				vel_x = 0
				vel_y = 0
			STATE_STANDING:
				set_ani(ANIM_IDLE, true)
				set_stride(har_stride)
				vel_x = 0
				vel_y = 0
			STATE_WALKTO:
				set_ani(ANIM_WALKING, true)
				set_stride(har_stride)
				fire(EV_WALK, null, 1)
			STATE_WALKFROM:
				set_ani(ANIM_WALKING, true)
				set_stride(har_stride)
				fire(EV_WALK, null, -1)
			STATE_JUMPING:
				set_ani(ANIM_JUMPING, false)
				var vx: int = 0
				var vy: int = jump_speed
				var jump_dir: int = 0
				if li == 57:
					vx = fwd_speed * dir
					set_tick_pos(110)
					set_stride(7)
					jump_dir = 1
				elif li == 55:
					set_playback_backwards(true)
					set_tick_pos(-110)
					vx = back_speed * dir * -1
					set_stride(7)
					jump_dir = -1
				elif li == 56:
					set_tick_pos(110)
					if har_id == HAR_GARGOYLE:
						set_stride(7)
				if input_staleness <= 6 and (inputs[1] == 49 or inputs[1] == 50 or inputs[1] == 51):
					vy = superjump_speed
				vel_x = vx
				vel_y = vy
				fire(EV_JUMP, null, jump_dir)
		return 1
	return 0


func face_enemy(e: SimObject) -> void:
	if in_stasis_ticks > 0:
		return
	direction = A.FACE_LEFT if px() > e.px() else A.FACE_RIGHT


## har_finished
func on_finish() -> void:
	executing_move = false
	if block_duration != 0 and (state == STATE_BLOCKSTUN or state == STATE_CROUCHBLOCK):
		set_custom_string("A1")
		dynamic_tick()
		block_duration -= 1
	elif state == STATE_SCRAP or state == STATE_DESTRUCTION:
		state = STATE_DONE
		set_ani(ANIM_VICTORY, false)
		fire(EV_DONE)
	elif state == STATE_VICTORY or state == STATE_DONE:
		set_finished(false)
		if anim_id != ANIM_VICTORY:
			set_ani(ANIM_IDLE, true)
			return
	elif state == STATE_RECOIL and health < 0:
		state = STATE_DEFEAT
		set_ani(custom_defeat_animation if custom_defeat_animation != 0 else ANIM_DEFEAT, false)
	elif state == STATE_RECOIL and last_frame_letter() == 77: # 'M'
		fire(EV_RECOVER)
		state = STATE_STANDING_UP
		set_custom_string("zzO7-bj2zzO2")
	elif (state == STATE_RECOIL or state == STATE_STANDING_UP) and (endurance >= endurance_max or endurance < 0):
		if state == STATE_RECOIL:
			fire(EV_RECOVER)
		if endurance >= endurance_max:
			endurance = (_cdiv(endurance_max - endurance, 256) * 5 / 2 - 60) * 256
		state = STATE_STUNNED
		set_ani(ANIM_STUNNED, true)
		fire(EV_STUN)
		enemy_har().fire(EV_ENEMY_STUN)
	elif state != STATE_CROUCHING and state != STATE_CROUCHBLOCK:
		if is_airborne() and state == STATE_RECOIL:
			if health < 0 or endurance <= 0:
				set_finished(false)
			else:
				state = STATE_JUMPING
				set_ani(ANIM_JUMPING, false)
		elif state == STATE_RECOIL:
			fire(EV_RECOVER)
			state = STATE_STANDING
			set_ani(ANIM_IDLE, true)
			act(A.ACT_NONE)
		elif is_airborne():
			state = STATE_JUMPING
			set_ani(ANIM_JUMPING, false)
		elif health < 0:
			state = STATE_DEFEAT
			set_ani(custom_defeat_animation if custom_defeat_animation != 0 else ANIM_DEFEAT, false)
		else:
			air_attacked = false
			state = STATE_NONE
			set_ani(ANIM_IDLE, true)
			act(A.ACT_NONE)
	else:
		state = STATE_NONE
		set_ani(ANIM_CROUCHING, true)
		act(A.ACT_NONE)


func state_array() -> Array:
	var a: Array = super()
	a.append_array([state, health, endurance, inputs.duplicate(), executing_move, throw_duration, in_stasis_ticks,
		punch_valid, kick_valid, block_duration, rehit_combo, air_attacked, jump_delay, last_input])
	return a
