## ASSAULT simulation: a side-scrolling beat-'em-up built on the unchanged OMF fight rules.
## One player HAR walks left/right/up/down (depth LANES) across a very long map while scaled-down
## enemy HARs (stats / HP divided by `stat_divisor`) enter from both sides in waves. Reaching the right
## end of the map (the GO >> sign) wins; the player's KO loses.
##
## It extends MatchSim (object list, hit pause, Har rules, projectiles) with N fighters:
## - `Har.enemy` is retargeted every tick (the player's target is the nearest enemy he is facing, every
##   enemy targets the player) and swapped to the actual attacker around each collision pair, since
##   OMF damage/throw maths read `enemy_har()` as "the other fighter";
## - collisions only happen between the two teams and only between fighters within LANE_TOL depth px;
## - the playfield walls are the whole map (MatchSim.wall_left/right).
## Deterministic: integer maths, seeded OmfRandom, input supplied per tick (like MatchSim).
class_name AssaultSim
extends MatchSim

const LANE_MAX: int = 40 ## depth of the walkable band (px); lane 0 = far edge, LANE_MAX = near edge
const LANE_TOL: int = 10 ## fighters further apart than this in depth cannot hit each other
const SCREEN_MARGIN: int = 14 ## the player cannot leave the visible window (px)
const GOAL_MARGIN: int = 70 ## the player wins when px() >= length - GOAL_MARGIN
const SPAWN_GAP_TICKS: int = 40
const REMOVE_AFTER_TICKS: int = 110 ## a defeated enemy lies on the floor this long, then leaves the world
const END_TICKS: int = 160 ## victory / defeat animation time before `finished`
const ATTACK_TOKENS: int = 2 ## enemies allowed to press the attack at once (the rest circle at distance)

var mission: Dictionary = {}
var length: int = 6400
var view_w: int = 320 ## visible logical width; the scene updates it with the window aspect
var cam_x: int = 0
var locked: bool = false
var lock_enabled: bool = true
var waves: Array = [] ## [{x: int, enemies: [entry...]}] (AssaultMission.build)
var next_wave: int = 0
var pending: Array = []
var wave_active: bool = false
var max_alive: int = 4
var kills: int = 0
var total_enemies: int = 0
var entries: Dictionary = {} ## player_id -> roster entry of every spawned enemy
var result: String = "" ## "", "won" or "lost"
var lane_input: int = 0 ## -1 up (far), +1 down (near); set by the scene before each step()
var player_facing: int = 1
var anchor: Har ## stand-in target when no enemy is in front of the player (never simulated)
var af_loader: Callable
var enemy_pilots: Dictionary = {} ## entry -> sim pilot dict builder (set by the scene/mission)
var ais: Dictionary = {}
var removed: Dictionary = {} ## player_id -> true once the enemy left the world
var defeated_at: Dictionary = {}
var engaged: Array[int] = []
var end_ticks: int = 0
var _last_spawn: int = -1000
var _spawn_side: int = 0
var multi_hit: bool = true ## false = plain OMF (one victim per hit window), kept for comparison/tests
var _lane_only: Dictionary = {}
var _hit_sets: Dictionary = {} ## attacker id -> {anim, victims: {id: true}} of the current hit window
var _holding: Dictionary = {} ## attacker id -> victim id while a grab holds it
var _rng: OmfRandom


## player_pilot: Har pilot dict (TournamentRun.sim_pilot). waves: AssaultMission.build()["waves"].
func _init(player_af: AfFile, player_har_id: int, player_pilot: Dictionary, p_mission: Dictionary, p_waves: Array,
		p_af_loader: Callable, seed: int = 1, settings: Dictionary = {}) -> void:
	var ms: Dictionary = {"tournament": true, "rounds": 0, "power1": 5, "power2": 5, "vitality": 100}
	for k: String in settings:
		ms[k] = settings[k]
	super([player_af], [player_har_id], [player_pilot], seed, ms, 1)
	mission = p_mission
	af_loader = p_af_loader
	waves = p_waves
	length = int(mission.get("length", 6400))
	max_alive = int(mission.get("max_alive", 4))
	lock_enabled = bool(mission.get("lock_waves", true))
	for w: Dictionary in waves:
		total_enemies += (w.enemies as Array).size()
	wall_left = A.LEFT_WALL
	wall_right = length - A.LEFT_WALL
	_rng = OmfRandom.new(seed ^ 0x2545F491)
	arena_state = ARENA_FIGHTING
	state_ticks = 0
	var p: Har = hars[0]
	p.pos_x = Fixedpt.from_int(70)
	p.lane = LANE_MAX / 2
	anchor = Har.new(self, player_af, A.FACE_RIGHT, player_har_id, -1, player_pilot, 400, A.FLOOR)
	p.enemy = anchor
	events.clear()


func player() -> Har:
	return hars[0]


func hars_alive() -> bool:
	return hars[0].health >= 0


## Hits never slow the whole crowd down (several fights run at once); the KO itself is shown by the scene.
func slowdown(_ticks: int, _rate: int) -> void:
	pass


## Enemies currently in the world (alive or lying on the floor, not yet removed).
func enemies() -> Array[Har]:
	var out: Array[Har] = []
	for i: int in range(1, hars.size()):
		if not removed.has(i):
			out.append(hars[i])
	return out


func living_enemies() -> Array[Har]:
	var out: Array[Har] = []
	for h: Har in enemies():
		if h.health >= 0:
			out.append(h)
	return out


## Progress 0..1 along the map for the HUD.
func progress() -> float:
	return clampf(float(hars[0].px() - 70) / float(maxi(1, length - GOAL_MARGIN - 70)), 0.0, 1.0)


# ---- per tick ------------------------------------------------------------------

## actions[0] = player's ACT_* mask for this tick (jump = ACT_UP, see InputSetup.held_assault);
## `lane_input` carries the depth movement.
func step(actions: Array) -> void:
	if hit_pause > 0:
		hit_pause -= 1
		return
	if screen_shake_horizontal > 0:
		screen_shake_horizontal -= 1
	if screen_shake_vertical > 0:
		screen_shake_vertical -= 1
	_lane_only.clear()
	var p: Har = hars[0]
	var act: int = int(actions[0]) if actions.size() > 0 else 0
	if result == "":
		_update_waves(p)
		_update_goal(p)
	_update_engaged(p)
	_update_targets(p, act)
	if p.health >= 0 and result != "lost":
		act = _with_lane_walk(p, act, lane_input)
		p.act(act)
	for h: Har in enemies():
		if h.health < 0 or result != "":
			continue
		var ai: AssaultAi = ais.get(h.player_id)
		if ai == null:
			continue
		var d: Dictionary = ai.poll(self, h)
		h.act(_with_lane_walk(h, int(d.act), int(d.lane)))
	var alive: Array[SimObject] = []
	for o: SimObject in objects:
		if o is Har or not o.is_finished():
			alive.append(o)
	objects = alive
	var i0: int = 0
	while i0 < objects.size():
		objects[i0].dynamic_tick_advance()
		i0 += 1
	var xs: Dictionary = {}
	for id: int in _lane_only:
		xs[id] = hars[id].pos_x
	i0 = 0
	while i0 < objects.size():
		objects[i0].object_move()
		i0 += 1
	for id: int in xs: # walking up/down only: the walk animation plays but the HAR keeps its x
		hars[id].pos_x = xs[id]
	_call_collide()
	i0 = 0
	while i0 < objects.size():
		objects[i0].dynamic_tick_apply()
		i0 += 1
	tick += 1
	state_ticks += 1
	_separate()
	_clamp_player(p)
	_remove_defeated()
	_update_end(p)


## Walking in depth only: feed a forward walk so the walk animation plays (x is restored after the move).
func _with_lane_walk(h: Har, act: int, lane_dir: int) -> int:
	if lane_dir == 0 or h.health < 0:
		return act
	var can_walk: bool = not h.is_airborne() and not h.executing_move \
		and h.state in [Har.STATE_STANDING, Har.STATE_WALKTO, Har.STATE_WALKFROM] and h.in_stasis_ticks == 0
	if not can_walk:
		return act
	# the player walks every tick, enemies a little slower (their agility is a third of a normal HAR's)
	if h.player_id != 0 and (tick + h.player_id) % 2 == 1:
		return act
	h.lane = clampi(h.lane + lane_dir, 0, LANE_MAX)
	if (act & (A.ACT_LEFT | A.ACT_RIGHT)) == 0 and (act & (A.ACT_PUNCH | A.ACT_KICK | A.ACT_UP)) == 0:
		_lane_only[h.player_id] = true
		return A.ACT_RIGHT if h.direction == A.FACE_RIGHT else A.ACT_LEFT
	return act


# ---- waves, camera, spawning -----------------------------------------------------

func _update_waves(p: Har) -> void:
	var px: int = p.px()
	if next_wave < waves.size() and not wave_active and px >= int(waves[next_wave].x):
		pending.append_array(waves[next_wave].enemies)
		next_wave += 1
		wave_active = true
		locked = lock_enabled
		events.append({"type": "wave", "n": next_wave, "of": waves.size()})
	if wave_active:
		if not pending.is_empty() and living_enemies().size() < max_alive and tick - _last_spawn >= SPAWN_GAP_TICKS:
			_spawn(pending.pop_front())
		elif pending.is_empty() and living_enemies().is_empty():
			wave_active = false
			locked = false
			events.append({"type": "wave_clear", "n": next_wave})
	if not locked:
		var follow: int = px - int(view_w * 0.45)
		cam_x = clampi(maxi(cam_x, follow), 0, maxi(0, length - view_w))


func _spawn(entry: Dictionary) -> void:
	var left_ok: bool = cam_x - 40 > wall_left + 10
	var from_left: bool = left_ok and _spawn_side == 0
	_spawn_side = 1 - _spawn_side
	var x: int = (cam_x - 40) if from_left else (cam_x + view_w + 40)
	var id: int = hars.size()
	var pilot: Dictionary = entry.pilot
	var af: AfFile = af_loader.call(int(entry.har_id))
	var h: Har = Har.new(self, af, A.FACE_RIGHT if from_left else A.FACE_LEFT, int(entry.har_id), id, pilot, x, A.FLOOR)
	h.lane = _rng.next_int(LANE_MAX + 1)
	h.enemy = hars[0]
	hars.append(h)
	objects.append(h)
	god_mode.append(false)
	entries[id] = entry
	ais[id] = AssaultAi.new(_rng.next_int(0x7fffffff), 42 + _rng.next_int(14))
	_last_spawn = tick
	events.append({"type": "spawn", "player": id})


func _update_goal(p: Har) -> void:
	if p.health >= 0 and p.px() >= length - GOAL_MARGIN:
		result = "won"
		locked = false
		pending.clear()
		end_ticks = 0
		events.append({"type": "goal"})
		p.state = Har.STATE_VICTORY
		if not p.is_airborne():
			p.executing_move = false
			p.vel_x = 0
			p.set_ani(Har.ANIM_VICTORY, false)


func _update_end(p: Har) -> void:
	if result == "" and p.health < 0:
		result = "lost"
		end_ticks = 0
		over = true
		winner = 1
		events.append({"type": "lost"})
	elif result == "won" and not over:
		over = true
		winner = 0
	if result != "":
		end_ticks += 1
		if end_ticks >= END_TICKS and not finished:
			finished = true
			events.append({"type": "match_over", "winner": winner})


# ---- targeting / collisions -------------------------------------------------------

## Enemies allowed to attack right now: the ATTACK_TOKENS closest ones.
func _update_engaged(p: Har) -> void:
	var scored: Array = []
	for h: Har in living_enemies():
		scored.append([absi(h.px() - p.px()) + absi(h.lane - p.lane) * 3, h.player_id])
	scored.sort()
	engaged.clear()
	for k: int in mini(ATTACK_TOKENS, scored.size()):
		engaged.append(scored[k][1])


func _update_targets(p: Har, act: int) -> void:
	# The player faces the nearest enemy on screen (OMF rule), NOT the direction pressed: "back" is away from
	# the enemy, so back+kick, back+punch and every special's input work as in a 1v1 fight. Only with nobody
	# around does the pressed direction decide where he looks.
	var best: Har = null
	var best_score: int = 1 << 30
	for h: Har in living_enemies():
		h.enemy = p
		var dx: int = absi(h.px() - p.px())
		if dx > view_w * 0.6:
			continue
		var score: int = dx + absi(h.lane - p.lane) * 4
		if score < best_score:
			best = h
			best_score = score
	if best == null:
		if (act & A.ACT_LEFT) != 0 and (act & A.ACT_RIGHT) == 0:
			player_facing = -1
		elif (act & A.ACT_RIGHT) != 0 and (act & A.ACT_LEFT) == 0:
			player_facing = 1
		else:
			player_facing = 1 if p.direction == A.FACE_RIGHT else -1
		anchor.pos_x = p.pos_x + Fixedpt.from_int(400 * player_facing)
		anchor.pos_y = p.pos_y
		best = anchor
	p.enemy = best


func _team(o: SimObject) -> int:
	var oh: SimObject = o.owner_har()
	return 0 if oh == null or (oh as Har).player_id == 0 else 1


func _call_collide() -> void:
	var size: int = objects.size()
	for i: int in size:
		for k: int in range(i + 1, size):
			var a: SimObject = objects[i]
			var b: SimObject = objects[k]
			if not (a is Har) and b is Har: # Har.on_collide handles projectiles: the Har must be the receiver
				var t: SimObject = a
				a = b
				b = t
			if not (a is Har):
				continue
			var interacts: bool = a.group != b.group or a.group == A.GROUP_UNKNOWN or b.group == A.GROUP_UNKNOWN \
				or (a.group == A.GROUP_HAR and b.group == A.GROUP_HAR)
			if not interacts or (a.layers & b.layers) == 0:
				continue
			if _team(a) == _team(b) or absi(a.lane - b.lane) > LANE_TOL:
				continue
			var ha: Har = a as Har
			if ha.health < 0 or (b is Har and (b as Har).health < 0):
				continue
			if b is Har:
				_collide_pair(ha, b as Har)
				continue
			var ea: SimObject = ha.enemy
			var eb: SimObject = b.enemy
			ha.enemy = (b as Projectile).owner
			ha.on_collide(b)
			ha.enemy = ea
			b.enemy = eb


## One attack hits EVERY enemy it touches, not only the first: OMF keeps one `damage_done` flag per attacker
## (one victim per hit window), so here each attacker remembers which victims the current hit window already
## connected with and the flag is lifted for the others. Grabs/throws stay single: while a HAR holds a victim, or
## its move is a CAT_CLOSE one that already connected, it cannot touch anyone else. Both directions of the pair
## are handled because Har.on_collide runs a's attack and, when it misses, b's attack on a.
func _collide_pair(x: Har, y: Har) -> void:
	var ex: SimObject = x.enemy
	var ey: SimObject = y.enemy
	x.enemy = y
	y.enemy = x
	if not multi_hit:
		x.on_collide(y)
		x.enemy = ex
		y.enemy = ey
		return
	var roles: Array = [[x, y], [y, x]]
	var forced: Array[bool] = [false, false]
	var disabled_orig: Array[bool] = [x.hit_pixels_disabled, y.hit_pixels_disabled]
	for r: int in 2:
		var a: Har = roles[r][0]
		var v: Har = roles[r][1]
		var st: Dictionary = _hit_sets.get(a.player_id, {"anim": -1, "victims": {}})
		_hit_sets[a.player_id] = st
		var holding: int = int(_holding.get(a.player_id, -1))
		if holding >= 0 and hars[holding].throw_duration <= 0:
			_holding.erase(a.player_id)
			holding = -1
		if a.can_hit or (a.anim_id != st.anim and holding < 0):
			st.victims.clear()
		st.anim = a.anim_id
		var victims: Dictionary = st.victims
		var mv: AfFile.AfMove = a.af.get_move(a.anim_id)
		var grab: bool = mv != null and mv.category == Har.CAT_CLOSE
		if holding >= 0 and holding != v.player_id:
			a.hit_pixels_disabled = true # holding someone: grabs are single
		elif grab and not victims.is_empty() and not victims.has(v.player_id):
			a.hit_pixels_disabled = true
		elif a.damage_done and not victims.is_empty() and not victims.has(v.player_id):
			a.damage_done = false # this window already hit someone else: this victim is still fair game
			forced[r] = true
	x.on_collide(y)
	for r: int in 2:
		var a: Har = roles[r][0]
		var v: Har = roles[r][1]
		var st: Dictionary = _hit_sets[a.player_id]
		if a.damage_done and not st.victims.has(v.player_id) and not a.hit_pixels_disabled:
			st.victims[v.player_id] = true
			var mv: AfFile.AfMove = a.af.get_move(a.anim_id)
			if v.throw_duration > 0 and mv != null and mv.category == Har.CAT_CLOSE:
				_holding[a.player_id] = v.player_id
		elif forced[r] and not a.damage_done:
			a.damage_done = true # nothing new was touched: keep the window closed
	x.hit_pixels_disabled = disabled_orig[0]
	y.hit_pixels_disabled = disabled_orig[1]
	x.enemy = ex
	y.enemy = ey


## Keeps fighters from standing inside one another (OMF push_players, generalised to the crowd).
func _separate() -> void:
	var hs: Array[Har] = [hars[0]]
	hs.append_array(living_enemies())
	for i: int in hs.size():
		for k: int in range(i + 1, hs.size()):
			var a: Har = hs[i]
			var b: Har = hs[k]
			if absi(a.lane - b.lane) > 6 or a.is_airborne() or b.is_airborne() or a.throw_duration > 0 or b.throw_duration > 0:
				continue
			var d: int = a.px() - b.px()
			if absi(d) < 26:
				var dir: int = 1 if d > 0 or (d == 0 and a.player_id > b.player_id) else -1
				a.pos_x += Fixedpt.ONE * dir
				b.pos_x -= Fixedpt.ONE * dir


func _clamp_player(p: Har) -> void:
	if p.health < 0 or result == "won":
		return
	var lo: int = cam_x + SCREEN_MARGIN
	var hi: int = (cam_x + view_w - SCREEN_MARGIN) if locked else (length - 20)
	if p.px() < lo:
		p.pos_x = Fixedpt.from_int(lo)
	elif p.px() > hi:
		p.pos_x = Fixedpt.from_int(hi)


func _remove_defeated() -> void:
	for h: Har in enemies():
		if h.health >= 0:
			continue
		if not defeated_at.has(h.player_id):
			defeated_at[h.player_id] = tick
		elif tick - int(defeated_at[h.player_id]) >= REMOVE_AFTER_TICKS and not h.is_airborne():
			removed[h.player_id] = true
			objects.erase(h)
			events.append({"type": "remove", "player": h.player_id})


# ---- HAR hooks (replaces the two-HAR arena hooks) ----------------------------------

func on_har_event(h: Har, ev: int, move: AfFile.AfMove, _value: int) -> void:
	if h.player_id < 0:
		return
	match ev:
		Har.EV_ATTACK:
			if h.is_airborne():
				h.air_attacked = true
		Har.EV_AIR_ATTACK_DONE:
			h.air_attacked = false
		Har.EV_DEFEAT:
			if h.player_id != 0 and not defeated_at.has(h.player_id):
				kills += 1
				events.append({"type": "ko", "loser": h.player_id, "winner": 0})
		Har.EV_TAKE_HIT, Har.EV_TAKE_HIT_PROJECTILE:
			events.append({"type": "take_hit", "player": h.player_id, "move": move.id if move != null else -1})
		Har.EV_BLOCK, Har.EV_BLOCK_PROJECTILE:
			events.append({"type": "blocked", "player": h.player_id})
		Har.EV_STUN:
			events.append({"type": "stun", "player": h.player_id})


func _can_wallslam(_h: Har) -> bool:
	return false


func state_hash() -> String:
	var parts: Array = [tick, rand.seed, hit_pause, cam_x, next_wave, kills, result]
	for o: SimObject in objects:
		parts.append(o.state_array())
		parts.append(o.lane)
	return str(parts).md5_text()
