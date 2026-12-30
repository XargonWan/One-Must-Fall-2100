extends TestBase
## Owner: Jaguar's neck takes the joint colour (channel P), the chest logo and eyes take the secondary colour (S, per the 2097 sprite and owner).
## Checks the authoring source (tools/blender/hars/jaguar_parts.py), which the GLB is built from.

const SRC: String = "res://tools/blender/hars/jaguar_parts.py"


func _channel_of(part: String) -> String:
	for line: String in FileAccess.get_file_as_string(SRC).split("\n"):
		if line.begins_with("add(\"%s\"" % part):
			var code: String = line.split("#")[0].strip_edges()
			var tail: String = code.rstrip(")").rstrip(" ")
			return tail.substr(tail.rfind(" ") + 1) if code.contains("ch=") == false else code.substr(code.rfind("ch=") + 3).rstrip(")").strip_edges()
	return ""


func test_neck_uses_joint_channel() -> void:
	var src: String = FileAccess.get_file_as_string(SRC)
	assert_eq(src.contains("add(\"neck_joint\""), true, "neck part exists")
	assert_eq(_channel_of("neck_joint"), "P", "neck = joint channel P")
	assert_eq(src.contains("def drum(c, r, axis, hl, ch=P"), true, "joints (drum/ball) default to P")


func test_logo_and_eyes_are_secondary() -> void:
	var src: String = FileAccess.get_file_as_string(SRC)
	assert_eq(_channel_of("emblem"), "S", "logo = secondary S")
	assert_eq(src.contains("_ring(*_a)), (_b[0], _ring(*_b))], S))"), true, "eyes are on S")
