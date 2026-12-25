## TRAINING MODE state (presentation/controller side; the sim stays deterministic): the DUMMY is
## driven purely by input injection into the sim's second player controller, like the CPU or a
## second human. Also holds the on-screen input history, hit statistics and the options edited in
## the pause menu. Everything here is a pure function of (sim state, events, previous state, seeded
## rng), so a training session replays identically from the same inputs.
class_name TrainingSession
extends RefCounted

const A = preload("res://src/simulation/arena_const.gd")

enum { D_STAND, D_CROUCH, D_JUMP, D_BLOCK_ALL, D_BLOCK_FIRST, D_BLOCK_RANDOM, D_CPU, D_PLAYBACK }
const DUMMY_NAMES: PackedStringArray = ["STAND", "CROUCH", "JUMP", "BLOCK ALL", "BLOCK AFTER FIRST HIT",
	"RANDOM BLOCK", "CPU", "RECORD / PLAYBACK"]
enum { H_NORMAL, H_INFINITE, H_REFILL }
const HEALTH_NAMES: PackedStringArray = ["NORMAL", "INFINITE", "REFILL AFTER N SEC"]
const HISTORY_MAX: int = 20
const RECORD_MAX_TICKS: int = 1800
const COMBO_GAP_TICKS: int = 40
const BLOCK_FIRST_RELAX_TICKS: int = 90 # "block after first hit" disarms after this long without contact

## Options survive scene reloads (and the pause menu edits them live).
static var saved: Dictionary = {}

var dummy: int = D_STAND
var dummy_health: int = H_NORMAL
var refill_secs: int = 3
var player_infinite: bool = true
var input_display: bool = true
var info_display: bool = true

## stats
var last_damage: int = 0
var total_damage: int = 0
var hits: int = 0
var combo: int = 0
var best_combo: int = 0
var last_hit_tick: int = -1000

## input history of P1: [[mask, frames], ...] newest first
var history: Array = []
var held_now: int = 0

## record/playback (sequences are stored facing right)
var recording: bool = false
var sequence: Array[int] = []
var seq_pos: int = 0
var notice: String = ""
var notice_ticks: int = 0

var ai: AiController = null
var rng: OmfRandom = OmfRandom.new(0x7a11)
var _armed: bool = false # BLOCK AFTER FIRST HIT
var _last_contact: int = -1000
var _rb_block: bool = false # RANDOM BLOCK current decision
var _rb_until: int = 0


func _init() -> void:
	for k: String in saved:
		set(k, saved[k])


func save_options() -> void:
	for k: String in ["dummy", "dummy_health", "refill_secs", "player_infinite", "input_display", "info_display"]:
		saved[k] = get(k)


# ---- dummy behaviour (returns the P2 controller action for this tick) -------------------------

static func block_action(sim: MatchSim, p: int = 1) -> int:
	var me: Har = sim.hars[p]
	var foe: Har = sim.hars[1 - p]
	var back: int = A.ACT_RIGHT if me.direction == A.FACE_LEFT else A.ACT_LEFT
	if foe.is_airborne():
		return back # jumping attacks need a standing block
	return back | A.ACT_DOWN # crouching block covers high, mid and low


func _blocking_now(sim: MatchSim) -> bool:
	match dummy:
		D_BLOCK_ALL:
			return true
		D_BLOCK_FIRST:
			return _armed
		D_BLOCK_RANDOM:
			if sim.tick >= _rb_until:
				_rb_block = rng.next_int(100) < 50
				_rb_until = sim.tick + 20 + rng.next_int(40)
			return _rb_block
	return false


func dummy_action(sim: MatchSim) -> Variant:
	if recording:
		return A.ACT_STOP # the dummy waits while the player records
	var me: Har = sim.hars[1]
	match dummy:
		D_STAND:
			return A.ACT_STOP
		D_CROUCH:
			return A.ACT_DOWN
		D_JUMP:
			return A.ACT_UP
		D_BLOCK_ALL, D_BLOCK_FIRST, D_BLOCK_RANDOM:
			return block_action(sim) if _blocking_now(sim) else A.ACT_STOP
		D_CPU:
			return ai.poll(sim) if ai != null else A.ACT_STOP
		D_PLAYBACK:
			if sequence.is_empty():
				return A.ACT_STOP
			var a: int = sequence[seq_pos]
			seq_pos = (seq_pos + 1) % sequence.size()
			return MoveList.mirror(a) if me.direction == A.FACE_LEFT else a
	return A.ACT_STOP


## Called with P1's action for this tick BEFORE sim.step (records the sequence, input history).
func before_step(sim: MatchSim, p1_action: int, held: int) -> void:
	history_push(held)
	if recording:
		sequence.append(MoveList.mirror(p1_action) if sim.hars[0].direction == A.FACE_LEFT else p1_action)
		if sequence.size() >= RECORD_MAX_TICKS:
			stop_recording()
	if notice_ticks > 0:
		notice_ticks -= 1


func history_push_for_test(held: int) -> void:
	history_push(held)


func history_push(held: int) -> void:
	held_now = held
	if history.is_empty() or int(history[0][0]) != held:
		history.push_front([held, 1])
		if history.size() > HISTORY_MAX:
			history.pop_back()
	else:
		history[0][1] = mini(int(history[0][1]) + 1, 99)


## Called after sim.step with the tick's events: stats, health options, block-after-hit arming.
func after_step(sim: MatchSim) -> void:
	for e: Dictionary in sim.events:
		match e.type:
			"hit":
				if int(e.player) == 1:
					_on_dummy_hit(sim, int(e.damage))
				_last_contact = sim.tick
				if int(e.player) == 1 and dummy == D_BLOCK_FIRST:
					_armed = true
			"block":
				_last_contact = sim.tick
	if _armed and sim.tick - _last_contact > BLOCK_FIRST_RELAX_TICKS:
		_armed = false
	apply_health(sim)


func _on_dummy_hit(sim: MatchSim, damage: int) -> void:
	if sim.tick - last_hit_tick <= COMBO_GAP_TICKS and combo > 0:
		combo += 1
	else:
		combo = 1
	best_combo = maxi(best_combo, combo)
	last_hit_tick = sim.tick
	last_damage = damage
	total_damage += damage
	hits += 1


func apply_health(sim: MatchSim) -> void:
	sim.god_mode[0] = player_infinite
	sim.god_mode[1] = dummy_health == H_INFINITE
	if player_infinite:
		sim.hars[0].endurance = 0 # energy (stun/exhaustion) refilled too
	if dummy_health == H_REFILL:
		var d: Har = sim.hars[1]
		var ticks: int = refill_secs * 1000 / maxi(1, sim.ms_per_tick())
		if d.health < d.health_max and d.health >= 0 and sim.tick - last_hit_tick >= ticks:
			d.health = d.health_max


func combo_shown(sim_tick: int) -> int:
	return combo if sim_tick - last_hit_tick <= COMBO_GAP_TICKS * 2 else 0


func reset_stats() -> void:
	last_damage = 0
	total_damage = 0
	hits = 0
	combo = 0
	best_combo = 0
	last_hit_tick = -1000


## Reset positions (hotkey / menu): sim reset plus a restart of playback.
func reset_positions(sim: MatchSim) -> void:
	sim.reset_positions()
	seq_pos = 0
	_armed = false
	combo = 0
	if recording:
		sequence.clear()


# ---- record / playback ------------------------------------------------------------------------

func start_recording() -> void:
	sequence.clear()
	seq_pos = 0
	recording = true
	dummy = D_PLAYBACK
	say("RECORDING - F6 TO STOP")


func stop_recording() -> void:
	recording = false
	seq_pos = 0
	say("PLAYBACK %d TICKS" % sequence.size() if not sequence.is_empty() else "NOTHING RECORDED")


func toggle_recording() -> void:
	if recording:
		stop_recording()
	else:
		start_recording()


## A move of the dummy's HAR from the MOVE LIST becomes the looping playback sequence.
func send_move(mv: Dictionary) -> void:
	recording = false
	sequence = MoveList.demo_actions(mv)
	seq_pos = 0
	dummy = D_PLAYBACK
	say("DUMMY PLAYS %s" % mv.name)


func say(s: String) -> void:
	notice = s
	notice_ticks = 150


# ---- pause menu rows (testable without UI) ----------------------------------------------------

enum { R_DUMMY, R_DUMMY_HEALTH, R_REFILL, R_PLAYER_INF, R_INPUT, R_INFO, R_RECORD, R_RESET, R_RESET_STATS, R_BACK }


func option_rows() -> Array:
	var on: PackedStringArray = ["OFF", "ON"]
	return [
		["DUMMY", DUMMY_NAMES[dummy]],
		["DUMMY HEALTH", HEALTH_NAMES[dummy_health]],
		["REFILL AFTER", "%d SEC" % refill_secs],
		["PLAYER HEALTH + ENERGY", "INFINITE" if player_infinite else "NORMAL"],
		["INPUT DISPLAY", on[int(input_display)]],
		["HIT INFO DISPLAY", on[int(info_display)]],
		["RECORD SEQUENCE", "STOP" if recording else "START"],
		["RESET POSITIONS", ""],
		["RESET HIT INFO", ""],
		["BACK", ""],
	]


func change_row(row: int, dir: int) -> void:
	match row:
		R_DUMMY: dummy = posmod(dummy + dir, DUMMY_NAMES.size())
		R_DUMMY_HEALTH: dummy_health = posmod(dummy_health + dir, HEALTH_NAMES.size())
		R_REFILL: refill_secs = clampi(refill_secs + dir, 1, 10)
		R_PLAYER_INF: player_infinite = not player_infinite
		R_INPUT: input_display = not input_display
		R_INFO: info_display = not info_display
		_: return
	if dummy != D_PLAYBACK:
		recording = false
	save_options()


## Returns true when the menu should close (resume the fight).
func activate_row(row: int, sim: MatchSim) -> bool:
	match row:
		R_RECORD:
			toggle_recording()
			save_options()
			return recording
		R_RESET:
			if sim != null:
				reset_positions(sim)
			return true
		R_RESET_STATS:
			reset_stats()
		R_BACK:
			return false
	change_row(row, 1)
	return false
