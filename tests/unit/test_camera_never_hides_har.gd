## "The dynamic camera must never hide my robot": scripted fights (separation extremes, corners, knockback
## to the walls, jumps, scrapes) per aspect ratio; EVERY frame the local HAR box must be inside the safe
## area (window minus ~6% margin, below the HUD bars). Prints the violation counts per aspect.
extends TestBase

const Cam = preload("res://src/presentation/dyn_camera.gd")
const View = preload("res://src/presentation/arena_view_3d.gd")
const WINDOWS: Array = [
	["16:10", Vector2(1280, 800)], ["16:9", Vector2(1920, 1080)], ["21:9", Vector2(2560, 1080)], ["32:9", Vector2(3840, 1080)],
]
const FLOOR: float = 190.0
const DT: float = 1.0 / 60.0


## Scripted fights: [p1(t), p2(t)] as Callables of seconds.
func _scripts() -> Array:
	return [
		["max separation", func(t: float) -> Array: return [Vector2(22, FLOOR), Vector2(298, FLOOR)]],
		["close then apart", func(t: float) -> Array: return [Vector2(150 - 10 * minf(t, 1), FLOOR), Vector2(170 + 128 * clampf(t - 3, 0, 1) * 0.0 + 120 * clampf((t - 4) * 4, 0, 1), FLOOR)]],
		["corner p1 vs wall", func(t: float) -> Array: return [Vector2(20, FLOOR), Vector2(70, FLOOR)]],
		["corner p1 right", func(t: float) -> Array: return [Vector2(300, FLOOR), Vector2(250, FLOOR)]],
		["knockback to walls", func(t: float) -> Array:
			var k: float = clampf((t - 2.0) * 3.0, 0, 1)
			return [Vector2(lerpf(150, 20, k), FLOOR), Vector2(lerpf(170, 60, k), FLOOR)]],
		["jump high", func(t: float) -> Array:
			var j: float = maxf(0.0, sin(t * 3.0)) * 70.0
			return [Vector2(120, FLOOR - j), Vector2(200, FLOOR)]],
		["both jump near", func(t: float) -> Array:
			var j: float = maxf(0.0, sin(t * 4.0)) * 60.0
			return [Vector2(150, FLOOR - j), Vector2(175, FLOOR - j * 0.5)]],
		["scrape sweep", func(t: float) -> Array:
			var x: float = 40.0 + 220.0 * (0.5 + 0.5 * sin(t * 1.3))
			return [Vector2(x, FLOOR), Vector2(clampf(x + 40 * sin(t * 5.0), 20, 300), FLOOR)]],
		["swap sides fast", func(t: float) -> Array:
			var a: float = 20.0 + 280.0 * (0.5 + 0.5 * sin(t * 2.5))
			return [Vector2(a, FLOOR), Vector2(320.0 - a, FLOOR)]],
	]


func _run(win: Vector2, script: Callable, speed: int, fixed: bool) -> int:
	Cam.extra_x = 400.0
	Cam.min_zoom = Cam.HARD_MIN_ZOOM
	Cam.win_half_x = win.x / (2.0 * View.fit_scale(win))
	var cam: Cam = Cam.new()
	cam.locals = [true, false]
	var bad: int = 0
	for f: int in 900:
		var t: float = f * DT
		var p: Array = script.call(t)
		cam.step(DT, p[0], p[1], -1, true, speed)
		var r: Rect2 = Cam.safe_rect(Cam.clamp_center(cam.center, cam.zoom), cam.zoom)
		if not r.grow(0.01).encloses(Cam.har_box(p[0])):
			bad += 1
	return bad


func test_player_har_always_in_safe_area() -> void:
	Cam.hard_framing = false
	var before: PackedStringArray = []
	for w: Array in WINDOWS:
		var n: int = 0
		for s: Array in _scripts():
			for speed: int in 3:
				n += _run(w[1], s[1], speed, false)
		before.append("%s: %d" % [w[0], n])
	print("CAMERA_BEFORE ", ", ".join(before))
	Cam.hard_framing = true
	var total: int = 0
	var lines: PackedStringArray = []
	for w: Array in WINDOWS:
		var per: int = 0
		for s: Array in _scripts():
			for speed: int in 3:
				per += _run(w[1], s[1], speed, false)
		lines.append("%s: %d violating frames" % [w[0], per])
		total += per
	print("CAMERA_VIOLATIONS ", ", ".join(lines))
	assert_eq(total, 0, "player HAR outside the safe area in %d frames" % total)


func test_step_change_is_limited() -> void:
	Cam.extra_x = 400.0
	Cam.min_zoom = Cam.HARD_MIN_ZOOM
	Cam.win_half_x = 160.0
	var cam: Cam = Cam.new()
	var worst: float = 0.0
	var prev: float = 1.0
	for f: int in 600:
		var x: float = 20.0 + 280.0 * (0.5 + 0.5 * sin(f * DT * 2.5))
		cam.step(DT, Vector2(x, FLOOR), Vector2(320.0 - x, FLOOR), -1, true, 0)
		worst = maxf(worst, absf(cam.zoom - prev))
		prev = cam.zoom
	assert_eq(worst < 0.03, true, "zoom change per frame stays small (%f)" % worst)
