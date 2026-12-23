## One 3D HAR on a transparent SubViewport for the HD selection / tournament screens: loads
## assets/hars/<har>/models/<har>.glb, recolours it with ALTPALS colours (har_recolor shader),
## loops the idle pose (AF anim 11, pose library) and either sways near side-on (pose library
## poses are side-plane fits) or spins like the MECHLAB turntable. Draw get_texture() where
## needed. Compatibility-renderer friendly (unshaded-free standard lights only).
class_name HarStage3D
extends SubViewport

const IDLE_ANIM: int = 11
const FRAME_TIME: float = 0.12

var spin: bool = false
var mirror: bool = false
var har_id: int = -1
var _key: String = ""
var _model: Node3D
var _pivot: Node3D
var _sk: Skeleton3D
var _rest: Array = []
var _frames: Array = []
var _t: float = 0.0
var _cam: Camera3D


func _init() -> void:
	size = Vector2i(640, 720)
	transparent_bg = true
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_pivot = Node3D.new()
	add_child(_pivot)
	_cam = Camera3D.new()
	_cam.fov = 30.0
	_cam.position = Vector3(0, 2.5, 9.8)
	add_child(_cam)
	_cam.look_at_from_position(_cam.position, Vector3(0, 2.45, 0))
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.55, 0.5)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var key: DirectionalLight3D = DirectionalLight3D.new()
	key.light_energy = 1.1
	key.light_color = Color(1.0, 0.97, 0.92)
	key.rotation_degrees = Vector3(-30, 25, 0)
	add_child(key)
	var rim: DirectionalLight3D = DirectionalLight3D.new()
	rim.light_energy = 0.8
	rim.light_color = Color(0.3, 1.0, 0.6)
	rim.rotation_degrees = Vector3(-15, 160, 0)
	add_child(rim)
	var fill: OmniLight3D = OmniLight3D.new()
	fill.position = Vector3(-4, 1, 5)
	fill.light_color = Color(0.4, 0.7, 1.0)
	fill.light_energy = 0.6
	fill.omni_range = 14
	add_child(fill)


## colors: three ALTPALS indices [primary, secondary, tertiary] (PILOT_INFO[3..5] order);
## values >= 16 fall back to the HAR default (as tournament_run).
## ramp: optional 48 resolved paint shades (palette indices 0..47, e.g. the mechlab palette after
## palette_load_player_colors with the tournament photo palette for colour 16); overrides colors.
func set_har(id: int, colors: Array, face_left: bool = false, ramp: PackedColorArray = PackedColorArray()) -> void:
	var k: String = "%d/%s/%s/%d" % [id, str(colors), face_left, hash(ramp)]
	if k == _key:
		return
	_key = k
	har_id = id
	mirror = face_left
	if _model != null:
		_model.queue_free()
		_model = null
	_frames.clear()
	_sk = null
	var name: String = MatchSetup.HAR_NAMES[clampi(id, 0, MatchSetup.HAR_NAMES.size() - 1)].to_lower()
	var path: String = HarView3D.model_path(name)
	if not ResourceLoader.exists(path):
		return
	var cols: Array = colors.map(func(c: Variant) -> int: return posmod(int(c), 16))
	if cols.size() != 3:
		cols = [0, 0, 0]
	var sc: SpriteCache = SpriteCache.new()
	sc.setup(PackedColorArray(), SpriteCache.load_altpal(), [cols, cols])
	if ramp.size() >= 48:
		for i: int in range(1, 48):
			sc.base_palette[i] = ramp[i]
	_model = (load(path) as PackedScene).instantiate()
	_pivot.add_child(_model)
	var mat: ShaderMaterial = HarView3D.make_material(sc.base_palette, 0)
	for mi: Node in _model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = mat
	var ap: AnimationPlayer = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null:
		ap.stop()
	_sk = _model.find_child("Skeleton3D", true, false) as Skeleton3D
	_rest = HarView3D.rest_of(_sk)
	var anim: Variant = HarView3D.load_poses(name).get(str(IDLE_ANIM))
	if anim is Dictionary:
		var ids: Array = (anim as Dictionary).keys()
		ids.sort_custom(func(a: String, b: String) -> bool: return int(a) < int(b))
		for f: String in ids:
			_frames.append(anim[f])
	# models face +X; centre the body (sprite x origin is the ground point)
	# format-2 (3D) libraries were fitted with the model turned by yaw_deg: show the same three-quarter view
	_model.basis = HarView3D.view_basis(HarView3D.library_yaw(HarView3D.load_library(name)), not mirror)
	_process(0.0)


## Repair-bay pose (VS.BK anim 5, the plug report HAR picture): the HAR faces the camera, rest
## (T-)pose with both upper arms lowered `arm_deg` below horizontal, no idle loop or sway, and an
## orthographic camera framing the model's height exactly (draw the texture over the sprite's
## body rect: viewport height = model height).
var repair: bool = false


func set_repair_pose(arm_deg: float) -> void:
	repair = true
	_frames.clear()
	if _model == null or _sk == null:
		return
	_model.basis = HarView3D.view_basis(90.0, true)
	_pivot.rotation = Vector3.ZERO
	var down: Vector3 = Vector3.DOWN
	if _sk.is_inside_tree():
		down = (_sk.global_transform.basis.inverse() * Vector3.DOWN).normalized()
	var pose: Dictionary = {}
	for side: String in ["l", "r"]:
		var ua: int = _sk.find_bone("upperarm_" + side)
		var fa: int = _sk.find_bone("forearm_" + side)
		if ua < 0 or fa < 0:
			continue
		var piv: Vector3 = _rest[ua].origin
		var dir: Vector3 = (_rest[fa].origin - piv).normalized()
		var h: Vector3 = dir - down * dir.dot(down)
		if h.length() < 0.01:
			continue
		var a: float = deg_to_rad(arm_deg)
		var target: Vector3 = h.normalized() * cos(a) + down * sin(a)
		var q: Quaternion = Quaternion(dir, target.normalized())
		for b: int in _sk.get_bone_count():
			var p: int = b
			while p >= 0 and p != ua:
				p = _sk.get_bone_parent(p)
			if p != ua:
				continue
			var o: Vector3 = _rest[b].origin
			var d: Vector3 = q * (o - piv) + piv - o
			pose[_sk.get_bone_name(b)] = [q.x, q.y, q.z, q.w, d.x, d.y, d.z]
	HarView3D.apply_pose(_sk, _rest, {"b": pose})
	# orthographic framing on the model's bounds
	var box: AABB = AABB()
	var first: bool = true
	for mi: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi as MeshInstance3D
		var bb: AABB = m.global_transform * m.get_aabb() if m.is_inside_tree() else _model.transform * m.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	if first:
		return
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = box.size.y
	var c: Vector3 = box.get_center()
	_cam.transform = Transform3D(Basis.IDENTITY, Vector3(c.x, c.y, c.z + 20.0))


func _process(delta: float) -> void:
	_t += delta
	if repair:
		return
	if _sk != null and not _frames.is_empty():
		# idle ping-pong like the AF idle loop
		var n: int = _frames.size()
		var i: int = int(_t / FRAME_TIME) % maxi(1, 2 * n - 2) if n > 1 else 0
		if i >= n:
			i = 2 * n - 2 - i
		HarView3D.apply_pose(_sk, _rest, _frames[i])
	if spin:
		_pivot.rotation.y = _t * 0.6
	else:
		_pivot.rotation.y = deg_to_rad((1.0 if mirror else -1.0) * (16.0 + 10.0 * sin(_t * 0.7)))
