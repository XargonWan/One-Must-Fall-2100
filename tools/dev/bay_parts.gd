extends SceneTree
## Dev probe: renders HarStage3D in the repair pose for HAR ids and lists every mesh part (visible, AABB).
## godot --path . --display-driver wayland -s tools/dev/bay_parts.gd -- --har=0 --out=/abs/dir
func _initialize() -> void:
	var har: int = 0
	var out: String = "/tmp"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--har="):
			har = a.trim_prefix("--har=").to_int()
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	var st: HarStage3D = HarStage3D.new()
	root.add_child(st)
	st.set_har(har, [0, 1, 2], false, [])
	for i in 3:
		await process_frame
	var PR: Script = load("res://scenes/tournament/plug_report.gd")
	var arm_deg: float = float(PR.REPAIR_ARM_DEG.get(har, 40.0))
	st.set_repair_pose(arm_deg, har in PR.REPAIR_FOREARM_DOWN, float(PR.REPAIR_FOREARM_OUT.get(har, NAN)), float(PR.REPAIR_BLADE_DEG.get(har, NAN)), {}, float(PR.REPAIR_WING_DEG.get(har, NAN)), float(PR.REPAIR_ARM_LEN.get(har, 1.0)))
	for i in 6:
		await process_frame
	for m: Node in st.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m as MeshInstance3D
		print("PART ", har, " ", mi.name, " vis=", mi.is_visible_in_tree(), " aabb=", mi.get_aabb(), " skin=", mi.skin != null)
	print("CAM size=", st._cam.size, " proj=", st._cam.projection, " far=", st._cam.far, " near=", st._cam.near)
	st.get_texture().get_image().save_png("%s/stage_%d.png" % [out, har])
	quit()
