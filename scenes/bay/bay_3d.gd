## 3D repair / hangar bay (docs/design/BAY_3D.md): diagonal green striped back wall and floor, two railings with posts,
## gantry, crane, cables and tool carts from primitives, cool green fill + warm key. Logical frame 320x200 (1 px = 0.05 m)
## looks down -z through an orthographic camera (BayView3D), so the original bay picture's screen positions are kept:
## world x = (px - 160) * PX, y = (100 - py) * PX. The robot stands at z = 0, IN FRONT of both railings (z = RAIL_Z).
extends Node3D

const PX: float = 0.05
## Colours measured from the original bay picture as the game shows it (docs/design/BAY_3D.md).
## Wall/floor base colours come per logical row from data/bay/bay_region_colours.json (measured on the 2D bay as the game
## shows it, i.e. AFTER its holo tint + scanlines: the 3D bay is drawn untinted, so nothing is tinted twice).
const TABLE: String = "res://data/bay/bay_region_colours.json"
const C_STRIPE_ADD: Color = Color(0.027, 0.094, 0.024) # soft green stripe crest added in the middle of the wall (dim)
const C_RAIL: Color = Color(0.17, 0.17, 0.17)
const WALL_Z: float = -6.0
const RAIL_Z: float = -1.6
const RAIL_LOGICAL_Y: Array[float] = [73.0, 110.5] # bar rows in the HD layout's 320x200 frame (screen 265 / 397 px at 1280x720)
const RAIL_POST_STEP: float = 7.4 # logical px between posts (26 px on a 1280x720 screen, measured on the original)
const RAIL_POST_H: float = 5.7 # logical px the posts hang below the bar
const FLOOR_ROW: int = 121 # first floor row of the picture (screen y 445 at 1280x720)
const BAY_RECT: Rect2 = Rect2(0, 0, 151, 148) # the bay picture inside the 320x200 frame
const TEX_SCALE: int = 2 # backdrop texels per logical px
const STRIPE_CX: float = 86.0 # chevron centre (logical x)
const STRIPE_SLOPE: float = 0.4 # rows per column of the diagonal stripes
const STRIPE_PERIOD: float = 27.0 # rows between stripes

var parts: Array[Node3D] = []
## Wall, floor, gantry and carts live under this node: the 2D bay PICTURE is drawn by the HD screen with the "cover" map
## (4 px per picture px) while the robot, rails and crew use the HoloLayout map (about 3.5 px), so the picture is
## scaled/offset to land on the same screen area as the 2D bay (BayView3D.set_backdrop_map).
var backdrop: Node3D
var _into: Node3D = null


static func wx(px: float) -> float:
	return (px - 160.0) * PX


static func wy(py: float) -> float:
	return (100.0 - py) * PX


func _ready() -> void:
	build()


## Maps the bay picture (BK px) to the 3D logical frame: logical = origin + scale * picture px.
func set_backdrop_map(origin: Vector2, scale: float) -> void:
	if backdrop == null:
		return
	backdrop.scale = Vector3.ONE * scale
	backdrop.position = Vector3((origin.x + 160.0 * scale - 160.0) * PX, (100.0 - origin.y - 100.0 * scale) * PX, 0.0)


func _unshaded(c: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _mat(c: Color, emit: float = 0.0, rough: float = 0.9) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c * Color(0.4, 0.4, 0.4, 1.0) if c != Color.WHITE and c != Color.BLACK else c # props sit in the dark bay
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m


static func load_table() -> Dictionary:
	var f: FileAccess = FileAccess.open(TABLE, FileAccess.READ)
	if f == null:
		return {}
	var d: Variant = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


## Wall + floor picture: per-row base colour measured on the original (left/right columns blended), darker in the middle,
## with soft diagonal chevron stripes added there. Pure data + maths, no original pixels.
static func backdrop_image(table: Dictionary) -> Image:
	var w: int = int(BAY_RECT.size.x) * TEX_SCALE
	var h: int = int(BAY_RECT.size.y) * TEX_SCALE
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGB8)
	var rl: Array = table.get("rows_l", [])
	var rr: Array = table.get("rows_r", [])
	for y: int in h:
		var r: int = clampi(y / TEX_SCALE, 0, 147)
		var cl: Color = Color(rl[r]) if r < rl.size() else Color(0.02, 0.08, 0.05)
		var cr: Color = Color(rr[r]) if r < rr.size() else cl
		var yl: float = (float(y) + 0.5) / TEX_SCALE
		for x: int in w:
			var xl: float = (float(x) + 0.5) / TEX_SCALE
			var base: Color = cl.lerp(cr, clampf(xl / BAY_RECT.size.x, 0.0, 1.0))
			var e: float = minf(xl, BAY_RECT.size.x - xl)
			var c: float = smoothstep(10.0, 40.0, e)
			var t: float = fposmod((yl - STRIPE_SLOPE * absf(xl - STRIPE_CX)) / STRIPE_PERIOD, 1.0)
			var band: float = smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.42, 0.6, t)) # soft edges
			var fl: bool = r >= FLOOR_ROW # the floor keeps more of its light and has stronger stripes than the wall
			var col: Color = base * (1.0 - (0.2 if fl else 0.45) * c) + C_STRIPE_ADD * (band * c * (2.6 if fl else 1.0))
			img.set_pixel(x, y, Color(col.r, col.g, col.b))
	return img


## Faint horizontal floor lines (spacing grows towards the viewer), transparent elsewhere.
static func floor_lines_image() -> Image:
	var w: int = int(BAY_RECT.size.x) * TEX_SCALE
	var h: int = (int(BAY_RECT.size.y) - FLOOR_ROW) * TEX_SCALE
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var yy: float = 0.0
	var step: float = 1.5
	while yy < float(h):
		for x: int in w:
			img.set_pixel(x, int(yy), Color(0.06, 0.45, 0.25, 0.07))
		yy += step
		step *= 1.22
	return img


func _box(name: String, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = name
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	(_into if _into != null else self).add_child(mi)
	parts.append(mi)
	return mi


func _cyl(name: String, pos: Vector3, r: float, h: float, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = name
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 8
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	(_into if _into != null else self).add_child(mi)
	parts.append(mi)
	return mi


func build() -> void:
	var table: Dictionary = load_table()
	backdrop = Node3D.new()
	backdrop.name = "Backdrop"
	add_child(backdrop)
	_into = backdrop
	var tex: ImageTexture = ImageTexture.create_from_image(backdrop_image(table))
	# back wall (whole picture rect, unshaded: the measured colours ARE the picture)
	var bw: float = BAY_RECT.size.x * PX
	var bh: float = BAY_RECT.size.y * PX
	var wall: MeshInstance3D = MeshInstance3D.new()
	wall.name = "Wall"
	var wq: QuadMesh = QuadMesh.new()
	wq.size = Vector2(bw, bh)
	wall.mesh = wq
	wall.material_override = _unshaded(Color.WHITE)
	wall.position = Vector3(wx(BAY_RECT.get_center().x), wy(BAY_RECT.get_center().y), WALL_Z)
	backdrop.add_child(wall)
	parts.append(wall)
	(wall.material_override as StandardMaterial3D).albedo_texture = tex
	(wall.material_override as StandardMaterial3D).texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	# floor: faint perspective lines over the floor rows of the picture, in front of the wall
	var fh: float = (BAY_RECT.size.y - float(FLOOR_ROW)) * PX
	var floor_mi: MeshInstance3D = MeshInstance3D.new()
	floor_mi.name = "Floor"
	var fq: QuadMesh = QuadMesh.new()
	fq.size = Vector2(bw, fh)
	floor_mi.mesh = fq
	var fm: StandardMaterial3D = _unshaded(Color.WHITE)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.albedo_texture = ImageTexture.create_from_image(floor_lines_image())
	fm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	floor_mi.material_override = fm
	floor_mi.position = Vector3(wx(BAY_RECT.get_center().x), wy(float(FLOOR_ROW) + (BAY_RECT.size.y - float(FLOOR_ROW)) * 0.5), WALL_Z + 0.15)
	backdrop.add_child(floor_mi)
	parts.append(floor_mi)
	_into = self
	# two thin dark railings: one bar + short posts every 6.5 px, behind the robot
	var rail_mat: StandardMaterial3D = _unshaded(C_RAIL)
	for i: int in RAIL_LOGICAL_Y.size():
		var ry: float = wy(RAIL_LOGICAL_Y[i])
		var x0: float = 2.5
		var x1: float = 151.0
		var len: float = (x1 - x0) * PX
		_box("Rail%d_Top" % i, Vector3(wx((x0 + x1) * 0.5), ry, RAIL_Z), Vector3(len, 0.045, 0.05), rail_mat)
		_box("Rail%d_Mid" % i, Vector3(wx((x0 + x1) * 0.5), ry - RAIL_POST_H * PX, RAIL_Z), Vector3(len, 0.012, 0.03), rail_mat)
		var px: float = x0 + 1.5
		while px <= x1:
			_box("Rail%d_Post" % i, Vector3(wx(px), ry - RAIL_POST_H * PX * 0.5, RAIL_Z), Vector3(0.09, RAIL_POST_H * PX, 0.05), rail_mat)
			px += RAIL_POST_STEP
	# gantry: only a faint dark silhouette far behind (a few units darker than the wall, no hard frame)
	_into = backdrop
	var steel: StandardMaterial3D = _unshaded(Color(0.004, 0.02, 0.012))
	steel.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steel.albedo_color.a = 0.4
	var gz: float = WALL_Z + 0.4
	_box("GantryBeam", Vector3(wx(75), wy(6), gz), Vector3(8.0, 0.35, 0.1), steel)
	_box("GantryColL", Vector3(wx(17), wy(75), gz), Vector3(0.35, 8.0, 0.1), steel)
	_box("GantryColR", Vector3(wx(139), wy(75), gz), Vector3(0.35, 8.0, 0.1), steel)
	_box("CraneTrolley", Vector3(wx(110), wy(11), gz), Vector3(0.9, 0.35, 0.1), steel)
	_cyl("CraneCable", Vector3(wx(110), wy(26), gz), 0.03, 2.6, steel)
	_box("CraneHook", Vector3(wx(110), wy(40), gz), Vector3(0.25, 0.3, 0.1), steel)
	for cxp: float in [30.0, 52.0, 128.0]:
		_cyl("Cable", Vector3(wx(cxp), wy(30), gz + 0.05), 0.025, 4.6, steel)
	_into = backdrop
	# tool carts on the floor, behind the robot's feet
	var cart_mat: StandardMaterial3D = _unshaded(Color(0.015, 0.05, 0.03, 0.35))
	cart_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for cp: float in [18.0, 135.0]:
		_box("ToolCart", Vector3(wx(cp), wy(140), -3.0), Vector3(1.0, 0.7, 0.6), cart_mat)
		_cyl("CartWheelA", Vector3(wx(cp) - 0.35, wy(146), -3.0), 0.08, 0.1, _unshaded(Color.BLACK), Vector3(0, 0, 90))
		_cyl("CartWheelB", Vector3(wx(cp) + 0.35, wy(146), -3.0), 0.08, 0.1, _unshaded(Color.BLACK), Vector3(0, 0, 90))
	_into = self
	# lights: warm key from the upper left front, cool green fill from the right, green glow behind the robot
	var key: DirectionalLight3D = DirectionalLight3D.new()
	key.name = "WarmKey"
	key.light_color = Color(1.0, 0.86, 0.66)
	key.light_energy = 0.55
	key.rotation_degrees = Vector3(-35, 30, 0)
	add_child(key)
	var fill: OmniLight3D = OmniLight3D.new()
	fill.name = "CoolFill"
	fill.light_color = Color(0.3, 1.0, 0.55)
	fill.light_energy = 0.12
	fill.omni_range = 18.0
	fill.position = Vector3(2.0, 1.0, 4.0)
	add_child(fill)


## Every geometry part of the bay (tests: none may be hidden).
func geometry() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n: Node in find_children("*", "MeshInstance3D", true, false):
		out.append(n as MeshInstance3D)
	return out
