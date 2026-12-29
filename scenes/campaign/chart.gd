extends Control
## Clipped chart; every layer and picking share the navigation projection.
const STARS = preload("res://assets/campaign/milky.webp")
const SHIP = preload("res://assets/campaign/ship.png")
const H = preload("res://src/presentation/holo_ui.gd")
const DANGER = Color("ff674e")
const GLOBE = preload("res://scenes/campaign/globe.gdshader")
# Compressed radii, surface palette, turns/sec (compressed days), axial tilt.
const STYLE = {
	"sun": [59, "ff7912", "fff699", 0.008, 7],
	"mercury": [14, "655750", "ddcfc0", 0.005, 0],
	"venus": [21, "bf712b", "fff0ae", -0.003, -3],
	"earth": [22, "1953ae", "63aa81", 0.024, 23],
	"luna": [12, "565666", "dfdfef", 0.007, 6],
	"mars": [17, "792712", "ffac79", 0.023, 25],
	"jupiter": [46, "964127", "fff0d4", 0.046, 3],
	"ganymede": [15, "63534b", "decfc0", 0.013, 0],
	"saturn": [41, "b48252", "fff4c9", 0.042, -27],
	"uranus": [32, "4098ae", "c0ffff", -0.032, 82],
	"neptune": [31, "123490", "8ebcff", 0.034, 28],
	"iolo": [8],
}
var focus_id := ""
var overlay := Node2D.new()
var terrain := NoiseTexture2D.new()
var data: Dictionary
var zoom := 1.0
var pan := Vector2.ZERO
var unit := 1.0
var bodies: Dictionary
var labels: Dictionary


func project(point: Vector2) -> Vector2:
	return size * 0.5 + ((point - Vector2.ONE * 0.5) * zoom + pan) * (size - Vector2(146, 134) * unit)


func adjust(factor: float, point: Vector2, drag := Vector2.ZERO) -> void:
	var before := zoom
	zoom = clampf(zoom * factor, 1, 4)
	var span := (size - Vector2(146, 134) * unit).max(Vector2.ONE)
	pan += drag / span + ((point - size * 0.5) / span - pan) * (1 - zoom / before)
	var bound := Vector2.ONE * (zoom - 1) * 0.5
	pan = pan.clamp(-bound, bound)
	queue_redraw()


func _ready() -> void:
	terrain.width = 256
	terrain.height = 128
	terrain.seamless = true
	terrain.noise = FastNoiseLite.new()
	terrain.noise.frequency = 0.055
	add_child(overlay)
	overlay.draw.connect(_markers)


func _radius(id: String) -> float:
	return STYLE.get(id, STYLE.luna)[0] * unit


func _ship() -> Vector2:
	var p := project(data.orion)
	for body: Dictionary in data.locations:
		if data.orion.is_equal_approx(body.pos):
			var dir := Vector2.LEFT if body.pos.x > 0.5 else Vector2.RIGHT
			return p + dir * (_radius(body.id) + 43 * unit)
	return p


func pick(point: Vector2) -> String:
	if data.is_empty() or not Rect2(Vector2.ZERO, size).has_point(point): return ""
	if point.distance_to(_ship()) <= 32 * unit: return "orion"
	var best := INF
	var id := ""
	for i in data.npcs.size():
		var d := point.distance_to(project(data.npcs[i].pos))
		if d < best and d <= 12 * unit:
			best = d
			id = "npc:%d" % i
	if not id.is_empty(): return id
	for body: Dictionary in data.locations:
		if labels.has(body.id) and labels[body.id].has_point(point): return body.id
		var delta := point - project(body.pos)
		var r := _radius(body.id)
		if body.id == "saturn":
			var q := delta.rotated(-deg_to_rad(STYLE.saturn[4])) / Vector2(1, 0.32)
			if q.length() <= 2.08 * r and q.length() >= 1.25 * r: return body.id
		if delta.length() < best and delta.length() <= r + 10 * unit:
			best = delta.length()
			id = body.id
	return id


func _sphere(id: String) -> ColorRect:
	if bodies.has(id): return bodies[id]
	var style: Array = STYLE.get(id, STYLE.luna)
	var mat := ShaderMaterial.new()
	mat.shader = GLOBE
	mat.set_shader_parameter("terrain", terrain)
	mat.set_shader_parameter("low", Color(style[1]))
	mat.set_shader_parameter("high", Color(style[2]))
	mat.set_shader_parameter("spin", style[3])
	mat.set_shader_parameter("tilt", deg_to_rad(style[4]))
	mat.set_shader_parameter("bands", id in ["jupiter", "saturn", "uranus", "neptune", "venus"])
	for flag in ["sun", "earth", "rings"]:
		mat.set_shader_parameter(flag, id == ("saturn" if flag == "rings" else flag))
	var globe := ColorRect.new()
	globe.mouse_filter = MOUSE_FILTER_IGNORE
	globe.material = mat
	add_child(globe)
	move_child(globe, 0)
	bodies[id] = globe
	return globe


func _draw() -> void:
	if data.is_empty(): return
	var side := maxf(size.x, size.y)
	draw_texture_rect(STARS, Rect2((size - Vector2.ONE * side) / 2, Vector2.ONE * side), false, Color(0.72, 0.79, 0.9))
	for route: Dictionary in data.routes:
		var pts := PackedVector2Array()
		for v: Vector2 in route.points: pts.append(project(v))
		if pts.size() < 2: continue
		if route.selected:
			MenuHud.glow_line(self, pts, H.GREEN, 2 * unit)
		else:
			draw_polyline(pts, Color(H.P2, 0.57), unit, true)
	labels.clear()
	var occupied: Array[Rect2] = [Rect2(size - Vector2(150, 170) * unit, Vector2(150, 170) * unit),
		Rect2(_ship() - Vector2.ONE * 32 * unit, Vector2.ONE * 64 * unit)]
	for body: Dictionary in data.locations:
		var p := project(body.pos)
		var r := _radius(body.id)
		var bounds := Rect2(p - Vector2.ONE * r, Vector2.ONE * 2 * r)
		occupied.append(bounds.grow(6 * unit))
		if body.id == "iolo":
			draw_rect(bounds, H.AMBER, false, 2 * unit)
		else:
			var globe := _sphere(body.id)
			globe.size = bounds.size * (2.2 if body.id == "saturn" else 1.08)
			globe.position = p - globe.size / 2
			draw_arc(p, r + 6 * unit, 0, TAU, 80, Color(H.GREEN, 0.35), unit, true)
	for body: Dictionary in data.locations:
		var p := project(body.pos)
		if not Rect2(Vector2.ZERO, size).has_point(p): continue
		var r := _radius(body.id)
		var w := clampf(TextFit.text_w(H.font(), body.name.to_upper(), int(16 * unit)) + 20 * unit, 70 * unit, 180 * unit)
		var box := Rect2(0, 0, w, 26 * unit)
		var first := Vector2.UP if body.id == "iolo" else Vector2.DOWN
		for dir: Vector2 in [first, -first, Vector2.RIGHT, Vector2.LEFT]:
			box.position = p + dir * (box.size / 2 + Vector2.ONE * (r + 10 * unit)) - box.size / 2
			if box.position.y < 65 * unit or box.end.y > size.y - 48 * unit: continue
			if box.position.x < 0 or box.end.x > size.x: continue
			if occupied.any(func(other: Rect2) -> bool: return box.intersects(other)): continue
			labels[body.id] = box
			occupied.append(box)
			break
	overlay.queue_redraw()


func _focus(p: Vector2, radius: float) -> void:
	for i in 4:
		var a := i * PI / 2.0
		overlay.draw_arc(p, radius + 6 * unit, a - 0.48, a + 0.48, 20, H.AMBER, 3 * unit, true)


func _markers() -> void:
	if data.is_empty(): return
	for body: Dictionary in data.locations:
		var focused: bool = focus_id == body.id
		if focused: _focus(project(body.pos), _radius(body.id))
		if not labels.has(body.id): continue
		var box: Rect2 = labels[body.id]
		overlay.draw_rect(box, Color("001812ee"))
		overlay.draw_rect(box, H.AMBER if focused else H.GREEN_DIM, false)
		H.text(overlay, box.position + Vector2(0, 19) * unit, body.name.to_upper(), int(16 * unit), H.AMBER if focused else H.GREEN, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
	for i in data.npcs.size():
		var npc: Dictionary = data.npcs[i]
		var p := project(npc.pos)
		if focus_id == "npc:%d" % i: _focus(p, 6 * unit)
		var col := DANGER if npc.hostile else (H.P2 if npc.faction == "civilian" else H.GREEN)
		var marker := PackedVector2Array()
		for dir in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
			marker.append(p + dir * 6 * unit)
		overlay.draw_polyline(marker, col, 2 * unit, true)
	var ship := _ship()
	if focus_id == "orion": _focus(ship, 32 * unit)
	overlay.draw_arc(ship, 32 * unit, 0, TAU, 48, H.AMBER, unit, true)
	overlay.draw_set_transform(ship, data.angle, Vector2.ONE * unit)
	overlay.draw_texture_rect(SHIP, Rect2(-29, -19, 58, 38), false)