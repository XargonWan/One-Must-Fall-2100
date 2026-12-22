## Locates original OMF:2097 data at runtime. Never committed: copied by
## tools/extraction/extract_local.py into res://assets/original/unlicensed/ (git-ignored).
## Falls back to the dev checkout's reference/omf2097-data/_raw/ and to user://original/.
class_name OriginalData
extends RefCounted

const DIRS: PackedStringArray = [
	"res://assets/original/unlicensed/",
	"user://original/",
	"res://reference/omf2097-data/_raw/",
]

static var _af_cache: Dictionary = {}


static func find(file_name: String) -> String:
	for d: String in DIRS:
		var p: String = d + file_name
		if FileAccess.file_exists(p):
			return p
	# Exported builds: also look next to the executable / AppImage.
	var exe_dir: String = OS.get_executable_path().get_base_dir()
	for p2: String in [exe_dir + "/original/" + file_name, OS.get_environment("OMF2100_DATA") + "/" + file_name]:
		if FileAccess.file_exists(p2):
			return p2
	return ""


## FIGHTR<id>.AF for HAR id 0..10 (0 = Jaguar). Cached; Har clones what it mutates.
static func load_af(har_id: int) -> AfFile:
	if _af_cache.has(har_id):
		return _af_cache[har_id]
	var p: String = find("FIGHTR%d.AF" % har_id)
	if p.is_empty():
		return null
	var af: AfFile = AfFile.load_path(p)
	if af != null:
		_af_cache[har_id] = af
	return af
