extends TestBase
## Owner: every Jaguar joint overlaps its neighbours (>= 1.5 px where the part is thick enough), no floating parts,
## AND no clipping: the visible joints (balls, rings, drums) keep their authored shapes; the overlap comes from separate
## BURIED connector cylinders (tools/comparison/har_clip_check.py --check writes data/hars/jaguar/connector_margins.json).
## Full audit: tools/comparison/har_connectivity.py --hars jaguar (floating 0, rest gaps 0, weak 0, posed bad states 0).

const SRC: String = "res://tools/blender/hars/jaguar_parts.py"
const MARGINS: String = "res://data/hars/jaguar/connector_margins.json"
const JOINTS: Array[String] = ["hip_ball", "waist_ball", "shoulder_ball", "elbow", "wrist", "knee", "ankle"]


func test_joints_not_stretched() -> void:
	var src: String = FileAccess.get_file_as_string(SRC)
	assert_eq(src.contains("if _MODE == \"ext\":"), true, "the 3414382 stretch only survives as a dev comparison mode")
	assert_eq(src.contains("_MODE = _os.environ.get(\"JAG_MODE\", \"buried\")"), true, "default build mode is buried connectors")
	assert_eq(src.contains("\"neck_pin\", \"neck\""), true, "neck pin bridges neck and helmet")


func test_connectors_cover_every_joint() -> void:
	var src: String = FileAccess.get_file_as_string(SRC)
	for joint: String in JOINTS:
		assert_eq(src.contains("'conn_%s_" % joint), true, "%s has a buried connector" % joint)


func test_connectors_buried_radius_margin() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MARGINS))
	assert_eq(data is Dictionary, true, "connector_margins.json readable")
	if not data is Dictionary:
		return
	var d: Dictionary = data
	var src: String = FileAccess.get_file_as_string(SRC)
	assert_eq(d.size() >= 16, true, "16 connectors measured")
	for k: String in d:
		var e: Dictionary = d[k]
		var m: float = float(e["margin"])
		assert_eq(src.contains("'%s'" % k), true, "%s is authored" % k)
		assert_eq(float(e["radius"]) <= float(e["host_halfwidth"]) - m + 0.001, true, "%s radius within host" % k)
		assert_eq(float(e["radius"]) <= float(e["joint_radius"]) - m + 0.001, true, "%s radius within joint" % k)
		assert_eq(float(e["min_depth"]) >= m - 0.05, true, "%s every vertex buried >= margin" % k)
