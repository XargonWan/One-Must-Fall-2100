## 3D repair / hangar bay (docs/design/BAY_3D.md): diagonal green striped back wall and floor, two railings with posts,
## gantry, crane, cables and tool carts from primitives, cool green fill + warm key. Logical frame 320x200 (1 px = 0.05 m)
## looks down -z through an orthographic camera (BayView3D), so the original bay picture's screen positions are kept:
## world x = (px - 160) * PX, y = (100 - py) * PX. The robot stands at z = 0, IN FRONT of both railings (z = RAIL_Z).
extends Node3D

const PX: float = 0.05
## Colours measured from the original bay picture as the game shows it (docs/design/BAY_3D.md).
const C_WALL: Color = Color("03110c")
const C_WALL_DARK: Color = Color("020c08")
const C_STRIPE: Color = Color("1d7743")
const C_STRIPE_WALL: Color = Color("0b2f1d")
const C_FLOOR: Color = Color("051810")
const C_RAIL: Color = Color("1d1d1d")
const C_RAIL_BAND: Color = Color("0f1814")
const WALL_Z: float = -6.0
const RAIL_Z: float = -1.6
const RAIL_LOGICAL_Y: Array[float] = [72.0, 107.0] # bar centre rows in the 320x200 frame (the two rails the robot crosses)
const BAY_RECT: Rect2 = Rect2(0, 0, 151, 148) # the bay picture inside the 320x200 frame

var parts: Array[Node3D] = []


static func wx(px: float) -> float:
	return (px - 160.0) * PX


static func wy(py: float) -> float:
	return (100.0 - py) * PX


func _ready() -> void:
	build()


func _mat(c: Color, emit: float = 0.0, rough: float = 0.9) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c * Color(0.4, 0.4, 0.4, 1.0) if c != Color.WHITE and c != Color.BLACK else c # props sit in the dark bay
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m


static func stripe_texture(dark: Color, light: Color, size: int = 256) -> ImageTexture:
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y: int in size:
		for x: int in size:
			var u: float = fposmod(float(x + y) / float(size) * 2.0, 1.0)
			img.set_pixel(x, y, light if u < 0.42 else dark)
	return ImageTexture.create_from_image(img)


func _box(name: String, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = name
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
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
	add_child(mi)
	parts.append(mi)
	return mi


func build() -> void:
	var tex_w: ImageTexture = stripe_texture(C_WALL, C_STRIPE_WALL)
	var tex_f: ImageTexture = stripe_texture(C_FLOOR, C_STRIPE)
	# back wall (whole frame, so the lateral view of other screens never shows void)
	var bw: float = BAY_RECT.size.x * PX
	var bh: float = BAY_RECT.size.y * PX
	var wall: MeshInstance3D = _box("Wall", Vector3(wx(BAY_RECT.get_center().x), wy(BAY_RECT.get_center().y), WALL_Z), Vector3(bw, bh, 0.2), _mat(Color.WHITE, 0.45))
	var wm: StandardMaterial3D = wall.material_override
	wm.albedo_texture = tex_w
	wm.emission_enabled = false
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.uv1_scale = Vector3(3, 3, 1)
	# floor: a slab under the feet (top at the robot's heel line) running back to the wall
	var floor_mi: MeshInstance3D = MeshInstance3D.new()
	floor_mi.name = "Floor"
	var fq: QuadMesh = QuadMesh.new()
	fq.size = Vector2(bw, 3.2)
	floor_mi.mesh = fq
	floor_mi.material_override = _mat(Color.WHITE, 0.55)
	floor_mi.position = Vector3(wx(BAY_RECT.get_center().x), wy(137.0), -2.0)
	floor_mi.rotation_degrees = Vector3(-68, 0, 0)
	add_child(floor_mi)
	parts.append(floor_mi)
	var fm: StandardMaterial3D = floor_mi.material_override
	fm.albedo_texture = tex_f
	fm.emission_enabled = false
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.uv1_scale = Vector3(3, 1.5, 1)
	# two railings: top bar, mid bar, posts every ~8 px, behind the robot
	var rail_mat: StandardMaterial3D = _mat(C_RAIL, 0.1, 0.6)
	for i: int in RAIL_LOGICAL_Y.size():
		var ry: float = wy(RAIL_LOGICAL_Y[i])
		var x0: float = BAY_RECT.position.x + 4.0
		var x1: float = BAY_RECT.end.x - 4.0
		var len: float = (x1 - x0) * PX
		var cx: float = wx((x0 + x1) * 0.5)
		_box("Rail%d_Top" % i, Vector3(cx, ry + 0.22, RAIL_Z), Vector3(len, 0.06, 0.08), rail_mat)
		_box("Rail%d_Mid" % i, Vector3(cx, ry, RAIL_Z), Vector3(len, 0.04, 0.05), rail_mat)
		var px: float = x0
		while px <= x1:
			_box("Rail%d_Post" % i, Vector3(wx(px), ry - 0.1, RAIL_Z), Vector3(0.07, 0.62, 0.07), rail_mat)
			px += 8.0
	# gantry: overhead beam, two columns, hanging cables, a crane hook and trolley
	var steel: StandardMaterial3D = _mat(Color("101a15"), 0.1, 0.5)
	_box("GantryBeam", Vector3(wx(75), wy(6), WALL_Z + 1.0), Vector3(8.0, 0.35, 0.35), steel)
	_box("GantryColL", Vector3(wx(4), wy(75), WALL_Z + 1.0), Vector3(0.35, 8.0, 0.35), steel)
	_box("GantryColR", Vector3(wx(147), wy(75), WALL_Z + 1.0), Vector3(0.35, 8.0, 0.35), steel)
	_box("CraneTrolley", Vector3(wx(110), wy(11), WALL_Z + 1.0), Vector3(0.9, 0.35, 0.5), _mat(Color("2a2a10"), 0.2))
	_cyl("CraneCable", Vector3(wx(110), wy(26), WALL_Z + 1.0), 0.03, 2.6, _mat(Color("0a0a0a")))
	_box("CraneHook", Vector3(wx(110), wy(40), WALL_Z + 1.0), Vector3(0.25, 0.3, 0.25), _mat(Color("3a3a20"), 0.2))
	for cxp: float in [30.0, 52.0, 128.0]:
		_cyl("Cable", Vector3(wx(cxp), wy(30), WALL_Z + 1.2), 0.025, 4.6, _mat(Color("070707")))
	# tool carts on the floor, behind the robot's feet
	var cart_mat: StandardMaterial3D = _mat(Color("2c3a14"), 0.15)
	for cp: float in [18.0, 135.0]:
		_box("ToolCart", Vector3(wx(cp), wy(140), -3.0), Vector3(1.0, 0.7, 0.6), cart_mat)
		_cyl("CartWheelA", Vector3(wx(cp) - 0.35, wy(146), -3.0), 0.08, 0.1, _mat(Color.BLACK), Vector3(0, 0, 90))
		_cyl("CartWheelB", Vector3(wx(cp) + 0.35, wy(146), -3.0), 0.08, 0.1, _mat(Color.BLACK), Vector3(0, 0, 90))
	# lights: warm key from the upper left front, cool green fill from the right, green glow behind the robot
	var key: DirectionalLight3D = DirectionalLight3D.new()
	key.name = "WarmKey"
	key.light_color = Color(1.0, 0.86, 0.66)
	key.light_energy = 0.9
	key.rotation_degrees = Vector3(-35, 30, 0)
	add_child(key)
	var fill: OmniLight3D = OmniLight3D.new()
	fill.name = "CoolFill"
	fill.light_color = Color(0.3, 1.0, 0.55)
	fill.light_energy = 0.25
	fill.omni_range = 18.0
	fill.position = Vector3(2.0, 1.0, 4.0)
	add_child(fill)


## Every geometry part of the bay (tests: none may be hidden).
func geometry() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n: Node in find_children("*", "MeshInstance3D", true, false):
		out.append(n as MeshInstance3D)
	return out
