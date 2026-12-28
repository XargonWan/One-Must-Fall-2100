## 3D main-menu backdrop: procedural night city (lit windows, blue glowing skyline, rooftop
## crowd silhouettes, string lights) with the menu HAR (MenuHarPreference) standing on a rooftop
## on the LEFT in its victory pose (AF anim 48, pose library), like MAIN.BK. Slow camera drift.
## All geometry/textures are generated here (own assets); Compatibility-renderer friendly.
class_name MenuCity3D
extends Node3D

const VICTORY_ANIM: int = 48
const IDLE_ANIM: int = 11
const FRAME_TIME: float = 0.15
const IDLE_FRAME_TIME: float = 0.12
const IDLE_HOLD: float = 1.0 # idle loop before the HAR strikes the victory pose
const POSE_BLEND: float = 0.3 # idle -> first victory frame blend

var cam: Camera3D
var har: Node3D
var _sk: Skeleton3D
var _rest: Array = []
var _frames: Array = [] # skeleton-space globals of the victory animation frames, in sprite order
var _idle: Array = [] # same for the idle animation
var _seq_t: float = -1.0 # time since start_pose_sequence(); < 0 = waiting (idle loop)
var _idle_t: float = 0.0
var _chest: int = -1
const PHOTOGRAPHERS: Array[int] = [1, 4, 7, 9, 12, 15, 18, 20, 23]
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
		# Regression note: the shared node is detached from the menu on _exit_tree and the static
		# var kept it alive at quit, so its meshes/shaders leaked and the exported (release) engine
		# aborted with 'double free or corruption' while tearing down the GLES3 renderer.
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		if not root.tree_exiting.is_connected(_free_shared):
			root.tree_exiting.connect(_free_shared)
	return _shared


static func _free_shared() -> void:
	if _shared != null and is_instance_valid(_shared):
		_shared.free()
	_shared = null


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
	_build_spotlights()
	_build_drone_pool()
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
	_update_har(delta)
	_update_spots()
	_update_flashes(delta)
	_update_drones(delta)


## Restarts the menu entrance: idle loop for IDLE_HOLD, then the whole victory animation from its first
## frame (joint-by-joint blends), then the last frame is held with a subtle breath. Called by the main
## menu when it opens (after the intro overlay, if shown).
func start_pose_sequence() -> void:
	_seq_t = 0.0


func _sample(frames: Array, t: float, ft: float, loop: bool) -> Array:
	var n: int = frames.size()
	var f: float = t / ft
	if loop:
		f = fmod(f, float(n))
	elif f >= n - 1:
		return frames[n - 1]
	var i: int = int(f)
	return HarView3D.blend_globals(frames[i], frames[(i + 1) % n], f - i, _sk)


func _update_har(delta: float) -> void:
	if _sk == null or (_frames.is_empty() and _idle.is_empty()):
		return
	_idle_t += delta
	var g: Array = []
	var idle_g: Array = _sample(_idle, _idle_t, IDLE_FRAME_TIME, true) if not _idle.is_empty() else []
	if _seq_t >= 0.0:
		_seq_t += delta
	var v: float = _seq_t - IDLE_HOLD
	if _frames.is_empty() or _seq_t < 0.0 or v < 0.0:
		g = idle_g if not idle_g.is_empty() else _frames[0]
	else:
		g = _sample(_frames, v, FRAME_TIME, false)
		if v < POSE_BLEND and not idle_g.is_empty():
			var k: float = smoothstep(0.0, 1.0, v / POSE_BLEND)
			g = HarView3D.blend_globals(idle_g, g, k, _sk)
	HarView3D.set_globals(_sk, g)
	var end: float = FRAME_TIME * (_frames.size() - 1)
	if _chest >= 0 and _seq_t >= 0.0 and v > end:
		# held victory frame: slow breathing on the chest (children follow)
		var amp: float = 0.025 * clampf((v - end) / 0.8, 0.0, 1.0)
		var lp: Transform3D = _sk.get_bone_pose(_chest)
		_sk.set_bone_pose(_chest, Transform3D(lp.basis * Basis(Vector3(0, 0, 1), sin(v * 2.2) * amp), lp.origin))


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
		if i in PHOTOGRAPHERS:
			_photographer(Vector3(-9.0 + i * 0.75, -0.55, 6.6), 1.08)
			continue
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
	var mat: ShaderMaterial = HarView3D.make_material(sc.base_palette, 0, name)
	HarMaterials.prepare(har, name)
	for mi: Node in har.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = mat
	var ap: AnimationPlayer = har.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null:
		ap.stop()
	_sk = har.find_child("Skeleton3D", true, false) as Skeleton3D
	HarSpin.attach(_sk)
	_rest = HarView3D.rest_of(_sk)
	_chest = _sk.find_bone("chest") if _sk != null else -1
	var poses: Dictionary = HarView3D.load_poses(name)
	_frames = _anim_globals(poses.get(str(VICTORY_ANIM)))
	_idle = _anim_globals(poses.get(str(IDLE_ANIM)))


func _anim_globals(anim: Variant) -> Array:
	var out: Array = []
	if not anim is Dictionary or _sk == null:
		return out
	var ids: Array = (anim as Dictionary).keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return int(a) < int(b))
	for k: String in ids:
		out.append(HarView3D.pose_globals(_sk, _rest, anim[k]))
	return out



# ---- photographers, flashes, drones, spotlights ----------------------------------

var _flash_mat: StandardMaterial3D
var _flash_quad: QuadMesh
var _cams: Array = [] # photographer state dictionaries
var _flashes: Array = [] # [MeshInstance3D, age]
var _next_flash: float = 1.5
var _har_flash: OmniLight3D
var _har_flash_e: float = 0.0
var _drones: Array = [] # Dictionary per drone
var _next_drone: float = 4.0
var _dev_drone: bool = "--menu-drone" in OS.get_cmdline_user_args()
var _spots: Array = [] # [pivot Node3D, base target, phase, sky]
var _beam_shader: Shader


func _photographer(p: Vector3, scale: float) -> void:
	# ordinary silhouette; one arm with a smartphone is raised at random moments (_update_flashes)
	_person(p, scale)
	var black: Material = _flat(Color(0.0, 0.0, 0.01), true)
	var side: float = -1.0 if _rng.randf() < 0.5 else 1.0
	var pivot: Node3D = Node3D.new()
	pivot.position = p + Vector3(0.2 * side, 1.25, 0) * scale # shoulder
	add_child(pivot)
	var arm: MeshInstance3D = _box(Vector3(0.09, 0.62, 0.09) * scale, Vector3(0, 0.31, 0) * scale, black)
	remove_child(arm)
	pivot.add_child(arm)
	var phone: MeshInstance3D = _box(Vector3(0.24, 0.15, 0.03) * scale, Vector3(0, 0.66, -0.03) * scale, black)
	remove_child(phone)
	pivot.add_child(phone)
	phone.rotation.z = 0.15 * side # landscape-ish tilt, clearly a flat rectangle
	pivot.visible = false
	_cams.append({"pivot": pivot, "side": side, "t": -1.0, "shot": false, "scale": scale})


const ARM_UP: float = 0.3
const ARM_HOLD: float = 1.1


func _flash_material() -> StandardMaterial3D:
	if _flash_mat != null:
		return _flash_mat
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.add_point(0.18, Color(0.95, 0.97, 1.0, 0.85))
	grad.set_color(grad.get_point_count() - 1, Color(0.8, 0.9, 1.0, 0.0))
	var gt: GradientTexture2D = GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flash_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_flash_mat.albedo_texture = gt
	_flash_mat.albedo_color = Color(2.5, 2.5, 2.5)
	_flash_mat.disable_fog = true
	_flash_mat.no_depth_test = false
	_flash_quad = QuadMesh.new()
	_flash_quad.size = Vector2(1, 1)
	return _flash_mat


## Brief camera flash at `p` (white sprite) plus a small light burst on the HAR.
func _flash(p: Vector3, size: float) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.material_override = _flash_material()
	mi.mesh = _flash_quad
	mi.position = p
	mi.scale = Vector3.ONE * size
	add_child(mi)
	_flashes.append([mi, 0.0, size])
	_har_flash_e = maxf(_har_flash_e, 1.0)


func _update_flashes(delta: float) -> void:
	_next_flash -= delta
	if _next_flash <= 0.0 and not _cams.is_empty():
		_next_flash = _rng.randf_range(0.25, 1.2) # staggered, calm
		var active: int = _cams.filter(func(c: Dictionary) -> bool: return c["t"] >= 0.0).size()
		if active < _rng.randi_range(1, 4):
			var c: Dictionary = _cams[_rng.randi() % _cams.size()]
			if c["t"] < 0.0:
				c["t"] = 0.0
				c["shot"] = false
	for c: Dictionary in _cams:
		if c["t"] < 0.0:
			continue
		c["t"] += delta
		var t: float = c["t"]
		var total: float = ARM_UP * 2.0 + ARM_HOLD
		var pivot: Node3D = c["pivot"]
		if t >= total:
			c["t"] = -1.0
			pivot.visible = false
			continue
		var k: float = smoothstep(0.0, 1.0, minf(t / ARM_UP, (total - t) / ARM_UP))
		pivot.visible = true
		# arm swings from hanging (down beside the body) to raised, phone in front of/above the head
		pivot.rotation = Vector3(lerpf(0.0, -0.35, k), 0.0, lerpf(PI * 0.92, 0.55, k) * float(c["side"]))
		if not c["shot"] and t > ARM_UP + 0.35:
			c["shot"] = true
			var tip: Vector3 = pivot.global_transform * (Vector3(0, 0.66, -0.06) * float(c["scale"]))
			_flash(tip, _rng.randf_range(0.7, 1.0))
	for i: int in range(_flashes.size() - 1, -1, -1):
		var f: Array = _flashes[i]
		f[1] += delta
		var a: float = 1.0 - f[1] / 0.14
		if a <= 0.0:
			(f[0] as Node).queue_free()
			_flashes.remove_at(i)
			continue
		(f[0] as Node3D).scale = Vector3.ONE * float(f[2]) * (0.6 + 0.4 * a)
	if _har_flash != null:
		_har_flash_e = maxf(0.0, _har_flash_e - delta / 0.12)
		_har_flash.light_energy = 3.0 * _har_flash_e
		_har_flash.visible = _har_flash_e > 0.0


func _build_drone_pool() -> void:
	_har_flash = OmniLight3D.new()
	_har_flash.light_color = Color(0.9, 0.95, 1.0)
	_har_flash.omni_range = 7.0
	_har_flash.position = (har.position if har != null else Vector3(-4, 0, 1.5)) + Vector3(1.5, 2.5, 3.0)
	_har_flash.visible = false
	add_child(_har_flash)
	if _dev_drone:
		_next_drone = 0.0


func _make_drone() -> Node3D:
	var d: Node3D = Node3D.new()
	var black: Material = _flat(Color(0.0, 0.0, 0.008), true)
	var body: BoxMesh = BoxMesh.new()
	body.size = Vector3(0.26, 0.09, 0.26)
	var parts: Array = [[body, Vector3.ZERO]]
	for k: int in 4:
		var ang: float = PI * 0.25 + k * PI * 0.5
		var dir: Vector3 = Vector3(cos(ang), 0, sin(ang))
		var arm: BoxMesh = BoxMesh.new()
		arm.size = Vector3(0.36, 0.035, 0.04)
		var am: MeshInstance3D = MeshInstance3D.new()
		am.mesh = arm
		am.material_override = black
		am.position = dir * 0.2
		am.rotation.y = -ang
		d.add_child(am)
		var rotor: CylinderMesh = CylinderMesh.new()
		rotor.top_radius = 0.14
		rotor.bottom_radius = 0.14
		rotor.height = 0.015
		rotor.radial_segments = 12
		parts.append([rotor, dir * 0.36 + Vector3(0, 0.05, 0)])
		var light: SphereMesh = SphereMesh.new()
		light.radius = 0.025
		light.height = 0.05
		light.radial_segments = 6
		light.rings = 3
		var lm: MeshInstance3D = MeshInstance3D.new()
		lm.mesh = light
		lm.material_override = _flat(Color(1.0, 0.1, 0.1) if k < 2 else Color(0.1, 1.0, 0.3), true, 5.0)
		lm.position = dir * 0.36 - Vector3(0, 0.03, 0)
		lm.name = "nav%d" % k
		d.add_child(lm)
	var cam_m: BoxMesh = BoxMesh.new()
	cam_m.size = Vector3(0.1, 0.08, 0.1)
	parts.append([cam_m, Vector3(0, -0.09, 0.05)])
	for pr: Array in parts:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = pr[0]
		mi.material_override = black
		mi.position = pr[1]
		d.add_child(mi)
	d.scale = Vector3.ONE * 1.4
	add_child(d)
	return d


func _spawn_drone(slot: int) -> void:
	var from_left: bool = _rng.randf() < 0.5
	var y: float = _rng.randf_range(4.5, 7.0)
	var z: float = _rng.randf_range(-3.0, 0.0)
	var a: Vector3 = Vector3(-24.0 if from_left else 18.0, y + _rng.randf_range(-1, 1), z)
	var b: Vector3 = Vector3(_rng.randf_range(-1.2, 1.8) + slot * 1.4, _rng.randf_range(3.6, 5.0), _rng.randf_range(0.0, 2.0))
	var c: Vector3 = Vector3(18.0 if from_left else -24.0, y + _rng.randf_range(0.5, 2.5), z - 2.0)
	var node: Node3D = _make_drone()
	node.position = a
	var dr: Dictionary = {"n": node, "a": a, "b": b, "c": c, "t": 0.0, "in": _rng.randf_range(3.5, 5.0),
		"hold": _rng.randf_range(2.5, 4.0), "out": _rng.randf_range(3.5, 5.0), "shot": false, "ph": _rng.randf() * 6.0}
	if _dev_drone:
		dr["t"] = dr["in"] # dev screenshot: already hovering
		dr["hold"] = 1e9
	_drones.append(dr)


func _update_drones(delta: float) -> void:
	_next_drone -= delta
	if _next_drone <= 0.0:
		_next_drone = 1e9 if _dev_drone else _rng.randf_range(6.0, 15.0)
		var n: int = 1 if _rng.randf() < 0.65 else 2
		for k: int in n:
			_spawn_drone(k)
	for i: int in range(_drones.size() - 1, -1, -1):
		var d: Dictionary = _drones[i]
		var node: Node3D = d["n"]
		d["t"] += delta
		var t: float = d["t"]
		var t_in: float = d["in"]
		var t_hold: float = d["hold"]
		var pos: Vector3
		var vel_x: float = 0.0
		if t < t_in:
			var k: float = smoothstep(0.0, 1.0, t / t_in)
			pos = (d["a"] as Vector3).lerp(d["b"], k)
			vel_x = (d["b"] as Vector3).x - (d["a"] as Vector3).x
		elif t < t_in + t_hold:
			pos = d["b"]
			var h: float = t - t_in
			if _dev_drone:
				if fmod(h, 0.6) < delta:
					_flash(node.global_position + Vector3(0, -0.12, 0.2), 0.9)
			elif not d["shot"] and h > 1.0:
				d["shot"] = true
				_flash(node.global_position + Vector3(0, -0.12, 0.2), 0.9)
		else:
			var k: float = (t - t_in - t_hold) / float(d["out"])
			if k >= 1.0:
				node.queue_free()
				_drones.remove_at(i)
				continue
			pos = (d["b"] as Vector3).lerp(d["c"], smoothstep(0.0, 1.0, k))
			vel_x = (d["c"] as Vector3).x - (d["b"] as Vector3).x
		var ph: float = d["ph"] + t
		node.position = pos + Vector3(sin(ph * 0.9) * 0.05, sin(ph * 1.7) * 0.06, 0)
		node.rotation = Vector3(0, sin(ph * 0.3) * 0.3, -signf(vel_x) * 0.18 if vel_x != 0.0 else sin(ph * 1.1) * 0.03)
		for k: int in 4:
			(node.get_node("nav%d" % k) as Node3D).visible = fmod(ph * 1.4 + k * 0.5, 1.0) < 0.55


func _beam_material(c: Color, length: float) -> ShaderMaterial:
	if _beam_shader == null:
		_beam_shader = Shader.new()
		_beam_shader.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform vec4 col : source_color;
uniform float len = 10.0;
uniform float strength = 0.35;
varying float h;
void vertex() { h = VERTEX.y / len + 0.5; }
void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
	float along = pow(clamp(h, 0.0, 1.0), 1.4);
	ALBEDO = col.rgb * strength * edge * along;
}
"""
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _beam_shader
	m.set_shader_parameter("col", c)
	m.set_shader_parameter("len", length)
	return m


func _build_spotlights() -> void:
	var tgt: Vector3 = (har.position if har != null else Vector3(-4, 0.35, 1.5)) + Vector3(0, 2.4, 0)
	# [source on the stage corners, target, colour, sky sweep?, real light?]
	var defs: Array = [
		[Vector3(-10.6, 0.15, 2.9), tgt + Vector3(0.2, 0.0, 0.0), Color(0.3, 0.9, 1.0), false, true],
		[Vector3(-1.4, 0.15, 2.9), tgt + Vector3(-0.2, 0.3, 0.0), Color(1.0, 0.3, 0.85), false, true],
		[Vector3(-10.6, 0.15, -4.6), Vector3(-7.0, 16.0, -8.0), Color(0.85, 0.92, 1.0), true, false],
		[Vector3(-1.4, 0.15, -4.6), Vector3(1.0, 16.0, -9.0), Color(0.3, 0.9, 1.0), true, false],
	]
	var housing: Material = _flat(Color(0.05, 0.05, 0.07))
	for i: int in defs.size():
		var d: Array = defs[i]
		var src: Vector3 = d[0]
		var target: Vector3 = d[1]
		var length: float = 9.0 if not d[3] else 22.0
		var pivot: Node3D = Node3D.new()
		pivot.position = src
		add_child(pivot)
		pivot.look_at(target)
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = 0.12
		cyl.bottom_radius = 1.1 if not d[3] else 2.6
		cyl.height = length
		cyl.radial_segments = 20
		cyl.rings = 1
		cyl.cap_top = false
		cyl.cap_bottom = false
		var beam: MeshInstance3D = MeshInstance3D.new()
		beam.mesh = cyl
		beam.material_override = _beam_material(d[2], length)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.rotation_degrees.x = 90.0 # mesh +Y (narrow end) -> toward the source (pivot +Z)
		beam.position = Vector3(0, 0, -length * 0.5)
		pivot.add_child(beam)
		var lamp: MeshInstance3D = MeshInstance3D.new()
		var lm: CylinderMesh = CylinderMesh.new()
		lm.top_radius = 0.16
		lm.bottom_radius = 0.2
		lm.height = 0.3
		lamp.mesh = lm
		lamp.material_override = housing
		lamp.rotation_degrees.x = -90.0
		pivot.add_child(lamp)
		var lens: MeshInstance3D = MeshInstance3D.new()
		var le: SphereMesh = SphereMesh.new()
		le.radius = 0.13
		le.height = 0.06
		lens.mesh = le
		lens.material_override = _flat(d[2], true, 4.0)
		lens.position = Vector3(0, 0, -0.16)
		lens.rotation_degrees.x = 90.0
		pivot.add_child(lens)
		if d[4]:
			var sl: SpotLight3D = SpotLight3D.new()
			sl.light_color = d[2]
			sl.light_energy = 6.0
			sl.spot_range = 14.0
			sl.spot_angle = 11.0
			sl.spot_attenuation = 0.5
			pivot.add_child(sl)
		_spots.append([pivot, target, float(i) * 1.7, d[3]])


func _update_spots() -> void:
	# slow sweeps (periods 10-20 s): no motion sickness
	for s: Array in _spots:
		var pivot: Node3D = s[0]
		var ph: float = s[2]
		var amp: float = 3.5 if s[3] else 0.35
		var t: Vector3 = (s[1] as Vector3) + Vector3(sin(_t * 0.33 + ph) * amp, sin(_t * 0.21 + ph * 2.0) * amp * 0.5, 0)
		pivot.look_at(t)
