## Decouples the authoritative simulation from rendering.
## The simulation advances in whole "OMF ticks"; the wall-clock length of one tick is
## presentation-side (OpenOMF: game_state_ms_per_dyntick, depends on the speed setting).
## Rendering interpolates between the last two tick states using `alpha`.
class_name SimClock
extends RefCounted

## Wall-clock milliseconds per tick; set from the game speed setting (see docs/ARCHITECTURE.md).
var ms_per_tick: float = 15.0
var _accumulator_ms: float = 0.0
var tick: int = 0
## Pause menu: no ticks and no accumulated wall time, so the sim resumes exactly where it stopped.
var paused: bool = false
const MAX_TICKS_PER_FRAME: int = 10 # OpenOMF engine.c


## Returns how many ticks to run for this rendered frame.
func advance(delta_ms: float) -> int:
	if paused:
		return 0
	_accumulator_ms += delta_ms
	var n: int = 0
	while _accumulator_ms >= ms_per_tick and n < MAX_TICKS_PER_FRAME:
		_accumulator_ms -= ms_per_tick
		n += 1
	if n == MAX_TICKS_PER_FRAME:
		_accumulator_ms = 0.0
	tick += n
	return n


func alpha() -> float:
	return clampf(_accumulator_ms / ms_per_tick, 0.0, 1.0)
