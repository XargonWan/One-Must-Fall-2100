## One 3D HAR on a transparent SubViewport for the HD selection / tournament screens: loads
## assets/hars/<har>/models/<har>.glb, recolours it with ALTPALS colours (har_recolor shader),
## loops the idle pose (AF anim 11, pose library) and either sways near side-on (pose library
## poses are side-plane fits) or spins like the MECHLAB turntable. Draw get_texture() where
## needed. Compatibility-renderer friendly (unshaded-free standard lights only).
class_name HarStage3D
extends SubViewport

const IDLE_ANIM: int = 11
const REPAIR_VIEW_SIZE: Vector2i = Vector2i(1920, 720) # repair-bay frame: 3x the turntable width, same height (Shadow's hands sit at +-3.7 u of a 4.3 u frame)
const REPAIR_FIN_UP_DEG: float = 62.0 # Nova: fin blades fanned up behind the head in the repair bay
const REPAIR_FOREARM_OUT_DEG: float = 9.0 # Nova: gauntlets flare outward at the bottom in the repair bay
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
var repair_box: AABB = AABB() # posed model bounds of the last set_repair_pose (skeleton-global units)


func _init() -> void:
	size = Vector2i(640, 720)
	transparent_bg = true
	own_world_3d = true
	var st: Node = SettingsRef.node()
	if st != null:
		st.configure_viewport(self)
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
	if st != null:
		st.configure_environment(env)
	we.environment = env
	add_child(we)
	var key: DirectionalLight3D = DirectionalLight3D.new()
	key.light_energy = 1.1
	key.light_color = Color(1.0, 0.97, 0.92)
	key.rotation_degrees = Vector3(-30, 25, 0)
	if st != null:
		st.configure_light(key)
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
	var cols: Array = colors.map(func(c: Variant) -> int: return int(c) if int(c) > 16 else posmod(int(c), 16))
	if cols.size() != 3:
		cols = [0, 0, 0]
	var sc: SpriteCache = SpriteCache.new()
	sc.setup(PackedColorArray(), SpriteCache.load_altpal(), [cols, cols])
	if ramp.size() >= 48:
		for i: int in range(1, 48):
			sc.base_palette[i] = ramp[i]
	_model = (load(path) as PackedScene).instantiate()
	_pivot.add_child(_model)
	var mat: ShaderMaterial = HarView3D.make_material(sc.base_palette, 0, name)
	HarMaterials.prepare(_model, name)
	for mi: Node in _model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = mat
	var ap: AnimationPlayer = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null:
		ap.stop()
	_sk = _model.find_child("Skeleton3D", true, false) as Skeleton3D
	HarSpin.attach(_sk)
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
	if spin:
		_setup_turntable()
	_add_blob()
	HarView3D.apply_pose(_sk, _rest, {}) # hides the repair-only bones (`_rp_`) outside the repair pose
	_process(0.0)


## Soft contact shadow under the feet (HarView3D.make_blob, follows Settings graphics/shadows).
var _blob: MeshInstance3D

func _add_blob() -> void:
	if _blob != null:
		_blob.queue_free()
		_blob = null
	var box: AABB = AABB()
	var first: bool = true
	for mi: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = _model.transform * (mi as MeshInstance3D).get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	if first:
		return
	var d: float = clampf(box.size.y * 0.42, 0.5, maxf(box.size.x, box.size.z) * 1.05)
	_blob = HarView3D.make_blob(d, d)
	if _blob == null:
		return
	_blob.rotation_degrees.x = -90.0 # flat on the floor
	_blob.position = Vector3(0.0, 0.01, 0.0) if spin else Vector3(box.get_center().x, 0.01, box.get_center().z)
	_pivot.add_child(_blob)


## MECHLAB turntable (anim 15 + har): the HAR stands in its rest T-pose on a thin round holo
## pedestal that rotates with it. Orthographic camera looking down 15 deg, the calibrated MECHLAB
## turntable camera (tools/blender/mechlab_render.py). The model is framed so its projected
## silhouette (sweep over a full turn) maps onto the original sprites' union box: call
## turntable_draw_rect(box) for the logical rect to draw the square texture into.
const TT_PITCH: float = 15.0
var _platform: Node3D
var _tt_top: float = 0.0 # projected model top (world units, camera up axis)
var _tt_bottom: float = 0.0 # projected model bottom
var _tt_ext: float = 1.0 # ortho size (square viewport)
var _tt_vc: float = 0.0 # projected centre of the viewport


## Rest-pose (T-pose, skinned) vertices of every mesh under `model`, in the model's own space
## (arms, spikes, wings, chains included). Used to frame the turntable by the REAL silhouette.
## Optional projection collects current world XY triangles, restricted to a rigid bone if supplied.
static func rest_points(model: Node3D, rigid_points: Dictionary = {}, projection: Dictionary = {}) -> PackedVector3Array:
	var pts: PackedVector3Array = PackedVector3Array()
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null or (not projection.is_empty() and not mi.is_visible_in_tree()):
			continue
		var to_model: Transform3D = Transform3D.IDENTITY
		var p: Node = mi
		while p != null and p != model:
			to_model = (p as Node3D).transform * to_model
			p = p.get_parent()
		var sk: Skeleton3D = mi.get_node_or_null(mi.skeleton) as Skeleton3D if mi.skin != null else null
		var skin_pose: Array[Transform3D] = []
		var rigid: Dictionary = {}
		if sk != null:
			for i: int in mi.skin.get_bind_count():
				var bi: int = mi.skin.get_bind_bone(i)
				if bi < 0:
					bi = sk.find_bone(mi.skin.get_bind_name(i))
				if rigid_points.has(bi) or projection.get("bone") == bi:
					rigid[i] = bi
				skin_pose.append(sk.get_bone_global_pose(bi) * mi.skin.get_bind_pose(i) if bi >= 0 else Transform3D.IDENTITY)
		for si: int in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES] if arr[Mesh.ARRAY_BONES] != null else PackedInt32Array()
			var wts: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS] if arr[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
			var per: int = bones.size() / maxi(1, vs.size())
			var start := pts.size()
			for vi: int in vs.size():
				var v: Vector3 = vs[vi]
				# Retain rigid geometry in bone space for fight registration.
				if not rigid_points.is_empty() and per > 0 and wts[vi * per] == 1.0:
					var bind := bones[vi * per]
					if rigid.has(bind) and rigid_points.has(rigid[bind]):
						rigid_points[rigid[bind]].append(mi.skin.get_bind_pose(bind) * v)
				if not skin_pose.is_empty() and per > 0 and bones.size() >= (vi + 1) * per:
					var acc: Vector3 = Vector3.ZERO
					var wsum: float = 0.0
					for k: int in per:
						var w: float = wts[vi * per + k]
						var bi2: int = bones[vi * per + k]
						if w > 0.0 and bi2 < skin_pose.size():
							acc += (skin_pose[bi2] * v) * w
							wsum += w
					if wsum > 0.0:
						v = acc / wsum
				pts.append(to_model * v)
			if not projection.is_empty():
				var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vs.size()))
				var triangles: PackedVector2Array = projection.triangles
				var xf := model.global_transform
				for j in range(0, indices.size() - 2, 3):
					var mark := triangles.size()
					for k in 3:
						var idx := indices[j + k]
						if projection.has("bone") and (per == 0 or rigid.get(bones[idx * per], -1) != projection.bone):
							triangles.resize(mark)
							break
						var point := xf * pts[start + idx]
						triangles.append(Vector2(point.x, point.y))
	return pts


## Turntable framing from the real rest-pose points (model space, feet NOT yet moved): spin axis =
## centre of the smallest circle around the points (xz), `radius` = the farthest point from that axis
## = the horizontal extent at the worst yaw, `h` = height. top/bottom = projected extent (camera
## pitched down `pitch`) over a FULL rotation: a point at radius r and height y reaches up to
## y*cos + r*sin (far side) and down to y*cos - r*sin (near side).
static func turntable_metrics(pts: PackedVector3Array, pitch: float = TT_PITCH) -> Dictionary:
	var lo: Vector3 = Vector3(INF, INF, INF)
	var hi: Vector3 = Vector3(-INF, -INF, -INF)
	for v: Vector3 in pts:
		lo = lo.min(v)
		hi = hi.max(v)
	if pts.is_empty():
		return {}
	var c: Vector2 = Vector2((lo.x + hi.x) * 0.5, (lo.z + hi.z) * 0.5)
	for i: int in 64: # Badoiu-Clarkson minimum enclosing circle
		var far: Vector2 = c
		var fd: float = -1.0
		for v: Vector3 in pts:
			var d: float = c.distance_squared_to(Vector2(v.x, v.z))
			if d > fd:
				fd = d
				far = Vector2(v.x, v.z)
		c += (far - c) / float(i + 2)
	var pr: float = deg_to_rad(pitch)
	var radius: float = 0.0
	var top: float = -INF
	var bottom: float = INF
	for v: Vector3 in pts:
		var r: float = c.distance_to(Vector2(v.x, v.z))
		radius = maxf(radius, r)
		var y: float = v.y - lo.y
		top = maxf(top, y * cos(pr) + r * sin(pr))
		bottom = minf(bottom, y * cos(pr) - r * sin(pr))
	return {"axis": c, "foot": lo.y, "radius": radius, "h": hi.y - lo.y, "top": top, "bottom": bottom}


## Developer/screenshot override: --tt-yaw=DEG freezes the turntable at that yaw.
static func dev_yaw() -> float:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--tt-yaw="):
			return a.trim_prefix("--tt-yaw=").to_float()
	return NAN


## Square-viewport extent that holds a spin of `radius` and a projected span of lo..top with margin.
const TT_MARGIN: float = 1.05
var tt_radius: float = 1.0 # worst-case horizontal radius (model or pedestal) over a full turn
var _tt_lo: float = 0.0
var _tt_h: float = 1.0


func _setup_turntable() -> void:
	_frames.clear() # rest pose = T-pose
	size = Vector2i(720, 720)
	var m: Dictionary = turntable_metrics(rest_points(_model))
	if m.is_empty():
		return
	var axis: Vector2 = m["axis"]
	_model.position = Vector3(-axis.x, -float(m["foot"]), -axis.y) # feet on y=0, centred on the spin axis
	var h: float = m["h"]
	var r: float = h * 0.24
	var t: float = h * 0.012 # thin, flat disc
	if _platform != null:
		_platform.queue_free()
	_platform = _make_platform(r, t)
	_pivot.add_child(_platform)
	var pr: float = deg_to_rad(TT_PITCH)
	tt_radius = maxf(float(m["radius"]), r)
	_tt_top = float(m["top"])
	_tt_h = h
	_tt_bottom = minf(float(m["bottom"]), -r * sin(pr) - t)
	var lo: float = _tt_bottom
	_tt_lo = lo
	_tt_ext = maxf(_tt_top - lo, 2.0 * tt_radius) * TT_MARGIN
	_tt_vc = (_tt_top + lo) * 0.5
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = _tt_ext
	var bs: Basis = Basis(Vector3.RIGHT, -pr)
	_cam.transform = Transform3D(bs, Vector3(0, _tt_vc * cos(pr), -_tt_vc * sin(pr)) + bs.z * 40.0)
	_cam.far = 200.0


## Interactive viewer (CODEX): the turntable driven from outside. yaw/pitch in degrees, zoom 1 = the
## whole spin (radius AND projected height) fits a viewport of `px` at the default pitch.
var view_manual: bool = false
var _view_yaw: float = 0.0


## Square-free fit: orthographic camera height (world units) that holds `radius` across and `span` up.
const VIEW_MARGIN: float = 1.22 # roomier than the turntable: the CODEX draws prev/next buttons over the view edges


static func view_extent(radius: float, span: float, aspect: float) -> float:
	return maxf(span, 2.0 * radius / maxf(aspect, 0.1)) * VIEW_MARGIN


func set_view(yaw_deg: float, pitch_deg: float, zoom: float, px: Vector2i) -> void:
	if not spin or _model == null:
		return
	view_manual = true
	_view_yaw = yaw_deg
	if size != px:
		size = px
	_cam.size = view_extent(tt_radius, _tt_top - _tt_lo, float(px.x) / float(px.y)) / maxf(zoom, 0.05)
	var pr: float = deg_to_rad(pitch_deg)
	var bs: Basis = Basis(Vector3.RIGHT, -pr)
	_cam.transform = Transform3D(bs, Vector3(0, _tt_vc * cos(pr), -_tt_vc * sin(pr)) + bs.z * 40.0)


## Logical rect for the turntable texture so the whole spin (radius AND projected height) fits
## inside `area` with the model as big as possible, centred on area, feet/pedestal on its bottom.
func turntable_fit_rect(area: Rect2) -> Rect2:
	var k: float = turntable_fit_scale(tt_radius, _tt_top - _tt_lo, area)
	var side: float = _tt_ext * k
	var cx: float = area.get_center().x
	var bottom: float = area.end.y - maxf(0.0, area.size.y - (_tt_top - _tt_lo) * k) * 0.35 # sit a little above the floor if height is spare
	var top: float = bottom - (_tt_vc + _tt_ext * 0.5 - _tt_lo) * k
	return Rect2(cx - side * 0.5, top, side, side)


## Logical px per world unit so radius*TT_MARGIN <= area half-width and span*TT_MARGIN <= height.
static func turntable_fit_scale(radius: float, span: float, area: Rect2) -> float:
	return minf(area.size.x * 0.5 / (maxf(radius, 0.001) * TT_MARGIN), area.size.y / (maxf(span, 0.001) * TT_MARGIN))


## Logical rect for the turntable texture so the model's projected height equals `box` (the union
## of the original anim 15+har sprites), feet on box bottom, centred on box. The viewport itself
## always holds the full spin radius (see _setup_turntable), so nothing is clipped at any yaw.
func turntable_draw_rect(box: Rect2) -> Rect2:
	var st: float = _tt_h * cos(deg_to_rad(TT_PITCH)) + tt_radius * sin(deg_to_rad(TT_PITCH)) * 0.5 # sprite-box top (as before)
	var sb: float = -_tt_h * 0.08 * sin(deg_to_rad(TT_PITCH))
	var k: float = box.size.y / maxf(0.001, st - sb) # logical px per world unit
	var side: float = _tt_ext * k
	var top: float = box.position.y - (_tt_vc + _tt_ext * 0.5 - st) * k
	return Rect2(box.get_center().x - side * 0.5, top, side, side)


static func _make_platform(r: float, t: float) -> Node3D:
	var root: Node3D = Node3D.new()
	var top: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = r
	cyl.bottom_radius = r * 1.06
	cyl.height = t
	cyl.radial_segments = 16 # low-poly facets
	cyl.rings = 1
	top.mesh = cyl
	top.position.y = -t * 0.5
	var dark: StandardMaterial3D = StandardMaterial3D.new()
	dark.albedo_color = Color(0.03, 0.09, 0.07)
	dark.roughness = 0.6
	top.material_override = dark
	root.add_child(top)
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(0.3, 1.0, 0.6)
	for k: int in 2: # glowing rim + inner ring (rotation reads on the inner ring's facets)
		var ring: MeshInstance3D = MeshInstance3D.new()
		var tor: TorusMesh = TorusMesh.new()
		var rr: float = r * (1.0 if k == 0 else 0.62)
		var th: float = t * (0.35 if k == 0 else 0.18)
		tor.outer_radius = rr + th
		tor.inner_radius = rr - th
		tor.rings = 16 if k == 0 else 8
		tor.ring_segments = 4
		ring.mesh = tor
		ring.material_override = glow
		ring.position.y = 0.002 if k == 1 else -t * 0.1
		root.add_child(ring)
	return root


## Repair-bay pose (VS.BK anim 5, the plug report HAR picture): the HAR faces the camera, rest
## (T-)pose with both upper arms lowered `arm_deg` below horizontal, no idle loop or sway, and an
## orthographic camera framing the model's height exactly (draw the texture over the sprite's
## body rect: viewport height = model height).
var repair: bool = false

## Repair-pose-only part adjustments per har_id (see HarView3D.apply_repair_adjust): {bone: {offset, scale, hide}}.
## Fights, menus and the turntable never read this table.
## Katana (5): blades re-rooted toward the belt line, longer and thinner (R3); thighs/shins/feet pulled to the sprite's
## leg layout, right leg and both feet narrower (R10-R12). Offsets are skeleton units (z = screen horizontal, -z = to the
## viewer's right); the crest wings, V and chest spike pairs are `_rp_` bones shown by the repair pose alone.
const REPAIR_PART_ADJ: Dictionary = {
	# Flail (docs/comparison/FLAIL_DETAILS.md stage 3): the sprite slab stops ~10 px short of the model's thin end tips
	7: {
		"x_flail_tip_r": {"scale": [1.0, 0.05, 1.0]},
		"x_flail_tip_l": {"scale": [1.0, 0.05, 1.0]},
		# the sprite has the slanted strut (x_flail_rp_strut_*) instead of arm rod + ball + fist
		"upperarm_r": {"hide": true}, "upperarm_l": {"hide": true},
		"forearm_r": {"hide": true}, "forearm_l": {"hide": true},
		"hand_r": {"hide": true}, "hand_l": {"hide": true},
		# the sprite drums hang ~4 px lower than the turntable's
		"foot_r": {"offset": [0.0, -0.07, 0.0]}, "foot_l": {"offset": [0.0, -0.07, 0.0]},
	},
	# Shredder (docs/comparison/SHREDDER_DETAILS.md R2, step 2): the sprite arms are slimmer than the turntable tubes,
	# the claws smaller (cross-section only: the wrist end stays put, offset along the arm keeps it on the wrist pin),
	# the legs spread (right leg 4 px out, the turntable agrees with the combat-pose legs) and the feet wider
	6: {
		"upperarm_r": {"scale": [0.8, 1.0, 0.8]}, "upperarm_l": {"scale": [0.8, 1.0, 0.8]},
		"forearm_r": {"scale": [0.8, 1.0, 0.8]}, "forearm_l": {"scale": [0.8, 1.0, 0.8]},
		"hand_r": {"offset": [0.0, 0.20, 0.0], "scale": [0.7, 1.0, 0.7]}, "hand_l": {"offset": [0.0, 0.20, 0.0], "scale": [0.7, 1.0, 0.7]},
		"thigh_r": {"offset": [0.0, 0.0, 0.13]}, "shin_r": {"offset": [0.0, 0.0, 0.13]},
		"foot_r": {"offset": [0.0, 0.0, 0.09], "scale": [1.0, 1.0, 1.28]}, "foot_l": {"offset": [0.0, 0.0, -0.05], "scale": [1.0, 1.0, 1.28]},
	},
	5: {
		"x_katana_blade_l": {"offset": [0.0, 0.02, -0.2], "scale": [0.6, 1.05, 0.6]},
		"x_katana_blade_r": {"offset": [0.0, 0.02, 0.2], "scale": [0.6, 1.05, 0.6]},
		"thigh_l": {"offset": [0.0, 0.0, -0.15]},
		"shin_l": {"offset": [0.0, 0.0, -0.15]},
		"foot_l": {"offset": [0.0, 0.0, -0.15]},
		"thigh_r": {"offset": [0.0, 0.0, -0.1]},
		"shin_r": {"offset": [0.0, 0.0, -0.1]},
		"foot_r": {"offset": [0.0, 0.0, -0.1]},
	},
}


## fore_down: the forearm hangs straight down from the elbow (sprite arms bent like Nova's), not a straight rod.
func set_repair_pose(arm_deg: float, fore_down: bool = false, fore_out_deg: float = NAN, blade_deg: float = NAN, adj: Dictionary = {}, wing_deg: float = NAN, arm_len: float = 1.0) -> void:
	repair = true
	# the T-pose arms reach past the 640 px turntable frame: a wider frame (same height = same scale, ortho size is
	# vertical) so no arm tip / hand is ever clipped by the viewport edge
	size = REPAIR_VIEW_SIZE
	if adj.is_empty():
		adj = REPAIR_PART_ADJ.get(har_id, {})
	adj = adj.duplicate(true)
	if _blob != null: # hangs in the repair cage: no floor contact
		_blob.visible = false
	_frames.clear()
	if _model == null or _sk == null:
		return
	_model.basis = HarView3D.view_basis(90.0, true)
	_pivot.rotation = Vector3.ZERO
	var down: Vector3 = Vector3.DOWN
	if _sk.is_inside_tree():
		down = (_sk.global_transform.basis.inverse() * Vector3.DOWN).normalized()
	var pose: Dictionary = {}
	# Nova (the only HAR with fin bones): the sprite's gauntlets flare outward at the bottom
	var fore_out: float = deg_to_rad(REPAIR_FOREARM_OUT_DEG) if _sk.find_bone("x_nova_fin_l") >= 0 else 0.0
	if not is_nan(fore_out_deg): # per-HAR override (Katana: forearms fold inward, negative)
		fore_out = deg_to_rad(fore_out_deg)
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
		if absf(arm_len - 1.0) > 1e-4: # shorten the arm parts along their own axis (Gargoyle R4: sprite arms are shorter)
			for lb: String in ["upperarm_", "forearm_"]:
				var la: Dictionary = adj.get(lb + side, {})
				var ls: Array = la.get("scale", [1.0, 1.0, 1.0])
				la["scale"] = [ls[0], float(ls[1]) * arm_len, ls[2]]
				adj[lb + side] = la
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
			var d: Vector3 = q * (o - piv) * arm_len + piv - o # arm_len < 1 pulls every arm child toward the shoulder
			var bq: Quaternion = q
			if fore_down:
				var q2: Quaternion = Quaternion((q * dir).normalized(), (down * cos(fore_out) + h.normalized() * sin(fore_out)).normalized())
				var el: Vector3 = q * (_rest[fa].origin - piv) + piv
				var fp: int = b
				while fp >= 0 and fp != fa:
					fp = _sk.get_bone_parent(fp)
				if fp == fa:
					d = q2 * (q * (o - piv) + piv - el) + el - o
					bq = q2 * q
			# arm blades (x_*_blade_*) stay upright like the sprite's: follow the hilt, do not rotate
			if _sk.get_bone_name(b).begins_with("x_") and "_blade_" in _sk.get_bone_name(b):
				bq = Quaternion.IDENTITY
				if not is_nan(blade_deg): # blade points outward, blade_deg below horizontal (Katana)
					var bdir: Vector3 = _rest[b].basis.y.normalized()
					var bt: Vector3 = h.normalized() * cos(deg_to_rad(blade_deg)) + down * sin(deg_to_rad(blade_deg))
					bq = Quaternion(bdir, bt.normalized())
			pose[_sk.get_bone_name(b)] = [bq.x, bq.y, bq.z, bq.w, d.x, d.y, d.z]
	# Nova's fin blades fan UP behind the head in the repair-bay sprite (dark spikes), not out sideways like the T-pose
	for side2: String in ["l", "r"]:
		var fin: int = _sk.find_bone("x_nova_fin_" + side2)
		if fin < 0:
			continue
		var fdir: Vector3 = _rest[fin].basis.y.normalized()
		var fup: Vector3 = -down
		var fh: Vector3 = fdir - fup * fdir.dot(fup)
		if fh.length() < 0.01:
			continue
		var ft: Vector3 = fh.normalized() * cos(deg_to_rad(REPAIR_FIN_UP_DEG)) + fup * sin(deg_to_rad(REPAIR_FIN_UP_DEG))
		var fq: Quaternion = Quaternion(fdir, ft.normalized())
		pose["x_nova_fin_" + side2] = [fq.x, fq.y, fq.z, fq.w, 0.0, 0.0, 0.0]
	# Gargoyle: wings (wing_root_* chain, rooted on the back) stand up/out in the repair-bay sprite; wing_deg turns the whole
	# chain about the view-depth axis, positive = raise (screen-plane rotation about the wing root)
	if not is_nan(wing_deg):
		for side3: String in ["l", "r"]:
			var wr: int = _sk.find_bone("wing_root_" + side3)
			var ua3: int = _sk.find_bone("upperarm_" + side3)
			if wr < 0 or ua3 < 0:
				continue
			var fwd: Vector3 = (_rest[_sk.find_bone("forearm_" + side3)].origin - _rest[ua3].origin).normalized()
			var out3: Vector3 = (fwd - down * fwd.dot(down)).normalized()
			var axis: Vector3 = down.cross(out3).normalized()
			var wq: Quaternion = Quaternion(axis, deg_to_rad(wing_deg))
			var wpiv: Vector3 = _rest[wr].origin
			for b3: int in _sk.get_bone_count():
				var p3: int = b3
				while p3 >= 0 and p3 != wr:
					p3 = _sk.get_bone_parent(p3)
				if p3 != wr:
					continue
				var o3: Vector3 = _rest[b3].origin
				var d3: Vector3 = wq * (o3 - wpiv) + wpiv - o3
				pose[_sk.get_bone_name(b3)] = [wq.x, wq.y, wq.z, wq.w, d3.x, d3.y, d3.z]
	HarView3D.apply_pose(_sk, _rest, {"b": pose, "repair": true, "adj": adj})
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
	repair_box = box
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
		var fy: float = dev_yaw()
		_pivot.rotation.y = -_t * 0.6 if is_nan(fy) else -deg_to_rad(fy)
		if view_manual:
			_pivot.rotation.y = -deg_to_rad(_view_yaw)
	else:
		_pivot.rotation.y = deg_to_rad((1.0 if mirror else -1.0) * (16.0 + 10.0 * sin(_t * 0.7)))


## Hands the posed robot (and its lights) to another 3D world (BayView3D): the model keeps its pose, is scaled so the
## posed bounds are `body.size.y` logical px tall (1 px = `px` m) and centred on the body rect centre. The stage's own
## viewport stops rendering.
func release_to(root: Node3D, body: Rect2, px: float, logical: Vector2, x_comp: float = 1.0) -> void:
	if _pivot == null or repair_box.size.y <= 0.0:
		return
	var k: float = body.size.y * px / repair_box.size.y
	var c: Vector3 = repair_box.get_center()
	var centre: Vector3 = Vector3((body.get_center().x - logical.x * 0.5) * px, (logical.y * 0.5 - body.get_center().y) * px, 0.0)
	_pivot.reparent(root, false)
	# x_comp: the screen maps logical x and y with different factors (HoloLayout); the robot keeps its own aspect
	_pivot.scale = Vector3(k * x_comp, k, k)
	_pivot.position = centre - Vector3(c.x * k * x_comp, c.y * k, c.z * k)
	for n: Node in get_children():
		if n is Light3D:
			n.reparent(root, false)
	render_target_update_mode = SubViewport.UPDATE_DISABLED
