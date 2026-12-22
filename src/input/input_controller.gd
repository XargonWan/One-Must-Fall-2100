## Turns held buttons into one OMF controller action per tick.
## Port of OpenOMF src/controller/keyboard.c (keyboard_poll) + controller.c (controller_cmd)
## with repeat enabled (arena): punch/kick are edge-triggered, no input -> ACT_STOP.
## Directions are absolute screen directions; Har flips them by facing.
class_name InputController
extends RefCounted

const A = preload("res://src/simulation/arena_const.gd")

var last: int = 0


## held: bitmask of ACT_UP/DOWN/LEFT/RIGHT/PUNCH/KICK currently held.
func poll(held: int) -> int:
	var action: int = held & (A.ACT_MASK_DIRS | A.ACT_PUNCH | A.ACT_KICK)
	# opposite directions cancel like a single d-pad (keyboard_poll priority picks one; we drop both)
	if (action & A.ACT_LEFT) != 0 and (action & A.ACT_RIGHT) != 0:
		action &= ~(A.ACT_LEFT | A.ACT_RIGHT)
	if (action & A.ACT_UP) != 0 and (action & A.ACT_DOWN) != 0:
		action &= ~(A.ACT_UP | A.ACT_DOWN)
	var current: int = action if action != 0 else A.ACT_STOP
	var out: int = current & ~(last & (A.ACT_KICK | A.ACT_PUNCH))
	if out == A.ACT_NONE:
		out = A.ACT_STOP
	last = current
	return out
