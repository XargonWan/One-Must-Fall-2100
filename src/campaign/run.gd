## Campaign profiles are independent of CHR saves and tournament.cfg. One file
## per pilot, replaced only after the entire next snapshot has been written.
class_name CampaignRun
extends RefCounted

const VERSION: int = 1
const THEME := "res://assets/audio/campaign/outer_space.ogg"
static var save_dir: String = "user://campaign/"
static var s: Dictionary = {}
static var loading: bool = false
static var deleting := false
static var resuming := false


static func delete_profile(profile: Dictionary) -> bool:
	# Only delete the exact campaign snapshot displayed at confirmation.
	for current: Dictionary in list_saves():
		if current != profile: continue
		if DirAccess.remove_absolute(path_for(current.name)) != OK: return false
		if s.get("name") == current.name: s = {}
		return true
	return false


static func path_for(pilot_name: String) -> String:
	return save_dir + "pilot_" + TournamentRun.sanitized(pilot_name) + ".json"


static func create(pilot_name: String, photo: int) -> bool:
	if not NewPilotFlow.can_confirm(pilot_name) or FileAccess.file_exists(path_for(pilot_name)):
		return false
	if photo < 0 or photo >= PilotPortraits.PLAYER_PHOTO_FEMALE.size():
		return false
	var previous: Dictionary = s
	s = {"name": pilot_name, "photo": photo, "intro": false, "money": 2000,
		"time": 0, "location": "earth", "rep": {}, "travel": {},
		"encounter": {}, "npcs": [], "seed": randi_range(1, 0x7ffffffe)}
	CampaignFleet.init(s)
	CampaignNav.init(s)
	if save():
		return true
	s = previous
	return false


static func complete_intro() -> bool:
	s.intro = true
	if save():
		return true
	s.intro = false
	return false


static func save() -> bool:
	if s.is_empty() or DirAccess.make_dir_recursive_absolute(save_dir) != OK:
		return false
	var path: String = path_for(s.name)
	var tmp: String = path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"version": VERSION, "saved_at": Time.get_unix_time_from_system(), "state": s}, "", false, true))
	f.flush()
	var ok: bool = f.get_error() == OK
	f.close()
	return ok and DirAccess.rename_absolute(tmp, path) == OK


## Godot decodes JSON numbers as floats. Restore discrete counters (including
## nested jobs and inventory) without rounding fractional route positions.
static func _restore(v: Variant) -> Variant:
	if v is Dictionary:
		for k: String in v:
			v[k] = _restore(v[k])
	elif v is Array:
		for i: int in v.size():
			v[i] = _restore(v[i])
	elif v is float and v == floorf(v):
		return int(v)
	return v


static func list_saves() -> Array:
	var profiles: Array = []
	var timestamps := {}
	if not DirAccess.dir_exists_absolute(save_dir):
		return profiles
	for file: String in DirAccess.get_files_at(save_dir):
		if not file.ends_with(".json"):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(save_dir + file)) != OK:
			continue
		var data: Variant = json.data
		if not data is Dictionary or data.get("version") != VERSION or not data.get("state") is Dictionary:
			continue
		var profile: Dictionary = _restore(data.state)
		if _valid(profile) and path_for(profile.name) == save_dir + file:
			if not profile.rep.has("enceladus"):
				profile.rep.enceladus = 0
				CampaignNav.populate_routes(profile)
			profile.erase("fuel")
			profile.erase("credit")
			profile.ship.erase("tank")
			if profile.travel.has("fuel"):
				profile.travel.erase("fuel")
				profile.travel.erase("required")
				profile.travel.cost = 0 # Legacy flights were already paid for.
			timestamps[profile.name] = data.get("saved_at", FileAccess.get_modified_time(save_dir + file))
			profiles.append(profile)
	profiles.sort_custom(func(a, b): return timestamps[a.name] > timestamps[b.name])
	return profiles


static func _valid(profile: Dictionary) -> bool:
	for key: String in ["money", "time", "photo", "seed"]:
		if not profile.get(key) is int:
			return false
	for key: String in ["name", "location", "active"]:
		if not profile.get(key) is String:
			return false
	for key: String in ["ship", "rep", "kits", "markets", "storage", "travel", "encounter"]:
		if not profile.get(key) is Dictionary:
			return false
	return (profile.get("intro") is bool and profile.get("hars") is Array and profile.get("npcs") is Array
			and profile.photo >= 0 and profile.photo < PilotPortraits.PLAYER_PHOTO_FEMALE.size())
