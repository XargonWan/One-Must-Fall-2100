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
	var dev: Dictionary = dev_override(OS.get_cmdline_user_args())
	if not dev.is_empty():
		return dev
	var t: Dictionary = _latest_tournament_har()
	if not t.is_empty():
		return t
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(PATH) == OK and cf.has_section_key("last_used", "har_id"):
		return {"har_id": int(cf.get_value("last_used", "har_id")), "colors": cf.get_value("last_used", "colors", []),
				"source": "last_used"}
	return {"har_id": JAGUAR, "colors": [], "source": "default"}


## Dev flags `--menu-har=<name|id>` and/or `--menu-pilot=<name|id>` force the menu HAR and its colours
## (the pilot's real default colours, MatchSetup.pilot_info; pilot alone: that pilot's own HAR is not
## known for originals, so Jaguar). Used by tools/dev/regen_showcase.sh. {} when neither flag is given.
static func dev_override(args: PackedStringArray) -> Dictionary:
	var har_arg: String = ""
	var pilot_arg: String = ""
	for a: String in args:
		if a.begins_with("--menu-har="):
			har_arg = a.get_slice("=", 1)
		elif a.begins_with("--menu-pilot="):
			pilot_arg = a.get_slice("=", 1)
	if har_arg.is_empty() and pilot_arg.is_empty():
		return {}
	var har_id: int = JAGUAR
	if not har_arg.is_empty():
		var hi: int = MatchSetup.HAR_NAMES.find(har_arg.to_upper())
		har_id = hi if hi >= 0 else clampi(har_arg.to_int(), 0, MatchSetup.HAR_NAMES.size() - 1)
	var colors: Array = []
	if not pilot_arg.is_empty():
		var pid: int = MatchSetup.PILOT_NAMES.find(pilot_arg.to_upper())
		if pid < 0:
			pid = pilot_arg.to_int()
		var info: Array = MatchSetup.pilot_info(pid)
		colors = [info[3], info[4], info[5]]
	return {"har_id": har_id, "colors": colors, "source": "dev"}


static func _latest_tournament_har() -> Dictionary:
	var dir: DirAccess = DirAccess.open(TournamentRun.save_dir)
	if dir == null:
		return {}
	var best: String = ""
	var best_t: int = -1
	for f: String in dir.get_files():
		var t: int = FileAccess.get_modified_time(TournamentRun.save_dir + f)
		if t > best_t:
			best_t = t
			best = f
	if best.is_empty():
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(TournamentRun.save_dir + best))
	if not d is Dictionary:
		return {}
	var p: Dictionary = (d as Dictionary).get("pilot", d)
	if not p.has("har_id"):
		return {}
	return {"har_id": int(p.har_id), "colors": [p.get("color_1", 0), p.get("color_2", 0), p.get("color_3", 0)],
			"source": "tournament"}
