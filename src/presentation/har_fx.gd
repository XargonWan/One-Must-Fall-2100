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
const SHADOW_SHADER: Shader = preload("res://src/presentation/har_shadow.gdshader")
const JET_SHADER: Shader = preload("res://src/presentation/har_jet.gdshader")
const COMPONENTS: Array[String] = [
	"glow", "jets", "particles", "particles2", "particles3", "particles4", "arcs", "rings", "streak", "trail", "ghosts", "bone_arcs", "clone"]
const PART_KEYS: Array[String] = ["particles", "particles2", "particles3", "particles4"]
const VICTIM_MIN_S: float = 0.7 # a marked hit shows its victim state at least this long
const VICTIM_MAX_S: float = 2.5

var data: Dictionary = {}
var root: Node3D
var _contact: Emitter
var _contact_tick := -1
var _kicker := -1
var palette: PackedColorArray
var har_names: Array = []
var quality: int = 2 # graphics/particles: 0 off, 1 low, 2 high
var _live: Dictionary = {} # key -> Emitter
var _dying: Array = [] # [Emitter, seconds left]
var log_unmapped: bool = "--fx-log" in OS.get_cmdline_user_args() # dev: print sprite-fallback effect objects
var _logged: Dictionary = {}
var _launch_ticks: Dictionary = {} # Projectile instance -> first visible tick.
var view: Object # HarView3D (skeletons/models of both fighters) for bone-attached components
var _pending_scale: float = 0.0 # burst scale handed to the next Emitter (read in its _init)
var _prev_health: Array[int] = [-1, -1]
var _victim: Array = [["", 0.0], ["", 0.0]] # per fighter: [preset, seconds left]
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
			if not (k in COMPONENTS or k in ["hide_sprite", "sprite_timed", "z", "note", "on", "anchor_bone", "anchor_along", "launch"]):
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
	for har: String in d.get("victim", {}):
		var vc: Dictionary = d.victim[har]
		if not presets.has(str(vc.get("preset", ""))):
			errs.append("victim/%s: unknown preset %s" % [har, vc.get("preset", "")])
	for k: String in (d.get("impact", {}) as Dictionary):
		if d.impact[k] is String and not presets.has(str(d.impact[k])):
			errs.append("impact/%s: unknown preset %s" % [k, d.impact[k]])
	for k: String in ["stasis", "ko", "stun"]:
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
	if pn == "" or not data.presets[pn].get("hide_sprite", true):
		return false
	return not data.presets[pn].has("clone") or (view != null and view.has_pose(player, o.anim_id, o.cur_sprite_id))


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
			em = Emitter.new(self, e[1], data.presets[e[1]], int(e[2]), int(e[6]) if e.size() > 6 else -1)
			root.add_child(em)
			_live[key] = em
			if log_unmapped:
				print("FX_SPAWN %s %s target=%d bone_emitters=%d" % [key, e[1], em.target, em.bone_parts.size()])
		em.place(e[3], e[4], float(e[5]))
		if e.size() > 7:
			em.pose_clone(e[7])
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
	_update_contact(sim, dt)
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
			# `r` tag (sprite flipped) mirrors the drawn facing, e.g. the Shadow Grab image facing the enemy
			var fr: bool = (o.direction == ArenaConst.FACE_RIGHT) != ((o.flipmode & ArenaConst.FLIP_HORIZONTAL) != 0)
			var zz: float = float(har_z[p]) + 1.0
			if o is Har:
				var h: Har = o as Har
				var bp: String = body_preset(data, har_names[p], h.anim_id)
				if bp != "":
					objs.append(["b%d" % p, bp, p, r, fr, zz, p])
				if h.in_stasis_ticks > 0 and data.has("stasis"):
					objs.append(["s%d" % p, str(data.stasis), 1 - p, r, fr, zz, p])
				var vp: String = _victim_state(sim, h, p, dt)
				if vp != "":
					objs.append(["v%d" % p, vp, 1 - p, r, fr, zz, p])
				if (h.state == Har.STATE_STUNNED or h.anim_id == Har.ANIM_STUNNED) and data.has("stun"):
					objs.append(["d%d" % p, str(data.stun), p, r, fr, zz, p])
				if h.state >= Har.STATE_DEFEAT and h.state != Har.STATE_WALLDAMAGE and h.health <= 0 and data.has("ko"):
					objs.append(["k%d" % p, str(data.ko), p, r, fr, zz, p])
			else:
				var op: String = object_preset(data, har_names[p], o.anim_id)
				if op == "" and log_unmapped and not _logged.has("%d:%d" % [p, o.anim_id]):
					_logged["%d:%d" % [p, o.anim_id]] = true
					print("FX_UNMAPPED %s object anim %d (%s)" % [har_names[p], o.anim_id, o.get_class()])
				if op != "":
					# Flash tracks use null sprites for dark intervals, not an 8px emitter.
					if o.cur_sprite_id < 0 and data.presets[op].get("sprite_timed", false):
						continue
					objs.append(["o%d" % o.get_instance_id(), op, p, r, fr, zz + 0.5, p,
							[o.px(), o.py(), o.anim_id, o.cur_sprite_id, HarView3D.frame_opacity(o)]])
	update_list(objs, dt)
	_update_ground_shadows(dt)


## Shadow's images are his own ground shadow peeling off: while any clone emitter of fighter i lives,
## his blob shadow fades out; it fades back in after the last one has gone.
func _update_ground_shadows(dt: float) -> void:
	if view == null or not "blob_hide" in view:
		return
	for i: int in 2:
		var want: float = 0.0
		for em: Emitter in _live.values():
			if em.target == i and em.cfg.has("clone"):
				want = 1.0
		for d: Array in _dying:
			var de: Emitter = d[0]
			if de.target == i and de.cfg.has("clone"):
				want = maxf(want, de.fade)
		var cur: float = view.blob_hide[i]
		view.blob_hide[i] = move_toward(cur, want, dt * (6.0 if want > cur else 3.0))


## Victim state (shocked/burning...) of fighter p: starts when p loses health while the opponent plays a
## move or owns an effect object listed in data.victim[<opponent har>]; lasts while p recoils.
func _victim_state(sim: MatchSim, h: Har, p: int, dt: float) -> String:
	var v: Array = _victim[p]
	var hit: bool = _prev_health[p] >= 0 and h.health < _prev_health[p]
	_prev_health[p] = h.health
	var vc: Dictionary = (data.get("victim", {}) as Dictionary).get(har_names[1 - p], {})
	# Throws apply damage on release. Show configured hold effects during the
	# grab itself, including its final tick, without starting a recoil timer.
	if (h.throw_duration > 0 or h.is_grabbed) and vc.has("hold_anims"):
		var source: Har = sim.hars[1 - p]
		for id: Variant in vc.hold_anims:
			if source.anim_id == int(id):
				return str(vc.preset)
	if hit and not vc.is_empty():
		var att: Har = sim.hars[1 - p]
		var from_move: bool = att.anim_id in (vc.get("anims", []) as Array).map(func(x: Variant) -> int: return int(x))
		var objs: Array = (vc.get("objects", []) as Array).map(func(x: Variant) -> int: return int(x))
		if not from_move and not objs.is_empty():
			for o: SimObject in sim.objects:
				if not o is Har and o.anim_id in objs and o is Projectile:
					from_move = true
					break
		if from_move:
			v[0] = str(vc.preset)
			v[1] = VICTIM_MAX_S
	if v[1] > 0.0:
		v[1] -= dt
		var held: bool = h.state in [Har.STATE_RECOIL, Har.STATE_STUNNED] or h.anim_id == Har.ANIM_DAMAGE
		if not held and v[1] < VICTIM_MAX_S - VICTIM_MIN_S:
			v[1] = 0.0
	return str(v[0]) if v[1] > 0.0 else ""


## World positions of the named bones of fighter i ("" names skipped; a name without _l/_r also
## matches both sides). Empty when the model has no skeleton or is hidden.
func bone_ids(i: int, names: Array) -> Array[int]:
	var out: Array[int] = []
	var sk: Skeleton3D = skeleton(i)
	if sk == null:
		return out
	for n: Variant in names:
		for cand: String in [str(n), str(n) + "_l", str(n) + "_r"]:
			var b: int = sk.find_bone(cand)
			if b >= 0 and not b in out:
				out.append(b)
	return out


func skeleton(i: int) -> Skeleton3D:
	if view == null or i < 0 or i >= (view.skeletons as Array).size():
		return null
	var sk: Skeleton3D = view.skeletons[i]
	if sk == null or not sk.is_inside_tree() or not (view.models[i] as Node3D).visible:
		return null
	return sk


## Visual launch point (logical px) of a projectile preset's `launch` config: the tip of the model's launcher bone
## (`bones`, e.g. Nova's hands: arm cannons) that is furthest forward, `along` px past the bone head.
## Vector2.INF when the fighter has no 3D skeleton (sprite fallback keeps the simulated point).
func launch_point(i: int, face_right: bool, lc: Dictionary) -> Vector2:
	var best: Vector2 = Vector2.INF
	var sgn: float = 1.0 if face_right else -1.0
	for b: int in bone_ids(i, lc.get("bones", [])):
		var xf: Transform3D = bone_xf(i, b)
		var tip: Vector3 = xf.origin + xf.basis.y.normalized() * float(lc.get("along", 0.0)) * PX
		var p: Vector2 = Vector2(160.0 + tip.x / PX, 200.0 - tip.y / PX)
		if best == Vector2.INF or p.x * sgn > best.x * sgn:
			best = p
	return best


## Bone transform in world space (origin = bone head, basis.y = along the bone).
func bone_xf(i: int, b: int) -> Transform3D:
	var sk: Skeleton3D = skeleton(i)
	if sk == null:
		return Transform3D()
	return sk.global_transform * sk.get_bone_global_pose(b)


## One-shot 3D impact burst at a hit/block point (logical px), scaled by damage (data.impact).
## Returns false when no preset applies (caller then draws its 2D sparks).
func burst(x: float, y: float, damage: int, blocked: bool, z: float, attacker: String = "") -> bool:
	var ic: Dictionary = data.get("impact", {})
	var pn: String = str(ic.get("block" if blocked else "hit", ""))
	if not blocked and attacker in (ic.get("slash_hars", []) as Array): # blade/claw HARs: longer slicing streaks
		pn = str(ic.get("slash", pn))
	var k: float = 0.6 if blocked else clampf(0.6 + float(damage) / 12.0, 0.6, 1.8)
	return oneshot(pn, x, y, k, z)


## The visual starts at the tip, not the sim pivot. Both sprite and FX passes
## request this offset; fire the flash only on the first visible lookup.
func launch_offset(o: Projectile, p: int, tick: int) -> Vector2:
	const SLIDE_TICKS := 12
	var id := o.get_instance_id()
	var age := tick - int(_launch_ticks.get(id, tick))
	if age >= SLIDE_TICKS or o.current_sprite() == null:
		return Vector2.ZERO
	var pn := object_preset(data, har_names[p], o.anim_id)
	var lc: Dictionary = data.presets[pn].get("launch", {}) if pn != "" else {}
	if lc.is_empty():
		return Vector2.ZERO
	var tip := launch_point(p, o.direction == ArenaConst.FACE_RIGHT, lc)
	if tip == Vector2.INF:
		return Vector2.ZERO
	var pivot := Vector2(o.px(), o.py())
	if not _launch_ticks.has(id):
		_launch_ticks[id] = tick
		oneshot(str(lc.get("flash", "")), tip.x, tip.y, 1.0, 1.5)
		if log_unmapped:
			print("FX_LAUNCH tick=%d (+%d) point=%s sim=%s" % [tick, age, tip, pivot])
	return (tip - pivot) * (1.0 - float(age) / SLIDE_TICKS)


## One-shot preset flash at a logical-px point (impact sparks, muzzle flashes).
func oneshot(pn: String, x: float, y: float, k: float, z: float) -> bool:
	if root == null or quality <= 0 or not (data.get("presets", {}) as Dictionary).has(pn):
		return false
	_pending_scale = k
	var em: Emitter = Emitter.new(self, pn, data.presets[pn], 0, -1)
	_pending_scale = 0.0
	root.add_child(em)
	var sz: float = 10.0 * k
	em.place(Rect2(x - sz * 0.5, y - sz * 0.5, sz, sz), true, z)
	em.stopping = true # flash fades at once; one-shot particles live out their lifetime
	var life: float = 0.3
	for pp: Array in em.parts:
		life = maxf(life, (pp[0] as CPUParticles3D).lifetime)
	_dying.append([em, life + 0.1])
	return true


## Only the damage event can arm this effect. Simulation ticks freeze during hit pause.
func confirm_contact(sim: MatchSim, event: Dictionary) -> void:
	if quality == 0 or event.type != "hit" or event.get("move") != 41 or event.get("damage", 0) <= 0:
		return
	var att := 1 - int(event.player)
	if att >= 0 and att < har_names.size() and har_names[att] == "electra" and sim.hars[att].anim_id == 41:
		_contact_tick = sim.tick
		_kicker = att


func _update_contact(sim: MatchSim, dt: float) -> void:
	if _kicker < 0:
		return
	if _contact != null:
		_contact.bone_arc_mesh.clear_surfaces()
	if quality == 0 or sim.tick != _contact_tick or sim.hit_pause <= 0 or sim.hars[_kicker].anim_id != 41:
		_kicker = -1
		return
	var points := _contact_points(_kicker)
	if points.is_empty():
		return
	if _contact == null:
		var arc: Dictionary = data.presets.electra_sparks.bone_arcs.duplicate()
		arc.jitter = 0.14
		_contact = Emitter.new(self, "electra_sparks", {"bone_arcs": arc}, _kicker, _kicker)
		root.add_child(_contact)
	_contact._build_bone_arcs(null, 3.5, dt, points)


func _contact_points(att: int) -> PackedVector2Array:
	var sk := skeleton(att)
	if sk == null or skeleton(1 - att) == null:
		return []
	var foot := sk.find_bone("foot_l")
	if foot < 0:
		return []
	var toe := PackedVector2Array()
	var victim := PackedVector2Array()
	HarStage3D.rest_points(view.models[att], {}, {"triangles": toe, "bone": foot})
	HarStage3D.rest_points(view.models[1 - att], {}, {"triangles": victim})
	return _surface_gap(toe, victim)


## Orthographic fight camera: nearest projected edges, not the AF hit point or bone origins.
static func _surface_gap(toe: PackedVector2Array, victim: PackedVector2Array) -> PackedVector2Array:
	var best := INF
	var result := PackedVector2Array()
	if toe.is_empty():
		return result
	var bounds := Rect2(toe[0], Vector2.ZERO)
	for point in toe:
		bounds = bounds.expand(point)
	var search := bounds
	for j in range(0, victim.size(), 3):
		var box := Rect2(victim[j], Vector2.ZERO).expand(victim[j + 1]).expand(victim[j + 2])
		if best < INF and not search.intersects(box, true):
			continue
		for i in range(0, toe.size(), 3):
			if Geometry2D.point_is_inside_triangle(toe[i], victim[j], victim[j + 1], victim[j + 2]) or Geometry2D.point_is_inside_triangle(victim[j], toe[i], toe[i + 1], toe[i + 2]):
				return []
			for a in 3:
				for b in 3:
					var pair := Geometry2D.get_closest_points_between_segments(toe[i + a], toe[i + (a + 1) % 3], victim[j + b], victim[j + (b + 1) % 3])
					var d := pair[0].distance_squared_to(pair[1])
					if d <= PX * PX:
						return []
					if d < best:
						best = d
						search = bounds.grow(sqrt(d))
						result = pair
	return result


func clear() -> void:
	_kicker = -1
	if _contact != null:
		_contact.hide()
		_contact.queue_free()
		_contact = null
	_launch_ticks.clear()
	for k: String in _live:
		(_live[k] as Node).queue_free()
	_live.clear()
	for d: Array in _dying:
		(d[0] as Node).queue_free()
	_dying.clear()


func _retire(em: Emitter) -> void:
	if em.cfg.get("sprite_timed", false):
		em.hide() # No fade across the next flash.
		em.queue_free()
		return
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
	var burst_scale: float = 0.0 # > 0: one-shot impact burst, particle count/size scaled
	var target: int = -1 # fighter whose skeleton bone-attached components follow
	var bone_parts: Array = [] # [CPUParticles3D, cfg, bone id]
	var jets: Array = [] # [[MeshInstance3D layer, layer cfg], jet cfg, bone id, amp, seed] (continuous flame tongues)
	var trail_mesh: ImmediateMesh
	var trail_hist: Dictionary = {} # bone id -> Array[Vector3] (newest last)
	var bone_arc_mesh: ImmediateMesh
	var ghosts: Array = [] # [Node3D copy, age]
	var ghost_next: float = 0.0
	var clone: Node3D # 3D shadow copy of the owner's model posed like the object's frame (Shadow images)
	var clone_sk: Skeleton3D
	var clone_mat: ShaderMaterial
	var clone_opacity := 1.0
	var clone_key: String = ""
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()

	func _init(p_fx: RefCounted, p_preset: String, p_cfg: Dictionary, p_player: int, p_target: int = -1) -> void:
		fx = p_fx
		preset = p_preset
		cfg = p_cfg
		player = p_player
		target = p_target
		burst_scale = float(fx._pending_scale)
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
		for key: String in fx.PART_KEYS:
			if cfg.has(key):
				var pc: Dictionary = cfg[key]
				if pc.has("bones"): # one emitter per bone of the target's 3D model
					for b: int in fx.bone_ids(target, pc.bones):
						var bcp: CPUParticles3D = _make_particles(pc, q)
						add_child(bcp)
						bone_parts.append([bcp, pc, b])
						parts.append([bcp, pc, true])
					continue
				var cp: CPUParticles3D = _make_particles(pc, q)
				add_child(cp)
				parts.append([cp, pc])
		if cfg.has("jets") and q > 0:
			var jc: Dictionary = cfg.jets
			for b: int in fx.bone_ids(target, jc.get("bones", [])):
				var layers: Array = []
				for lc: Variant in _list(jc.get("layers")):
					var lm: MeshInstance3D = MeshInstance3D.new()
					var jq: QuadMesh = QuadMesh.new()
					jq.size = Vector2.ONE
					jq.subdivide_depth = 10
					jq.subdivide_width = 2
					lm.mesh = jq
					var jm: ShaderMaterial = ShaderMaterial.new()
					jm.shader = JET_SHADER
					var l: Dictionary = lc
					jm.set_shader_parameter("col_core", fx.color(l.get("core", "#fffbe0"), player))
					jm.set_shader_parameter("col_mid", fx.color(l.get("mid", "#ffb020"), player))
					jm.set_shader_parameter("col_out", fx.color(l.get("out", "#c02800"), player))
					jm.set_shader_parameter("seed", rng.randf() * 40.0)
					jm.set_shader_parameter("width_mul", float(l.get("width_mul", 1.0)))
					jm.set_shader_parameter("sway", float(l.get("sway", 0.3)))
					jm.set_shader_parameter("flick", float(l.get("flick", 14.0)))
					jm.set_shader_parameter("taper", float(l.get("taper", 0.85)))
					jm.set_shader_parameter("gain", float(l.get("gain", 1.5)))
					jm.set_shader_parameter("cover", float(l.get("cover", 0.8)))
					lm.material_override = jm
					lm.visible = false
					add_child(lm)
					layers.append([lm, l])
				jets.append([layers, jc, b, 0.0, rng.randf() * 10.0])
		if cfg.has("trail"):
			trail_mesh = ImmediateMesh.new()
			var tm: MeshInstance3D = MeshInstance3D.new()
			tm.mesh = trail_mesh
			tm.material_override = fx.material(Color.WHITE, false, float((cfg.trail as Dictionary).get("cover", 0.4)))
			add_child(tm)
		if cfg.has("bone_arcs"):
			bone_arc_mesh = ImmediateMesh.new()
			var bm: MeshInstance3D = MeshInstance3D.new()
			bm.mesh = bone_arc_mesh
			bm.material_override = fx.material(Color.WHITE, false, float((cfg.bone_arcs as Dictionary).get("cover", 0.6)))
			add_child(bm)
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
		if bool(pc.get("one_shot", false)):
			cp.one_shot = true
			cp.explosiveness = 1.0
			var bs: float = maxf(burst_scale, 0.3)
			cp.amount = maxi(1, int(cp.amount * bs))
			cp.initial_velocity_max *= sqrt(bs)
		var qm: QuadMesh = QuadMesh.new()
		qm.size = Vector2.ONE * float(pc.get("size", 3.0)) * PX
		var stretch: float = float(pc.get("stretch", 1.0))
		if stretch != 1.0:
			qm.size.x *= stretch
		cp.mesh = qm
		var length: float = float(pc.get("length", 0.0))
		if length > 0.0: # tongue flame / streak: quad stretched along the velocity
			qm.size.y = length * PX
			cp.particle_flag_align_y = true
		cp.material_override = fx.material(Color.WHITE, true, float(pc.get("cover", 0.4)))
		if str(pc.get("shape", "")) == "flame":
			(cp.material_override as ShaderMaterial).set_shader_parameter("shape", 1.0)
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
		if cfg.has("anchor_bone") and fx.skeleton(target) != null: # e.g. Jaguar's beam leaves from its eyes
			var ids: Array[int] = fx.bone_ids(target, [cfg.anchor_bone])
			if not ids.is_empty():
				var xf: Transform3D = fx.bone_xf(target, ids[0])
				var ey: float = 200.0 - (xf.origin + xf.basis.y.normalized() * float(cfg.get("anchor_along", 0.0)) * PX).y / PX
				r.position.y += ey - r.get_center().y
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
			if pp.size() > 2:
				continue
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
		_tick_bones(dt)
		if clone_mat != null:
			clone_mat.set_shader_parameter("alpha", float((cfg.clone as Dictionary).get("alpha", 0.7)) * fade * clone_opacity)

	## Bone-attached components: particles at bones (optionally aimed along the bone), motion trails,
	## arcs crawling over the skeleton, translucent ghost copies of the model.
	func _tick_bones(dt: float) -> void:
		var sk: Skeleton3D = fx.skeleton(target)
		var zf: float = float(cfg.get("z", 0.6)) # in front of the model so it is not buried in armour
		for bp: Array in bone_parts:
			var cp: CPUParticles3D = bp[0]
			var pc: Dictionary = bp[1]
			if sk == null:
				cp.emitting = false
				continue
			var xf: Transform3D = fx.bone_xf(target, int(bp[2]))
			var ax: Vector3 = xf.basis.y.normalized()
			var par: int = sk.get_bone_parent(int(bp[2]))
			if str(pc.get("axis_from", "")) == "parent" and par >= 0: # nozzle points away from the parent joint
				var pd: Vector3 = xf.origin - fx.bone_xf(target, par).origin
				if pd.length() > 0.01:
					ax = pd.normalized()
			var gp: Vector3 = xf.origin + ax * float(pc.get("along", 0.0)) * PX
			cp.global_position = Vector3(gp.x, gp.y, gp.z + zf)
			if bool(pc.get("axis", false)):
				var dv: Vector3 = Vector3(ax.x, ax.y, 0.0) * float(pc.get("axis_sign", 1.0))
				cp.direction = dv.normalized() if dv.length() > 0.01 else Vector3.DOWN
			elif pc.has("dir_out"): # sprite-given direction, x pointing away from the body centre
				var dout: Array = pc.dir_out
				var mx: float = (fx.view.models[target] as Node3D).global_position.x
				var side: float = signf(gp.x - mx) if absf(gp.x - mx) > 0.05 else (-1.0 if face_right else 1.0)
				cp.direction = Vector3(absf(float(dout[0])) * side, -float(dout[1]), 0.0).normalized()
			elif pc.has("dir"):
				var d: Array = pc.dir
				cp.direction = Vector3(float(d[0]) * (1.0 if face_right else -1.0), -float(d[1]), 0.0)
			cp.emission_box_extents = Vector3.ONE * float(pc.get("extent", 1.0)) * PX
			cp.emitting = not stopping and _picked(bp, bone_parts, xf)
		if not jets.is_empty():
			_tick_jets(sk, zf, dt)
		if trail_mesh != null:
			_build_trail(sk, zf)
		if bone_arc_mesh != null:
			arc_next -= 0.0
			_build_bone_arcs(sk, zf, dt)
		if cfg.has("ghosts"):
			_tick_ghosts(dt)

	## Compare bone origins, never layer positions: smoke and flame have different `along` offsets.
	func _picked(part: Array, group: Array, xf: Transform3D) -> bool:
		var pick: String = str(part[1].get("pick", ""))
		if pick != "rear" and pick != "front":
			return true
		var sgn: float = (1.0 if face_right else -1.0) * (1.0 if pick == "rear" else -1.0)
		for other: Array in group:
			if other[2] != part[2] and other[1] == part[1]:
				var ox: float = fx.bone_xf(target, int(other[2])).origin.x
				if (ox - xf.origin.x) * sgn < 0.0:
					return false
		return true

	## Continuous flame tongues from the nozzle opening: base at bone origin + `along` px on the bone axis, direction =
	## the tube axis (exhaust velocity direction), layers = outer/mid/core quads of different length/width, a fast ramp
	## in/out so a jet ignites and dies like a gas burner, upward bend (buoyancy) and a gentle length flicker.
	func _tick_jets(sk: Skeleton3D, zf: float, dt: float) -> void:
		for j: Array in jets:
			var jc: Dictionary = j[1]
			var on: bool = sk != null and not stopping
			var xf: Transform3D = Transform3D.IDENTITY
			if on:
				xf = fx.bone_xf(target, int(j[2]))
				on = _picked(j, jets, xf)
			var amp: float = move_toward(float(j[3]), 1.0 if on else 0.0, dt * (9.0 if on else 6.0))
			j[3] = amp
			var ax: Vector3 = xf.basis.y.normalized() * float(jc.get("axis_sign", 1.0))
			var d2: Vector3 = Vector3(ax.x, ax.y, 0.0)
			if d2.length() < 0.01:
				d2 = Vector3.DOWN
			d2 = d2.normalized()
			var base: Vector3 = xf.origin + ax * float(jc.get("along", 0.0)) * PX + Vector3(0, 0, zf)
			var flick: float = 0.9 + 0.1 * sin(t * 37.0 + float(j[4]) * 5.0) + 0.06 * sin(t * 61.0 + float(j[4]))
			for lp: Array in j[0]:
				var lm: MeshInstance3D = lp[0]
				var lc: Dictionary = lp[1]
				lm.visible = amp > 0.01
				if not lm.visible:
					continue
				var ln: float = float(lc.get("length", jc.get("length", 30.0))) * PX * flick * (0.35 + 0.65 * amp)
				var wd: float = float(lc.get("width", jc.get("width", 8.0))) * PX
				var yv: Vector3 = d2
				var xv: Vector3 = Vector3(yv.y, -yv.x, 0.0)
				lm.global_transform = Transform3D(Basis(xv * wd, yv * ln, Vector3(0, 0, 1)), base + yv * ln * 0.5 + Vector3(0, 0, float(lc.get("z", 0.0))))
				var jm: ShaderMaterial = lm.material_override
				jm.set_shader_parameter("amp", amp * fade)
				jm.set_shader_parameter("bend", float(jc.get("bend", 6.0)) * PX)

	func _build_trail(sk: Skeleton3D, zf: float) -> void:
		var tc: Dictionary = cfg.trail
		var n: int = int(tc.get("length", 10))
		trail_mesh.clear_surfaces()
		if sk != null and not stopping:
			for b: int in fx.bone_ids(target, tc.get("bones", [])):
				var xf: Transform3D = fx.bone_xf(target, b)
				var h: Array = trail_hist.get(b, [])
				h.append(xf.origin + xf.basis.y.normalized() * float(tc.get("along", 0.0)) * PX + Vector3(0, 0, zf))
				while h.size() > n:
					h.pop_front()
				trail_hist[b] = h
		elif not trail_hist.is_empty():
			for b: int in trail_hist:
				if not (trail_hist[b] as Array).is_empty():
					(trail_hist[b] as Array).pop_front()
		var col: Color = fx.color(tc.get("color", "#ffffff"), player)
		var w: float = float(tc.get("width", 3.0)) * PX
		var a0: float = float(tc.get("alpha", 0.5)) * fade
		var any: bool = false
		trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for b: int in trail_hist:
			var h2: Array = trail_hist[b]
			for i: int in h2.size() - 1:
				var p0: Vector3 = h2[i]
				var p1: Vector3 = h2[i + 1]
				if p0.distance_to(p1) < 0.002 or p0.distance_to(p1) > 2.0:
					continue
				var u0: float = float(i) / h2.size()
				var u1: float = float(i + 1) / h2.size()
				var d: Vector3 = p1 - p0
				var nrm: Vector3 = Vector3(-d.y, d.x, 0).normalized() * 0.5
				var c0: Color = Color(col, a0 * u0)
				var c1: Color = Color(col, a0 * u1)
				var v: Array = [p0 - nrm * w * u0, p0 + nrm * w * u0, p1 + nrm * w * u1, p0 - nrm * w * u0, p1 + nrm * w * u1, p1 - nrm * w * u1]
				var cs: Array = [c0, c0, c1, c0, c1, c1]
				for k: int in 6:
					trail_mesh.surface_set_color(cs[k])
					trail_mesh.surface_add_vertex(v[k])
				any = true
		if any:
			trail_mesh.surface_end()

	# electric arcs jumping between bones of the target (victim crackling with current)
	var _barc_next: float = 0.0
	var _barc_rng := RandomNumberGenerator.new()
	var _barc_state: int
	func _build_bone_arcs(sk: Skeleton3D, zf: float, dt: float, contact := PackedVector2Array()) -> void:
		var ac: Dictionary = cfg.bone_arcs
		_barc_next -= dt
		if (sk == null and contact.is_empty()) or stopping:
			_barc_next = 0.0
			bone_arc_mesh.clear_surfaces()
			return
		# Replay one flash's random choices against the current bones every render.
		# Draw the spur direction unconditionally so moving endpoints cannot shift
		# the random stream for the rest of the flash.
		if _barc_next <= 0.0:
			_barc_next = float(ac.get("refresh", 0.08))
			_barc_rng.seed = rng.randi()
			_barc_state = _barc_rng.state
		_barc_rng.state = _barc_state
		bone_arc_mesh.clear_surfaces()
		var ids: Array[int] = fx.bone_ids(target, ac.get("bones", ["head", "chest", "spine", "pelvis", "forearm", "hand", "shin", "upperarm", "thigh"]))
		if ids.size() < 2 and contact.is_empty():
			return
		var n: int = int(ac.get("count", 4)) if contact.is_empty() else 1
		if fx.quality < 2:
			n = maxi(1, n / 2)
		var col: Color = fx.color(ac.get("color", "#6fd0ff"), player)
		var core: Color = fx.color(ac.get("core", "#ffffff"), player)
		var w: float = float(ac.get("width", 1.0)) * PX
		bone_arc_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for k: int in n:
			var a3: Vector3
			var b3: Vector3
			if not contact.is_empty():
				a3 = Vector3(contact[0].x, contact[0].y, 0)
				b3 = Vector3(contact[1].x, contact[1].y, 0)
			else:
				var b0: int = ids[_barc_rng.randi() % ids.size()]
				var b1: int = sk.get_bone_parent(b0)
				if b1 < 0 or _barc_rng.randf() < 0.5:
					b1 = ids[_barc_rng.randi() % ids.size()]
				var spur := Vector3(_barc_rng.randf_range(-1, 1), _barc_rng.randf_range(-1, 1), 0)
				a3 = fx.bone_xf(target, b0).origin
				b3 = fx.bone_xf(target, b1).origin
				if a3.distance_to(b3) < 0.1:
					b3 = a3 + spur.normalized() * 0.6
			var pts: Array[Vector3] = [a3, b3]
			var jit: float = float(ac.get("jitter", 0.3)) * a3.distance_to(b3)
			for lvl: int in 3:
				var nxt: Array[Vector3] = []
				for i: int in pts.size() - 1:
					var m: Vector3 = (pts[i] + pts[i + 1]) * 0.5
					var d: Vector3 = pts[i + 1] - pts[i]
					var nrm: Vector3 = Vector3(-d.y, d.x, 0).normalized()
					nxt.append(pts[i])
					nxt.append(m + nrm * _barc_rng.randf_range(-jit, jit))
				nxt.append(pts[-1])
				pts = nxt
				jit *= 0.5
			for pair: Array in [[w * 2.6, Color(col, 0.55 * fade), zf], [w, Color(core, 0.95 * fade), zf + 0.01]]:
				for i: int in pts.size() - 1:
					var p0: Vector3 = pts[i] + Vector3(0, 0, pair[2])
					var p1: Vector3 = pts[i + 1] + Vector3(0, 0, pair[2])
					var dd: Vector3 = p1 - p0
					var nn: Vector3 = Vector3(-dd.y, dd.x, 0).normalized() * float(pair[0]) * 0.5
					for vv: Vector3 in [p0 - nn, p0 + nn, p1 + nn, p0 - nn, p1 + nn, p1 - nn]:
						bone_arc_mesh.surface_set_color(pair[1])
						bone_arc_mesh.surface_add_vertex(vv)
		bone_arc_mesh.surface_end()

	## Poses the clone like the sim object's frame: info = [x, y, anim id, sprite id, opacity] (pose library of the
	## owner's HAR, same placement/mirroring as HarView3D.update).
	func pose_clone(info: Array) -> void:
		if not cfg.has("clone") or fx.view == null or target < 0:
			return
		if not fx.view.has_pose(target, info[2], info[3]):
			if clone != null:
				clone.visible = false
			return
		var pose: Dictionary = fx.view.poses[target][str(info[2])][str(info[3])]
		if clone == null:
			clone = (fx.view.models[target] as Node3D).duplicate() as Node3D
			clone_mat = ShaderMaterial.new()
			clone_mat.shader = fx.SHADOW_SHADER
			var cc: Dictionary = cfg.clone
			clone_mat.set_shader_parameter("body", fx.color(cc.get("color", "#06060c"), player))
			clone_mat.set_shader_parameter("rim", fx.color(cc.get("rim", "#3a5cff"), player))
			for mi: Node in clone.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_override = clone_mat
				(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(clone)
			clone_sk = clone.find_child("Skeleton3D", true, false) as Skeleton3D
		clone.visible = true
		# peels off the owner's ground shadow: starts flat at his feet, rises into the pose while it travels
		var rise: float = clampf(t / float((cfg.clone as Dictionary).get("rise", 0.3)), 0.0, 1.0)
		var e: float = rise * rise * (3.0 - 2.0 * rise)
		var at: Vector3 = Vector3((float(info[0]) - 160.0) * PX, (200.0 - float(info[1])) * PX, global_position.z - 0.4)
		var feet: Vector3 = (fx.view.models[target] as Node3D).global_position
		feet.y = (200.0 - ArenaConst.FLOOR) * PX
		feet.z = at.z
		clone.global_position = feet.lerp(at, e) if e < 1.0 else at
		clone.basis = Basis.from_scale(Vector3(1, maxf(0.04, e), 1)) * HarView3D.view_basis(float(fx.view.yaws[target]), face_right)
		var key: String = "%d:%d" % [info[2], info[3]]
		if key != clone_key and clone_sk != null:
			clone_key = key
			var rest: Array = HarView3D.rest_of(clone_sk)
			HarView3D.apply_pose(clone_sk, rest, pose)
		clone_opacity = float(info[4]) if info.size() > 4 else 1.0

	# translucent copies of the target model frozen in its pose, fading out behind it (Shadow images)
	func _tick_ghosts(dt: float) -> void:
		var gc: Dictionary = cfg.ghosts
		var life: float = float(gc.get("life", 0.45))
		for g: Array in ghosts:
			g[1] += dt
			var gm: Node3D = g[0]
			var a: float = clampf(1.0 - float(g[1]) / life, 0.0, 1.0) * float(gc.get("alpha", 0.35)) * fade
			(gm.get_meta("mat") as StandardMaterial3D).albedo_color.a = a
		for g: Array in ghosts.filter(func(x: Array) -> bool: return float(x[1]) >= life):
			(g[0] as Node).queue_free()
		ghosts = ghosts.filter(func(x: Array) -> bool: return float(x[1]) < life)
		ghost_next -= dt
		var sk: Skeleton3D = fx.skeleton(target)
		if sk == null or stopping or ghost_next > 0.0 or fx.quality <= 0:
			return
		ghost_next = float(gc.get("interval", 0.09))
		var src: Node3D = fx.view.models[target]
		var copy: Node3D = src.duplicate() as Node3D
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.albedo_color = Color(fx.color(gc.get("color", "p1"), player), float(gc.get("alpha", 0.35)))
		copy.set_meta("mat", mat)
		for mi: Node in copy.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = mat
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(copy)
		copy.global_transform = src.global_transform
		copy.global_position.z -= 0.6 # behind the fighter
		var csk: Skeleton3D = copy.find_child("Skeleton3D", true, false) as Skeleton3D
		if csk != null:
			for b: int in sk.get_bone_count():
				csk.set_bone_pose(b, sk.get_bone_pose(b))
		ghosts.append([copy, 0.0])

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
