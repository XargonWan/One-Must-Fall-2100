## 3D main-menu backdrop: procedural night city (lit windows, blue glowing skyline, rooftop
## crowd silhouettes, string lights) with the menu HAR (MenuHarPreference) standing on a rooftop
## on the LEFT in its victory pose (AF anim 48, pose library), like MAIN.BK. Slow camera drift.
## All geometry/textures are generated here (own assets); Compatibility-renderer friendly.
class_name MenuCity3D
extends Node3D

const VICTORY_ANIM: int = 48
const FRAME_TIME: float = 0.14

var cam: Camera3D
var har: Node3D
var _sk: Skeleton3D
var _rest: Array = []
var _frames: Array = [] # pose dictionaries of the victory animation, in sprite order
var _t: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _mats: Dictionary = {}
var _built: bool = false
static var _shared: MenuCity3D


## Session-wide instance (rebuilt only if the menu HAR preference changed).
static func shared() -> MenuCity3D:
	var pref: Dictionary = MenuHarPreference.current()
	if _shared != null and _shared.pref_key != str(pref):
		_shared.free()
		_shared = null
	if _shared == null:
		_shared = MenuCity3D.new()
		_shared.pref_key = str(pref)
	return _shared


var pref_key: String = ""


func _init() -> void:
	cam = Camera3D.new()
	cam.fov = 50.0
	cam.near = 0.1
	cam.far = 400.0


func _ready() -> void:
	if _built:
		return
	_built = true
	_rng.seed = 2100
	_build_environment()
	_build_city()
	_build_crowd()
	_build_string_lights()
	_build_har()
	add_child(cam)
	var st: Node = SettingsRef.node()
	if st != null:
		st.changed.connect(_apply_settings)
	_apply_settings()
	_process(0.0)


var _env: Environment
var _moon: DirectionalLight3D
## Background detail: nodes shown from MEDIUM (index 1) / HIGH (index 2) up.
var _detail: Array[Array] = [[], [], []]
var _detail_level: int = 2


func _apply_settings() -> void:
	var st: Node = SettingsRef.node()
	if st == null:
		return
	if _env != null:
		st.configure_environment(_env, true)
	if _moon != null:
		st.configure_light(_moon)
	var lvl: int = int(st.get_value("graphics/city_detail"))
	for k: int in _detail.size():
		for n: Node3D in _detail[k]:
			n.visible = lvl >= k


func _tag(level: int, from: int) -> void:
	# tags children added since `from` with a detail level
	for i: int in range(from, get_child_count()):
		var n: Node = get_child(i)
		if n is Node3D:
			_detail[level].append(n)


func _process(delta: float) -> void:
	_t += delta
	var base: Vector3 = Vector3(0.6, 1.9, 11.5)
	cam.position = base + Vector3(sin(_t * 0.07) * 1.6, sin(_t * 0.05) * 0.35, cos(_t * 0.06) * 0.8)
	cam.look_at(Vector3(-1.2 + sin(_t * 0.04) * 0.3, 4.4, -2.0))
	if not _frames.is_empty() and _sk != null:
		var i: int = mini(int(_t / FRAME_TIME), _frames.size() - 1)
		HarView3D.apply_pose(_sk, _rest, _frames[i])


# ---- environment ----------------------------------------------------------------

func _build_environment() -> void:
	var env: Environment = Environment.new()
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.0, 0.0, 0.015)
	sky_mat.sky_horizon_color = Color(0.02, 0.045, 0.15)
	sky_mat.ground_horizon_color = Color(0.02, 0.045, 0.15)
	sky_mat.ground_bottom_color = Color(0.0, 0.0, 0.02)
	sky_mat.sun_angle_max = 0.0
	sky_mat.sky_curve = 0.25
	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.004, 0.006, 0.025)
	# blue skyline glow: additive gradient band behind the far towers
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color(0.1, 0.35, 1.0, 0.0))
	grad.set_color(1, Color(0.12, 0.4, 1.0, 0.55))
	var gt: GradientTexture2D = GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	var band_mat: StandardMaterial3D = StandardMaterial3D.new()
	band_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	band_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	band_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	band_mat.albedo_texture = gt
	band_mat.disable_fog = true
	var band: QuadMesh = QuadMesh.new()
	band.size = Vector2(500, 60)
	var bi: MeshInstance3D = MeshInstance3D.new()
	bi.mesh = band
	bi.material_override = band_mat
	bi.position = Vector3(0, 10, -110)
	add_child(bi)
	sky_mat.sky_curve = 0.25
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.3, 0.6)
	env.ambient_light_energy = 0.15
	env.fog_enabled = true
	env.fog_light_color = Color(0.03, 0.06, 0.18)
	env.fog_sky_affect = 0.0
	env.fog_density = 0.012
	env.glow_enabled = true
	env.glow_intensity = 1.1
	env.glow_bloom = 0.15
	env.glow_hdr_threshold = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we: WorldEnvironment = WorldEnvironment.new()
	_env = env
	we.environment = env
	add_child(we)
	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.light_color = Color(0.45, 0.55, 1.0)
	moon.light_energy = 0.35
	moon.rotation_degrees = Vector3(-35, 30, 0)
	_moon = moon
	add_child(moon)
	# magenta/cyan neon washes on the HAR rooftop
	_omni(Vector3(-8, 3, 3), Color(1.0, 0.2, 0.7), 2.5, 12)
	_omni(Vector3(2, 2, 2), Color(0.2, 0.8, 1.0), 2.0, 12)


func _omni(p: Vector3, c: Color, energy: float, rng: float) -> void:
	var l: OmniLight3D = OmniLight3D.new()
	l.position = p
	l.light_color = c
	l.light_energy = energy
	l.omni_range = rng
	add_child(l)


## Facade texture: dark wall with a grid of windows, `lit` = probability, palette of lit colours.
func _facade_material(key: String, wall: Color, lit: float, cols: Array, energy: float) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var w: int = 128
	var h: int = 128
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGB8)
	img.fill(wall)
	var cw: int = 8 # 16 columns x 16 floors per 32 m tile
	for fy: int in h / cw:
		for fx: int in w / cw:
			if _rng.randf() > lit:
				img.fill_rect(Rect2i(fx * cw + 2, fy * cw + 2, cw - 4, cw - 3), wall.lightened(0.06))
				continue
			var c: Color = cols[_rng.randi() % cols.size()]
			c = c.darkened(_rng.randf() * 0.35)
			img.fill_rect(Rect2i(fx * cw + 2, fy * cw + 2, cw - 4, cw - 3), c)
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = tex
	m.emission_enabled = true
	m.emission_texture = tex
	m.emission_energy_multiplier = energy
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / 40.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 0.9
	_mats[key] = m
	return m


func _flat(c: Color, unshaded: bool = false, emission: float = 0.0) -> StandardMaterial3D:
	var key: String = "%s%s%f" % [c.to_html(), unshaded, emission]
	if _mats.has(key):
		return _mats[key]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emission
	_mats[key] = m
	return m


func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


## Building whose roof is at height `top`, with a dark roof cap and optional neon edge.
func _building(x: float, z: float, w: float, d: float, top: float, mat: Material, neon: Color = Color(0, 0, 0, 0)) -> void:
	var bottom: float = -40.0
	_box(Vector3(w, top - bottom, d), Vector3(x, (top + bottom) * 0.5, z), mat)
	_box(Vector3(w + 0.3, 0.35, d + 0.3), Vector3(x, top + 0.17, z), _flat(Color(0.03, 0.03, 0.05)))
	if neon.a > 0.0:
		_box(Vector3(w + 0.32, 0.06, 0.06), Vector3(x, top + 0.36, z + d * 0.5 + 0.15), _flat(neon, true, 3.0))


func _build_city() -> void:
	var warm: Material = _facade_material("warm", Color(0.07, 0.05, 0.06), 0.45,
			[Color(1.0, 0.8, 0.45), Color(1.0, 0.65, 0.3), Color(0.9, 0.9, 0.7)], 1.6)
	var mixed: Material = _facade_material("mixed", Color(0.05, 0.05, 0.09), 0.4,
			[Color(1.0, 0.8, 0.45), Color(0.3, 0.7, 1.0), Color(0.9, 0.3, 0.8)], 1.6)
	var blue: Material = _facade_material("blue", Color(0.01, 0.015, 0.05), 0.4,
			[Color(0.2, 0.5, 1.0), Color(0.3, 0.7, 1.0), Color(0.5, 0.8, 1.0)], 1.8)
	var dim: Material = _facade_material("dim", Color(0.04, 0.04, 0.07), 0.2,
			[Color(1.0, 0.85, 0.5), Color(0.4, 0.7, 1.0)], 1.2)
	# HAR rooftop (left) and the near rooftops the crowd stands on
	_building(-6.0, -1.0, 10.0, 8.0, 0.0, warm, Color(0.2, 1.0, 0.5))
	_building(4.5, -3.0, 7.0, 6.0, -2.5, mixed, Color(1.0, 0.25, 0.7))
	_building(10.5, 1.0, 6.0, 6.0, -1.5, dim)
	_building(-15.0, 2.0, 7.0, 6.0, -3.0, mixed)
	# mid ring (odd towers only from MEDIUM up)
	for i: int in 18:
		var c0: int = get_child_count()
		var x: float = -40.0 + i * 4.8 + _rng.randf_range(-1.0, 1.0)
		var z: float = _rng.randf_range(-22.0, -14.0)
		_building(x, z, _rng.randf_range(3.0, 5.0), _rng.randf_range(3.0, 5.0), _rng.randf_range(2.0, 12.0),
				[warm, mixed, dim][_rng.randi() % 3])
		if i % 2 == 1:
			_tag(1, c0)
	# far blue skyline
	for i: int in 34:
		var x: float = -90.0 + i * 5.6 + _rng.randf_range(-1.5, 1.5)
		var z: float = _rng.randf_range(-70.0, -45.0)
		_building(x, z, _rng.randf_range(4.0, 7.0), _rng.randf_range(4.0, 7.0), _rng.randf_range(10.0, 42.0), blue)
	# a few towers with glowing blue crowns
	for x: float in [-30.0, 18.0, 46.0]:
		var top: float = _rng.randf_range(40.0, 55.0)
		_building(x, -80.0, 7.0, 7.0, top, blue)
		_box(Vector3(7.4, 0.5, 7.4), Vector3(x, top + 1.0, -80.0), _flat(Color(0.3, 0.7, 1.0), true, 4.0))


# ---- crowd + lights ------------------------------------------------------------

func _person(p: Vector3, scale: float) -> void:
	var black: Material = _flat(Color(0.0, 0.0, 0.01), true)
	var body: CapsuleMesh = CapsuleMesh.new()
	body.radius = 0.24 * scale
	body.height = 1.35 * scale
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = body
	mi.material_override = black
	mi.position = p + Vector3(0, 0.68 * scale, 0)
	add_child(mi)
	var head: SphereMesh = SphereMesh.new()
	head.radius = 0.15 * scale
	head.height = 0.3 * scale
	var hi: MeshInstance3D = MeshInstance3D.new()
	hi.mesh = head
	hi.material_override = black
	hi.position = p + Vector3(_rng.randf_range(-0.04, 0.04), 1.5 * scale, 0)
	add_child(hi)


func _build_crowd() -> void:
	# foreground audience along the bottom edge (silhouettes against the lit facades), MEDIUM+
	var _c0: int = get_child_count()
	for i: int in 26:
		_person(Vector3(-9.0 + i * 0.75 + _rng.randf_range(-0.2, 0.2), _rng.randf_range(-0.7, -0.4),
				_rng.randf_range(6.0, 7.5)), _rng.randf_range(1.0, 1.15))
	_tag(1, _c0)
	# watchers on the neighbouring rooftops (HIGH detail)
	var _c1: int = get_child_count()
	for i: int in 10:
		_person(Vector3(2.0 + i * 0.6 + _rng.randf_range(-0.1, 0.1), -2.5, -1.0 + _rng.randf_range(-0.6, 0.6)), 0.95)
	for i: int in 8:
		_person(Vector3(-17.5 + i * 0.7, -3.0, 4.0 + _rng.randf_range(-0.5, 0.5)), 0.95)
	_tag(2, _c1)
	# floor under the foreground crowd
	_box(Vector3(40, 0.4, 6), Vector3(0, -0.9, 7.0), _flat(Color(0.02, 0.02, 0.03)))


func _build_string_lights() -> void:
	var c0: int = get_child_count()
	var cols: Array[Color] = [Color(1.0, 0.75, 0.3), Color(1.0, 0.3, 0.5), Color(0.3, 0.9, 1.0), Color(0.5, 1.0, 0.4)]
	var bulb: SphereMesh = SphereMesh.new()
	bulb.radius = 0.06
	bulb.height = 0.12
	var runs: Array = [
		[Vector3(-10.8, 2.6, 2.8), Vector3(0.8, 2.4, 2.8)],
		[Vector3(-10.8, 2.6, 2.8), Vector3(-10.8, 2.4, -4.8)],
		[Vector3(0.8, 2.4, 2.8), Vector3(7.5, 0.2, -0.5)],
	]
	var pole_mat: Material = _flat(Color(0.05, 0.05, 0.06))
	for r: Array in runs:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		for e: Vector3 in [a, b]:
			var floor_y: float = 0.0 if e.x < 1.5 else -2.5
			_box(Vector3(0.08, e.y - floor_y, 0.08), Vector3(e.x, (e.y + floor_y) * 0.5, e.z), pole_mat)
		var n: int = int(a.distance_to(b) / 0.45)
		for k: int in n + 1:
			var t: float = float(k) / n
			var p: Vector3 = a.lerp(b, t) - Vector3(0, sin(t * PI) * 0.7, 0)
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = bulb
			mi.material_override = _flat(cols[k % cols.size()], true, 4.0)
			mi.position = p
			add_child(mi)
	_omni(Vector3(-5, 2.0, 2.8), Color(1.0, 0.7, 0.4), 1.2, 6)
	_tag(1, c0) # string lights: MEDIUM+


# ---- HAR ------------------------------------------------------------------------

func _build_har() -> void:
	var pref: Dictionary = MenuHarPreference.current()
	var har_id: int = clampi(int(pref.get("har_id", 0)), 0, MatchSetup.HAR_NAMES.size() - 1)
	var name: String = MatchSetup.HAR_NAMES[har_id].to_lower()
	var path: String = HarView3D.model_path(name)
	if not ResourceLoader.exists(path):
		name = "jaguar"
		path = HarView3D.model_path(name)
	if not ResourceLoader.exists(path):
		return
	var colors: Array = pref.get("colors", [])
	if colors.size() != 3:
		var info: Array = MatchSetup.PILOT_INFO[0]
		colors = [info[3], info[4], info[5]]
	colors = colors.map(func(c: Variant) -> int: return int(c) if int(c) > 16 else posmod(int(c), 16)) # as tournament_run (16 = default)
	var sc: SpriteCache = SpriteCache.new()
	sc.setup(PackedColorArray(), SpriteCache.load_altpal(), [colors, colors])
	har = (load(path) as PackedScene).instantiate()
	add_child(har)
	har.position = Vector3(-4.0, 0.35, 1.5)
	# side-plane (format 1) poses stay ~side-on; 3D libraries use their fitted three-quarter yaw
	var yaw: float = HarView3D.library_yaw(HarView3D.load_library(name))
	har.basis = HarView3D.view_basis(yaw if yaw > 0.0 else 18.0, true).scaled(Vector3.ONE * 1.3)
	var mat: ShaderMaterial = HarView3D.make_material(sc.base_palette, 0)
	for mi: Node in har.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = mat
	var ap: AnimationPlayer = har.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null:
		ap.stop()
	_sk = har.find_child("Skeleton3D", true, false) as Skeleton3D
	_rest = HarView3D.rest_of(_sk)
	var anim: Variant = HarView3D.load_poses(name).get(str(VICTORY_ANIM))
	if anim is Dictionary:
		var ids: Array = (anim as Dictionary).keys()
		ids.sort_custom(func(a: String, b: String) -> bool: return int(a) < int(b))
		for k: String in ids:
			_frames.append(anim[k])
