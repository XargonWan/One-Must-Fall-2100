## Data-driven 3D effects for HAR special moves and projectiles (presentation only).
## data/hars/effects.json maps (har, anim id) of sim effect objects (Projectile/FxObject spawned by
## AF 'm' tags) and of the HARs' own move animations (effects painted into the original body sprites)
## to presets built from CPUParticles3D, soft glow quads, crackling arcs and rings, rendered inside
## HarView3D's SubViewport so they sort with the 3D fighters. Effects follow the sim objects'
## positions every frame and live exactly as long as the object / animation; nothing is written
## back to the sim. The original sprite stays as fallback for objects without a preset
## (`covers()` tells the caller which sprites to skip). Inventory: docs/design/HAR_EFFECTS.md.
extends RefCounted

const PX: float = 0.05
const DATA_PATH: String = "res://data/hars/effects.json"
const SHADER: Shader = preload("res://src/presentation/har_fx.gdshader")
const COMPONENTS: Array[String] = ["glow", "particles", "particles2", "arcs", "rings", "streak"]

var data: Dictionary = {}
var root: Node3D
var palette: PackedColorArray
var har_names: Array = []
var quality: int = 2 # graphics/particles: 0 off, 1 low, 2 high
var _live: Dictionary = {} # key -> Emitter
var _dying: Array = [] # [Emitter, seconds left]
var log_unmapped: bool = "--fx-log" in OS.get_cmdline_user_args() # dev: print sprite-fallback effect objects
var _logged: Dictionary = {}
static var _soft_tex: Texture2D


# ---- data ----------------------------------------------------------------------------------

static func load_data(path: String = DATA_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


## Preset name for a spawned object of `har` playing AF animation `anim_id` ("" = none).
static func object_preset(d: Dictionary, har: String, anim_id: int) -> String:
	return _lookup(d, "objects", har, anim_id)


## Preset name for the HAR body while it plays `anim_id` ("" = none).
static func body_preset(d: Dictionary, har: String, anim_id: int) -> String:
	return _lookup(d, "body", har, anim_id)


static func _lookup(d: Dictionary, section: String, har: String, anim_id: int) -> String:
	var per: Variant = (d.get(section, {}) as Dictionary).get(har, {})
	if not per is Dictionary:
		return ""
	var v: Variant = (per as Dictionary).get(str(anim_id), "")
	if v is Dictionary:
		v = (v as Dictionary).get("preset", "")
	var name: String = str(v)
	return name if (d.get("presets", {}) as Dictionary).has(name) else ""


## Problems in the mapping (unknown presets/components, bad keys); empty = valid.
static func validate(d: Dictionary) -> PackedStringArray:
	var errs: PackedStringArray = []
	var presets: Dictionary = d.get("presets", {})
	if presets.is_empty():
		errs.append("no presets")
	for pn: String in presets:
		var p: Dictionary = presets[pn]
		for k: String in p:
			if not (k in COMPONENTS or k in ["hide_sprite", "z", "note"]):
				errs.append("%s: unknown key %s" % [pn, k])
	for section: String in ["objects", "body"]:
		for har: String in d.get(section, {}):
			for a: String in d[section][har]:
				if not a.is_valid_int():
					errs.append("%s/%s: bad anim id %s" % [section, har, a])
				var v: Variant = d[section][har][a]
				var name: String = str((v as Dictionary).get("preset", "")) if v is Dictionary else str(v)
				if not presets.has(name):
					errs.append("%s/%s/%s: unknown preset %s" % [section, har, a, name])
	for k: String in ["stasis"]:
		if d.has(k) and not presets.has(str(d[k])):
			errs.append("%s: unknown preset %s" % [k, d[k]])
	return errs


# ---- runtime -------------------------------------------------------------------------------

func setup(parent: Node, p_har_names: Array, p_palette: PackedColorArray, p_quality: int, p_data: Dictionary = {}) -> void:
	data = p_data if not p_data.is_empty() else load_data()
	har_names = p_har_names
	palette = p_palette
	quality = p_quality
	root = Node3D.new()
	root.name = "HarFx"
	parent.add_child(root)


## True when the sim object's original sprite is replaced by a 3D preset (caller skips drawing it).
func covers(o: SimObject, player: int) -> bool:
	if quality <= 0 or o is Har or player < 0 or player >= har_names.size():
		return false
	var pn: String = object_preset(data, har_names[player], o.anim_id)
	return pn != "" and bool((data.presets[pn] as Dictionary).get("hide_sprite", true))


## Called once per rendered frame. `objs` = [[key, preset, player, rect (logical px), face_right, z]].
func update_list(objs: Array, dt: float) -> void:
	var seen: Dictionary = {}
	for e: Array in objs:
		var key: String = e[0]
		seen[key] = true
		var em: Emitter = _live.get(key)
		if em == null or em.preset != e[1]:
			if em != null:
				_retire(em)
			em = Emitter.new(self, e[1], data.presets[e[1]], int(e[2]))
			root.add_child(em)
			_live[key] = em
		em.place(e[3], e[4], float(e[5]))
		em.tick(dt)
	for key: String in _live.keys():
		if not seen.has(key):
			_retire(_live[key])
			_live.erase(key)
	for d: Array in _dying:
		d[1] -= dt
		(d[0] as Emitter).tick(dt)
	for d: Array in _dying.filter(func(x: Array) -> bool: return x[1] <= 0.0):
		(d[0] as Emitter).queue_free()
	_dying = _dying.filter(func(x: Array) -> bool: return x[1] > 0.0)


## Collects the effect list from the sim (objects, HAR bodies, stasis) and updates the emitters.
## rect_of(o) returns the object's current sprite rect in logical px (Rect2() when it has none);
## har_z[i] is fighter i's model depth in HarView3D.
func update(sim: MatchSim, rect_of: Callable, owner_of: Callable, har_z: Array, dt: float) -> void:
	if root == null:
		return
	var objs: Array = []
	if quality > 0:
		for o: SimObject in sim.objects:
			if o is Announcement:
				continue
			var p: int = int(owner_of.call(o))
			if p < 0 or p >= har_names.size():
				continue
			var r: Rect2 = rect_of.call(o)
			if r.size == Vector2.ZERO:
				r = Rect2(o.px() - 4, o.py() - 4, 8, 8)
			var fr: bool = o.direction == ArenaConst.FACE_RIGHT
			var zz: float = float(har_z[p]) + 1.0
			if o is Har:
				var h: Har = o as Har
				var bp: String = body_preset(data, har_names[p], h.anim_id)
				if bp != "":
					objs.append(["b%d" % p, bp, p, r, fr, zz])
				if h.in_stasis_ticks > 0 and data.has("stasis"):
					objs.append(["s%d" % p, str(data.stasis), 1 - p, r, fr, zz])
			else:
				var op: String = object_preset(data, har_names[p], o.anim_id)
				if op == "" and log_unmapped and not _logged.has("%d:%d" % [p, o.anim_id]):
					_logged["%d:%d" % [p, o.anim_id]] = true
					print("FX_UNMAPPED %s object anim %d (%s)" % [har_names[p], o.anim_id, o.get_class()])
				if op != "":
					objs.append(["o%d" % o.get_instance_id(), op, p, r, fr, zz + 0.5])
	update_list(objs, dt)


func clear() -> void:
	for k: String in _live:
		(_live[k] as Node).queue_free()
	_live.clear()
	for d: Array in _dying:
		(d[0] as Node).queue_free()
	_dying.clear()


func _retire(em: Emitter) -> void:
	_dying.append([em, em.stop()])


## Player colour channel ch (0..2) of player p, bright shade; '#rrggbb' or 'pN' strings in presets.
func color(spec: Variant, player: int) -> Color:
	var s: String = str(spec)
	if s.begins_with("p") and s.length() == 2:
		var i: int = player * 48 + clampi(s.substr(1).to_int() - 1, 0, 2) * 16 + 13
		return palette[i] if i < palette.size() else Color.WHITE
	return Color.from_string(s, Color.WHITE)


static func soft_texture() -> Texture2D:
	if _soft_tex == null:
		var g: Gradient = Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color.BLACK)
		g.add_point(0.35, Color(0.75, 0.75, 0.75))
		var t: GradientTexture2D = GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_soft_tex = t
	return _soft_tex


static func material(tint: Color = Color.WHITE, textured: bool = true, cover: float = 0.45) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("tex", soft_texture())
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("use_tex", 1.0 if textured else 0.0)
	m.set_shader_parameter("cover", cover)
	return m


static func to3d(p: Vector2, z: float) -> Vector3:
	return Vector3((p.x - 160.0) * PX, (200.0 - p.y) * PX, z)


# ---- one live effect -----------------------------------------------------------------------

class Emitter:
	extends Node3D

	var fx: RefCounted
	var preset: String
	var cfg: Dictionary
	var player: int
	var rect: Rect2 = Rect2()
	var face_right: bool = true
	var t: float = 0.0
	var fade: float = 1.0
	var stopping: bool = false
	var glows: Array = [] # [MeshInstance3D, cfg]
	var parts: Array = [] # [CPUParticles3D, cfg]
	var arc_mesh: ImmediateMesh
	var arc_mi: MeshInstance3D
	var arc_next: float = 0.0
	var ring_mesh: ImmediateMesh
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()

	func _init(p_fx: RefCounted, p_preset: String, p_cfg: Dictionary, p_player: int) -> void:
		fx = p_fx
		preset = p_preset
		cfg = p_cfg
		player = p_player
		rng.seed = hash(p_preset) ^ p_player
		var q: int = fx.quality
		for g: Variant in _list(cfg.get("glow")):
			var gc: Dictionary = g
			var mi: MeshInstance3D = MeshInstance3D.new()
			var qm: QuadMesh = QuadMesh.new()
			qm.size = Vector2.ONE
			mi.mesh = qm
			mi.material_override = fx.material(fx.color(gc.get("color", "#ffffff"), player), true, float(gc.get("cover", 0.45)))
			add_child(mi)
			glows.append([mi, gc])
		for key: String in ["particles", "particles2"]:
			if cfg.has(key):
				var pc: Dictionary = cfg[key]
				var cp: CPUParticles3D = _make_particles(pc, q)
				add_child(cp)
				parts.append([cp, pc])
		if cfg.has("arcs"):
			arc_mesh = ImmediateMesh.new()
			arc_mi = MeshInstance3D.new()
			arc_mi.mesh = arc_mesh
			arc_mi.material_override = fx.material(Color.WHITE, false, float((cfg.arcs as Dictionary).get("cover", 0.6)))
			add_child(arc_mi)
		if cfg.has("rings") or cfg.has("streak"):
			ring_mesh = ImmediateMesh.new()
			var rm: MeshInstance3D = MeshInstance3D.new()
			rm.mesh = ring_mesh
			rm.material_override = fx.material(Color.WHITE, false, 0.35)
			add_child(rm)

	static func _list(v: Variant) -> Array:
		if v is Array:
			return v
		return [] if v == null else [v]

	func _make_particles(pc: Dictionary, q: int) -> CPUParticles3D:
		var cp: CPUParticles3D = CPUParticles3D.new()
		cp.amount = maxi(1, int(float(pc.get("amount", 16)) * (1.0 if q >= 2 else 0.5)))
		cp.lifetime = float(pc.get("lifetime", 0.5))
		cp.explosiveness = float(pc.get("explosiveness", 0.0))
		cp.randomness = 0.5
		cp.local_coords = bool(pc.get("local", false))
		cp.fixed_fps = 0
		var qm: QuadMesh = QuadMesh.new()
		qm.size = Vector2.ONE * float(pc.get("size", 3.0)) * PX
		var stretch: float = float(pc.get("stretch", 1.0))
		if stretch != 1.0:
			qm.size.x *= stretch
		cp.mesh = qm
		cp.material_override = fx.material(Color.WHITE, true, float(pc.get("cover", 0.4)))
		cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		cp.emission_box_extents = Vector3(0.05, 0.05, 0.05)
		cp.spread = float(pc.get("spread", 30.0))
		cp.flatness = 1.0
		cp.initial_velocity_min = float(pc.get("speed", 20.0)) * 0.6 * PX
		cp.initial_velocity_max = float(pc.get("speed", 20.0)) * PX
		cp.gravity = Vector3(0, -float(pc.get("gravity", 0.0)) * PX, 0)
		cp.damping_min = float(pc.get("damping", 0.0)) * PX
		cp.damping_max = cp.damping_min
		cp.scale_amount_min = 0.6
		cp.scale_amount_max = 1.0
		var grow: float = float(pc.get("grow", 0.3))
		var sc: Curve = Curve.new()
		sc.max_value = maxf(1.0, grow)
		sc.add_point(Vector2(0, 1))
		sc.add_point(Vector2(1, grow))
		cp.scale_amount_curve = sc
		cp.angle_min = 0.0
		cp.angle_max = 360.0 if bool(pc.get("rotate", true)) else 0.0
		var g: Gradient = Gradient.new()
		var c0: Color = fx.color(pc.get("color", "#ffffff"), player)
		var c1: Color = fx.color(pc.get("color_end", pc.get("color", "#ffffff")), player)
		c1.a = float(pc.get("alpha_end", 0.0))
		c0.a = float(pc.get("alpha", 1.0))
		g.set_color(0, c0)
		g.set_color(1, c1)
		if pc.has("color_mid"):
			g.add_point(0.35, fx.color(pc.color_mid, player))
		cp.color_ramp = g
		return cp

	## rect in logical px, face_right, model depth z.
	func place(r: Rect2, fr: bool, z: float) -> void:
		rect = r
		face_right = fr
		position = Vector3(0, 0, z)
		var c: Vector2 = r.get_center()
		var s: float = 1.0 if fr else -1.0
		for gp: Array in glows:
			var mi: MeshInstance3D = gp[0]
			var gc: Dictionary = gp[1]
			var off: Array = gc.get("offset", [0, 0])
			var at: Vector2 = c + Vector2(float(off[0]) * r.size.x * s, float(off[1]) * r.size.y)
			var sz: Vector2
			if gc.get("fit", "rect") == "rect":
				sz = r.size * float(gc.get("scale", 1.4))
			else:
				sz = Vector2.ONE * float(gc.get("size", 16.0))
			var p3: Vector3 = fx.to3d(at, 0.0)
			mi.position = Vector3(p3.x, p3.y, float(gc.get("z", 0.0)))
			mi.scale = Vector3(sz.x * PX, sz.y * PX, 1.0)
		for pp: Array in parts:
			var cp: CPUParticles3D = pp[0]
			var pc: Dictionary = pp[1]
			var rr: Rect2 = _region(r, pc)
			var cc: Vector3 = fx.to3d(rr.get_center(), 0.0)
			cp.position = Vector3(cc.x, cc.y, float(pc.get("z", 0.0)))
			cp.emission_box_extents = Vector3(maxf(0.02, rr.size.x * 0.5 * PX), maxf(0.02, rr.size.y * 0.5 * PX), 0.02)
			var d: Array = pc.get("dir", [0, -1])
			cp.direction = Vector3(float(d[0]) * s, -float(d[1]), 0.0)

	## Sub-rect `c.region` = [x0, y0, x1, y1] fractions of r, x measured from the front (facing side).
	func _region(r: Rect2, c: Dictionary) -> Rect2:
		var region: Array = c.get("region", [0, 0, 1, 1])
		var rx0: float = float(region[0])
		var rx1: float = float(region[2])
		var x0: float = r.position.x + (rx0 if face_right else 1.0 - rx1) * r.size.x
		var x1: float = r.position.x + (rx1 if face_right else 1.0 - rx0) * r.size.x
		var y0: float = r.position.y + float(region[1]) * r.size.y
		var y1: float = r.position.y + float(region[3]) * r.size.y
		return Rect2(x0, y0, x1 - x0, y1 - y0)

	func tick(dt: float) -> void:
		t += dt
		if stopping:
			fade = maxf(0.0, fade - dt * 4.0)
		for gp: Array in glows:
			var gc: Dictionary = gp[1]
			var mat: ShaderMaterial = (gp[0] as MeshInstance3D).material_override
			var pulse: float = float(gc.get("pulse", 0.0))
			var a: float = float(gc.get("alpha", 0.8)) * (1.0 - pulse * 0.5 * (1.0 + sin(t * TAU * float(gc.get("rate", 2.0)))))
			var col: Color = fx.color(gc.get("color", "#ffffff"), player)
			col.a = a * fade
			mat.set_shader_parameter("tint", col)
		if arc_mesh != null:
			arc_next -= dt
			if stopping:
				arc_mesh.clear_surfaces()
			elif arc_next <= 0.0:
				arc_next = float((cfg.arcs as Dictionary).get("refresh", 0.08))
				_build_arcs()
		if ring_mesh != null:
			_build_rings()

	## Stops emitting; returns how long the emitter needs to fade out.
	func stop() -> float:
		stopping = true
		var life: float = 0.3
		for pp: Array in parts:
			(pp[0] as CPUParticles3D).emitting = false
			life = maxf(life, (pp[0] as CPUParticles3D).lifetime)
		return life

	# crackling lightning: jagged polylines (midpoint displacement) drawn as thin quads
	func _build_arcs() -> void:
		var ac: Dictionary = cfg.arcs
		arc_mesh.clear_surfaces()
		var n: int = int(ac.get("count", 3))
		if fx.quality < 2:
			n = maxi(1, n / 2)
		var col: Color = fx.color(ac.get("color", "#bff6ff"), player)
		var core: Color = fx.color(ac.get("core", "#ffffff"), player)
		var w: float = float(ac.get("width", 1.2)) * PX
		var mode: String = ac.get("mode", "radial")
		var r: Rect2 = _region(rect, ac).grow(float(ac.get("grow", 0.0)))
		var c: Vector2 = r.get_center()
		arc_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		var any: bool = false
		for k: int in n:
			var a: Vector2
			var b: Vector2
			match mode:
				"span": # across the rect, left to right
					a = Vector2(r.position.x, rng.randf_range(r.position.y, r.end.y))
					b = Vector2(r.end.x, rng.randf_range(r.position.y, r.end.y))
				"body": # between two random points of the rect
					a = Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
					b = Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
				_: # radial from the centre to the rect's ellipse
					var ang: float = rng.randf() * TAU
					a = c
					b = c + Vector2(cos(ang) * r.size.x * 0.5, sin(ang) * r.size.y * 0.5) * rng.randf_range(0.7, 1.15)
			var pts: Array[Vector2] = [a, b]
			var jit: float = float(ac.get("jitter", 0.25)) * a.distance_to(b)
			for lvl: int in 3:
				var nxt: Array[Vector2] = []
				for i: int in pts.size() - 1:
					var m: Vector2 = (pts[i] + pts[i + 1]) * 0.5
					var nrm: Vector2 = (pts[i + 1] - pts[i]).orthogonal().normalized()
					nxt.append(pts[i])
					nxt.append(m + nrm * rng.randf_range(-jit, jit))
				nxt.append(pts[-1])
				pts = nxt
				jit *= 0.5
			_strip(arc_mesh, pts, w * 2.6, Color(col, 0.55 * fade))
			_strip(arc_mesh, pts, w, Color(core, 0.95 * fade), 0.01)
			any = true
		if any:
			arc_mesh.surface_end()

	func _strip(m: ImmediateMesh, pts: Array[Vector2], w: float, col: Color, dz: float = 0.0) -> void:
		for i: int in pts.size() - 1:
			var p0: Vector3 = fx.to3d(pts[i], dz)
			var p1: Vector3 = fx.to3d(pts[i + 1], dz)
			var d: Vector3 = (p1 - p0)
			var nrm: Vector3 = Vector3(-d.y, d.x, 0).normalized() * w * 0.5
			for v: Vector3 in [p0 - nrm, p0 + nrm, p1 + nrm, p0 - nrm, p1 + nrm, p1 - nrm]:
				m.surface_set_color(col)
				m.surface_add_vertex(v)

	# expanding ellipses (stasis/teleport) and vertical shimmer streaks
	func _build_rings() -> void:
		ring_mesh.clear_surfaces()
		ring_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		var c: Vector2 = rect.get_center()
		var drew: bool = false
		if cfg.has("rings"):
			var rc: Dictionary = cfg.rings
			var n: int = int(rc.get("count", 3))
			var period: float = float(rc.get("period", 1.2))
			var col: Color = fx.color(rc.get("color", "#ffe08a"), player)
			var w: float = float(rc.get("width", 1.5))
			for k: int in n:
				var ph: float = fposmod(t / period + float(k) / n, 1.0)
				var rad: Vector2 = rect.size * 0.5 * lerpf(float(rc.get("from", 0.4)), float(rc.get("to", 1.2)), ph)
				rad.y *= float(rc.get("flat", 0.35))
				var cy: float = c.y + (float(rc.get("rise", 0.0)) * (ph - 0.5) * rect.size.y)
				var a: float = sin(ph * PI) * float(rc.get("alpha", 0.7)) * fade
				var seg: int = 28
				var pts: Array[Vector2] = []
				for i: int in seg + 1:
					var ang: float = TAU * i / seg
					pts.append(Vector2(c.x + cos(ang) * rad.x, cy + sin(ang) * rad.y))
				_strip(ring_mesh, pts, w * PX, Color(col, a))
				drew = true
		if cfg.has("streak"):
			var sc: Dictionary = cfg.streak
			var n2: int = int(sc.get("count", 8))
			var col2: Color = fx.color(sc.get("color", "#ffffff"), player)
			for k: int in n2:
				var u: float = fposmod(k * 0.618 + t * float(sc.get("drift", 0.15)), 1.0)
				var x: float = rect.position.x + u * rect.size.x
				var ph2: float = fposmod(t * float(sc.get("rate", 1.5)) + k * 0.37, 1.0)
				var len: float = rect.size.y * float(sc.get("length", 0.35))
				var y: float = rect.end.y - ph2 * (rect.size.y + len)
				var a2: float = sin(ph2 * PI) * float(sc.get("alpha", 0.6)) * fade
				var pts2: Array[Vector2] = [Vector2(x, y), Vector2(x, y + len)]
				_strip(ring_mesh, pts2, float(sc.get("width", 1.0)) * PX, Color(col2, a2))
				drew = true
		if drew:
			ring_mesh.surface_end()
