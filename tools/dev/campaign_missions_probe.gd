## Dev probe: opens the Campaign cockpit on the MISSIONS page with a scratch profile (never touches real saves).
## godot --path . tools/dev/campaign_missions_probe.tscn -- --shot=/abs.png --shot-frames=60
extends Control

func _ready() -> void:
	CampaignRun.save_dir = OS.get_environment("TMPDIR").path_join("camp_probe") + "/"
	DirAccess.make_dir_recursive_absolute(CampaignRun.save_dir)
	DirAccess.remove_absolute(CampaignRun.path_for("PROBE"))
	CampaignRun.create("PROBE", 0)
	var cockpit: Control = load("res://scenes/campaign/campaign.tscn").instantiate()
	add_child(cockpit)
	await get_tree().process_frame
	cockpit.set("modal", "")
	if cockpit.comms != null:
		cockpit.comms.queue_free()
		cockpit.comms = null
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if "--accepted" in args or "--docked" in args:
		cockpit.state.merge({"mission": "2034vf9"}, true)
		if "--docked" in args:
			cockpit.state.location = "vf9"
		cockpit.call("_refresh")
		cockpit.call("_select", 0)
		var place: String = CampaignNav.mission_location(cockpit.state)
		for i in cockpit.rows.size():
			if cockpit.rows[i].get("destination", "") == place or cockpit.rows[i].action.begins_with("mission:start"):
				cockpit.cursor = i
				break
	else:
		cockpit.call("_select", cockpit.PAGES.find("missions"))
	print("page=", cockpit.page, " rows=", cockpit.rows.size(), " avail=", cockpit._available(7), " enc=", cockpit.state.encounter, " create=", CampaignRun.s.name)
