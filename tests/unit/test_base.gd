class_name TestBase
extends RefCounted

var failed: bool = false
var message: String = ""


func assert_eq(actual: Variant, expected: Variant, what: String = "") -> void:
	if actual != expected:
		failed = true
		message += "[%s expected %s got %s] " % [what, str(expected), str(actual)]
