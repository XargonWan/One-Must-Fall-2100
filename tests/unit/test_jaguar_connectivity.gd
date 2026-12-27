extends TestBase
## Owner: every Jaguar joint overlaps its neighbours (>= 1.5 px), no floating parts.
## Full audit: tools/comparison/har_connectivity.py --hars jaguar (floating 0, rest gaps 0, posed gaps <= 0.5 px).

const SRC: String = "res://tools/blender/hars/jaguar_parts.py"


func test_joint_stretches_authored() -> void:
	var src: String = FileAccess.get_file_as_string(SRC)
	for joint: String in ["hip_ball", "waist_ball", "shoulder_ball", "elbow", "wrist", "knee", "ankle"]:
		assert_eq(src.contains("_ext(\"%s\" + _s" % joint), true, "%s is stretched into its neighbours" % joint)
	assert_eq(src.contains("\"neck_pin\", \"neck\""), true, "neck pin bridges neck and helmet")

