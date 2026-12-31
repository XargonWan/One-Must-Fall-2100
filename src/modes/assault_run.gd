## Entry point and hand-over for ASSAULT mode (docs/design/ASSAULT.md). Not in the main menu yet: it is the
## Campaign test mission. Like every Campaign mission it works in two steps:
##   1. MISSIONS tab: ACCEPT makes the mission active, which plots its route on the chart (the mission's
##      place and the route to it exist only while the mission is active, see CampaignNav.visible_location);
##   2. fly the route; once docked at the mission place, NAVIGATION offers "Begin" which starts the scene.
## Winning completes the mission (it can be accepted again); losing keeps it active so it can be retried.
## Like every Campaign fight the HAR enters with the integrity it has and keeps the damage it takes
## (CampaignFight.outcome / damage); no money or reputation changes. A KO with no other ready HAR tows the
## ship to the nearest serviced port (CampaignNav.rescue) and opens repairs.
class_name AssaultRun
extends RefCounted

const SCENE: String = "res://scenes/modes/assault.tscn"

static var active: bool = false ## scene started from the Campaign cockpit: leaving returns there
static var mission_id: String = AssaultMission.DEFAULT_ID
static var state: Dictionary = {}
static var last_result: Dictionary = {} ## {mission, won, kills, total, ticks} of the last finished run (session only)
static var har_uid: String = "" ## Campaign HAR id flying the current run


static func is_active(s: Dictionary, id: String = "") -> bool:
	return str(s.get("mission", "")) == (id if id != "" else AssaultMission.DEFAULT_ID)


## Campaign MISSIONS rows.
static func rows(s: Dictionary) -> Array:
	var m: Dictionary = AssaultMission.load_mission()
	if m.is_empty():
		return []
	var place: String = CampaignNav.cfg.locations[m.nav_location].name
	var detail: String = "%s\n\nTest mission, repeatable. Enemy HARs have 1/%d of normal stats. Reaching the far right end of the asteroid wins." % [
		m.briefing, int(m.stat_divisor)]
	if not last_result.is_empty() and last_result.mission == m.id:
		detail += "\nLast run: %s, %d/%d defeated." % ["VICTORY" if last_result.won else "FAILED", last_result.kills, last_result.total]
	if not is_active(s, m.id):
		return [{"label": m.title, "action": "mission:accept:" + String(m.id), "enabled": true,
			"detail": detail + "\n\nAccepting plots the route to %s in NAVIGATION." % place}]
	var where: String = "Docked at %s: choose BEGIN in NAVIGATION." % place if s.location == m.nav_location and s.travel.is_empty() \
		else "Route to %s plotted in NAVIGATION." % place
	return [
		{"label": String(m.title) + "  [ACTIVE]", "action": "mission:show:" + String(m.id), "enabled": true, "detail": detail + "\n\n" + where},
		{"label": "Abandon mission", "action": "mission:abandon:" + String(m.id), "enabled": true, "detail": "Removes the route to %s from the chart." % place}]


## NAVIGATION row shown while docked at the active mission's place.
static func begin_row(s: Dictionary) -> Dictionary:
	var m: Dictionary = AssaultMission.load_mission()
	if m.is_empty() or not is_active(s, m.id) or s.location != m.nav_location:
		return {}
	var fighter: Dictionary = AssaultMission.fighter(s)
	var detail: String = "%s\nYour HAR enters with the integrity it has now (%d%%) and keeps the damage it takes." % [
		m.briefing, int(fighter.get("integrity", 0))]
	if fighter.is_empty():
		detail = "No operational HAR. Repair or deploy one in HAR Hangar."
	return {"label": "Begin: " + String(m.title), "action": "mission:start:" + String(m.id), "enabled": not fighter.is_empty(),
		"destination": "", "detail": detail}


## Applies accept / abandon. Returns the status line for the cockpit.
static func apply(s: Dictionary, verb: String, id: String) -> String:
	var m: Dictionary = AssaultMission.load_mission(id)
	if m.is_empty():
		return "Unknown mission."
	var place: String = CampaignNav.cfg.locations[m.nav_location].name
	match verb:
		"accept":
			s.mission = id
			return "Mission accepted. Route to %s plotted." % place
		"abandon":
			s.erase("mission")
			return "Mission abandoned."
	return ""


## From the Campaign cockpit (docked at the mission's place).
static func start_campaign(p_state: Dictionary, id: String) -> void:
	active = true
	mission_id = id
	state = p_state
	var fighter: Dictionary = AssaultMission.fighter(p_state)
	har_uid = String(fighter.get("id", ""))
	if har_uid != "":
		p_state.active = har_uid
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.change_scene_to_file.call_deferred(SCENE)


static func clear() -> void:
	active = false
	state = {}


## Scene left (victory, KO or forfeit). The HAR keeps its damage; a win completes the mission, a loss or a
## forfeit keeps it active for another try.
static func finish(sim: AssaultSim) -> void:
	if sim == null:
		return
	if sim.finished:
		last_result = {"mission": mission_id, "won": sim.result == "won", "kills": sim.kills, "total": sim.total_enemies, "ticks": sim.tick}
	if not active:
		return
	var out: Dictionary = CampaignFight.outcome(sim)
	for h: Dictionary in state.hars:
		if h.id == har_uid:
			h.integrity = maxi(0, int(h.integrity) - int(out.damage))
	if sim.result == "won":
		state.erase("mission")
	if not state.hars.any(CampaignFleet.ready):
		CampaignNav.rescue(state, true) # nothing left to fly: towed to the nearest serviced port, repairs open
	if not CampaignRun.save():
		push_error("Unable to save campaign after mission")
