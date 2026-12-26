## CODEX 3D view controller (pure logic, no nodes): yaw/pitch/zoom with inertia, clamping, robot
## cycling (wrap-around), reset and auto-rotation. Driven by codex.gd; unit-tested.
class_name CodexView
extends RefCounted

const PITCH_MIN: float = -5.0
const PITCH_MAX: float = 60.0
const ZOOM_MIN: float = 0.5
const ZOOM_MAX: float = 4.0
const DEFAULT_PITCH: float = HarStage3D.TT_PITCH
const DEFAULT_YAW: float = 35.0
const AUTO_DPS: float = 20.0 # auto-rotation speed (deg/s)
const AUTO_IDLE_S: float = 2.5 # auto-rotation resumes this long after the last input
const KEY_DPS: float = 150.0 # max key/stick rotation speed
const DECAY: float = 5.0 # inertia: velocity *= exp(-DECAY dt)
const ZOOM_STEP: float = 1.15 # per wheel notch / key tap

var count: int = 11
var index: int = 0
var yaw: float = DEFAULT_YAW
var pitch: float = DEFAULT_PITCH
var zoom: float = 1.0
var auto: bool = true
var yaw_v: float = 0.0 # deg/s
var pitch_v: float = 0.0
var zoom_target: float = 1.0 # eased towards (log space)
var _idle: float = 0.0


func _init(n: int = 11) -> void:
	count = n


## Held-input step: dirs in -1..1 (yaw, pitch, zoom). Accelerates towards KEY_DPS.
func hold(yaw_dir: float, pitch_dir: float, zoom_dir: float, dt: float) -> void:
	if yaw_dir != 0.0 or pitch_dir != 0.0 or zoom_dir != 0.0:
		_idle = 0.0
	yaw_v = move_toward(yaw_v, yaw_dir * KEY_DPS, KEY_DPS * 6.0 * dt) if yaw_dir != 0.0 else yaw_v
	pitch_v = move_toward(pitch_v, pitch_dir * KEY_DPS * 0.5, KEY_DPS * 3.0 * dt) if pitch_dir != 0.0 else pitch_v
	if zoom_dir != 0.0:
		zoom_target = clampf(zoom_target * pow(ZOOM_STEP, zoom_dir * dt * 8.0), ZOOM_MIN, ZOOM_MAX)


## Direct drag (pixels moved, grab-the-model: both axes opposite to the pointer): rotates 0.35 deg/px and keeps the speed as inertia.
func drag(dx: float, dy: float, dt: float = 0.016) -> void:
	_idle = 0.0
	yaw -= dx * 0.35
	pitch = clampf(pitch - dy * 0.25, PITCH_MIN, PITCH_MAX)
	yaw_v = -dx * 0.35 / maxf(dt, 0.001)
	pitch_v = 0.0


## Wheel / pinch: multiplicative zoom steps (notches > 0 = in).
func zoom_by(notches: float) -> void:
	_idle = 0.0
	zoom_target = clampf(zoom_target * pow(ZOOM_STEP, notches), ZOOM_MIN, ZOOM_MAX)


func step(dt: float) -> void:
	_idle += dt
	if auto and _idle > AUTO_IDLE_S and absf(yaw_v) < 1.0:
		yaw += AUTO_DPS * dt
	yaw = fposmod(yaw + yaw_v * dt, 360.0)
	pitch += pitch_v * dt
	if pitch <= PITCH_MIN or pitch >= PITCH_MAX:
		pitch = clampf(pitch, PITCH_MIN, PITCH_MAX)
		pitch_v = 0.0
	var k: float = exp(-DECAY * dt)
	yaw_v *= k
	pitch_v *= k
	zoom = clampf(exp(lerpf(log(zoom), log(zoom_target), 1.0 - exp(-12.0 * dt))), ZOOM_MIN, ZOOM_MAX)


func cycle(dir: int) -> void:
	index = posmod(index + dir, maxi(count, 1))
	reset()


func select(i: int) -> void:
	index = clampi(i, 0, maxi(count - 1, 0))
	reset()


func reset() -> void:
	yaw = DEFAULT_YAW
	pitch = DEFAULT_PITCH
	zoom = 1.0
	zoom_target = 1.0
	yaw_v = 0.0
	pitch_v = 0.0
	_idle = 0.0


func toggle_auto() -> void:
	auto = not auto
	_idle = AUTO_IDLE_S
