extends TestBase

## Repair-pose-only part adjustments (HarView3D.apply_repair_adjust, docs/comparison/KATANA_DETAILS.md stage 3):
## fight/turntable poses are identical before and after a repair pose is computed, `_rp_` bones are hidden outside the
## repair pose, adj offset/scale/hide only act inside it.

func _skeleton() -> Skeleton3D:
	var scn: PackedScene = load("res://assets/hars/katana/models/katana.glb") as PackedScene
	if scn == null:
		return null
	var root: Node = scn.instantiate()
	return root.find_child("Skeleton3D", true, false) as Skeleton3D


func _same(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i: int in a.size():
		if not (a[i] as Transform3D).is_equal_approx(b[i] as Transform3D):
			return false
	return true


func test_fight_and_turntable_pose_unchanged_by_repair_adjust() -> void:
	var sk: Skeleton3D = _skeleton()
	assert_true(sk != null, "katana skeleton loads")
	if sk == null:
		return
	var rest: Array = HarView3D.rest_of(sk)
	var lib: Dictionary = HarView3D.load_poses("katana")
	var idle: Dictionary = (lib.get("11", {}) as Dictionary)
	assert_true(not idle.is_empty(), "idle poses exist")
	var fight: Dictionary = idle[(idle.keys())[0]]
	var fight_before: Array = HarView3D.pose_globals(sk, rest, fight)
	var tt_before: Array = HarView3D.pose_globals(sk, rest, {})
	var adj: Dictionary = {"thigh_l": {"offset": [0.0, 0.0, -0.3], "scale": [1.0, 1.0, 0.5]}, "foot_r": {"hide": true}}
	var rep: Array = HarView3D.pose_globals(sk, rest, {"b": {}, "repair": true, "adj": adj})
	assert_true(not _same(rep, tt_before), "repair pose with adj differs from the turntable pose")
	assert_true(_same(HarView3D.pose_globals(sk, rest, fight), fight_before), "fight pose identical after a repair call")
	assert_true(_same(HarView3D.pose_globals(sk, rest, {}), tt_before), "turntable pose identical after a repair call")
	# an adj table is ignored without "repair": true
	assert_true(_same(HarView3D.pose_globals(sk, rest, {"adj": adj}), tt_before), "adj ignored outside the repair pose")


func test_repair_only_bones_hidden_outside_repair() -> void:
	var sk: Skeleton3D = _skeleton()
	assert_true(sk != null, "katana skeleton loads")
	if sk == null:
		return
	var rest: Array = HarView3D.rest_of(sk)
	var wing: int = sk.find_bone("x_katana_rp_wing_l")
	assert_true(wing >= 0, "katana has the repair-only wing bone")
	if wing < 0:
		return
	var off: Array = HarView3D.pose_globals(sk, rest, {})
	var on: Array = HarView3D.pose_globals(sk, rest, {"repair": true})
	assert_true((off[wing] as Transform3D).basis.get_scale().x < 0.01, "wing collapsed outside repair")
	assert_true(absf((on[wing] as Transform3D).basis.get_scale().x - 1.0) < 0.01, "wing full size in the repair pose")


func test_adj_offset_scale_hide() -> void:
	var sk: Skeleton3D = _skeleton()
	if sk == null:
		return
	var rest: Array = HarView3D.rest_of(sk)
	var th: int = sk.find_bone("thigh_l")
	var base: Array = HarView3D.pose_globals(sk, rest, {"repair": true})
	var moved: Array = HarView3D.pose_globals(sk, rest, {"repair": true, "adj": {"thigh_l": {"offset": [0.0, 0.5, 0.0], "scale": [2.0, 1.0, 1.0]}}})
	assert_true(absf(((moved[th] as Transform3D).origin - (base[th] as Transform3D).origin).y - 0.5) < 0.0001, "offset applied")
	assert_true(absf((moved[th] as Transform3D).basis.get_scale().length() - (base[th] as Transform3D).basis.get_scale().length()) > 0.1, "scale applied")
	var hid: Array = HarView3D.pose_globals(sk, rest, {"repair": true, "adj": {"thigh_l": {"hide": true}}})
	assert_true((hid[th] as Transform3D).basis.get_scale().x < 0.01, "hide collapses the bone")
	assert_true(((hid[sk.find_bone("thigh_r")]) as Transform3D).is_equal_approx(base[sk.find_bone("thigh_r")] as Transform3D), "other bones untouched")
