## Entry point and hand-over for ASSAULT mode (docs/design/ASSAULT.md). Not in the main menu yet: the
## Campaign MISSIONS page lists the always-available, repeatable test mission, which starts the scene
## and returns to the cockpit afterwards. Nothing in the Campaign save changes (no damage, no pay).
class_name AssaultRun
extends RefCounted

const SCENE: String = "res://scenes/modes/assault.tscn"

static var active: bool = false ## started from the Campaign cockpit: leaving returns there
static var mission_id: String = AssaultMission.DEFAULT_ID
static var state: Dictionary = {}
static var last_result: Dictionary = {} ## {mission, won, kills, total, ticks} of the last finished run (session only)


## Campaign MISSIONS rows. The test mission is always enabled: it uses the active HAR of the profile at
## full integrity, or a stock Jaguar when no HAR can fly.
static func rows(_state: Dictionary) -> Array:
	var m: Dictionary = AssaultMission.load_mission()
	if m.is_empty():
		return []
	var detail: String = "%s\n%s\n\nTest mission, repeatable. Enemy HARs have 1/%d of normal stats. Reaching the far right end of the asteroid wins." % [
		m.location, m.briefing, int(m.stat_divisor)]
	if not last_result.is_empty() and last_result.mission == m.id:
		detail += "\nLast run: %s, %d/%d defeated." % ["VICTORY" if last_result.won else "FAILED", last_result.kills, last_result.total]
	return [{"label": m.title, "action": "mission:" + String(m.id), "enabled": true, "detail": detail}]


## From the Campaign cockpit.
static func start_campaign(p_state: Dictionary, id: String) -> void:
	active = true
	mission_id = id
	state = p_state
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.change_scene_to_file.call_deferred(SCENE)


static func clear() -> void:
	active = false
	state = {}


static func finish(sim: AssaultSim) -> void:
	if sim == null:
		return
	last_result = {"mission": mission_id, "won": sim.result == "won", "kills": sim.kills, "total": sim.total_enemies, "ticks": sim.tick}
