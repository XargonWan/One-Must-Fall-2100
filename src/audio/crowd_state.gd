## Crowd cheering intensity (presentation only, reads sim events/state; never touches the sim).
## Two layers: a crowd bed and a rhythmic chant. Targets: fight start quiet, first hit of the
## match swells and stays up, big hits give a brief surge, low health (< LOW_HEALTH) crossfades
## the chant in, KO = loudest swell, stop() fades everything out. Levels ramp linearly at a
## capped rate, so there are no clicks.
extends RefCounted

enum { QUIET, ENGAGED, LOW_HEALTH_CHANT, KO, OUT }
const STATE_NAMES: PackedStringArray = ["QUIET", "ENGAGED", "CHANT", "KO", "OUT"]
const BED: Array[float] = [0.25, 0.55, 0.65, 1.0, 0.0] # per state (non-decreasing: the crowd never calms down)
const CHANT: Array[float] = [0.0, 0.0, 0.65, 0.9, 0.0]
const SURGE: float = 0.3 # extra bed level during a surge
const SURGE_TIME: float = 1.2
const BIG_HIT: float = 0.10 # damage >= 10% of max health = big hit
const LOW_HEALTH: float = 0.45 # owner: chant starts earlier so it lasts; it stays until the round ends
const RAMP: float = 0.5 # level units per second
const RAMP_OUT: float = 1.5

var state: int = QUIET
var surge_t: float = 0.0
var bed: float = 0.0
var chant: float = 0.0
var hit_seen: bool = false


## A HAR took `damage` of `health_max`. Returns true when this was a big hit (surge).
func on_hit(damage: int, health_max: int) -> bool:
	if state == KO or state == OUT:
		return false
	if not hit_seen:
		hit_seen = true
		if state == QUIET:
			state = ENGAGED
	if health_max > 0 and float(damage) / float(health_max) >= BIG_HIT:
		surge_t = SURGE_TIME
		return true
	return false


## Health fractions of both HARs, checked every frame.
func on_health(f1: float, f2: float) -> void:
	if state == ENGAGED and minf(f1, f2) < LOW_HEALTH:
		state = LOW_HEALTH_CHANT


## New round. Owner: once the crowd gets going it never regresses during the match, so a new
## round keeps the chant level (KO drops back to the chant, still above ENGAGED).
func on_round_start() -> void:
	if state == KO:
		state = LOW_HEALTH_CHANT


func on_ko() -> void:
	if state != OUT:
		state = KO
		surge_t = 0.0
		hit_seen = true # the KO blow can arrive before its hit event in the same tick


func stop() -> void:
	state = OUT


func target_bed() -> float:
	return minf(1.0, BED[state] + (SURGE if surge_t > 0.0 else 0.0))


func target_chant() -> float:
	return CHANT[state]


func step(delta: float) -> void:
	surge_t = maxf(0.0, surge_t - delta)
	var r: float = (RAMP_OUT if state == OUT else RAMP) * delta
	bed = move_toward(bed, target_bed(), r)
	chant = move_toward(chant, target_chant(), r)
