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
	cockpit.call("_select", cockpit.PAGES.find("missions"))
	print("page=", cockpit.page, " rows=", cockpit.rows.size(), " avail=", cockpit._available(7), " enc=", cockpit.state.encounter, " create=", CampaignRun.s.name)
