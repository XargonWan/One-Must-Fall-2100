class_name HarMaterials
extends RefCounted
## Per-part material classes for the HAR recolour shader (docs/design/HAR_MATERIALS.md).
## Models are untouched: at load time every mesh surface is rewritten once (cached) so that
## COLOR.a = class id / 10 and CUSTOM0 = (rest position xyz, AO proxy). The class comes from the paint
## channel (data/hars/materials.json "channel_defaults") and optional per-HAR rules (bone + channel -> class).
## Default OFF: `--har-materials=on|off`; material_quality 0 leaves the old look bit for bit.

const DATA: String = "res://data/hars/materials.json"
const CLASS_IDS: Dictionary = {"PAINT": 2, "JOINT_STEEL": 3, "RUBBER_DARK": 4, "EMISSIVE": 5, "BRIGHT_STEEL": 6, "TINTED_METAL": 7}
const ARGS_FLAG: String = "--har-materials="

static var _override: int = -1  # -1 = read the command line, 0 off, 1 on (tests, dev)
static var _cfg: Dictionary = {}
static var _cache: Dictionary = {}  # "har/mesh" -> ArrayMesh
static var _part_names: Dictionary = {}  # har -> {part id (int) -> authoring part name}


## Parses `--har-materials=on|off` from an argument list: 1 on, 0 off, -1 not given/unknown.
static func parse_flag(args: PackedStringArray) -> int:
	var out: int = -1
	for a: String in args:
		if a.begins_with(ARGS_FLAG):
			match a.substr(ARGS_FLAG.length()).to_lower():
				"on", "1", "true":
					out = 1
				"off", "0", "false":
					out = 0
	return out


static func set_override(v: int) -> void:
	_override = v


## 1 = materials on, 0 = off. Order: dev override, `--har-materials=` flag, Settings row (graphics/har_materials, default OFF).
static func quality() -> int:
	if _override >= 0:
		return _override
	var f: int = parse_flag(OS.get_cmdline_user_args())
	if f >= 0:
		return f  # explicit --har-materials=on|off beats the setting
	var st: Node = SettingsRef.node()
	if st != null and st.has_method("get_value") and bool(st.call("get_value", "graphics/har_materials")):
		return 1
	return 0


static func config() -> Dictionary:
	if _cfg.is_empty():
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		_cfg = v if v is Dictionary else {"classes": CLASS_IDS, "channel_defaults": {}, "hars": {}}
	return _cfg


## Sets the shader uniforms for one material (called by every site that builds a recolour material).
static func configure(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("material_quality", float(quality()))


## Paint channel letter of a vertex colour (see har_recolor.gdshader): P/S/T/W/STEEL/BORE/RED/NAVY/BLACK/GLOW.
static func channel_of(c: Color) -> String:
	var m: float = maxf(c.r, maxf(c.g, c.b))
	if m > 0.5:
		if minf(c.r, minf(c.g, c.b)) > 0.5:
			return "W"
		if c.g > 0.5 and c.r > 0.1 and c.r < 0.75 and c.b < 0.25:
			return "GLOW"
		return "P" if c.r >= m else ("S" if c.g >= m else "T")
	var grey: bool = absf(c.r - c.g) < 0.02 and absf(c.g - c.b) < 0.02
	if m > 0.2 and c.g < 0.05 and c.b < 0.05 and c.r >= m:
		return "RED"
	if m > 0.2 and c.r < 0.05 and c.g < 0.05 and c.b >= m:
		return "NAVY"
	if grey and m > 0.2:
		return "STEEL"
	if grey and m > 0.04:
		return "BORE"
	return "BLACK"


## Authoring part names of a HAR: {id -> name}. The build pipeline (tools/blender/sculpt_clean.py) writes the part id
## into the vertex colour alpha (id/255) and the table into data/hars/<har>/components.json "parts".
static func part_names(har: String) -> Dictionary:
	if not _part_names.has(har):
		var out: Dictionary = {}
		var path: String = "res://data/hars/%s/components.json" % har
		if FileAccess.file_exists(path):
			var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if v is Dictionary and (v as Dictionary).get("parts") is Dictionary:
				var pd: Dictionary = (v as Dictionary)["parts"]
				for k: Variant in pd.keys():
					out[int(k)] = String((pd[k] as Dictionary).get("name", ""))
		_part_names[har] = out
	return _part_names[har]


## Part id stored in a vertex colour alpha (0 = untagged: alpha 1.0 or none).
static func part_id_of(a: float) -> int:
	return 0 if a >= 0.999 or a <= 0.0 else roundi(a * 255.0)


## Class from the per-HAR part rules (glob patterns on the authoring name; `conn_*` connectors are ignored), 0 = none.
static func part_class(har: String, part: String, channel: String) -> int:
	if part.is_empty() or part.begins_with("conn_"):
		return 0
	var cfg: Dictionary = config()
	var ids: Dictionary = cfg.get("classes", CLASS_IDS)
	var har_cfg: Dictionary = (cfg.get("hars", {}) as Dictionary).get(har, {})
	for r: Variant in har_cfg.get("part_rules", []):
		var rd: Dictionary = r
		if rd.has("channel") and rd["channel"] != channel:
			continue
		for pat: Variant in rd.get("parts", []):
			if part.matchn(String(pat)):
				return int(ids.get(rd.get("class", ""), 0))
	return 0


## Class id (0 = leave unclassified) for a channel on a bone / authoring part of a HAR.
static func class_for(har: String, bone: String, channel: String, part: String = "") -> int:
	if channel == "GLOW":
		return 0
	var pc: int = part_class(har, part, channel)
	if pc > 0:
		return pc
	var cfg: Dictionary = config()
	var ids: Dictionary = cfg.get("classes", CLASS_IDS)
	var har_cfg: Dictionary = (cfg.get("hars", {}) as Dictionary).get(har, {})
	for r: Variant in har_cfg.get("rules", []):
		var rd: Dictionary = r
		if rd.get("channel", channel) == channel and (rd.get("bones", [bone]) as Array).has(bone):
			return int(ids.get(rd.get("class", ""), 0))
	var d: String = (cfg.get("channel_defaults", {}) as Dictionary).get(channel, "")
	return int(ids.get(d, 0))


## Rewrites every mesh below `model` (once per HAR mesh, cached) when materials are on.
static func prepare(model: Node, har: String) -> void:
	if quality() <= 0 or model == null:
		return
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null:
			continue
		var key: String = "%s/%s" % [har, mi.name]
		if not _cache.has(key):
			_cache[key] = _classified(mi, har)
		if _cache[key] != null:
			mi.mesh = _cache[key]


static func _classified(mi: MeshInstance3D, har: String) -> ArrayMesh:
	var src: Mesh = mi.mesh
	var out: ArrayMesh = ArrayMesh.new()
	var skin: Skin = mi.skin
	for s: int in src.get_surface_count():
		var arr: Array = src.surface_get_arrays(s)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var cols: Variant = arr[Mesh.ARRAY_COLOR]
		if cols == null or (cols as PackedColorArray).size() != vs.size():
			return null
		var bones: Variant = arr[Mesh.ARRAY_BONES]
		var weights: Variant = arr[Mesh.ARRAY_WEIGHTS]
		var stride: int = (bones as PackedInt32Array).size() / maxi(vs.size(), 1) if bones != null else 0
		var cc: PackedColorArray = cols
		var custom: PackedFloat32Array = PackedFloat32Array()
		custom.resize(vs.size() * 4)
		var names: Dictionary = part_names(har)
		var ao: PackedFloat32Array = _ao_proxy(vs, arr[Mesh.ARRAY_NORMAL])
		for i: int in vs.size():
			var bone: String = ""
			if stride > 0 and skin != null:
				var bi: int = (bones as PackedInt32Array)[i * stride]
				var bw: float = (weights as PackedFloat32Array)[i * stride]
				for k: int in range(1, stride):
					if (weights as PackedFloat32Array)[i * stride + k] > bw:
						bw = (weights as PackedFloat32Array)[i * stride + k]
						bi = (bones as PackedInt32Array)[i * stride + k]
				bone = skin.get_bind_name(bi) if bi < skin.get_bind_count() else ""
			var pname: String = String(names.get(part_id_of(cc[i].a), ""))
			var id: int = class_for(har, bone, channel_of(cc[i]), pname)
			cc[i] = Color(cc[i].r, cc[i].g, cc[i].b, float(id) / 10.0)  # also clears the part-id alpha
			custom[i * 4] = vs[i].x
			custom[i * 4 + 1] = vs[i].y
			custom[i * 4 + 2] = vs[i].z
			custom[i * 4 + 3] = ao[i]
		arr[Mesh.ARRAY_COLOR] = cc
		arr[Mesh.ARRAY_CUSTOM0] = custom
		var fmt: int = src.surface_get_format(s) & ~(Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		fmt = (fmt & (Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_BONES | Mesh.ARRAY_FORMAT_WEIGHTS)) \
			| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		out.add_surface_from_arrays(src.surface_get_primitive_type(s), arr, [], {}, fmt)
	return out


## AO proxy per vertex: vertices facing down/inward (normal pointing toward the part's own centroid or the ground)
## are darkened a little. Cheap O(n), no neighbour search, stable per rest pose.
static func _ao_proxy(vs: PackedVector3Array, ns: PackedVector3Array) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(vs.size())
	var centre: Vector3 = Vector3.ZERO
	for v: Vector3 in vs:
		centre += v
	centre /= maxf(float(vs.size()), 1.0)
	for i: int in vs.size():
		var outward: float = ns[i].dot((vs[i] - centre).normalized()) if ns.size() == vs.size() else 0.0
		var down: float = clampf(-ns[i].y, 0.0, 1.0) if ns.size() == vs.size() else 0.0
		out[i] = clampf(1.0 - 0.30 * down - 0.22 * clampf(-outward, 0.0, 1.0), 0.45, 1.0)
	return out
