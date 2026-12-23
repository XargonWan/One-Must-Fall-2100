## CPU opponent: logical port of OpenOMF src/controller/ai_controller.c (MIT, Copyright (C) OpenOMF Project).
## Difficulty 0..5 as in settings (ai_controller_create stores difficulty + 1), pilot personality table
## (reset_pilot_personality), tactics, move learning, blocking and per-HAR charge/push/projectile inputs.
## poll() returns the list of controller actions for this tick, like the ctrl_event chain upstream: each one
## is fed to Har.act() in order (MatchSim.step accepts an Array per player). The AI controller never sets
## ctrl->last upstream, so nothing is debounced; ACT_NONE becomes ACT_STOP (controller_cmd).
## Upstream uses the global rand_int(); here each AI owns a seeded OmfRandom so matches stay reproducible.
## Floats in sd_pilot (learning, forget) are kept as hundredths so comparisons stay integer.
class_name AiController
extends RefCounted

const A = preload("res://src/simulation/arena_const.gd")
const T = preload("res://src/simulation/script_tag.gd")

const MAX_TIMES_THROWN: int = 3
const MAX_TIMES_SHOT: int = 4
const BASE_ACT_CHANCE: int = 5
const BASE_ACT_TIMER: int = 28
const BASE_FWD_JUMP_CHANCE: int = 5
const BASE_BACK_JUMP_CHANCE: int = 5
const BASE_STILL_JUMP_CHANCE: int = 40
const TACTIC_MOVE_TIMER_MAX: int = 30
const TACTIC_ATTACK_TIMER_MAX: int = 3
const TACTIC_JUMP_ATTACK_TIMER_MAX: int = 12
const RANDOM_ATTACK_CHANCE: int = 10

enum { TACTIC_NONE = 0, TACTIC_ESCAPE, TACTIC_TURTLE, TACTIC_GRAB, TACTIC_SPAM, TACTIC_SHOOT, TACTIC_TRIP,
	TACTIC_QUICK, TACTIC_CLOSE, TACTIC_FLY, TACTIC_PUSH, TACTIC_COUNTER }
enum { MOVE_NONE = 0, MOVE_CLOSE, MOVE_AVOID, MOVE_JUMP, MOVE_HIGH_JUMP, MOVE_BLOCK }
enum { ATTACK_NONE = 0, ATTACK_ID, ATTACK_TRIP, ATTACK_GRAB, ATTACK_LIGHT, ATTACK_HEAVY, ATTACK_JUMP,
	ATTACK_RANGED, ATTACK_CHARGE, ATTACK_PUSH, ATTACK_RANDOM }
enum { RANGE_CRAMPED = 0, RANGE_CLOSE, RANGE_MID, RANGE_FAR }
enum { MOVE_DIR_STILL, MOVE_DIR_FWD, MOVE_DIR_BACK }

enum { HAR_JAGUAR = 0, HAR_SHADOW, HAR_THORN, HAR_PYROS, HAR_ELECTRA, HAR_KATANA, HAR_SHREDDER, HAR_FLAIL,
	HAR_GARGOYLE, HAR_CHRONOS, HAR_NOVA }

## reset_pilot_personality(): only the listed keys are written (others keep their value).
const PERSONALITY: Array = [
	{"att_normal": 30, "att_hyper": 10, "att_jump": 10, "att_sniper": 20, "ap_throw": 100, "ap_special": 75,
		"ap_jump": -30, "ap_high": -50, "ap_low": -50, "ap_middle": -50, "pref_jump": -10, "pref_fwd": 30,
		"pref_back": 10, "learning": 150, "forget": 25},
	{"att_normal": 40, "att_hyper": 60, "att_jump": 30, "ap_throw": 25, "ap_special": 20, "ap_high": -75,
		"ap_low": 75, "ap_middle": 50, "pref_jump": 6, "pref_fwd": 20, "pref_back": -9, "learning": 100, "forget": 40},
	{"att_normal": 20, "att_hyper": 30, "att_jump": 40, "att_sniper": 20, "ap_throw": -50, "ap_special": -50,
		"ap_jump": -50, "ap_high": 50, "ap_low": 50, "ap_middle": 50, "pref_jump": 8, "pref_fwd": 30, "pref_back": -3,
		"learning": 90, "forget": 10},
	{"att_normal": 20, "att_hyper": 15, "att_def": 30, "att_sniper": 10, "ap_throw": 30, "ap_special": 25,
		"ap_jump": 30, "ap_low": -25, "ap_middle": 20, "pref_jump": 2, "pref_fwd": 10, "pref_back": -10,
		"learning": 250, "forget": 35},
	{"att_normal": 15, "att_hyper": 5, "att_jump": 5, "att_def": 20, "att_sniper": 4, "ap_throw": 75,
		"ap_special": 50, "ap_jump": -50, "ap_high": -50, "ap_low": -50, "ap_middle": -50, "pref_jump": -20,
		"pref_fwd": 10, "pref_back": 10, "learning": 200, "forget": 20},
	{"att_normal": 20, "att_hyper": 10, "att_jump": 20, "att_def": 30, "att_sniper": 45, "ap_throw": -50,
		"ap_special": 75, "ap_jump": 100, "ap_high": -50, "ap_low": 100, "ap_middle": -50, "pref_fwd": 20,
		"learning": 120, "forget": 7},
	{"att_normal": 40, "att_hyper": 5, "att_jump": 5, "att_def": 50, "att_sniper": 7, "ap_special": 50,
		"ap_jump": -50, "ap_high": 50, "ap_low": 50, "ap_middle": 50, "pref_jump": 2, "pref_fwd": 10,
		"pref_back": -10, "learning": 250, "forget": 5},
	{"att_normal": 40, "att_hyper": 60, "att_jump": 30, "ap_throw": 25, "ap_special": 20, "ap_jump": 100,
		"ap_high": -75, "ap_low": 75, "ap_middle": 50, "pref_jump": 40, "pref_fwd": 40, "pref_back": -9,
		"learning": 300, "forget": 15},
	{"att_normal": 50, "att_hyper": 5, "att_jump": 5, "att_def": 5, "att_sniper": 5, "ap_throw": 25,
		"ap_special": -50, "ap_jump": -50, "ap_high": -25, "ap_low": 10, "ap_middle": -50, "pref_jump": -10,
		"pref_back": 10, "learning": 70, "forget": 20},
	{"att_normal": 30, "att_hyper": 40, "ap_throw": 100, "ap_special": 100, "ap_jump": 100, "ap_high": 100,
		"ap_low": 100, "ap_middle": 100, "pref_jump": 12, "pref_fwd": 30, "pref_back": -7, "learning": 300,
		"forget": 50},
	{"att_normal": 30, "att_hyper": 75, "att_sniper": 25, "ap_throw": 100, "ap_special": 100, "learning": 300,
		"forget": 25},
]
const PILOT_KEYS: PackedStringArray = ["att_normal", "att_hyper", "att_jump", "att_def", "att_sniper", "ap_throw",
	"ap_special", "ap_jump", "ap_high", "ap_low", "ap_middle", "pref_jump", "pref_fwd", "pref_back", "learning",
	"forget"]


class MoveStat:
	var max_hit_dist: int = -1
	var min_hit_dist: int = -1
	var value: int = 0
	var attempts: int = 0
	var consecutive: int = 0
	var last_dist: int = -1


var player: int = 1
var difficulty: int = 1 # 1..6 (settings difficulty + 1)
var rng: OmfRandom
var pilot: Dictionary = {}
var pilot_id: int = 0

var act_timer: int = 0
var cur_act: int = 0
var input_lag: int = 3
var input_lag_timer: int = 3
var selected_move: AfFile.AfMove = null
var last_move_id: int = 0
var move_str_pos: int = 0
var move_stats: Array = []
var blocked: int = 0
var thrown: int = 0
var shot: int = 0

# tactic_state
var tactic_type: int = 0
var last_tactic: int = 0
var move_type: int = 0
var move_timer: int = 0
var attack_type: int = 0
var attack_id: int = 0
var attack_timer: int = 0
var attack_on: int = -1 # har_event id or -1 (0 is a valid event id here)
var chain_hit_on: int = 0
var chain_hit_tactic: int = 0

# per-poll context
var _sim: MatchSim
var _h: Har
var _out: Array[int] = []


## p_difficulty: settings gameplay.difficulty (0..5); upstream stores difficulty + 1.
func _init(p_player: int, p_difficulty: int, p_pilot_id: int, seed: int) -> void:
	player = p_player
	difficulty = p_difficulty + 1
	pilot_id = p_pilot_id
	rng = OmfRandom.new(seed)
	for k: String in PILOT_KEYS:
		pilot[k] = 0
	reset_pilot_personality()
	for i: int in 70:
		move_stats.append(MoveStat.new())
	input_lag_timer = input_lag
	reset_tactic_state()


## Hook this controller into the sim's HAR events (controller_har_hook).
func attach(sim: MatchSim) -> void:
	sim.ai_hooks[player] = func(h: Har, ev: int, move: AfFile.AfMove) -> void: har_event(sim, h, ev, move)


func reset_pilot_personality() -> void:
	# OMF:2100 pilots (ids > KREISSACK) reuse an original pilot's personality (MatchSetup.ai_profile)
	var prof: int = pilot_id if pilot_id < PERSONALITY.size() else MatchSetup.ai_profile(pilot_id)
	if prof < 0 or prof >= PERSONALITY.size():
		return
	var p: Dictionary = PERSONALITY[prof]
	for k: String in p:
		pilot[k] = p[k]


# ---- rolls ---------------------------------------------------------------------

func rand_int(n: int) -> int:
	return rng.next_int(n)


func roll_chance(x: int) -> bool:
	return true if x <= 1 else rand_int(x) == 1


func roll_pref(v: int) -> bool:
	return rand_int(200) <= v + 100


func smart_usually() -> bool:
	if difficulty >= 6:
		return not roll_chance(12)
	elif difficulty >= 3:
		return roll_chance(7 - difficulty)
	return false


func dumb_usually() -> bool:
	if difficulty == 1:
		return not roll_chance(12)
	if difficulty <= 2:
		return roll_chance(difficulty + 1)
	return false


func smart_sometimes() -> bool:
	return roll_chance(10 - difficulty) if difficulty >= 2 else false


func dumb_sometimes() -> bool:
	return roll_chance(difficulty + 2) if difficulty <= 2 else false


func diff_scale() -> bool:
	return rand_int(36) <= difficulty * difficulty


func learning_moment() -> bool:
	return rand_int(8 if diff_scale() else 15) * 100 <= int(pilot["learning"])


func forgetful() -> bool:
	return rand_int(3 if diff_scale() else 2) * 100 <= int(pilot["forget"])


# ---- helpers -------------------------------------------------------------------

func _enemy() -> Har:
	return _sim.hars[1 - player]


func _cmd(action: int) -> void:
	_out.append(A.ACT_STOP if action == A.ACT_NONE else action)


func _fwd() -> int:
	return A.ACT_RIGHT if _h.direction == A.FACE_RIGHT else A.ACT_LEFT


func _back() -> int:
	return A.ACT_LEFT if _h.direction == A.FACE_RIGHT else A.ACT_RIGHT


func get_enemy_range() -> int:
	var d: int = Fixedpt.to_int(absi(_enemy().pos_x - _h.pos_x)) / 30
	match d:
		0, 1: return RANGE_CRAMPED
		2: return RANGE_CLOSE
		3, 4: return RANGE_MID
	return RANGE_FAR


func enemy_is_stunned_or_stasis() -> bool:
	var e: Har = _enemy()
	return e.state == Har.STATE_STUNNED or e.in_stasis_ticks != 0


static func is_special_move(m: AfFile.AfMove) -> bool:
	return not (m.move_string in ["K", "K1", "K2", "K3", "K4", "K6", "P", "P1", "P2", "P3", "P4", "P6"])


static func har_has_projectiles(id: int) -> bool:
	return id in [HAR_JAGUAR, HAR_SHADOW, HAR_ELECTRA, HAR_SHREDDER, HAR_CHRONOS, HAR_NOVA]


static func har_has_charge(id: int) -> bool:
	return id in [HAR_JAGUAR, HAR_SHADOW, HAR_KATANA, HAR_FLAIL, HAR_THORN, HAR_PYROS, HAR_ELECTRA, HAR_SHREDDER,
		HAR_CHRONOS, HAR_GARGOYLE]


static func har_has_push(id: int) -> bool:
	return id in [HAR_JAGUAR, HAR_KATANA, HAR_FLAIL, HAR_THORN, HAR_PYROS, HAR_ELECTRA, HAR_NOVA]


## char_to_act(): move strings are newest-first; P/K chained before a direction are merged in.
func char_to_act(s: String, dir: int) -> int:
	var action: int = 0
	var left: bool = dir == A.FACE_LEFT
	match s[move_str_pos]:
		"8": action = A.ACT_UP
		"2": action = A.ACT_DOWN
		"6": action = A.ACT_RIGHT if not left else A.ACT_LEFT
		"4": action = A.ACT_LEFT if not left else A.ACT_RIGHT
		"7": action = A.ACT_UP | (A.ACT_RIGHT if left else A.ACT_LEFT)
		"9": action = A.ACT_UP | (A.ACT_LEFT if left else A.ACT_RIGHT)
		"1": action = A.ACT_DOWN | (A.ACT_RIGHT if left else A.ACT_LEFT)
		"3": action = A.ACT_DOWN | (A.ACT_LEFT if left else A.ACT_RIGHT)
		"K": action = A.ACT_KICK
		"P": action = A.ACT_PUNCH
		"5": return A.ACT_STOP
	for i: int in 2:
		if move_str_pos <= 0:
			break
		var c: String = s[move_str_pos - 1]
		if c == "K":
			action |= A.ACT_KICK
			move_str_pos -= 1
		elif c == "P":
			action |= A.ACT_PUNCH
			move_str_pos -= 1
		else:
			return action
	return action


# ---- tactics -------------------------------------------------------------------

func likes_tactic(t: int) -> bool:
	var h: Har = _h
	if (last_tactic == t and roll_chance(2)) or h.state == Har.STATE_JUMPING:
		return false
	var enemy_close: bool = h.close
	var er: int = get_enemy_range()
	var wall_close: bool = h.is_wallhugging
	var p: Dictionary = pilot
	match t:
		TACTIC_SHOOT:
			if har_has_projectiles(h.har_id) and roll_pref(p["att_sniper"]) and er > RANGE_CRAMPED and \
					(h.har_id != HAR_SHREDDER or ((er <= RANGE_MID and smart_usually()) or dumb_sometimes())):
				return true
		TACTIC_CLOSE:
			if er > RANGE_CRAMPED and (har_has_charge(h.har_id) or roll_chance(4)) and roll_pref(p["att_hyper"]):
				return true
		TACTIC_QUICK:
			if er > RANGE_CRAMPED and er < RANGE_FAR and ((roll_pref(p["att_sniper"]) and roll_chance(3)) or \
					(roll_pref(p["att_hyper"]) and roll_chance(6)) or (roll_pref(p["att_normal"]) and roll_chance(8))):
				return true
		TACTIC_GRAB:
			if (thrown <= MAX_TIMES_THROWN or roll_chance(2)) and ((roll_pref(p["att_hyper"]) and roll_chance(3)) or \
					((h.har_id == HAR_FLAIL or h.har_id == HAR_THORN) and roll_chance(3))):
				return true
		TACTIC_TURTLE:
			if thrown <= MAX_TIMES_THROWN and (roll_pref(p["att_def"]) and roll_chance(3)):
				return true
		TACTIC_COUNTER:
			if thrown < MAX_TIMES_THROWN and roll_pref(p["att_def"]) and roll_chance(3):
				return true
		TACTIC_ESCAPE:
			if (roll_pref(p["att_jump"]) and roll_chance(3)) or (roll_pref(p["att_def"]) and roll_chance(5)):
				return true
		TACTIC_FLY:
			if (roll_pref(p["att_jump"]) or (shot > MAX_TIMES_SHOT and learning_moment()) or \
					(h.har_id == HAR_GARGOYLE or h.har_id == HAR_PYROS)) and ((wall_close and roll_chance(2)) or roll_chance(4)):
				return true
		TACTIC_PUSH:
			if (er <= RANGE_CLOSE or ((h.har_id == HAR_THORN or h.har_id == HAR_KATANA) and er <= RANGE_MID)) and \
					((har_has_push(h.har_id) and smart_usually()) and ((roll_pref(p["att_hyper"]) and roll_chance(2)) or \
					(roll_pref(p["att_def"]) and roll_chance(4)) or (wall_close and roll_chance(5)))):
				return true
		TACTIC_TRIP:
			if er <= RANGE_MID and ((roll_pref(p["att_def"]) and roll_chance(4)) or (roll_pref(p["att_sniper"]) and roll_chance(6))):
				return true
		TACTIC_SPAM:
			if (enemy_close or dumb_usually()) and (wall_close or roll_chance(6)) and roll_pref(p["att_normal"]):
				return true
	return false


func queue_tactic(t: int) -> void:
	var h: Har = _h
	last_tactic = tactic_type if tactic_type > 0 else 0
	tactic_type = t
	var enemy_close: bool = h.close
	var wall_close: bool = h.is_wallhugging
	var er: int = get_enemy_range()
	var do_charge: bool = false
	match t:
		TACTIC_GRAB, TACTIC_TRIP, TACTIC_QUICK, TACTIC_CLOSE:
			if enemy_close:
				move_type = 0
			elif (t == TACTIC_CLOSE or (t == TACTIC_QUICK and roll_chance(3))) and smart_usually() and har_has_charge(h.har_id):
				move_type = 0
				do_charge = true
			elif smart_usually() and roll_pref(pilot["pref_jump"]):
				move_type = MOVE_JUMP
			else:
				move_type = MOVE_CLOSE
		TACTIC_FLY:
			move_type = MOVE_HIGH_JUMP
		TACTIC_SHOOT:
			move_type = MOVE_AVOID if (er == RANGE_CRAMPED and not wall_close) else 0
		TACTIC_PUSH, TACTIC_SPAM:
			move_type = 0
		TACTIC_ESCAPE:
			move_type = MOVE_JUMP if wall_close else MOVE_AVOID
		TACTIC_TURTLE:
			if er == RANGE_CRAMPED:
				move_type = MOVE_JUMP if wall_close else MOVE_AVOID
			else:
				move_type = MOVE_BLOCK
		TACTIC_COUNTER:
			move_type = MOVE_BLOCK if er > RANGE_CRAMPED else 0
	if move_type > 0:
		move_timer = TACTIC_MOVE_TIMER_MAX
	if do_charge:
		attack_type = ATTACK_CHARGE
		attack_id = 0
	else:
		match t:
			TACTIC_GRAB:
				attack_type = ATTACK_GRAB
				attack_id = 0
			TACTIC_TRIP:
				attack_type = ATTACK_TRIP
				attack_id = 0
				if move_type == MOVE_JUMP:
					attack_on = Har.EV_LAND
			TACTIC_QUICK:
				attack_type = ATTACK_LIGHT
				attack_id = 0
			TACTIC_FLY:
				attack_type = ATTACK_JUMP if smart_usually() else 0
				attack_id = 0
			TACTIC_SHOOT:
				attack_type = ATTACK_RANGED
				attack_id = 0
			TACTIC_PUSH:
				attack_type = ATTACK_PUSH if har_has_push(h.har_id) else ATTACK_HEAVY
				attack_id = 0
			TACTIC_SPAM:
				if last_move_id > 0:
					attack_type = ATTACK_ID
					attack_id = last_move_id
				else:
					attack_type = ATTACK_LIGHT
					attack_id = 0
			TACTIC_COUNTER:
				attack_type = ATTACK_TRIP if roll_chance(3) else ATTACK_HEAVY
				if er > RANGE_CRAMPED:
					attack_on = Har.EV_BLOCK
			TACTIC_CLOSE:
				attack_type = ATTACK_RANDOM
				attack_id = 0
			TACTIC_ESCAPE, TACTIC_TURTLE:
				attack_type = 0
				attack_id = 0
	if attack_type > 0:
		if move_type == MOVE_JUMP or move_type == MOVE_HIGH_JUMP:
			attack_timer = TACTIC_JUMP_ATTACK_TIMER_MAX
		else:
			attack_timer = TACTIC_ATTACK_TIMER_MAX


func chain_consider_tactics(tacs: Array) -> void:
	for t: int in tacs:
		if likes_tactic(t):
			queue_tactic(t)
			return


func reset_tactic_state() -> void:
	last_tactic = tactic_type if tactic_type != 0 else 0
	tactic_type = 0
	move_type = 0
	move_timer = 0
	attack_type = 0
	attack_id = 0
	attack_timer = 0
	attack_on = -1
	chain_hit_on = 0
	chain_hit_tactic = 0


func reset_act_timer() -> void:
	act_timer = BASE_ACT_TIMER - (difficulty * 2) - rand_int(3)


func dislikes_move(m: AfFile.AfMove) -> bool:
	var p: Dictionary = pilot
	if is_special_move(m):
		return not roll_pref(p["ap_special"])
	match m.category:
		Har.CAT_BASIC: return not roll_pref(p["att_normal"]) and smart_usually()
		Har.CAT_LOW: return not roll_pref(p["att_normal"]) and not roll_pref(p["ap_low"])
		Har.CAT_MEDIUM: return not roll_pref(p["att_normal"]) and not roll_pref(p["ap_middle"])
		Har.CAT_HIGH: return not roll_pref(p["att_normal"]) and not roll_pref(p["ap_high"])
		Har.CAT_CLOSE: return not roll_pref(p["att_hyper"]) and not roll_pref(p["ap_throw"])
		Har.CAT_JUMPING: return not roll_pref(p["att_jump"]) and not roll_pref(p["ap_jump"])
		Har.CAT_PROJECTILE: return not roll_pref(p["att_sniper"]) and not roll_pref(p["ap_special"])
	return false


func move_too_powerful(m: AfFile.AfMove) -> bool:
	return is_special_move(m) and dumb_usually()


# ---- HAR events (ai_har_event) ------------------------------------------------------

func har_event(sim: MatchSim, h: Har, ev: int, move: AfFile.AfMove) -> void:
	_sim = sim
	_h = sim.hars[player]
	var has_queued: bool = tactic_type > 0
	var cat: int = move.category if move != null else -1
	if has_queued:
		match ev:
			Har.EV_BLOCK, Har.EV_BLOCK_PROJECTILE:
				if tactic_type != TACTIC_COUNTER and tactic_type != TACTIC_TURTLE and tactic_type != TACTIC_TRIP and \
						tactic_type != TACTIC_PUSH and tactic_type != TACTIC_SPAM and tactic_type != TACTIC_FLY and \
						(tactic_type != TACTIC_GRAB or roll_chance(2)) and (chain_hit_on == 0 or chain_hit_on != cat):
					reset_tactic_state()
					has_queued = false
			Har.EV_TAKE_HIT:
				if tactic_type == TACTIC_CLOSE or tactic_type == TACTIC_FLY or tactic_type == TACTIC_COUNTER or \
						(tactic_type == TACTIC_TURTLE and int(pilot["att_def"]) == 0):
					reset_tactic_state()
					has_queued = false
			Har.EV_ENEMY_STUN:
				if tactic_type == TACTIC_GRAB or tactic_type == TACTIC_CLOSE or tactic_type == TACTIC_TRIP:
					move_timer = TACTIC_MOVE_TIMER_MAX
				elif tactic_type != TACTIC_SHOOT:
					reset_tactic_state()
					has_queued = false
	match ev:
		Har.EV_ATTACK, Har.EV_ENEMY_BLOCK, Har.EV_ENEMY_BLOCK_PROJECTILE, Har.EV_LAND_HIT, Har.EV_LAND_HIT_PROJECTILE:
			selected_move = null
	match ev:
		Har.EV_LAND_HIT, Har.EV_LAND_HIT_PROJECTILE:
			if move == null:
				return
			var ms: MoveStat = move_stats[move.id]
			if roll_chance(2) and forgetful():
				reset_pilot_personality()
				blocked = 0
				thrown = 0
				shot = 0
			if ms.max_hit_dist == -1 or ms.last_dist > ms.max_hit_dist:
				ms.max_hit_dist = ms.last_dist
			if ms.min_hit_dist == -1 or ms.last_dist < ms.min_hit_dist:
				ms.min_hit_dist = ms.last_dist
			ms.value = mini(ms.value + 1, 10)
			last_move_id = move.id
			if chain_hit_on == move.category:
				queue_tactic(chain_hit_tactic)
				return
			if has_queued or not smart_usually():
				return
			if ev == Har.EV_LAND_HIT_PROJECTILE:
				chain_consider_tactics([TACTIC_FLY, TACTIC_TURTLE, TACTIC_CLOSE, TACTIC_SHOOT])
			else:
				chain_consider_tactics([TACTIC_QUICK, TACTIC_TRIP, TACTIC_GRAB, TACTIC_PUSH, TACTIC_CLOSE, TACTIC_SHOOT,
					TACTIC_TURTLE, TACTIC_SPAM])
		Har.EV_ENEMY_BLOCK, Har.EV_ENEMY_BLOCK_PROJECTILE:
			if move == null:
				return
			var ms: MoveStat = move_stats[move.id]
			if blocked == 0:
				blocked = 1
				ms.value -= 1
				last_move_id = move.id
				if has_queued or not smart_usually():
					return
				if ev == Har.EV_ENEMY_BLOCK_PROJECTILE:
					chain_consider_tactics([TACTIC_FLY, TACTIC_ESCAPE, TACTIC_TURTLE, TACTIC_CLOSE, TACTIC_SHOOT])
				else:
					chain_consider_tactics([TACTIC_GRAB, TACTIC_TRIP, TACTIC_PUSH, TACTIC_COUNTER, TACTIC_TURTLE,
						TACTIC_ESCAPE, TACTIC_FLY, TACTIC_QUICK, TACTIC_SPAM])
		Har.EV_BLOCK, Har.EV_BLOCK_PROJECTILE:
			if has_queued and attack_on == Har.EV_BLOCK:
				move_timer = 0
				return
			if has_queued or not smart_usually():
				return
			if ev == Har.EV_BLOCK_PROJECTILE:
				shot += 1
				chain_consider_tactics([TACTIC_FLY, TACTIC_SHOOT, TACTIC_CLOSE, TACTIC_TURTLE])
			else:
				chain_consider_tactics([TACTIC_TRIP, TACTIC_PUSH, TACTIC_TURTLE, TACTIC_GRAB, TACTIC_ESCAPE,
					TACTIC_QUICK, TACTIC_SPAM])
		Har.EV_LAND:
			if has_queued and attack_on == Har.EV_LAND and _h.state == Har.STATE_STANDING:
				move_timer = 0
				attack_on = -1
				return
			act_timer = 0
			if not has_queued and smart_usually():
				chain_consider_tactics([TACTIC_TRIP, TACTIC_QUICK, TACTIC_PUSH, TACTIC_GRAB, TACTIC_SHOOT,
					TACTIC_COUNTER, TACTIC_TURTLE, TACTIC_CLOSE])
		Har.EV_ATTACK:
			move_timer = 0
		Har.EV_HIT_WALL:
			if has_queued or not smart_usually():
				return
			chain_consider_tactics([TACTIC_SHOOT, TACTIC_PUSH, TACTIC_TURTLE, TACTIC_TRIP, TACTIC_FLY, TACTIC_ESCAPE,
				TACTIC_COUNTER, TACTIC_CLOSE])
		Har.EV_TAKE_HIT, Har.EV_TAKE_HIT_PROJECTILE:
			if cat == Har.CAT_CLOSE:
				thrown += 1
				if learning_moment() and thrown >= MAX_TIMES_THROWN:
					if pilot["att_def"] > 90: pilot["att_def"] = 10
					if pilot["att_sniper"] < 90: pilot["att_sniper"] += 10
					if pilot["att_jump"] < 90: pilot["att_jump"] += 10
					if pilot["pref_jump"] < 90: pilot["pref_jump"] += 10
					if pilot["pref_back"] < 90: pilot["pref_back"] += 10
					if pilot["pref_fwd"] > 90: pilot["pref_fwd"] -= 10
			elif ev == Har.EV_TAKE_HIT_PROJECTILE:
				shot += 1
				if learning_moment() and shot >= MAX_TIMES_SHOT:
					# upstream assigns (not adds) 10 to att_sniper / att_hyper here
					if pilot["att_def"] > 90: pilot["att_def"] = 10
					if pilot["att_sniper"] < 90: pilot["att_sniper"] = 10
					if pilot["att_hyper"] < 90: pilot["att_hyper"] = 10
					if pilot["att_jump"] < 20: pilot["att_jump"] += 20
					if pilot["pref_jump"] < 90: pilot["pref_jump"] += 10
					if pilot["pref_fwd"] < 90: pilot["pref_fwd"] += 10
					if pilot["pref_back"] > 90: pilot["pref_back"] -= 10
			if has_queued or not smart_usually():
				return
			if cat == Har.CAT_CLOSE:
				chain_consider_tactics([TACTIC_ESCAPE, TACTIC_PUSH, TACTIC_FLY])
			elif ev == Har.EV_TAKE_HIT_PROJECTILE:
				chain_consider_tactics([TACTIC_CLOSE, TACTIC_FLY, TACTIC_SHOOT, TACTIC_GRAB])
			else:
				chain_consider_tactics([TACTIC_COUNTER, TACTIC_TURTLE, TACTIC_ESCAPE, TACTIC_PUSH, TACTIC_TRIP,
					TACTIC_QUICK, TACTIC_SPAM])
		Har.EV_RECOVER:
			if has_queued or not smart_usually():
				return
			chain_consider_tactics([TACTIC_SHOOT, TACTIC_COUNTER, TACTIC_TURTLE, TACTIC_ESCAPE])
		Har.EV_ENEMY_HAZARD_HIT:
			if has_queued or not smart_usually():
				return
			chain_consider_tactics([TACTIC_GRAB, TACTIC_TRIP, TACTIC_QUICK, TACTIC_CLOSE, TACTIC_SHOOT])
		Har.EV_ENEMY_STUN:
			if has_queued or not smart_usually():
				return
			chain_consider_tactics([TACTIC_GRAB, TACTIC_CLOSE, TACTIC_TRIP, TACTIC_SHOOT])


# ---- move selection ---------------------------------------------------------------

func is_valid_move(m: AfFile.AfMove, h: Har, force_allow_projectile: bool) -> bool:
	match m.category:
		Har.CAT_CLOSE, Har.CAT_LOW, Har.CAT_MEDIUM, Har.CAT_HIGH:
			if not h.close and h.state != Har.STATE_JUMPING:
				return false
	if m.category == Har.CAT_JUMPING and h.state != Har.STATE_JUMPING:
		return false
	if m.category != Har.CAT_JUMPING and h.state == Har.STATE_JUMPING:
		return false
	if m.category == Har.CAT_SCRAP and h.state != Har.STATE_VICTORY:
		return false
	if m.category == Har.CAT_DESTRUCTION and h.state != Har.STATE_SCRAP:
		return false
	if m.category == Har.CAT_VICTORY:
		return false
	var s: String = m.move_string
	for i: int in s.length():
		var c: String = s[i]
		if not ((c >= "1" and c <= "9") or c == "K" or c == "P"):
			if force_allow_projectile and m.category == Har.CAT_PROJECTILE:
				return true
			return false
	return (m.damage > 0 or m.category == Har.CAT_PROJECTILE or m.category == Har.CAT_SCRAP or \
		m.category == Har.CAT_DESTRUCTION) and s.length() > 0


func set_selected_move(m: AfFile.AfMove) -> void:
	var ms: MoveStat = move_stats[m.id]
	ms.attempts += 1
	ms.consecutive += 1
	selected_move = m
	move_str_pos = m.move_string.length() - 1
	ms.last_dist = Fixedpt.to_int(absi(_h.pos_x - _enemy().pos_x))
	blocked = 0


func _value_learned(m: AfFile.AfMove, ms: MoveStat) -> int:
	var value: int = ms.value + rand_int(10)
	if learning_moment() and ms.min_hit_dist != -1:
		if ms.last_dist < ms.max_hit_dist + 5 and ms.last_dist > ms.min_hit_dist + 5:
			value += 2
		elif ms.last_dist > ms.max_hit_dist + 10:
			value -= 3
	return value


func _halve_consecutive() -> void:
	for ms: MoveStat in move_stats:
		ms.consecutive /= 2


func assign_move_by_cat(category: int, highest_damage: bool) -> bool:
	var sel: AfFile.AfMove = null
	var top: int = 0
	for i: int in 70:
		var m: AfFile.AfMove = _h.af.get_move(i)
		if m == null or m.category != category:
			continue
		var ms: MoveStat = move_stats[i]
		if is_valid_move(m, _h, true):
			var value: int
			if highest_damage:
				value = m.damage * 10
			else:
				value = _value_learned(m, ms)
				if smart_usually():
					value += m.damage / 3
				value -= ms.attempts / 2
				value -= ms.consecutive * 2
			if sel == null or value > top:
				sel = m
				top = value
	if sel != null:
		_halve_consecutive()
		set_selected_move(sel)
		return true
	return false


func assign_move_by_id(id: int) -> bool:
	for i: int in 70:
		var m: AfFile.AfMove = _h.af.get_move(i)
		if m != null and is_valid_move(m, _h, true) and m.id == id:
			set_selected_move(m)
			return true
	return false


func attempt_attack(highest_damage: bool) -> bool:
	var er: int = get_enemy_range()
	var in_range: bool = er <= RANGE_CLOSE or (er == RANGE_MID and dumb_sometimes())
	var sel: AfFile.AfMove = null
	var top: int = 0
	for i: int in 70:
		var m: AfFile.AfMove = _h.af.get_move(i)
		if m == null:
			continue
		var ms: MoveStat = move_stats[i]
		if not is_valid_move(m, _h, false):
			continue
		if not in_range and m.category in [Har.CAT_BASIC, Har.CAT_LOW, Har.CAT_MEDIUM, Har.CAT_HIGH]:
			continue
		var value: int
		if highest_damage:
			value = m.damage * 10
		else:
			value = _value_learned(m, ms)
			if last_move_id > 0 and last_move_id == m.id:
				value -= rand_int(10)
			if smart_usually():
				value += m.damage / 4
			if dislikes_move(m):
				value -= rand_int(10)
			value -= ms.attempts / 2
			value -= ms.consecutive * 2
			if move_too_powerful(m):
				continue
		if sel == null or value > top:
			sel = m
			top = value
	if sel != null:
		_halve_consecutive()
		set_selected_move(sel)
		return true
	return false


# ---- blocking / movement ------------------------------------------------------------

func ai_block_har() -> bool:
	var e: Har = _enemy()
	if Fixedpt.to_int(absi(e.pos_x - _h.pos_x)) < 100 and e.executing_move and smart_usually():
		cur_act = (_back() | A.ACT_DOWN) if e.is_crouching() else _back()
		_cmd(cur_act)
		return true
	return false


func ai_block_projectile() -> bool:
	var remember: bool = learning_moment() and shot >= MAX_TIMES_SHOT
	for o: SimObject in _sim.objects:
		if not (o is Projectile):
			continue
		var prj: Projectile = o
		if prj.owner == _h:
			continue
		if prj.cur_sprite_id >= 0 and (smart_usually() or remember):
			var spr: AfFile.AfSprite = prj.current_sprite()
			if spr != null:
				var x: int = prj.px() + spr.x
				if prj.direction == A.FACE_LEFT:
					x = prj.px() + (-spr.x - spr.w)
				if absi(x - _h.px()) < 120:
					cur_act = _back() | A.ACT_DOWN
					_cmd(cur_act)
					return true
	return false


func process_selected_move() -> void:
	if input_lag_timer > 0:
		input_lag_timer -= 1
	else:
		move_str_pos -= 1
		if move_str_pos <= 0:
			move_str_pos = 0
		input_lag_timer = input_lag
	_cmd(char_to_act(selected_move.move_string, _h.direction))
	if move_str_pos == 0:
		selected_move = null


func handle_movement() -> void:
	var h: Har = _h
	var jump_chance: int = 100
	if roll_pref(pilot["pref_jump"]):
		jump_chance -= 10
	if diff_scale():
		jump_chance -= 10
	if act_timer <= 0 and (roll_chance(BASE_ACT_CHANCE) or diff_scale()):
		var er: int = get_enemy_range()
		var move_dir: int = MOVE_DIR_STILL
		if not h.is_wallhugging and er == RANGE_CRAMPED:
			move_dir = MOVE_DIR_BACK if roll_pref(pilot["pref_back"]) else MOVE_DIR_STILL
		elif roll_pref(pilot["pref_fwd"]):
			move_dir = MOVE_DIR_FWD
		elif not h.is_wallhugging and roll_pref(pilot["pref_back"]):
			move_dir = MOVE_DIR_BACK
		elif (h.har_id == HAR_FLAIL or h.har_id == HAR_THORN or h.har_id == HAR_NOVA) and smart_usually():
			move_dir = MOVE_DIR_FWD
		match move_dir:
			MOVE_DIR_FWD:
				cur_act = _fwd()
				jump_chance = BASE_FWD_JUMP_CHANCE
				if diff_scale():
					jump_chance -= 2
			MOVE_DIR_BACK:
				cur_act = _back()
				jump_chance = BASE_BACK_JUMP_CHANCE
				if diff_scale():
					jump_chance -= 2
			_:
				if smart_usually() or roll_pref(pilot["att_def"]):
					cur_act = _back() | A.ACT_DOWN
					jump_chance = 0
				else:
					cur_act = A.ACT_STOP
					jump_chance = BASE_STILL_JUMP_CHANCE
					if diff_scale():
						jump_chance -= 5
		reset_act_timer()
		_cmd(cur_act)
	if jump_chance > 0 and roll_chance(jump_chance) and roll_pref(pilot["pref_jump"]):
		if smart_usually() and roll_pref(pilot["att_jump"]):
			_cmd(A.ACT_DOWN)
		if h.vel_x < 0:
			_cmd(A.ACT_UP | A.ACT_LEFT)
		elif h.vel_x > 0:
			_cmd(A.ACT_UP | A.ACT_RIGHT)
		else:
			_cmd(A.ACT_UP)
		_cmd(A.ACT_STOP)


func _stop_if_moving(allow_standing_only: bool = true) -> bool:
	match _h.state:
		Har.STATE_WALKTO, Har.STATE_WALKFROM, Har.STATE_CROUCHBLOCK, Har.STATE_CROUCHING:
			_cmd(A.ACT_STOP)
		Har.STATE_STANDING:
			pass
		_:
			return false
	return true


func attempt_charge_attack() -> bool:
	var er: int = get_enemy_range()
	if not _stop_if_moving():
		return false
	var F: int = _fwd()
	var B: int = _back()
	var D: int = A.ACT_DOWN
	var p: Dictionary = pilot
	match _h.har_id:
		HAR_JAGUAR:
			if er >= RANGE_MID and roll_pref(p["ap_special"]) and diff_scale():
				_cmds([B, B | D])
			_cmds([D, D | F, F | A.ACT_PUNCH])
		HAR_SHADOW:
			_cmds([D, A.ACT_STOP, D | A.ACT_PUNCH])
		HAR_KATANA:
			if roll_chance(2) and roll_pref(p["ap_low"]):
				_cmds([B | D | A.ACT_KICK])
			elif er >= RANGE_MID and roll_chance(2):
				_cmds([D, D | F, F | A.ACT_KICK])
			else:
				if er >= RANGE_CLOSE and roll_pref(p["ap_special"]) and diff_scale():
					_cmds([B, B | D])
				_cmds([D, D | F, F | A.ACT_PUNCH])
		HAR_FLAIL:
			if er > RANGE_MID and roll_pref(p["ap_special"]) and diff_scale():
				_cmds([D, D | B, B, A.ACT_STOP, B | A.ACT_PUNCH])
			else:
				_cmds([B, A.ACT_STOP, B | A.ACT_PUNCH])
		HAR_THORN:
			_cmds([F, A.ACT_STOP, F | A.ACT_PUNCH])
		HAR_PYROS:
			if er > RANGE_MID and roll_pref(p["ap_special"]) and diff_scale():
				_cmds([F, A.ACT_STOP])
			_cmds([F, A.ACT_STOP, F | A.ACT_PUNCH])
		HAR_ELECTRA:
			if er >= RANGE_MID and roll_pref(p["ap_special"]) and diff_scale():
				_cmds([D, D | F])
			_cmds([F, A.ACT_STOP, F | A.ACT_PUNCH])
		HAR_CHRONOS:
			if er >= RANGE_MID and roll_pref(p["ap_special"]) and diff_scale():
				_cmds([D, A.ACT_PUNCH])
				chain_consider_tactics([TACTIC_GRAB, TACTIC_PUSH, TACTIC_SHOOT, TACTIC_SPAM, TACTIC_TRIP])
			else:
				_cmds([B | D | A.ACT_KICK])
		HAR_SHREDDER:
			if er > RANGE_MID and roll_pref(p["att_jump"]) and diff_scale():
				_cmds([D, A.ACT_STOP, D | A.ACT_KICK])
			else:
				if er >= RANGE_MID and roll_pref(p["ap_special"]) and diff_scale():
					_cmds([B, B | D])
				_cmds([D, D | F, F | A.ACT_PUNCH])
		HAR_GARGOYLE:
			if er > RANGE_MID and roll_pref(p["att_jump"]) and diff_scale():
				_cmds([F, A.ACT_STOP, F, A.ACT_PUNCH])
			else:
				if er >= RANGE_MID and roll_pref(p["ap_special"]) and diff_scale():
					_cmds([B, B | D])
				_cmds([D, D | F, F, A.ACT_PUNCH])
		_:
			return false
	return true


func attempt_push_attack() -> bool:
	var er: int = get_enemy_range()
	if not _stop_if_moving():
		return false
	var F: int = _fwd()
	var B: int = _back()
	var D: int = A.ACT_DOWN
	match _h.har_id:
		HAR_JAGUAR:
			_cmds([B | A.ACT_KICK])
		HAR_KATANA:
			if er >= RANGE_CLOSE and roll_pref(pilot["ap_special"]) and diff_scale():
				_cmds([B, B | D])
			_cmds([D, D | F, F | A.ACT_PUNCH])
		HAR_FLAIL:
			if roll_chance(3):
				_cmds([D, A.ACT_KICK])
			else:
				_cmds([D, A.ACT_PUNCH])
		HAR_THORN:
			if er >= RANGE_CLOSE and roll_pref(pilot["ap_special"]) and diff_scale():
				_cmds([B, B | D])
			_cmds([D, D | F, F | A.ACT_KICK])
		HAR_PYROS:
			_cmds([D, A.ACT_PUNCH])
		HAR_ELECTRA:
			_cmds([D, D | F, F | A.ACT_PUNCH])
		HAR_NOVA:
			if diff_scale():
				_cmds([D, A.ACT_STOP, D | A.ACT_PUNCH])
			else:
				_cmds([B | A.ACT_KICK])
		_:
			return false
	return true


func attempt_trip_attack() -> bool:
	if not _stop_if_moving():
		return false
	_cmds([_back() | A.ACT_DOWN | A.ACT_KICK])
	return true


func attempt_projectile_attack() -> bool:
	var er: int = get_enemy_range()
	if _h.state == Har.STATE_WALKTO or _h.state == Har.STATE_WALKFROM or _h.state == Har.STATE_CROUCHBLOCK:
		_cmd(A.ACT_STOP)
	var F: int = _fwd()
	var B: int = _back()
	var D: int = A.ACT_DOWN
	match _h.har_id:
		HAR_JAGUAR, HAR_ELECTRA, HAR_SHREDDER:
			if _h.har_id == HAR_SHREDDER and er > RANGE_MID:
				return false
			_cmds([D, D | B, B | A.ACT_PUNCH])
			return true
		HAR_SHADOW:
			_cmds([D, D | B, B])
			_cmds([A.ACT_PUNCH] if roll_chance(2) else [A.ACT_KICK])
			return true
		HAR_CHRONOS:
			if er < RANGE_MID or enemy_is_stunned_or_stasis():
				return false
			_cmds([D, D | B, B | A.ACT_PUNCH])
			return true
		HAR_NOVA:
			_cmd(D)
			if roll_chance(3) and er >= RANGE_MID:
				_cmds([D, D | B, B | A.ACT_PUNCH])
			else:
				_cmds([D, D | F, F | A.ACT_PUNCH])
			return true
	return false


func _cmds(list: Array) -> void:
	for c: int in list:
		_cmd(c)


func _chain_after(cat: int, tacs: Array) -> void:
	for t: int in tacs:
		if likes_tactic(t):
			chain_hit_on = cat
			chain_hit_tactic = t
			return


func handle_queued_tactic() -> bool:
	var h: Har = _h
	var enemy_close: bool = h.close
	var er: int = get_enemy_range()
	var wall_close: bool = h.is_wallhugging
	var acted: bool = false
	if move_type > 0 and move_timer > 0:
		acted = true
		match move_type:
			MOVE_CLOSE:
				if not enemy_close:
					cur_act = _fwd()
					_cmd(cur_act)
					move_timer -= 1
				else:
					move_timer = 0
					if attack_type == 0 and smart_usually():
						queue_tactic(TACTIC_GRAB)
			MOVE_AVOID:
				if er == RANGE_FAR:
					move_timer = 0
					acted = false
				else:
					if er == RANGE_CRAMPED or not roll_pref(pilot["pref_jump"]):
						cur_act = _back()
					else:
						if smart_usually():
							_cmd(A.ACT_DOWN)
						cur_act = _back() | A.ACT_UP
					_cmd(cur_act)
					_cmd(A.ACT_STOP)
					move_timer -= 1
			MOVE_JUMP, MOVE_HIGH_JUMP:
				if er > RANGE_CRAMPED:
					if (er == RANGE_FAR and smart_usually()) or move_type == MOVE_HIGH_JUMP:
						_cmd(A.ACT_DOWN)
					cur_act = _fwd() | A.ACT_UP
					_cmd(cur_act)
					_cmd(A.ACT_STOP)
					if roll_pref(pilot["pref_jump"]):
						move_timer -= 1
					else:
						move_timer = 0
				elif tactic_type == TACTIC_FLY:
					if roll_pref(pilot["att_jump"]) and smart_sometimes():
						_cmd(A.ACT_DOWN)
					cur_act = _fwd() | A.ACT_UP
					_cmd(cur_act)
					_cmd(A.ACT_STOP)
					move_timer = 0
				else:
					move_timer = 0
			MOVE_BLOCK:
				cur_act = (_back() | A.ACT_DOWN) if (wall_close or h.is_crouching()) else _back()
				_cmd(cur_act)
				move_timer -= 1
			_:
				move_type = 0
				move_timer = 0
				acted = false
	elif attack_type > 0 and attack_timer > 0:
		var in_range: bool = er <= RANGE_CLOSE or (er <= RANGE_MID and dumb_sometimes())
		acted = true
		attack_timer -= 1
		if attack_on == -1:
			match attack_type:
				ATTACK_ID:
					if in_range and assign_move_by_id(attack_id):
						reset_tactic_state()
				ATTACK_TRIP:
					if attempt_trip_attack():
						reset_tactic_state()
						chain_consider_tactics([TACTIC_QUICK, TACTIC_GRAB, TACTIC_ESCAPE, TACTIC_SHOOT])
						if tactic_type > 0:
							chain_hit_on = Har.CAT_LOW
				ATTACK_GRAB:
					if enemy_close and assign_move_by_cat(Har.CAT_CLOSE, true):
						reset_tactic_state()
						if smart_sometimes():
							_chain_after(Har.CAT_CLOSE, [TACTIC_PUSH, TACTIC_FLY, TACTIC_COUNTER, TACTIC_SHOOT])
				ATTACK_LIGHT:
					if in_range:
						var lc: int = Har.CAT_BASIC if roll_chance(2) else Har.CAT_MEDIUM
						if assign_move_by_cat(lc, false):
							reset_tactic_state()
							if smart_sometimes():
								_chain_after(lc, [TACTIC_PUSH, TACTIC_TRIP, TACTIC_FLY])
				ATTACK_HEAVY:
					if in_range:
						var hc: int = Har.CAT_MEDIUM if roll_chance(2) else Har.CAT_HIGH
						if assign_move_by_cat(hc, true):
							reset_tactic_state()
							if smart_sometimes():
								_chain_after(hc, [TACTIC_TRIP, TACTIC_COUNTER, TACTIC_QUICK])
				ATTACK_JUMP:
					if not in_range and attack_timer > 0:
						return acted
					if attempt_attack(false):
						reset_tactic_state()
						if smart_usually():
							_chain_after(selected_move.category, [TACTIC_TRIP, TACTIC_GRAB, TACTIC_PUSH])
				ATTACK_RANGED:
					if attempt_projectile_attack():
						reset_tactic_state()
						if smart_sometimes():
							if int(pilot["att_sniper"]) != 0 and likes_tactic(TACTIC_SHOOT):
								chain_hit_on = Har.CAT_PROJECTILE
								chain_hit_tactic = TACTIC_SHOOT
							else:
								_chain_after(Har.CAT_PROJECTILE, [TACTIC_FLY, TACTIC_COUNTER])
				ATTACK_CHARGE:
					if attempt_charge_attack():
						reset_tactic_state()
						if h.har_id == HAR_SHADOW:
							chain_consider_tactics([TACTIC_SHOOT, TACTIC_GRAB, TACTIC_FLY])
				ATTACK_PUSH:
					if attempt_push_attack():
						reset_tactic_state()
				ATTACK_RANDOM:
					if attempt_attack(false):
						reset_tactic_state()
						if smart_usually():
							_chain_after(selected_move.category, [TACTIC_TRIP, TACTIC_GRAB, TACTIC_PUSH])
				_:
					attack_type = 0
					attack_timer = 0
	else:
		reset_tactic_state()
	return acted


# ---- poll (ai_controller_poll) --------------------------------------------------------

## Returns this tick's controller actions (may be empty: the HAR then gets no act() call).
func poll(sim: MatchSim) -> Array[int]:
	_sim = sim
	_h = sim.hars[player]
	_out = []
	if sim.arena_state != MatchSim.ARENA_FIGHTING:
		selected_move = null
		return _out
	var h: Har = _h
	act_timer -= 1
	if ai_block_har():
		return _out
	if ai_block_projectile():
		return _out
	if selected_move != null:
		process_selected_move()
		return _out
	var can_move: bool = h.state in [Har.STATE_STANDING, Har.STATE_WALKTO, Har.STATE_WALKFROM, Har.STATE_CROUCHING,
		Har.STATE_CROUCHBLOCK]
	var can_interrupt: bool = tactic_type == 0 or not (attack_type == ATTACK_CHARGE or attack_type == ATTACK_PUSH or \
		attack_type == ATTACK_TRIP)
	var enemy: Har = _enemy()
	if can_move and can_interrupt and enemy.frame_isset(T.UJ) and smart_sometimes():
		reset_tactic_state()
		_cmd(A.ACT_UP)
		_cmd(A.ACT_STOP)
		return _out
	if can_move and can_interrupt and thrown > 1 and difficulty > 2:
		var er0: int = get_enemy_range()
		if (er0 == RANGE_CRAMPED or (er0 == RANGE_CLOSE and thrown >= 2)) and \
				(assign_move_by_cat(Har.CAT_LOW, false) or attempt_attack(false)):
			reset_tactic_state()
			return _out
	if tactic_type > 0 and (can_move or (attack_type == ATTACK_JUMP and h.state == Har.STATE_JUMPING)):
		var acted: bool = handle_queued_tactic()
		if tactic_type == 0:
			act_timer = 3
		if acted:
			return _out
	var er: int = get_enemy_range()
	if (roll_chance(RANDOM_ATTACK_CHANCE) or diff_scale()) and (er <= RANGE_CLOSE or dumb_sometimes()) and \
			attempt_attack(false):
		reset_act_timer()
		return _out
	if can_move:
		handle_movement()
	if (last_move_id == 0 or tactic_type == 0 or (roll_chance(RANDOM_ATTACK_CHANCE) and diff_scale())) and can_move:
		chain_consider_tactics([TACTIC_SHOOT, TACTIC_CLOSE, TACTIC_FLY, TACTIC_PUSH, TACTIC_TRIP, TACTIC_GRAB,
			TACTIC_QUICK])
	return _out
