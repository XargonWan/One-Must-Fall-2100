## Shared P1/P2 input actions (keyboard + pads) for melee, VS and arena scenes.
## Keys: P1 arrows + A punch / S kick, P2 I J K L + O punch / P kick, pads 1/2.
class_name InputSetup
extends RefCounted

const A = preload("res://src/simulation/arena_const.gd")


static func ensure() -> void:
	var keys: Dictionary = {
		"p1_up": [KEY_UP], "p1_down": [KEY_DOWN], "p1_left": [KEY_LEFT], "p1_right": [KEY_RIGHT],
		"p1_punch": [KEY_A, KEY_ENTER, KEY_KP_ENTER], "p1_kick": [KEY_S], "p1_jump": [KEY_D],
		"p2_up": [KEY_I], "p2_down": [KEY_K], "p2_left": [KEY_J], "p2_right": [KEY_L],
		"p2_punch": [KEY_O], "p2_kick": [KEY_P], "p2_jump": [KEY_U],
	}
	for action: String in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.4)
		for k: int in keys[action]:
			var ev: InputEventKey = InputEventKey.new()
			ev.physical_keycode = k as Key
			InputMap.action_add_event(action, ev)
		var dev: int = 0 if action.begins_with("p1") else 1
		var name: String = action.substr(3)
		match name:
			"up": _add_pad(action, dev, JOY_BUTTON_DPAD_UP, JOY_AXIS_LEFT_Y, -1.0)
			"down": _add_pad(action, dev, JOY_BUTTON_DPAD_DOWN, JOY_AXIS_LEFT_Y, 1.0)
			"left": _add_pad(action, dev, JOY_BUTTON_DPAD_LEFT, JOY_AXIS_LEFT_X, -1.0)
			"right": _add_pad(action, dev, JOY_BUTTON_DPAD_RIGHT, JOY_AXIS_LEFT_X, 1.0)
			"punch":
				_add_pad(action, dev, JOY_BUTTON_X, -1, 0)
				_add_pad(action, dev, JOY_BUTTON_Y, -1, 0)
			"kick":
				_add_pad(action, dev, JOY_BUTTON_A, -1, 0)
				_add_pad(action, dev, JOY_BUTTON_B, -1, 0)
			"jump": # ASSAULT only: up/down walk the depth lanes, so jumping has its own button
				_add_pad(action, dev, JOY_BUTTON_RIGHT_SHOULDER, -1, 0)
				_add_pad(action, dev, JOY_BUTTON_LEFT_SHOULDER, -1, 0)
				_add_pad(action, dev, -1, JOY_AXIS_TRIGGER_RIGHT, 1.0)

static func _add_pad(action: String, dev: int, button: int, axis: int, axis_value: float) -> void:
	if button >= 0:
		var b: InputEventJoypadButton = InputEventJoypadButton.new()
		b.device = dev
		b.button_index = button as JoyButton
		InputMap.action_add_event(action, b)
	if axis >= 0:
		var m: InputEventJoypadMotion = InputEventJoypadMotion.new()
		m.device = dev
		m.axis = axis as JoyAxis
		m.axis_value = axis_value
		InputMap.action_add_event(action, m)


## Held-button bitmask (ACT_*) of player p (0/1), as the arena controller reads it.
static func held(p: int) -> int:
	var pre: String = "p%d_" % (p + 1)
	var h: int = 0
	if Input.is_action_pressed(pre + "up"): h |= A.ACT_UP
	if Input.is_action_pressed(pre + "down"): h |= A.ACT_DOWN
	if Input.is_action_pressed(pre + "left"): h |= A.ACT_LEFT
	if Input.is_action_pressed(pre + "right"): h |= A.ACT_RIGHT
	if Input.is_action_pressed(pre + "punch"): h |= A.ACT_PUNCH
	if Input.is_action_pressed(pre + "kick"): h |= A.ACT_KICK
	return h


## ASSAULT held mask: up/down are depth-lane walking (returned separately in `lane`), the jump button
## becomes ACT_UP for the HAR (so diagonal jumps work with left/right). Returns {act, lane}.
## Opposite directions do NOT cancel: the most recently pressed one wins, so holding forward and then pressing
## back+kick performs the back kick (and releasing back returns to walking forward).
static var _prev_held: Dictionary = {}
static var _recent: Dictionary = {} ## "p0h" / "p0v" -> the direction bit pressed last


static func held_assault(p: int) -> Dictionary:
	var h: int = held(p)
	var pre: String = "p%d_" % (p + 1)
	var prev: int = int(_prev_held.get(p, 0))
	h = _resolve(p, "h", h, prev, A.ACT_LEFT, A.ACT_RIGHT)
	h = _resolve(p, "v", h, prev, A.ACT_UP, A.ACT_DOWN)
	_prev_held[p] = held(p)
	var lane: int = (1 if (h & A.ACT_DOWN) != 0 else 0) - (1 if (h & A.ACT_UP) != 0 else 0)
	h &= ~(A.ACT_UP | A.ACT_DOWN)
	if Input.is_action_pressed(pre + "jump"): h |= A.ACT_UP
	return {"act": h, "lane": lane}


## Keeps only the most recently pressed of two opposite direction bits.
static func _resolve(p: int, axis: String, h: int, prev: int, a: int, b: int) -> int:
	var key: String = "p%d%s" % [p, axis]
	var now: int = held(p)
	if (now & a) != 0 and (prev & a) == 0:
		_recent[key] = a
	if (now & b) != 0 and (prev & b) == 0:
		_recent[key] = b
	if (h & a) != 0 and (h & b) != 0:
		var keep: int = int(_recent.get(key, b))
		h &= ~(a | b)
		h |= keep
	return h


## Menu-style action for a pressed event: [player, ACT_*] or [] (controller_cmd semantics:
## punch/kick combined with the other button if it is held).
static func event_action(event: InputEvent) -> Array:
	for p: int in 2:
		var pre: String = "p%d_" % (p + 1)
		for n: String in ["up", "down", "left", "right", "punch", "kick"]:
			if event.is_action_pressed(pre + n, false):
				var act: int = {"up": A.ACT_UP, "down": A.ACT_DOWN, "left": A.ACT_LEFT, "right": A.ACT_RIGHT,
					"punch": A.ACT_PUNCH, "kick": A.ACT_KICK}[n]
				if n == "punch" and Input.is_action_pressed(pre + "kick"):
					act |= A.ACT_KICK
				elif n == "kick" and Input.is_action_pressed(pre + "punch"):
					act |= A.ACT_PUNCH
				return [p, act]
	return []
