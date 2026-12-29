extends Control
## Clipped chart; every layer and picking share the navigation projection.
const STARS = preload("res://assets/campaign/milky.webp")
const SHIP = preload("res://assets/campaign/ship.png")
const H = preload("res://src/presentation/holo_ui.gd")
const DANGER = Color("ff674e")
const RADII = {"earth": 39, "luna": 17, "jupiter": 61, "ganymede": 24, "iolo": 8}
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


func pick(point: Vector2) -> String:
	var best := INF
	var id := ""
	for body: Dictionary in data.locations:
		var d := point.distance_to(project(body.pos))
		if labels.has(body.id) and labels[body.id].has_point(point):
			return body.id
		if d < best and d < (RADII.get(body.id, 15) + 14) * unit:
			best = d
			id = body.id
	return id


# Small shaded chart symbols, generated once, not astronomical surface maps.
func _sphere(id: String) -> Texture2D:
	if bodies.has(id):
		return bodies[id]
	var img := Image.create(144, 144, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.047
	var light := Vector3(0.52, -0.75, 0.42).normalized()
	for y in 144:
		for x in 144:
			var p := (Vector2(x, y) - Vector2(71.5, 71.5)) / 72
			if p.length_squared() >= 1: continue
			var n := Vector3(p.x, p.y, sqrt(1 - p.length_squared()))
			var v := noise.get_noise_3d(x, y, n.z * 72)
			var c := Color("9396ac").lerp(Color.WHITE, v)
			if id == "earth":
				c = Color("1b57af") if v < 0.1 else Color("63aa91")
				c = c.lerp(Color.WHITE, smoothstep(0.1, 0.42, noise.get_noise_2d(x * 1.5, y * 3)))
			elif id == "jupiter":
				var belt := sin(33 * (p.y + p.x * 0.14) + 1.6 * v + 2 * n.z)
				c = Color("a14d34").lerp(Color("ffe6c8"), 0.6 + belt * 0.32 + v * 0.4)
			c *= 0.13 + maxf(0, n.dot(light))
			c += Color("7cbfff") * pow(1 - n.z, 3)
			c.a = 1
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	bodies[id] = ImageTexture.create_from_image(img)
	return bodies[id]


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
	for body: Dictionary in data.locations:
		var p := project(body.pos)
		var r: float = RADII.get(body.id, 15) * unit
		if body.id == "iolo":
			draw_rect(Rect2(p - Vector2.ONE * r, Vector2.ONE * 2 * r), H.AMBER, false, 2 * unit)
		else:
			draw_arc(p, r + 8 * unit, 0, TAU, 80, Color(H.GREEN, 0.45), unit, true)
			draw_texture_rect(_sphere(body.id), Rect2(p - Vector2.ONE * r, Vector2.ONE * 2 * r), false)
		var w := clampf(TextFit.text_w(H.font(), body.name.to_upper(), int(16 * unit)) + 20 * unit, 70 * unit, 180 * unit)
		var box := Rect2(p.x - w / 2, p.y + r + 10 * unit, w, 26 * unit)
		if body.id == "iolo" or box.end.y > size.y:
			box.position.y = p.y - r - 36 * unit
		box.position.x = clampf(box.position.x, 0, size.x - w)
		for other: Rect2 in labels.values():
			if box.intersects(other): box.position.y = other.position.y - 29 * unit
		labels[body.id] = box
		draw_rect(box, Color("001812ee"))
		draw_rect(box, H.GREEN_DIM, false)
		H.text(self, box.position + Vector2(0, 19) * unit, body.name.to_upper(), int(16 * unit), H.GREEN, HORIZONTAL_ALIGNMENT_CENTER, w)
	for npc: Dictionary in data.npcs:
		var p := project(npc.pos)
		var col := DANGER if npc.hostile else (H.P2 if npc.faction == "civilian" else H.GREEN)
		var marker := PackedVector2Array()
		for dir in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
			marker.append(p + dir * 6 * unit)
		draw_polyline(marker, col, 2 * unit, true)
	var ship := project(data.orion)
	draw_arc(ship, 32 * unit, 0, TAU, 48, H.AMBER, unit, true)
	draw_set_transform(ship, data.angle, Vector2.ONE * unit)
	draw_texture_rect(SHIP, Rect2(-29, -19, 58, 38), false)
