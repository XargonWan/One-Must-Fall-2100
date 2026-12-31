## 3D bay (docs/design/BAY_3D.md): scene loads, logical frame / robot placement maths, BAY 3D setting, no robot part hidden
## and every arm tip inside the repair frame (the 640 px frame used to clip the T-pose arms).
extends TestBase

const SettingsScript = preload("res://src/core/settings.gd")


func test_scene_loads_and_has_geometry() -> void:
	assert_eq(BayView3D.has_scene(), true, "scene exists")
	var bay: Node3D = (load(BayView3D.SCENE) as PackedScene).instantiate() as Node3D
	(bay as Object).call("build") # detached (the unit runner has no scene tree): _ready never runs
	var names: PackedStringArray = PackedStringArray()
	for m: MeshInstance3D in bay.geometry():
		names.append(m.name)
		assert_eq(m.visible, true, "bay part visible: " + m.name)
	for want: String in ["Wall", "Floor", "Rail0_Top", "Rail1_Top", "Rail0_Post", "Rail1_Post", "GantryBeam", "CraneHook", "ToolCart"]:
		assert_eq(names.has(want), true, "has " + want)
	# robot (z = 0) is in front of both railings
	for m: MeshInstance3D in bay.geometry():
		if m.name.begins_with("Rail"):
			assert_true(m.position.z < 0.0, "rail behind the robot: " + m.name)
	bay.free()


func test_logical_guides() -> void:
	var S: Script = load("res://scenes/bay/bay_3d.gd")
	assert_true(absf(S.wx(160.0) - 0.0) < 1e-6, "centre x")
	assert_true(absf(S.wy(100.0) - 0.0) < 1e-6, "centre y")
	assert_true(absf(S.wx(0.0) - -8.0) < 1e-6, "left edge")
	assert_true(absf(S.wy(200.0) - -5.0) < 1e-6, "bottom edge")
	assert_true(absf(BayView3D.LOGICAL.y * BayView3D.PX - 10.0) < 1e-6, "ortho height 10 m")


func test_setting_default_on() -> void:
	assert_eq(BayView3D.flag_enabled(PackedStringArray(), false), true, "default ON")
	assert_eq(BayView3D.flag_enabled(PackedStringArray(["--bay3d=off"]), false), false, "off")
	var found: bool = false
	for o: Dictionary in SettingsScript.OPTIONS:
		if o["key"] == "graphics/bay3d":
			found = true
			assert_eq(o["label"], "BAY 3D", "label")
	assert_eq(found, true, "row exists")
	assert_eq(SettingsScript.defaults()["graphics/bay3d"], true, "default true")


func test_no_part_hidden_and_arm_tips_inside_frame() -> void:
	for har: int in 11:
		var st: HarStage3D = HarStage3D.new()
		st.set_har(har, [0, 1, 2], false, PackedColorArray())
		if st._sk == null:
			st.queue_free()
			continue
		st.set_repair_pose(float(_plug("REPAIR_ARM_DEG").get(har, 40.0)), har in _plug("REPAIR_FOREARM_DOWN"), float(_plug("REPAIR_FOREARM_OUT").get(har, NAN)),
			float(_plug("REPAIR_BLADE_DEG").get(har, NAN)), {}, float(_plug("REPAIR_WING_DEG").get(har, NAN)), float(_plug("REPAIR_ARM_LEN").get(har, 1.0)))
		for mi: Node in st.find_children("*", "MeshInstance3D", true, false):
			if mi.name.begins_with("@"):
				continue
			assert_eq((mi as MeshInstance3D).visible, true, "har %d part visible: %s" % [har, mi.name])
		assert_true(st.size.x >= 1920, "har %d repair frame wide" % har)
		var half_w: float = st._cam.size * float(st.size.x) / float(st.size.y) * 0.5
		for bn: String in ["hand_l", "hand_r", "forearm_l", "forearm_r"]:
			var b: int = st._sk.find_bone(bn)
			if b < 0:
				continue
			var p: Vector3 = st._cam.transform.affine_inverse() * (_to_stage(st._sk, st) * st._sk.get_bone_global_pose(b).origin)
			assert_true(absf(p.x) < half_w * 0.85, "har %d %s inside the frame (x %.2f of %.2f)" % [har, bn, p.x, half_w])
		st.queue_free()


## Skeleton-local -> stage-local transform of a detached node chain.
func _to_stage(n: Node3D, top: Node) -> Transform3D:
	var t: Transform3D = Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != top:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


## A `const NAME: Type = <literal>` of plug_report.gd, read from the source (preloading the scene script needs the autoloads).
func _plug(name: String) -> Variant:
	var src: String = FileAccess.get_file_as_string("res://scenes/tournament/plug_report.gd")
	var rx: RegEx = RegEx.create_from_string("(?m)^const %s: [^=]+= (.+)$" % name)
	var m: RegExMatch = rx.search(src)
	var ex: Expression = Expression.new()
	ex.parse(m.get_string(1))
	return ex.execute()
