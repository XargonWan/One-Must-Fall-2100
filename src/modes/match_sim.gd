## Authoritative match simulation: object list, OMF dynamic tick order, hit pause, slowdown,
## push_players, round flow (best of N), wall slam, HAR event hooks.
## Logical port of OpenOMF src/game/game_state.c (dynamic tick, collide) and
## src/game/scenes/arena.c (arena_dynamic_tick, arena_reset, hooks) (MIT, OpenOMF Project).
## Deterministic: integer math, seeded OmfRandom, inputs supplied per tick.
class_name MatchSim
extends RefCounted

const A = preload("res://src/simulation/arena_const.gd")

enum { ARENA_STARTING, ARENA_FIGHTING, ARENA_ENDING }
const MS_PER_OMF_TICK_SLOWEST: int = 0x3c00

var objects: Array[SimObject] = []
var hars: Array[Har] = []
var tick: int = 0
var rand: OmfRandom
var hit_pause: int = 0
var speed: int = 10 # settings speed 5 + 5 (game_state_create)
var speed_slowdown_previous: int = 10
var speed_slowdown_time: int = -1
var screen_shake_vertical: int = 0
var screen_shake_horizontal: int = 0
var events: Array = []
## Playfield bounds (px). 1v1 arenas keep the OpenOMF walls; AssaultSim widens them to the whole map.
var wall_left: int = A.LEFT_WALL
var wall_right: int = A.RIGHT_WALL
var god_mode: Array[bool] = [false, false]
var match_settings: Dictionary = {
	"throw_range": 100, "hit_pause": 4, "block_damage": 0, "vitality": 100, "jump_height": 100,
	"rehit": false, "defensive_throws": false, "power1": 5, "power2": 5, "hazards": false,
	"rounds": 1, "fight_mode": false,
}
var arena_state: int = ARENA_STARTING
var state_ticks: int = 0
var round_no: int = 0
var rounds: int = 3
var rounds_won: Array[int] = [0, 0]
var over: bool = false
var winner: int = -1
var finished: bool = false # arena_end reached
var round_start_tick: int = 0
## Arena BK announcements (arena.c): anims by BK id, sound translation table (copied, then
## patched per round like arena_reset), scene tick timers, you win / you lose state.
enum { WIN_NONE, WIN_YOULOSE, WIN_YOUWIN, WIN_DONE }
const BK_ANIM_ROUND: int = 6
const BK_ANIM_NUMBER: int = 7
const BK_ANIM_YOULOSE: int = 8
const BK_ANIM_YOUWIN: int = 9
const BK_ANIM_FIGHT: int = 10
const BK_ANIM_READY: int = 11
var bk_anims: Dictionary = {}
var bk_stl: PackedByteArray = PackedByteArray()
var tick_timers: Array = [] # [ticks, kind]
var win_state: int = WIN_NONE
## controller types: true = AI (is_singleplayer / is_demoplay)
var player_is_ai: Array[bool] = [false, true]
## TRAINING MODE: infinite rounds, no match end (a KO just starts the next round), no YOU WIN/LOSE.
var training: bool = false
## TRAINING ONLY (set by TrainingSession, default false so every other mode is unchanged): scrap and
## destruction can be performed at any time; the victim is forced into the defeated state.
var scrap_anytime: bool = false
var _next_id: int = 1
## Fight score + flying score texts (score.c chr_score). Index = player. Not part of state_hash().
var scores: Array[ScoreKeeper] = [ScoreKeeper.new(), ScoreKeeper.new()]


func wall_left_pt() -> int:
	return Fixedpt.from_int(wall_left)


func wall_right_pt() -> int:
	return Fixedpt.from_int(wall_right)


func next_object_id() -> int:
	_next_id += 1
	return _next_id - 1


## pilots: [{power, agility, endurance_level, ...}, ...]; afs: AfFile per player.
func _init(afs: Array, har_ids: Array, pilots: Array, seed: int = 1, settings: Dictionary = {}, count: int = 2) -> void:
	rand = OmfRandom.new(seed)
	for k: String in settings:
		match_settings[k] = settings[k]
	match int(match_settings.rounds):
		0: rounds = 1
		1: rounds = 3
		2: rounds = 5
		3: rounds = 7
		_: rounds = 1
	var dirs: Array[int] = [A.FACE_RIGHT, A.FACE_LEFT]
	var xs: Array[int] = [A.HAR1_START_POS, A.HAR2_START_POS]
	for i: int in count:
		var h: Har = Har.new(self, afs[i], dirs[mini(i, 1)], har_ids[i], i, pilots[i], xs[mini(i, 1)], A.FLOOR)
		hars.append(h)
		objects.append(h)
	scores[1].right_side = true
	if count >= 2:
		hars[0].enemy = hars[1]
		hars[1].enemy = hars[0]
	reset_round()


## Attaches the arena BK announcement animations and sound table (presentation data is
## optional: without it no announcement objects are created and the sim is unchanged).
func attach_bk(anims: Dictionary, sound_table: PackedByteArray) -> void:
	bk_anims = anims
	bk_stl = sound_table.duplicate()
	_patch_round_stl()


func has_announcements() -> bool:
	return bk_stl.size() == 30 and bk_anims.has(BK_ANIM_READY) and bk_anims.has(BK_ANIM_FIGHT)


## arena_reset: set correct sounds for READY, ROUND and NUMBER STL fields.
func _patch_round_stl() -> void:
	if bk_stl.size() != 30:
		return
	bk_stl[14] = 10 # READY
	bk_stl[15] = 16 # ROUND
	bk_stl[3] = 23 + round_no # NUMBER


func _add_announcement(kind: int, bk_id: int, finish_cb: bool) -> Announcement:
	var m: AfFile.AfMove = bk_anims.get(bk_id)
	if m == null:
		return null
	var o: Announcement = Announcement.new(self, kind, m, bk_stl)
	o.has_finish_cb = finish_cb
	objects.append(o)
	events.append({"type": "announce", "kind": kind, "bk_anim": bk_id})
	return o


## arena_create_roundstart_anim
func _create_roundstart_anim() -> void:
	if not has_announcements():
		return
	if rounds == 1:
		_add_announcement(Announcement.KIND_READY, BK_ANIM_READY, true)
	else:
		_add_announcement(Announcement.KIND_ROUND, BK_ANIM_ROUND, true)
		var n: Announcement = _add_announcement(Announcement.KIND_NUMBER, BK_ANIM_NUMBER, false)
		if n != null:
			n.select_sprite(round_no)
			n.sprite_override = true


## finish callbacks (scene_ready_anim_done / scene_youwin_anim_done / scene_youlose_anim_done)
func on_announcement_done(o: Announcement) -> void:
	match o.kind:
		Announcement.KIND_READY, Announcement.KIND_ROUND:
			tick_timers.append([10, Announcement.KIND_FIGHT]) # wait a moment before FIGHT
		Announcement.KIND_YOUWIN, Announcement.KIND_YOULOSE:
			win_state = WIN_DONE


## ticktimer_run (scene_dynamic_tick, before the arena tick)
func _run_tick_timers() -> void:
	var keep: Array = []
	for t: Array in tick_timers:
		if t[0] <= 0:
			if t[1] == Announcement.KIND_FIGHT:
				_add_announcement(Announcement.KIND_FIGHT, BK_ANIM_FIGHT, false) # scene_fight_anim_start
		else:
			t[0] -= 1
			keep.append(t)
	tick_timers = keep


func add_object(o: SimObject) -> void:
	objects.append(o)


func hars_alive() -> bool:
	return hars.size() == 2 and hars[0].health >= 0 and hars[1].health >= 0


func arena_is_over() -> int:
	return winner if over else -1


func hit_pause_start() -> void:
	hit_pause = int(match_settings.hit_pause)


func slowdown(ticks: int, rate: int) -> void:
	if speed_slowdown_time < 0:
		speed_slowdown_previous = speed
		speed_slowdown_time = ticks
		speed = maxi(rate, 0)


## game_state_ms_per_dyntick for arena scenes.
func ms_per_tick() -> int:
	var tmp: int = 0x800 + MS_PER_OMF_TICK_SLOWEST - Fixedpt.div(Fixedpt.mul(Fixedpt.from_int(speed), MS_PER_OMF_TICK_SLOWEST), 0xf00)
	return Fixedpt.to_int(tmp)


func reset_round() -> void:
	arena_state = ARENA_STARTING
	state_ticks = 0
	var keep: Array[SimObject] = []
	for o: SimObject in objects:
		if o is Har:
			keep.append(o)
	objects = keep
	var dirs: Array[int] = [A.FACE_RIGHT, A.FACE_LEFT]
	var xs: Array[int] = [A.HAR1_START_POS, A.HAR2_START_POS]
	for i: int in mini(2, hars.size()):
		var h: Har = hars[i]
		h.reset_for_round()
		h.pos_x = Fixedpt.from_int(xs[i])
		h.pos_y = Fixedpt.from_int(A.FLOOR)
		h.vel_x = 0
		h.vel_y = 0
		h.direction = dirs[i]
	tick_timers.clear()
	_patch_round_stl()
	round_start_tick = tick
	events.append({"type": "round_reset", "round": round_no})


## Training reset (hotkey / menu): both HARs back to their start positions with full health,
## straight into the fight (no READY/FIGHT announcement).
func reset_positions() -> void:
	reset_round()
	arena_state = ARENA_FIGHTING
	state_ticks = 0
	win_state = WIN_NONE


# ---- per tick ------------------------------------------------------------------

## actions: controller actions for P1/P2 for this tick (already debounced, see InputController).
func step(actions: Array) -> void:
	if hit_pause > 0:
		hit_pause -= 1
		return
	if screen_shake_horizontal > 0:
		screen_shake_horizontal -= 1
	if screen_shake_vertical > 0:
		screen_shake_vertical -= 1
	_arena_dynamic_tick()
	if finished:
		return
	for i: int in 2:
		# an Array is the controller's event chain for this tick (AI): act once per action, none if empty
		if actions[i] is Array:
			for a: int in actions[i]:
				hars[i].act(a)
		else:
			hars[i].act(int(actions[i]))
	# cleanup
	var alive: Array[SimObject] = []
	for o: SimObject in objects:
		if o is Har or not o.is_finished():
			alive.append(o)
	objects = alive
	var i0: int = 0
	while i0 < objects.size():
		objects[i0].dynamic_tick_advance()
		i0 += 1
	i0 = 0
	while i0 < objects.size():
		objects[i0].object_move()
		i0 += 1
	_call_collide()
	i0 = 0
	while i0 < objects.size():
		objects[i0].dynamic_tick_apply()
		i0 += 1
	tick += 1
	if not training: # arena.c: scrolling score texts tick with the arena
		scores[0].tick()
		scores[1].tick()
	if speed_slowdown_time == 0:
		speed = speed_slowdown_previous
	if speed_slowdown_time >= 0:
		speed_slowdown_time -= 1


func _call_collide() -> void:
	var size: int = objects.size()
	for i: int in size:
		var a: SimObject = objects[i]
		for k: int in range(i + 1, size):
			var b: SimObject = objects[k]
			if a.group != b.group or a.group == A.GROUP_UNKNOWN or b.group == A.GROUP_UNKNOWN or (a.group == A.GROUP_HAR and b.group == A.GROUP_HAR):
				if (a.layers & b.layers) != 0:
					a.on_collide(b)


func _push_players() -> void:
	var p1: Har = hars[0]
	var p2: Har = hars[1]
	if not (p1.pos_y == A.FLOOR_PT or p2.pos_y == A.FLOOR_PT) or p1.health < 0 or p2.health < 0:
		return
	var clearance: int = p1.height if p1.pos_y < p2.pos_y else p2.height
	while absi(p1.px() - p2.px()) < 30 and absi(p1.py() - p2.py()) < clearance and p1.throw_duration == 0 and p2.throw_duration == 0:
		var x1: int = p1.pos_x
		var x2: int = p2.pos_x
		if x1 < x2:
			x1 -= Fixedpt.ONE
			x2 += Fixedpt.ONE
		else:
			x1 += Fixedpt.ONE
			x2 -= Fixedpt.ONE
		var c1: int = clampi(x1, wall_left_pt(), wall_right_pt())
		var c2: int = clampi(x2, wall_left_pt(), wall_right_pt())
		if c1 == p1.pos_x and c2 == p2.pos_x:
			break # both pinned against the same wall; upstream would spin forever here
		p1.pos_x = c1
		p2.pos_x = c2


func _defeated_at_rest(h: Har) -> bool:
	var defeat_anim: int = h.custom_defeat_animation if h.custom_defeat_animation != 0 else Har.ANIM_DEFEAT
	return h.anim_id == defeat_anim and not h.is_airborne() and h.vel_x == 0


func _winner_needs_victory_pose(h: Har) -> bool:
	return not h.is_airborne() and (h.state == Har.STATE_DONE or h.state == Har.STATE_VICTORY) and h.anim_id != Har.ANIM_VICTORY


func _arena_dynamic_tick() -> void:
	_run_tick_timers()
	_push_players()
	state_ticks += 1
	if arena_state == ARENA_STARTING:
		if state_ticks == A.CROSSFADE_TICKS:
			events.append({"type": "round_start", "round": round_no, "rounds": rounds})
			_create_roundstart_anim()
		elif state_ticks == 90:
			arena_state = ARENA_FIGHTING
			state_ticks = 0
			events.append({"type": "fight"})
	elif arena_state == ARENA_ENDING:
		var h0: Har = hars[0]
		var h1: Har = hars[1]
		if _defeated_at_rest(h0) and _winner_needs_victory_pose(h1):
			h1.face_enemy(h0)
			h1.set_ani(Har.ANIM_VICTORY, false)
		elif _defeated_at_rest(h1) and _winner_needs_victory_pose(h0):
			h0.face_enemy(h1)
			h0.set_ani(Har.ANIM_VICTORY, false)
		if win_state != WIN_NONE and win_state != WIN_DONE and (_defeated_at_rest(h0) or _defeated_at_rest(h1)):
			if win_state == WIN_YOULOSE:
				_add_announcement(Announcement.KIND_YOULOSE, BK_ANIM_YOULOSE, true)
			else:
				_add_announcement(Announcement.KIND_YOUWIN, BK_ANIM_YOUWIN, true)
			win_state = WIN_NONE
		elif win_state == WIN_DONE:
			# you win/lose animation is done
			if h0.frame_isset(ScriptTag.BE) or h1.frame_isset(ScriptTag.BE) or _scrap_walking(h0) or _scrap_walking(h1):
				state_ticks = 50
		var target_end_ticks: int = 80
		if state_ticks >= target_end_ticks:
			var progress: int = state_ticks - target_end_ticks
			if progress >= A.CROSSFADE_TICKS:
				if over:
					finished = true
					events.append({"type": "match_over", "winner": winner})
				else:
					round_no += 1
					reset_round()


func _scrap_walking(h: Har) -> bool:
	return h.walk_destination > 0 and h.walk_done_anim != 0


# ---- HAR hooks (arena_har_hook) ------------------------------------------------

func on_har_event(h: Har, ev: int, move: AfFile.AfMove, value: int) -> void:
	match ev:
		Har.EV_HIT_WALL:
			_hit_wall_hook(h, value)
		Har.EV_ATTACK:
			if h.is_airborne():
				h.air_attacked = true
		Har.EV_AIR_ATTACK_DONE:
			h.air_attacked = false
		Har.EV_DEFEAT:
			if arena_state != ARENA_ENDING:
				arena_state = ARENA_ENDING
				state_ticks = 0
				_defeat_hook(h.player_id)
		Har.EV_SCRAP:
			scores[h.player_id].on_scrap()
		Har.EV_DESTRUCTION:
			scores[h.player_id].on_destruction()
		Har.EV_DONE:
			scores[h.player_id].on_done()
		Har.EV_RECOVER:
			# arena_har_recover_hook: the ENEMY of the recovering HAR ends its combo
			scores[1 - h.player_id].end_combo(h.px())
		Har.EV_TAKE_HIT, Har.EV_TAKE_HIT_PROJECTILE:
			_score_take_hit(h, move)
			events.append({"type": "take_hit", "player": h.player_id, "move": move.id if move != null else -1})
		Har.EV_BLOCK, Har.EV_BLOCK_PROJECTILE:
			events.append({"type": "blocked", "player": h.player_id})
		Har.EV_STUN:
			events.append({"type": "stun", "player": h.player_id})
	var ai: Variant = ai_hooks[h.player_id]
	if ai != null:
		ai.call(h, ev, move)


var ai_hooks: Array = [null, null]


## arena_har_take_hit_hook: h is the victim. Points only for human attackers (selectable); the
## victim's own consecutive-hit streak is interrupted at the victim's position.
func _score_take_hit(h: Har, move: AfFile.AfMove) -> void:
	if training:
		return
	var hitter: int = 1 - h.player_id
	if move != null and move.points != 0:
		scores[hitter].hit(move.points if scores[hitter].selectable else 0)
	scores[h.player_id].interrupt(h.px())


func _defeat_hook(loser: int) -> void:
	var w: int = absi(loser - 1)
	var wh: Har = hars[w]
	if not training:
		scores[w].rounds += 1
		scores[w].award_streaks()
		if not player_is_ai[w] and player_is_ai[loser]:
			scores[w].victory(int(100.0 * maxf(0.0, float(wh.health)) / float(wh.health_max)))
	if training:
		win_state = WIN_DONE
		events.append({"type": "ko", "loser": loser, "winner": w})
		wh.state = Har.STATE_DONE
		return
	# arena_har_defeat_hook: which of YOU WIN / YOU LOSE is shown
	if player_is_ai[0] and player_is_ai[1]:
		win_state = WIN_YOULOSE # demo mode always shows "you lose"
	elif not player_is_ai[1]:
		win_state = WIN_YOUWIN # two player mode always shows "you win"
	else:
		win_state = WIN_YOUWIN if loser == 1 else WIN_YOULOSE
	if not (bk_anims.has(BK_ANIM_YOUWIN) and bk_anims.has(BK_ANIM_YOULOSE)):
		win_state = WIN_DONE # no BK data: nothing to wait for
	rounds_won[w] += 1
	events.append({"type": "ko", "loser": loser, "winner": w})
	if rounds_won[w] >= ceili(rounds / 2.0):
		wh.state = Har.STATE_VICTORY
		if not wh.executing_move and _defeated_at_rest(hars[loser]):
			wh.face_enemy(hars[loser])
			wh.set_ani(Har.ANIM_VICTORY, false)
		over = true
		winner = w
	else:
		wh.state = Har.STATE_DONE


func _can_wallslam(h: Har) -> bool:
	var o: Har = hars[1 - h.player_id]
	if o.frame_isset(ScriptTag.CW):
		return true
	if h.is_grabbed:
		return false
	if h.pos_y >= A.FLOOR_PT - 0xa00:
		return false
	return true


## arena_har_hit_wall_hook (BK wall animations / dust are presentation-only here).
func _hit_wall_hook(h: Har, wall: int) -> void:
	if not _can_wallslam(h):
		return
	var o: Har = hars[1 - h.player_id]
	var abs_v: int = Fixedpt.div(absi(h.vel_x), h.hvm)
	if o.frame_isset(ScriptTag.CW):
		abs_v = 0x700
	if abs_v > 0x200:
		var tolerance: int = Fixedpt.from_int(A.WALL_SLAM_TOLERANCE_DEFAULT)
		if abs_v + 0x80 > tolerance and (h.state == Har.STATE_RECOIL or h.state == Har.STATE_DEFEAT):
			h.state = Har.STATE_WALLDAMAGE
			if h.pos_y == A.FLOOR_PT:
				h.pos_y -= 0xa00
			events.append({"type": "sound", "id": 36, "volume": 127, "pitch": 0, "pan": clampi(h.px() * 100 / 640 - 25, -100, 100)})
			events.append({"type": "wallslam", "player": h.player_id, "wall": wall})
			h.set_animation(h.af.get_move(Har.ANIM_DAMAGE))
			h.repeat = false
			screen_shake_horizontal = int(3 * absf(Fixedpt.to_float(h.vel_x)))
			h.set_custom_string("hQ1-hQ7-x-3Q5-x-2L5-x-2M900")
			if wall == 1:
				h.pos_x = wall_right_pt() - 0x200
				h.direction = A.FACE_RIGHT
			else:
				h.pos_x = wall_left_pt() + 0x200
				h.direction = A.FACE_LEFT


# ---- state hashing -------------------------------------------------------------

func state_hash() -> String:
	var parts: Array = [tick, rand.seed, hit_pause, arena_state, state_ticks, round_no, rounds_won, speed]
	for o: SimObject in objects:
		parts.append(o.state_array())
	return str(parts).md5_text()


func round_ticks() -> int:
	return tick - round_start_tick
