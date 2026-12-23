## Procedural lightning bolts (own effect, inspired by the OMF:2097 title screen's electric strikes):
## jagged midpoint-displaced polylines with random branches, drawn as layered glow + white core.
## Pure presentation: uses its own RandomNumberGenerator, never the sim RNG.
class_name LightningFx
extends RefCounted

const GLOW: Color = Color(0.35, 1.0, 0.6)
const CORE: Color = Color(0.92, 1.0, 0.95)


## One bolt: {"main": PackedVector2Array, "branches": Array[PackedVector2Array]}.
static func make_bolt(rng: RandomNumberGenerator, a: Vector2, b: Vector2, jag: float = 0.22, depth: int = 6,
		branch_chance: float = 0.35) -> Dictionary:
	var main: PackedVector2Array = _displace(rng, a, b, jag, depth)
	var branches: Array[PackedVector2Array] = []
	var len: float = a.distance_to(b)
	for i: int in range(2, main.size() - 2):
		if rng.randf() < branch_chance * 0.25:
			var p: Vector2 = main[i]
			var dir: Vector2 = (main[i + 1] - p).normalized().rotated(rng.randf_range(-0.9, 0.9))
			var end: Vector2 = p + dir * len * rng.randf_range(0.12, 0.3)
			branches.append(_displace(rng, p, end, jag, maxi(2, depth - 2)))
	return {"main": main, "branches": branches}


static func _displace(rng: RandomNumberGenerator, a: Vector2, b: Vector2, jag: float, depth: int) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array([a, b])
	var amp: float = a.distance_to(b) * jag
	for _d: int in depth:
		var np: PackedVector2Array = PackedVector2Array()
		for i: int in pts.size() - 1:
			var p: Vector2 = pts[i]
			var q: Vector2 = pts[i + 1]
			var n: Vector2 = (q - p).orthogonal().normalized()
			np.append(p)
			np.append((p + q) * 0.5 + n * rng.randf_range(-amp, amp))
		np.append(pts[pts.size() - 1])
		pts = np
		amp *= 0.5
	return pts


## Draw a bolt with glow; `alpha` fades it, `w` = core width in px.
static func draw_bolt(ci: CanvasItem, bolt: Dictionary, alpha: float, w: float) -> void:
	if alpha <= 0.01:
		return
	var lines: Array = [[bolt["main"], 1.0]]
	for br: PackedVector2Array in bolt["branches"]:
		lines.append([br, 0.55])
	for l: Array in lines:
		var pts: PackedVector2Array = l[0]
		var k: float = l[1]
		ci.draw_polyline(pts, Color(GLOW, 0.10 * alpha), w * 9.0 * k, true)
		ci.draw_polyline(pts, Color(GLOW, 0.22 * alpha), w * 4.0 * k, true)
		ci.draw_polyline(pts, Color(GLOW, 0.65 * alpha), w * 2.0 * k, true)
		ci.draw_polyline(pts, Color(CORE, alpha), maxf(1.0, w * k), true)


## Flicker curve for a strike that began `t` seconds ago (1 = full, 0 = gone); stutters like a real arc.
static func flicker(t: float, dur: float = 0.45) -> float:
	if t < 0.0 or t > dur:
		return 0.0
	var f: float = 1.0 - t / dur
	var stutter: float = 0.55 + 0.45 * absf(sin(t * 95.0)) * (1.0 if fmod(t, 0.09) < 0.06 else 0.3)
	return f * stutter
