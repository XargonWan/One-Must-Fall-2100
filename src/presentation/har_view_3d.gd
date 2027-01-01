## 3D presentation of the two HARs: loads each HAR model (assets/hars/<har>/models/<har>.glb),
## recolours it with the player's palette ranges (har_recolor.gdshader) and poses it every
## frame from the sim's current animation id + sprite id using the fitted pose library
## data/hars/<har>/poses.json (one pose per original sprite frame, tools/blender/fit_pose_library.py).
## Read-only on sim state; gameplay never depends on it. has_pose() lets the caller fall
## back to the original sprite for frames without a pose.
class_name HarView3D
extends RefCounted

const PX: float = 0.05
const FLOOR_SHADOW_SHADER: Shader = preload("res://src/presentation/har_floor_shadow.gdshader")
const FLOOR_SH_FLAT: float = 0.14 # height squash of the projected silhouette on the floor plane
const FLOOR_SH_SHEAR: float = 0.55 # horizontal lean away from the key light (upper left)
const FLOOR_SH_ARGS: String = "--har-shadows="
const BLOB_W: float = 64.0 # contact shadow size in sprite px
const BLOB_H: float = 12.0
const SHADER: Shader = preload("res://src/presentation/har_recolor.gdshader")
const METAL: PackedColorArray = [
	Color8(10, 10, 12), Color8(18, 18, 22), Color8(26, 26, 31), Color8(34, 34, 40),
	Color8(43, 43, 50), Color8(52, 52, 60), Color8(62, 62, 71), Color8(72, 72, 82),
	Color8(83, 83, 93), Color8(94, 94, 105), Color8(106, 106, 117), Color8(118, 118, 129),
	Color8(131, 131, 142), Color8(145, 145, 155), Color8(160, 160, 169), Color8(176, 176, 184)]

var viewport: SubViewport
var camera: Camera3D
var models: Array[Node3D] = []
var skeletons: Array[Skeleton3D] = []
var materials: Array[ShaderMaterial] = []
var poses: Array[Dictionary] = []
var yaws: Array[float] = []
var floor_sh: Array = [] # per fighter projected silhouette Node3D or null (HAR SHADOWS off)
var floor_sh_sk: Array = []
var floor_sh_mat: Array = []
var _floor_sh_g: Array = [null, null]
static var floor_override: int = -1 # tests/dev: 0 off, 1 on
var blobs: Array = [] # per fighter MeshInstance3D or null (shadows OFF)
var blob_hide: Array[float] = [0.0, 0.0] # 0..1: ground shadow lifted off (HarFx: Shadow's shadow images)
var _rest: Array = [] # per model: Array[Transform3D] global rest per bone
var _last_key: Array[String] = ["", ""]
var _feet: Array[Dictionary] = [{}, {}]
var support_bones: Array[Array] = [[], []]
var _other_bounds: Array[Dictionary] = [{}, {}]
var _other_points: Array[Dictionary] = [{}, {}]
var _bands: Dictionary = {}
var _contact: Array[Vector2] = [Vector2.INF, Vector2.INF]
var _idle_support: Array[float] = [NAN, NAN]
var _release_from: Array[float] = [NAN, NAN]
## Presentation-only pose blending: when the sim moves to the next sprite of the SAME animation, the
## bones slerp from the displayed pose to the new one over BLEND_S seconds (short next to an OMF sprite
## frame, so attacks still read at their true timing); animation changes snap. Gameplay never reads it.
const BLEND_S: float = 0.05
var blend_enabled: bool = true
var _anim: Array[int] = [-1, -1]
var _heat: Array = [0.0, 0.0] # smoothed incandescence per fighter
var _heat_t: int = 0
var har_names_: Array = []
var _fx_data: Dictionary = {}
var _from_g: Array = [[], []]
var _to_g: Array = [[], []]
var _cur_g: Array = [[], []]
var _blend_t0: Array[int] = [0, 0]
var _fallback: String = ""
var _palette: PackedColorArray = PackedColorArray()
var _floor_y: Array[float] = [190.0, 190.0] # per fighter floor line (sprite rows); AssaultSim lanes shift it


## Soft contact shadow (OMF:2100): the fighters use the unshaded palette-ramp shader and the arena floor
## is the 2D BK picture, so a real shadow map has nothing to land on. A radial blob under the feet does
## the job in gl_compatibility. Strength follows Settings graphics/shadows: OFF = none, LOW/HIGH = blob
## (HarStage3D also keeps its real directional-light shadow on the pedestal at LOW/HIGH).
const BLOB_CODE: String = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float strength = 0.4;
uniform float opacity = 1.0;
uniform float softness = 0.55;
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.0, 0.02, 0.01);
	ALPHA = opacity * strength * (1.0 - smoothstep(1.0 - softness, 1.0, d));
}
"""
static var _blob_shader: Shader


## Projected silhouette shadows on the floor: `--har-shadows=on|off`, else Settings graphics/har_shadows (default ON).
static func har_shadows_on() -> bool:
	if floor_override >= 0:
		return floor_override == 1
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with(FLOOR_SH_ARGS):
			return a.substr(FLOOR_SH_ARGS.length()).to_lower() in ["on", "1", "true"]
	var st: Node = SettingsRef.node()
	return bool(st.get_value("graphics/har_shadows")) if st != null and st.has_method("get_value") else true


## Basis of the flattened, sheared silhouette for a model basis (floor plane seen from the side camera).
static func floor_shadow_basis(model_basis: Basis) -> Basis:
	return Basis(Vector3(1, 0, 0), Vector3(FLOOR_SH_SHEAR, FLOOR_SH_FLAT, 0), Vector3(0, 0, 0.02)) * model_basis


static func shadow_quality() -> int:
	var st: Node = SettingsRef.node()
	return int(st.get_value("graphics/shadows")) if st != null else 1


## Blob quad of size (w, h) in its local XY plane; null when shadows are OFF.
static func make_blob(w: float, h: float) -> MeshInstance3D:
	var q: int = shadow_quality()
	if q <= 0:
		return null
	if _blob_shader == null:
		_blob_shader = Shader.new()
		_blob_shader.code = BLOB_CODE
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _blob_shader
	mat.set_shader_parameter("strength", 0.38 if q == 1 else 0.5)
	mat.set_shader_parameter("softness", 0.45 if q == 1 else 0.7)
	mat.render_priority = -1
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(w, h)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = qm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Optional painted-decal mask next to the model (Pyros' smooth flames): null when the HAR has none.
static func decal_for(har_name: String) -> Texture2D:
	var p: String = "res://assets/hars/%s/models/%s_decal.png" % [har_name, har_name]
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


static func model_path(har_name: String) -> String:
	return "res://assets/hars/%s/models/%s.glb" % [har_name, har_name]


static func load_poses(har_name: String) -> Dictionary:
	return load_library(har_name).get("poses", {})


## Whole pose library file. Format 1 (fit_pose_library.py): screen-plane [cum, dx, dz] per bone, model in
## side profile. Format 2 (fit_pose_library_3d.py): [qx, qy, qz, qw, dx, dy, dz] per bone, fitted with
## the model turned by "yaw_deg" toward the camera (the original sprites' three-quarter view).
static func load_library(har_name: String) -> Dictionary:
	var p: String = "res://data/hars/%s/poses.json" % har_name
	if not FileAccess.file_exists(p):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return d if d is Dictionary else {}


## Model yaw toward the camera (degrees) the pose library was fitted for; 0 for format-1 libraries.
static func library_yaw(lib: Dictionary) -> float:
	return float(lib.get("yaw_deg", 0.0)) if int(lib.get("format", 1)) >= 2 else 0.0


## Basis turning a +X-facing model `yaw_deg` toward the camera (+Z); mirrored for left-facing fighters
## so the same (near) side faces the camera, like the sprites.
static func view_basis(yaw_deg: float, face_right: bool) -> Basis:
	var y: float = deg_to_rad(yaw_deg)
	if face_right:
		return Basis(Vector3.UP, -y)
	return Basis(Vector3.UP, y) * Basis.from_scale(Vector3(-1, 1, 1))


## palette: SpriteCache.base_palette (player ranges already applied); returns 16x4 ramp image.
static func ramp_image(palette: PackedColorArray, player: int) -> Image:
	var img: Image = Image.create(16, 4, false, Image.FORMAT_RGB8)
	for ch: int in 3:
		for k: int in 16:
			var i: int = player * 48 + ch * 16 + k
			img.set_pixel(k, ch, palette[i] if i < palette.size() else Color8(k * 16, k * 16, k * 16))
	for k: int in 16:
		img.set_pixel(k, 3, METAL[k])
	return img


func setup(parent: Node, har_names: Array, palette: PackedColorArray, fallback_scene: String) -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(320 * 4, 200 * 4)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	var st: Node = SettingsRef.node()
	if st != null:
		st.configure_viewport(viewport)
	else:
		viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	parent.add_child(viewport)
	# side view matching sprite scale: ortho, 200 px = 10 m tall, centred on the 320x200 screen
	var cam: Camera3D = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 200 * PX
	cam.position = Vector3(0, 100 * PX, 40)
	cam.far = 100.0
	viewport.add_child(cam)
	camera = cam
	_fallback = fallback_scene
	_palette = palette
	har_names_ = []
	for i: int in har_names.size():
		add_fighter(har_names[i])


## Sets slot i of a per-fighter array (the first two exist up front, later ones are appended).
func _put(arr: Array, i: int, v: Variant) -> void:
	if i < arr.size():
		arr[i] = v
	else:
		arr.append(v)


## Adds one fighter (model, recolour material, pose library, shadows) and returns its slot index. The
## recolour ramp comes from `palette_index` of the palette given to setup() (default: the slot index).
## Slots are never reused: remove_fighter() frees one when an AssaultSim enemy leaves the world.
func add_fighter(har_name: String, palette_index: int = -1) -> int:
	var i: int = models.size()
	if palette_index < 0:
		palette_index = i
	har_names_.append(har_name)
	_put(blob_hide, i, 0.0)
	_put(_last_key, i, "")
	_put(_feet, i, {})
	_put(support_bones, i, [])
	_put(_other_bounds, i, {})
	_put(_other_points, i, {})
	_put(_contact, i, Vector2.INF)
	_put(_idle_support, i, NAN)
	_put(_release_from, i, NAN)
	_put(_anim, i, -1)
	_put(_heat, i, 0.0)
	_put(_from_g, i, [])
	_put(_to_g, i, [])
	_put(_cur_g, i, [])
	_put(_blend_t0, i, 0)
	_put(_floor_sh_g, i, null)
	_put(_floor_y, i, float(ArenaConst.FLOOR))
	var palette: PackedColorArray = _palette
	var path: String = model_path(har_name)
	if not ResourceLoader.exists(path):
		path = _fallback
	var m: Node3D = (load(path) as PackedScene).instantiate()
	viewport.add_child(m)
	models.append(m)
	var sk: Skeleton3D = m.find_child("Skeleton3D", true, false) as Skeleton3D
	HarSpin.attach(sk)
	skeletons.append(sk)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("ramps", ImageTexture.create_from_image(ramp_image(palette, palette_index)))
	HarMaterials.configure(mat)
	HarMaterials.prepare(m, har_name)
	var decal: Texture2D = decal_for(har_name)
	if decal != null:
		mat.set_shader_parameter("decal_mask", decal)
	materials.append(mat)
	for mi: Node in m.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = mat
	var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null:
		ap.stop()
	var rest: Array[Transform3D] = []
	if sk != null:
		for b: int in sk.get_bone_count():
			rest.append(sk.get_bone_global_rest(b))
	_rest.append(rest)
	var lib: Dictionary = load_library(har_name)
	support_bones[i] = _support_bones(har_name)
	poses.append(lib.get("poses", {}))
	yaws.append(library_yaw(lib))
	var fs: Node3D = null
	var fm: ShaderMaterial = null
	if har_shadows_on():
		fm = ShaderMaterial.new()
		fm.shader = FLOOR_SHADOW_SHADER
		fs = m.duplicate() as Node3D
		for mi: Node in fs.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = fm
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fs.visible = false
		viewport.add_child(fs)
	floor_sh.append(fs)
	floor_sh_mat.append(fm)
	floor_sh_sk.append(fs.find_child("Skeleton3D", true, false) if fs != null else null)
	# contact shadow on the floor line, behind both fighters (ortho side camera: an upright ellipse)
	var blob: MeshInstance3D = make_blob(BLOB_W * PX, BLOB_H * PX)
	if blob != null:
		blob.visible = false
		viewport.add_child(blob)
	blobs.append(blob)
	return i


## Frees fighter slot `i` (model, shadows). The slot index stays valid but permanently hidden.
func remove_fighter(i: int) -> void:
	if i < 0 or i >= models.size() or models[i] == null:
		return
	for n: Node in [models[i], floor_sh[i], blobs[i]]:
		if n != null:
			n.queue_free()
	models[i] = null
	skeletons[i] = null
	floor_sh[i] = null
	floor_sh_sk[i] = null
	blobs[i] = null


## Dynamic fight camera: render only the logical rect `vis` (inside 320x200) into the full
## viewport, so the caller draws the texture over `vis` and zoomed 3D stays sharp and aligned.
func set_view(vis: Rect2) -> void:
	if camera == null:
		return
	camera.size = vis.size.y * PX
	var c: Vector2 = vis.get_center()
	camera.position = Vector3((c.x - 160.0) * PX, (200.0 - c.y) * PX, 40)


## Window-sized viewport for the full-window 3D arena (ArenaView3D.viewport_size); the ortho camera
## keeps its HEIGHT (KEEP_HEIGHT), so a wider viewport only reveals more lateral world.
func resize(px: Vector2i) -> void:
	if viewport != null and viewport.size != px:
		viewport.size = px


func free_view() -> void:
	if viewport != null:
		viewport.get_parent().remove_child(viewport)
		viewport.queue_free()
	viewport = null
	models.clear()


func has_pose(i: int, anim_id: int, sprite_id: int) -> bool:
	if i >= poses.size():
		return false
	var mv: Variant = poses[i].get(str(anim_id))
	return mv is Dictionary and (mv as Dictionary).has(str(sprite_id))


## Shared AF bs/bf fade, independent of pose changes and stasis tint.
static func frame_opacity(o: SimObject) -> float:
	if o == null:
		return 1.0
	var moment := float(o.sprite_timer) / o.sprite_duration if o.sprite_duration > 0 else 1.0
	return clampf(o.blend_start + (o.blend_finish - o.blend_start) * moment, 0, 255) / 255.0


## Places fighter i at sprite-space position (x, y = ground point, 320x200 screen px) and applies
## the pose of (anim_id, sprite_id). Returns false (model hidden) when no pose exists.
## flip_v mirrors the model vertically about the ground point (sprite 'f' tag: thrown/held HARs); y_scale
## squashes it about screen row top_y (sprite 'y' tag).
func update(i: int, x: float, y: float, face_right: bool, anim_id: int, sprite_id: int, visible: bool, flash: float,
		flip_v: bool = false, y_scale: float = 1.0, top_y: float = 0.0, fighter: Har = null, floor_y: float = ArenaConst.FLOOR,
		depth_z: float = NAN) -> bool:
	if i >= models.size() or models[i] == null:
		return false
	_floor_y[i] = floor_y
	var m: Node3D = models[i]
	var blob: MeshInstance3D = blobs[i] if i < blobs.size() else null
	var fsh: Node3D = floor_sh[i] if i < floor_sh.size() else null
	if not visible or not has_pose(i, anim_id, sprite_id):
		_idle_support[i] = NAN
		_release_from[i] = NAN
		m.visible = false
		if fsh != null:
			fsh.visible = false
		if blob != null:
			blob.visible = false
		return false
	m.visible = true
	# AfFile shifts the jump move's sprites up by JUMP_COORD_ADJUSTMENT (af_move.h) but the pose library was
	# fitted on the raw sprite rows, so the model sat ~60 px too low during every jump (feet under the floor). The flipped
	# (somersault) frames mirror about the same shifted pivot, which equals the 2D rect's 2*adjustment rule.
	if anim_id == Har.ANIM_JUMPING:
		y -= AfFile.JUMP_COORD_ADJUSTMENT
	m.position = Vector3((x - 160.0) * PX, (200.0 - y) * PX, (depth_z if not is_nan(depth_z) else (0.0 if i == 0 else -2.0)))
	if blob != null:
		# stays on the floor while jumping, shrinking and fading with the height
		var air: float = clampf((floor_y - y) / 120.0, 0.0, 1.0)
		blob.visible = true
		blob.position = Vector3(m.position.x, (200.0 - floor_y) * PX, (m.position.z - 0.4) if not is_nan(depth_z) else -6.0)
		blob.scale = Vector3.ONE * lerpf(1.0, 0.55, air)
		# Compatibility ignores GeometryInstance3D.transparency. Fade in the shader on every renderer.
		(blob.material_override as ShaderMaterial).set_shader_parameter("opacity", (1.0 - air * 0.6) * (1.0 - blob_hide[i]))
	# models face +X; mirror (not rotate) for the left-facing side so near/far limbs stay as the sprites draw them
	# and turn it by the library's yaw toward the camera (three-quarter view of the original sprites);
	# the pivot is the ground point, so feet stay on the ground line
	m.basis = view_basis(yaws[i], face_right)
	if flip_v:
		m.basis = Basis.from_scale(Vector3(1, -1, 1)) * m.basis
	if not is_equal_approx(y_scale, 1.0):
		var ty: float = (200.0 - top_y) * PX
		m.position.y = ty + (m.position.y - ty) * y_scale
		m.basis = Basis.from_scale(Vector3(1, y_scale, 1)) * m.basis
	materials[i].set_shader_parameter("flash", flash)
	materials[i].set_shader_parameter("frame_opacity", frame_opacity(fighter))
	_update_heat(i, anim_id)
	if fsh != null:
		# on the floor line under the fighter, fading with height
		var h: float = clampf((floor_y - y) / 140.0, 0.0, 1.0)
		fsh.visible = h < 0.98
		fsh.basis = floor_shadow_basis(view_basis(yaws[i], face_right))
		fsh.position = Vector3(m.position.x, (200.0 - floor_y) * PX, (m.position.z - 0.3) if not is_nan(depth_z) else -5.0)
		(floor_sh_mat[i] as ShaderMaterial).set_shader_parameter("alpha", 0.42 * (1.0 - h * 0.8) * (1.0 - blob_hide[i]))
	var key: String = "%d:%d" % [anim_id, sprite_id]
	if key != _last_key[i]:
		_release_from[i] = _idle_support[i] if blend_enabled and anim_id != Har.ANIM_IDLE else NAN
		_last_key[i] = key
		var to: Array = pose_globals(skeletons[i], _rest[i], poses[i][str(anim_id)][str(sprite_id)])
		var blend: bool = blend_enabled and anim_id == _anim[i] and (_cur_g[i] as Array).size() == to.size()
		_from_g[i] = (_cur_g[i] as Array).duplicate() if blend else to
		_to_g[i] = to
		_anim[i] = anim_id
		_blend_t0[i] = Time.get_ticks_usec()
	_contact[i] = Vector2.INF
	if fighter != null and y == floor_y and not flip_v and y_scale == 1.0 \
			and fighter.o_correction_y == 0 and not fighter.is_airborne():
		if not _bands.has(fighter.anim):
			_bands[fighter.anim] = contact_band(fighter.anim)
		_contact[i] = _bands[fighter.anim]
	else:
		_release_from[i] = NAN
	_step_blend(i)
	var fk: Skeleton3D = floor_sh_sk[i] if i < floor_sh_sk.size() else null
	if fk != null and fsh.visible and _floor_sh_g[i] != _cur_g[i]:
		_floor_sh_g[i] = _cur_g[i]
		set_globals(fk, _cur_g[i])
	return true


## Incandescence of fighter i (effects.json "heat"): idle pulse, ramp up while a fire move plays, cool down after.
## Only HARs listed there get glow_ids set, so every other robot is untouched.
func _update_heat(i: int, anim_id: int) -> void:
	if _fx_data.is_empty():
		_fx_data = (load("res://src/presentation/har_fx.gd") as GDScript).call("load_data")
	var cfg: Dictionary = (_fx_data.get("heat", {}) as Dictionary).get(har_names_[i], {})
	if cfg.is_empty() or "--har-heat=off" in OS.get_cmdline_user_args():
		return
	var now: int = Time.get_ticks_usec()
	var dt: float = clampf(float(now - _heat_t) / 1e6, 0.0, 0.1) if i == 0 else 0.0
	if i == 0:
		_heat_t = now
	var fire: bool = ((_fx_data.get("body", {}) as Dictionary).get(har_names_[i], {}) as Dictionary).has(str(anim_id))
	var idle: Dictionary = cfg.get("idle", {})
	var tgt: float = float(cfg.get("peak", 1.0)) if fire else 0.0
	var cur: float = _heat[i]
	var rate: float = float(cfg.get("up", 6.0)) if tgt > cur else float(cfg.get("down", 1.2))
	cur = move_toward(cur, tgt, rate * (dt if dt > 0.0 else 0.016))
	_heat[i] = cur
	var t: float = float(now) / 1e6
	var pulse: float = float(idle.get("base", 0.0)) + float(idle.get("pulse", 0.0)) * (0.5 + 0.5 * sin(t * float(idle.get("rate", 1.0)) * TAU * 0.5))
	var g: float = clampf(maxf(cur, pulse * (1.0 - cur)), 0.0, 1.0)
	var ids: Array = cfg.get("parts", [])
	var v4: Vector4 = Vector4(-1, -1, -1, -1)
	for k: int in mini(ids.size(), 4):
		v4[k] = float(ids[k])
	materials[i].set_shader_parameter("glow_ids", v4)
	materials[i].set_shader_parameter("glow", g)


## A narrow, consistently planted AF silhouette is evidence of a stable contact.
## Negative edges or wider travel may be deliberate lifts, lunges or effects.
static func contact_band(move: AfFile.AfMove) -> Vector2:
	if move == null or (move.id not in [Har.ANIM_IDLE, Har.ANIM_WALKING] and move.category not in [Har.CAT_LOW, Har.CAT_MEDIUM, Har.CAT_HIGH]):
		return Vector2.INF
	var lo := INF
	var hi := -INF
	for s: AfFile.AfSprite in move.sprites:
		if s.w <= 0 or s.h <= 0 or s.pixels.size() != s.w * s.h:
			return Vector2.INF
		var end := s.pixels.size() - 1
		while end >= 0 and s.pixels[end] == 0:
			end -= 1
		if end < 0:
			return Vector2.INF
		var edge := s.y + 1 + end / s.w
		lo = minf(lo, edge)
		hi = maxf(hi, edge)
	# A planted idle can roll over spike tips (Flail: +5..+7). Keep that
	# envelope rather than locking to one tip height. Attacks remain stricter.
	if move.id == Har.ANIM_IDLE:
		return Vector2(lo, hi) if lo >= 0 and hi <= 7 and hi - lo <= 2 else Vector2.INF
	# A stride rolls between toe tips. Preserve that travel, but keep blends
	# from driving the planted foot outside the sprite envelope.
	if move.id == Har.ANIM_WALKING:
		return Vector2(lo, hi) if lo >= 0 and hi <= 5 and hi - lo <= 3 else Vector2.INF
	return Vector2(lo, hi) if lo >= 0 and hi <= 5 and hi - lo <= 1 else Vector2.INF


## A rigid base can replace both feet. Never guess from the lowest vertex (hands, FX).
static func _support_bones(har_name: String) -> Array:
	var path := "res://data/hars/%s/view.json" % har_name
	if FileAccess.file_exists(path):
		var config: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if config is Dictionary and config.get("support_bone") is String and config.support_bone != "":
			return [StringName(config.support_bone)]
	return [&"foot_l", &"foot_r"]


func _register_feet(i: int) -> void:
	_idle_support[i] = NAN
	var band := _contact[i]
	if band == Vector2.INF and not is_finite(_release_from[i]):
		return
	var sk := skeletons[i]
	var feet := _feet[i]
	var bounds := _other_bounds[i]
	if feet.is_empty() and bounds.is_empty():
		var rigid := {}
		for index: int in sk.get_bone_count():
			rigid[index] = PackedVector3Array()
		HarStage3D.rest_points(models[i], rigid)
		for index: int in rigid:
			var vertices: PackedVector3Array = rigid[index]
			if vertices.is_empty():
				continue
			if sk.get_bone_name(index) in support_bones[i]:
				feet[index] = vertices
			else:
				var box := AABB(vertices[0], Vector3.ZERO)
				for vertex: Vector3 in vertices:
					box = box.expand(vertex)
				bounds[index] = box
				_other_points[i][index] = vertices
	if feet.is_empty() or feet.size() != support_bones[i].size():
		return
	var bottom := -INF
	for index: int in feet:
		var points: PackedVector3Array = feet[index]
		if points.is_empty():
			return
		var pose := _current_pose(sk, index)
		for point: Vector3 in points:
			bottom = maxf(bottom, -(pose * point).y / PX)
	# Idle is planted even when an arm extends below the feet. Only use the AF
	# band as a target; the posed sole vertices above determine support.
	var idle := _anim[i] == Har.ANIM_IDLE
	var error := bottom - clampf(bottom, band.x, band.y) if band.is_finite() else 0.0
	if not idle and band.is_finite():
		# Attacks can deliberately lift both feet onto another support.
		var clearance := 1.0
		for index: int in bounds:
			var pose := _current_pose(sk, index)
			var box: AABB = pose * (bounds[index] as AABB)
			# An empty corner of a rotated shin box can dip below the sole.
			# Use boxes only to reject distant bones, then test actual vertices.
			if box.position.y / PX + bottom >= clearance:
				continue
			var points: PackedVector3Array = _other_points[i][index]
			for point: Vector3 in pose * points:
				clearance = minf(clearance, point.y / PX + bottom)
			if clearance <= 0.0:
				break
		error *= smoothstep(0.0, 1.0, clearance)
		# Large attack offsets may be intentional. Grounded strides can swing
		# a sole just as far, but still need support throughout the blend.
		if _anim[i] != Har.ANIM_WALKING:
			error *= 1.0 - smoothstep(5.0, 8.0, absf(error))
	if idle:
		_idle_support[i] = bottom - error
	elif is_finite(_release_from[i]):
		# Animations snap. Ease the displayed contact, not the old pose's offset.
		var t := (Time.get_ticks_usec() - _blend_t0[i]) / (BLEND_S * 1e6)
		error = lerpf(bottom - _release_from[i], error, smoothstep(0.0, 1.0, t))
		if t >= 1.0:
			_release_from[i] = NAN
	models[i].position.y = (200 - _floor_y[i] + error) * PX


## The global pose cache can still contain the last rendered frame after set_globals.
static func _current_pose(sk: Skeleton3D, index: int) -> Transform3D:
	var pose := sk.get_bone_pose(index)
	var parent := sk.get_bone_parent(index)
	while parent >= 0:
		pose = sk.get_bone_pose(parent) * pose
		parent = sk.get_bone_parent(parent)
	return pose


func _step_blend(i: int) -> void:
	var to: Array = _to_g[i]
	if to.is_empty() or skeletons[i] == null:
		return
	var a: float = 1.0
	if _from_g[i] != to:
		a = clampf(float(Time.get_ticks_usec() - _blend_t0[i]) / (BLEND_S * 1e6), 0.0, 1.0)
	var g: Array = to if a >= 1.0 else blend_globals(_from_g[i], to, a, skeletons[i])
	if a >= 1.0:
		_from_g[i] = to
		if _cur_g[i] == to:
			_register_feet(i)
			return
	_cur_g[i] = g
	set_globals(skeletons[i], g)
	_register_feet(i)


## Pose blend. With a skeleton the bones are interpolated in PARENT space (local rotation slerp, then
## recomposed down the hierarchy): slerping every global transform on its own shortest path let a child whose
## global rotation turns > 180 deg (victory anim 48: arm raised overhead) swing the other way and fold across
## the head. Without a skeleton: per-bone global interpolation (old behaviour).
static func blend_globals(a: Array, b: Array, t: float, sk: Skeleton3D = null) -> Array:
	var out: Array[Transform3D] = []
	if sk == null or sk.get_bone_count() != b.size():
		for k: int in b.size():
			out.append((a[k] as Transform3D).interpolate_with(b[k] as Transform3D, t))
		return out
	out.resize(b.size())
	var done: Array[bool] = []
	done.resize(b.size())
	for k: int in b.size():
		_blend_bone(sk, a, b, t, k, out, done)
	return out


static func _blend_bone(sk: Skeleton3D, a: Array, b: Array, t: float, k: int, out: Array, done: Array) -> void:
	if done[k]:
		return
	var p: int = sk.get_bone_parent(k)
	if p < 0:
		out[k] = (a[k] as Transform3D).interpolate_with(b[k] as Transform3D, t)
	else:
		_blend_bone(sk, a, b, t, p, out, done)
		var la: Transform3D = (a[p] as Transform3D).affine_inverse() * (a[k] as Transform3D)
		var lb: Transform3D = (b[p] as Transform3D).affine_inverse() * (b[k] as Transform3D)
		out[k] = (out[p] as Transform3D) * la.interpolate_with(lb, t)
	done[k] = true


## Recolour material for player slot `player` of `palette` (also used by the 3D main menu).
static func make_material(palette: PackedColorArray, player: int, har_name: String = "") -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("ramps", ImageTexture.create_from_image(ramp_image(palette, player)))
	HarMaterials.configure(mat)
	var decal: Texture2D = decal_for(har_name) if har_name != "" else null
	if decal != null:
		mat.set_shader_parameter("decal_mask", decal)
	return mat


static func rest_of(sk: Skeleton3D) -> Array:
	var rest: Array[Transform3D] = []
	if sk != null:
		for b: int in sk.get_bone_count():
			rest.append(sk.get_bone_global_rest(b))
	return rest


## Applies one pose-library entry (per bone [cum_angle, dx, dz] vs rest) to a skeleton.
static func apply_pose(sk: Skeleton3D, rest: Array, pose: Dictionary) -> void:
	if sk == null:
		return
	set_globals(sk, pose_globals(sk, rest, pose))


## Global (skeleton-space) transform per bone for one pose-library entry.
static func pose_globals(sk: Skeleton3D, rest: Array, pose: Dictionary) -> Array:
	var g: Array[Transform3D] = []
	if sk == null:
		return g
	var b: Dictionary = pose.get("b", {})
	for bi: int in sk.get_bone_count():
		var r: Transform3D = rest[bi]
		var t: Variant = b.get(sk.get_bone_name(bi))
		if t is Array and (t as Array).size() >= 7:
			var q: Quaternion = Quaternion(float(t[0]), float(t[1]), float(t[2]), float(t[3])).normalized()
			var rb: Basis = Basis(q)
			r = Transform3D(rb * r.basis, r.origin + Vector3(float(t[4]), float(t[5]), float(t[6])))
		elif t is Array:
			var piv: Vector3 = r.origin
			var rot: Basis = Basis(Vector3(0, 0, 1), float(t[0]))
			var d: Vector3 = Vector3(float(t[1]), float(t[2]), 0)
			r = Transform3D(rot * r.basis, rot * (r.origin - piv) + piv + d)
		g.append(r)
	var sc: Variant = pose.get("scale")
	if sc is Dictionary and not (sc as Dictionary).is_empty():
		apply_stretch(sk, rest, g, sc as Dictionary)
	apply_repair_adjust(sk, g, pose)
	return g


const REPAIR_ONLY_TAG: String = "_rp_"  # bones whose geometry exists only in the repair-bay pose
const HIDDEN_SCALE: float = 0.0001


## Repair-pose-only part adjustments (docs/comparison/KATANA_DETAILS.md stage 3). Non-destructive: it only edits the
## returned global transforms, so any pose without `"repair": true` (fights, menus, turntable) is unchanged and nothing
## persists on the skeleton. Bones named `*_rp_*` carry geometry that exists only in the repair bay: they collapse
## (scale ~0) in every other pose. In a repair pose (`"repair": true`) `"adj": {bone: {offset: [x,y,z] skeleton units,
## scale: [sx,sy,sz] in the bone's own axes about its origin (y = along the bone), hide: bool}}` is applied per bone
## (the bone's skinned geometry only; children are not moved).
static func apply_repair_adjust(sk: Skeleton3D, g: Array, pose: Dictionary) -> void:
	var in_repair: bool = bool(pose.get("repair", false))
	var adj: Dictionary = pose.get("adj", {}) if in_repair else {}
	for bi: int in g.size():
		var nm: String = sk.get_bone_name(bi)
		var t: Transform3D = g[bi]
		if REPAIR_ONLY_TAG in nm and not in_repair:
			g[bi] = Transform3D(t.basis * Basis.from_scale(Vector3.ONE * HIDDEN_SCALE), t.origin)
			continue
		var a: Variant = adj.get(nm)
		if not (a is Dictionary):
			continue
		var ad: Dictionary = a
		if bool(ad.get("hide", false)):
			g[bi] = Transform3D(t.basis * Basis.from_scale(Vector3.ONE * HIDDEN_SCALE), t.origin)
			continue
		var sc: Array = ad.get("scale", [1.0, 1.0, 1.0])
		var off: Array = ad.get("offset", [0.0, 0.0, 0.0])
		g[bi] = Transform3D(t.basis * Basis.from_scale(Vector3(float(sc[0]), float(sc[1]), float(sc[2]))),
			t.origin + Vector3(float(off[0]), float(off[1]), float(off[2])))


## Optional per-frame limb stretch (pose entry `"scale": {bone: s}`): bone `s` is scaled by s along its own
## (posed) axis, i.e. toward its longest rest child, so the skinned geometry between the joints stretches, and
## every child (and descendant) is shifted by the added length with its own basis untouched: boot / knee /
## hand blocks keep their size. Absent or all-1 scales leave the pose unchanged.
static func apply_stretch(sk: Skeleton3D, rest: Array, g: Array, scale: Dictionary) -> void:
	var n: int = sk.get_bone_count()
	var shift: Array[Vector3] = []
	shift.resize(n)
	for bi: int in n:  # parents come before children in Skeleton3D
		var p: int = sk.get_bone_parent(bi)
		var sh: Vector3 = Vector3.ZERO
		if p >= 0:
			sh = shift[p]
			var sp: float = float(scale.get(sk.get_bone_name(p), 1.0))
			if absf(sp - 1.0) > 1e-6:
				var rp: Transform3D = rest[p]
				var ax: Vector3 = _stretch_axis(sk, rest, p)
				var posed: Vector3 = ((g[p] as Transform3D).basis * rp.basis.inverse()) * ax.normalized()
				# along-axis length of this child's rest offset
				var along: float = ((rest[bi] as Transform3D).origin - rp.origin).dot(ax.normalized())
				sh += posed * (sp - 1.0) * along
		shift[bi] = sh
	for bi: int in n:
		var t: Transform3D = g[bi]
		var s: float = float(scale.get(sk.get_bone_name(bi), 1.0))
		if absf(s - 1.0) > 1e-6:
			var posed_a: Vector3 = (t.basis * (rest[bi] as Transform3D).basis.inverse()) * _stretch_axis(sk, rest, bi).normalized()
			t.basis = _stretch_basis(posed_a, s - 1.0) * t.basis
		t.origin += shift[bi]
		g[bi] = t


## I + k * a a^T: scales by (1 + k) along the unit axis `a`, 1 elsewhere.
static func _stretch_basis(a: Vector3, k: float) -> Basis:
	return Basis(Vector3.RIGHT + a * (k * a.x), Vector3.UP + a * (k * a.y), Vector3.BACK + a * (k * a.z))


## Rest-space axis of a bone: toward its longest child (zero-length bones fall back to local Y).
static func _stretch_axis(sk: Skeleton3D, rest: Array, bi: int) -> Vector3:
	var best: Vector3 = Vector3.ZERO
	for c: int in sk.get_bone_count():
		if sk.get_bone_parent(c) == bi:
			var d: Vector3 = (rest[c] as Transform3D).origin - (rest[bi] as Transform3D).origin
			if d.length_squared() > best.length_squared():
				best = d
	return best if best.length_squared() > 1e-10 else (rest[bi] as Transform3D).basis.y


static func set_globals(sk: Skeleton3D, g: Array) -> void:
	for bi: int in sk.get_bone_count():
		var p: int = sk.get_bone_parent(bi)
		var local: Transform3D = g[bi] if p < 0 else (g[p] as Transform3D).affine_inverse() * (g[bi] as Transform3D)
		sk.set_bone_pose(bi, local)
