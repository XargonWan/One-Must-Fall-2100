## Which HAR the (future 3D) main menu shows in its victory pose.
## Priority (owner request): HAR owned in the most recent Tournament save, then the last
## HAR used by a human player, then Jaguar. Stored in user://menu_har.cfg.
class_name MenuHarPreference
extends RefCounted

const PATH: String = "user://menu_har.cfg"
const JAGUAR: int = 0


## Call when a fight starts with a human-controlled player.
static func record_used(har_id: int, colors: Array = []) -> void:
	var cf: ConfigFile = ConfigFile.new()
	cf.load(PATH)
	cf.set_value("last_used", "har_id", har_id)
	cf.set_value("last_used", "colors", colors)
	cf.save(PATH)


## Returns {"har_id": int, "colors": Array, "source": "tournament"|"last_used"|"default"}.
static func current() -> Dictionary:
	var t: Dictionary = _latest_tournament_har()
	if not t.is_empty():
		return t
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(PATH) == OK and cf.has_section_key("last_used", "har_id"):
		return {"har_id": int(cf.get_value("last_used", "har_id")), "colors": cf.get_value("last_used", "colors", []),
				"source": "last_used"}
	return {"har_id": JAGUAR, "colors": [], "source": "default"}


static func _latest_tournament_har() -> Dictionary:
	var dir: DirAccess = DirAccess.open(TournamentRun.SAVE_DIR)
	if dir == null:
		return {}
	var best: String = ""
	var best_t: int = -1
	for f: String in dir.get_files():
		var t: int = FileAccess.get_modified_time(TournamentRun.SAVE_DIR + f)
		if t > best_t:
			best_t = t
			best = f
	if best.is_empty():
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(TournamentRun.SAVE_DIR + best))
	if not d is Dictionary:
		return {}
	var p: Dictionary = (d as Dictionary).get("pilot", d)
	if not p.has("har_id"):
		return {}
	return {"har_id": int(p.har_id), "colors": [p.get("color_1", 0), p.get("color_2", 0), p.get("color_3", 0)],
			"source": "tournament"}
