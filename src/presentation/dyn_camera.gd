## Dynamic fight camera (presentation only, never read by the sim): zoom + pan over the
## 320x200 logical fight view. Zooms in when the HARs are close, out as they separate, and
## frames the winner after the KO. The visible rect is always inside the BK (0,0)-(320,200),
## so the arena edge is never shown; zoom >= 1. The caller applies `transform()` to the whole
## world layer (BK, 3D view texture, sprites, shadows, effects); the HUD stays untransformed.
extends RefCounted

const BASE: Vector2 = Vector2(320, 200)
const ZOOM_MAX: float = 1.25 # HARs touching (owner: calm, small range)
const ZOOM_WIN: float = 1.4 # victory close-up
const NEAR: float = 50.0 # HAR distance (logical px) at which zoom is ZOOM_MAX
const FAR: float = 190.0 # distance at which zoom is back to 1
const MARGIN_X: float = 55.0 # logical px kept around each HAR horizontally
const HAR_H: float = 105.0 # logical HAR height above its feet kept in view
## Owner (motion sickness): critically damped smoothing, no overshoot. Time constants per
## gameplay/camera_speed (CALM / NORMAL / LIVELY), victory ease ~2.5 s, speed caps, dead zone.
const SMOOTH_TIMES: Array[float] = [2.0, 1.5, 1.0]
const WIN_TIME: float = 2.5
const MAX_ZOOM_SPEED: float = 0.12 # zoom units / s
const MAX_PAN_SPEED: float = 40.0 # logical px / s
const DEAD_ZONE: float = 24.0 # px of HAR distance / midpoint change ignored
const JUMP_IGNORE: float = 30.0 # feet this far above the floor count as on the floor (jumps, knockback)

## Hard framing (owner: "the dynamic camera must never hide my robot"): the local player's HAR box is
## always inside the SAFE area = window minus SAFE_X / SAFE_BOTTOM margins and below the HUD bars. With
## room both HARs are hard constraints, otherwise only the local ones (`locals`); zoom drops below the
## smooth target as needed (continuous in the HAR positions, so no snapping).
const SAFE_X: float = 0.06 # of the visible width, each side
const SAFE_BOTTOM: float = 8.0 # logical px (screen) above the window bottom (feet at y 190 stay inside)
const HUD_TOP: float = 32.0 # logical px (screen) of the HUD bars / names at the top
const HAR_HALF_W: float = 30.0 # logical px half width of the HAR box
const HARD_MIN_ZOOM: float = 0.7 # widest hard-constraint frame (3D arenas)
static var hard_framing: bool = true # false only for the before/after measurement in tests
var locals: Array = [true, true] # which HARs are the local player(s)
var zoom: float = 1.0
var center: Vector2 = BASE * 0.5
var _zv: float = 0.0
var _cv: Vector2 = Vector2.ZERO
var _ref_d: float = -1.0 # dead-zone anchors (distance, midpoint x) of the current target
var _ref_mx: float = 0.0
var _tz: float = 1.0
var _tc: Vector2 = BASE * 0.5


## Target zoom for two HAR feet positions: distance curve, then capped so both HARs (with
## margin) and their heads fit.
static func target_zoom(p1: Vector2, p2: Vector2) -> float:
	var d: float = absf(p1.x - p2.x)
	var t: float = clampf((d - NEAR) / (FAR - NEAR), 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	var z: float = lerpf(ZOOM_MAX, 1.0, t)
	z = minf(z, BASE.x / (d + 2.0 * MARGIN_X))
	var top: float = minf(p1.y, p2.y) - HAR_H
	var bottom: float = BASE.y
	z = minf(z, BASE.y / maxf(1.0, bottom - top))
	return maxf(z, 1.0)


## Centre for a zoom: midpoint in x, bottom-anchored (keeps the floor) but lifted for jumps.
static func target_center(p1: Vector2, p2: Vector2, z: float) -> Vector2:
	var h: float = BASE.y / z
	var top: float = minf(p1.y, p2.y) - HAR_H
	var cy: float = minf(BASE.y - h * 0.5, top + h * 0.5)
	return clamp_center(Vector2((p1.x + p2.x) * 0.5, cy), z)


## Winner close-up: zoomed on the winner, feet near the bottom.
static func win_frame(pw: Vector2) -> Array:
	var z: float = ZOOM_WIN
	var h: float = BASE.y / z
	var c: Vector2 = Vector2(pw.x, minf(BASE.y - h * 0.5, pw.y + 8.0 - h * 0.5))
	return [z, clamp_center(c, z)]


## 3D arenas (--arena3d) may show geometry beyond the BK: `extra_x` widens the lateral pan limit and
## `min_zoom` < 1 allows a wide frame. Defaults (0 / 1) keep the 2D behaviour exactly.
static var extra_x: float = 0.0
static var min_zoom: float = 1.0
## Half the visible width in logical px at zoom 1 once the 3D arena fills the whole window
## (160 = the 320 frame; 355 at 32:9). Only used while extra_x > 0.
static var win_half_x: float = 160.0


## Keeps the visible rect (BASE / z around c; the whole window with a 3D arena) inside the BK
## (plus `extra_x` laterally: the 3D arena's lateral content).
static func clamp_center(c: Vector2, z: float) -> Vector2:
	var half: Vector2 = BASE * 0.5 / maxf(z, min_zoom)
	var hx: float = (maxf(win_half_x, BASE.x * 0.5) if extra_x > 0.0 else BASE.x * 0.5) / maxf(z, min_zoom)
	return Vector2(_clamp_axis(c.x, hx - extra_x, BASE.x - hx + extra_x), _clamp_axis(c.y, half.y, BASE.y - half.y))


static func _clamp_axis(v: float, lo: float, hi: float) -> float:
	return (lo + hi) * 0.5 if lo > hi else clampf(v, lo, hi)


static func visible_rect(c: Vector2, z: float) -> Rect2:
	var sz: Vector2 = BASE / maxf(z, min_zoom)
	return Rect2(c - sz * 0.5, sz)


## Critically damped smoothing (SmoothDamp, no overshoot) with a speed cap; returns [value, velocity].
static func smooth_damp(cur: float, target: float, vel: float, smooth_time: float, max_speed: float, dt: float) -> Array:
	var st: float = maxf(0.0001, smooth_time)
	var omega: float = 2.0 / st
	var x: float = omega * dt
	var e: float = 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var max_change: float = max_speed * st
	var change: float = clampf(cur - target, -max_change, max_change)
	var t2: float = cur - change
	var temp: float = (vel + omega * change) * dt
	vel = (vel - omega * temp) * e
	var out: float = t2 + (change + temp) * e
	if (target - cur > 0.0) == (out > target): # never overshoot
		out = target
		vel = 0.0
	return [out, vel]


## Advances toward the target. winner < 0 = fight framing; enabled false eases back to 1.
## speed: gameplay/camera_speed index.
func step(delta: float, p1: Vector2, p2: Vector2, winner: int, enabled: bool, speed: int = 0) -> void:
	var st: float = SMOOTH_TIMES[clampi(speed, 0, SMOOTH_TIMES.size() - 1)]
	var tz: float = 1.0
	var tc: Vector2 = BASE * 0.5
	if enabled and winner >= 0:
		var wf: Array = win_frame(p1 if winner == 0 else p2)
		tz = wf[0]
		tc = wf[1]
		st = WIN_TIME
		_ref_d = -1.0
	elif enabled:
		# jumps/knockback: small heights are ignored, so hops don't move the camera
		var f1: Vector2 = Vector2(p1.x, p1.y if p1.y < 190.0 - JUMP_IGNORE else 190.0)
		var f2: Vector2 = Vector2(p2.x, p2.y if p2.y < 190.0 - JUMP_IGNORE else 190.0)
		var d: float = absf(f1.x - f2.x)
		var mx: float = (f1.x + f2.x) * 0.5
		var high: bool = minf(f1.y, f2.y) < 190.0 - JUMP_IGNORE
		if _ref_d < 0.0 or absf(d - _ref_d) > DEAD_ZONE or absf(mx - _ref_mx) > DEAD_ZONE or high:
			_ref_d = d
			_ref_mx = mx
			_tz = target_zoom(f1, f2)
			_tc = target_center(f1, f2, _tz)
		tz = _tz
		tc = _tc
	else:
		_ref_d = -1.0
	var rz: Array = smooth_damp(zoom, tz, _zv, st, MAX_ZOOM_SPEED, delta)
	zoom = rz[0]
	_zv = rz[1]
	var rx: Array = smooth_damp(center.x, tc.x, _cv.x, st, MAX_PAN_SPEED, delta)
	var ry: Array = smooth_damp(center.y, tc.y, _cv.y, st, MAX_PAN_SPEED, delta)
	_cv = Vector2(rx[1], ry[1])
	center = clamp_center(Vector2(rx[0], ry[0]), zoom)
	if winner < 0 and hard_framing:
		enforce(p1, p2)


## HAR box (feet position p) in world logical px.
static func har_box(p: Vector2) -> Rect2:
	return Rect2(p.x - HAR_HALF_W, p.y - HAR_H, HAR_HALF_W * 2.0, HAR_H)


## Safe area (world px) of the frame (c, z): window minus margins and HUD.
static func safe_rect(c: Vector2, z: float) -> Rect2:
	var zz: float = maxf(z, min_zoom)
	var hw: float = (maxf(win_half_x, BASE.x * 0.5) if extra_x > 0.0 else BASE.x * 0.5) / zz
	var hh: float = BASE.y * 0.5 / zz
	var x0: float = c.x - hw + 2.0 * hw * SAFE_X
	var x1: float = c.x + hw - 2.0 * hw * SAFE_X
	var y0: float = c.y - hh + HUD_TOP / zz
	var y1: float = c.y + hh - SAFE_BOTTOM / zz
	return Rect2(x0, y0, x1 - x0, y1 - y0)


## Centre nearest to `c` that puts every box in the safe area at zoom z (null-free: the midpoint
## when the boxes do not fit), then limited by the arena clamp. Returns [centre, fits].
static func _fit_center(c: Vector2, z: float, boxes: Array) -> Array:
	var s0: Rect2 = safe_rect(Vector2.ZERO, z) # offsets relative to the centre
	var lo: Vector2 = Vector2(-INF, -INF)
	var hi: Vector2 = Vector2(INF, INF)
	for b: Rect2 in boxes:
		lo.x = maxf(lo.x, b.end.x - s0.end.x)
		hi.x = minf(hi.x, b.position.x - s0.position.x)
		lo.y = maxf(lo.y, b.end.y - s0.end.y)
		hi.y = minf(hi.y, b.position.y - s0.position.y)
	var cc: Vector2 = Vector2(_clamp_axis(c.x, lo.x, hi.x), _clamp_axis(c.y, lo.y, hi.y))
	cc = clamp_center(cc, z)
	var r: Rect2 = safe_rect(cc, z).grow(0.01)
	var ok: bool = true
	for b: Rect2 in boxes:
		ok = ok and r.encloses(b)
	return [cc, ok]


## Applies the hard constraint to the current frame: the largest zoom <= current that fits the
## boxes (both HARs, else the local ones), centre moved the minimum needed.
func enforce(p1: Vector2, p2: Vector2) -> void:
	var all: Array = [har_box(p1), har_box(p2)]
	var mine: Array = []
	for i: int in 2:
		if locals[i]:
			mine.append(all[i])
	var lowest: float = minf(min_zoom, HARD_MIN_ZOOM) if min_zoom < 1.0 else 1.0
	for boxes: Array in [all, mine]:
		if boxes.is_empty():
			continue
		var z: float = zoom
		while true:
			var r: Array = _fit_center(center, z, boxes)
			if r[1]:
				zoom = z
				center = r[0]
				return
			if z <= lowest + 0.0001:
				break
			z = maxf(lowest, z - 0.01)
	# nothing fits: best effort on the local HARs at the widest allowed frame
	zoom = lowest if not mine.is_empty() else zoom
	if not mine.is_empty():
		center = _fit_center(center, zoom, mine)[0]


func reset() -> void:
	zoom = 1.0
	center = BASE * 0.5
	_zv = 0.0
	_cv = Vector2.ZERO
	_ref_d = -1.0


## Logical -> logical transform: visible rect mapped onto the full 320x200 box.
func transform() -> Transform2D:
	return transform_for(center, zoom)


static func transform_for(c: Vector2, z: float) -> Transform2D:
	var r: Rect2 = visible_rect(clamp_center(c, z), z)
	return Transform2D(0.0, Vector2(z, z), 0.0, -r.position * z)
