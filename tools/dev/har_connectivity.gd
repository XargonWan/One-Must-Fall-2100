## Dev tool: dumps the exact skeleton-space bone transforms the game uses (HarView3D.pose_globals incl. per-frame
## `scale` stretch, REPAIR_PART_ADJ via HarStage3D.set_repair_pose, turntable T-pose = rest) to JSON; the geometry
## analysis (skinning + part gaps) is tools/comparison/har_connectivity.py.
##   godot --headless --path . -s tools/dev/har_connectivity.gd -- --har=jaguar --out=/abs/x.json [--moves=11,10,41,42,48 | --all]
## Each transform = 12 floats: basis columns x,y,z then origin.
extends SceneTree

const CORE: Array[String] = ["11", "10", "41", "42", "48"]


func _initialize() -> void:
	var har: String = "jaguar"
	var out: String = ""
	var moves: Array = CORE.duplicate()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--har="):
			har = a.substr(6)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--moves="):
			moves = Array(a.substr(8).split(","))
		elif a == "--all":
			moves = []
	var scene: PackedScene = load(HarView3D.model_path(har)) as PackedScene
	var model: Node3D = scene.instantiate()
	root.add_child(model)
	var sk: Skeleton3D = model.find_child("Skeleton3D", true, false) as Skeleton3D
	var rest: Array = HarView3D.rest_of(sk)
	var res: Dictionary = {"har": har, "bones": [], "parent": [], "rest": [], "frames": {}}
	for b: int in sk.get_bone_count():
		(res["bones"] as Array).append(sk.get_bone_name(b))
		(res["parent"] as Array).append(sk.get_bone_parent(b))
		(res["rest"] as Array).append(_flat(rest[b]))
	res["tpose"] = _flat_all(HarView3D.pose_globals(sk, rest, {}))
	var lib: Dictionary = HarView3D.load_poses(har)
	var keys: Array = lib.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(a) < int(b))
	for mv: String in keys:
		if not moves.is_empty() and not moves.has(mv):
			continue
		for f: String in (lib[mv] as Dictionary).keys():
			(res["frames"] as Dictionary)["%s:%s" % [mv, f]] = _flat_all(HarView3D.pose_globals(sk, rest, lib[mv][f]))
	# repair-bay pose exactly as plug_report.gd configures it
	var pr: Script = load("res://scenes/tournament/plug_report.gd") as Script
	var hid: int = MatchSetup.HAR_NAMES.find(har.to_upper())
	var st: HarStage3D = HarStage3D.new()
	root.add_child(st)
	st.set_har(hid, [0, 0, 0])
	var consts: Dictionary = pr.get_script_constant_map()
	st.set_repair_pose(float((consts["REPAIR_ARM_DEG"] as Dictionary).get(hid, 40.0)), hid in (consts["REPAIR_FOREARM_DOWN"] as Array),
		float((consts["REPAIR_FOREARM_OUT"] as Dictionary).get(hid, NAN)), float((consts["REPAIR_BLADE_DEG"] as Dictionary).get(hid, NAN)), {},
		float((consts["REPAIR_WING_DEG"] as Dictionary).get(hid, NAN)), float((consts["REPAIR_ARM_LEN"] as Dictionary).get(hid, 1.0)))
	var g: Array = []
	for b: int in st._sk.get_bone_count():
		g.append(st._sk.get_bone_global_pose(b))
	res["repair"] = _flat_all(g)
	var fa: FileAccess = FileAccess.open(out, FileAccess.WRITE)
	fa.store_string(JSON.stringify(res))
	fa.close()
	print("har_connectivity: %s frames=%d bones=%d" % [har, (res["frames"] as Dictionary).size(), sk.get_bone_count()])
	quit()


func _flat(t: Transform3D) -> Array:
	var b: Basis = t.basis
	return [b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z, t.origin.x, t.origin.y, t.origin.z]


func _flat_all(g: Array) -> Array:
	var o: Array = []
	for t: Variant in g:
		o.append(_flat(t as Transform3D).map(func(v: float) -> float: return snappedf(v, 0.00001)))
	return o
