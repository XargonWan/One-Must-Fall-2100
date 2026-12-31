## Enemy brain of ASSAULT mode: a small beat-'em-up crowd AI. Walks into the player's depth lane, keeps a
## spacing, and only the AssaultSim.ATTACK_TOKENS closest enemies press the attack (the others circle at a
## distance), so the player is never hit by the whole crowd at once. Deterministic (own OmfRandom).
class_name AssaultAi
extends RefCounted

const A = preload("res://src/simulation/arena_const.gd")

var rng: OmfRandom
var reach: int = 48 ## preferred horizontal distance (px) when attacking
var cooldown: int = 30
var _pause: int = 0
var _mash: int = 0
var _swinging: bool = false
var _hp_before: int = 0


func _init(seed: int, p_reach: int = 48) -> void:
	rng = OmfRandom.new(seed)
	reach = p_reach
	cooldown = 20 + rng.next_int(50)


## Returns {act: ACT_* mask, lane: -1/0/1} for this tick.
func poll(sim: AssaultSim, h: Har) -> Dictionary:
	var out: Dictionary = {"act": A.ACT_STOP, "lane": 0}
	var t: Har = sim.hars[0]
	if t.health < 0:
		return out
	if cooldown > 0:
		cooldown -= 1
	if h.endurance < 0: # dizzy: mash buttons to recover (Har.act); slow, so the player gets a free hit window
		_mash += 1
		if _mash % 6 == 0:
			out.act = A.ACT_PUNCH
		return out
	if _pause > 0:
		_pause -= 1
		return out
	if _swinging and not h.executing_move: # swing over: a miss means the reach was too long for this HAR
		_swinging = false
		if t.health >= _hp_before:
			reach = maxi(18, reach - 6)
	var dx: int = t.px() - h.px()
	var dl: int = t.lane - h.lane
	var adx: int = absi(dx)
	var attacker: bool = sim.engaged.has(h.player_id)
	var lane_slack: int = 3 if attacker else 14
	if absi(dl) > lane_slack:
		out.lane = 1 if dl > 0 else -1
	var want: int = reach if attacker else reach + 60 + (h.player_id * 13) % 40
	var toward: int = A.ACT_RIGHT if dx > 0 else A.ACT_LEFT
	if adx > want + 6:
		out.act = toward
	elif not attacker and adx < want - 16:
		out.act = A.ACT_LEFT if dx > 0 else A.ACT_RIGHT
	elif attacker and cooldown <= 0 and absi(dl) <= 4 and adx <= reach + 8:
		out.act = A.ACT_PUNCH if rng.next_int(100) < 60 else A.ACT_KICK
		_swinging = true
		_hp_before = t.health
		cooldown = 45 + rng.next_int(55)
		_pause = 6 # let the swing play, no walking over it
	return out
