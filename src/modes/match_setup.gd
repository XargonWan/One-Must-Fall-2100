## Versus match configuration handed from the selection screens (melee -> vs -> arena).
## Mirrors what OpenOMF keeps in game_player->pilot (pilot_id, har_id, colours) and gs->arena.
## Pilot table: resources/pilots.c pilot_get_info(); names: game/common_defines.c.
class_name MatchSetup
extends RefCounted

enum { MODE_VS_CPU = 0, MODE_TWO_PLAYERS = 1, MODE_DEMO = 2, MODE_TRAINING = 3 }

const HAR_NAMES: PackedStringArray = ["JAGUAR", "SHADOW", "THORN", "PYROS", "ELECTRA", "KATANA", "SHREDDER",
	"FLAIL", "GARGOYLE", "CHRONOS", "NOVA"]
const PILOT_NAMES: PackedStringArray = ["CRYSTAL", "STEFFAN", "MILANO", "CHRISTIAN", "SHIRRO", "JEAN-PAUL",
	"IBRAHIM", "ANGEL", "COSSETTE", "RAVEN", "KREISSACK"]
const PILOT_CRYSTAL: int = 0
const PILOT_SHIRRO: int = 4
const PILOT_KREISSACK: int = 10
const PILOT_JESTER: int = 25 # arcade final-stage placeholder (omf2100_pilots.json, arcade_only)
const HAR_FLAIL: int = 7
const HAR_NOVA: int = 10
## pilot_get_info(): [power, agility, endurance_level, color_1, color_2, color_3, female]
const PILOT_INFO: Array = [
	[5, 16, 9, 5, 11, 8, true], [13, 9, 8, 10, 15, 7, false], [7, 20, 4, 11, 12, 7, false],
	[9, 7, 15, 8, 15, 6, false], [20, 1, 8, 4, 7, 14, false], [9, 10, 11, 1, 7, 6, false],
	[10, 1, 20, 8, 6, 14, false], [7, 10, 13, 0, 15, 7, true], [14, 8, 8, 0, 8, 2, true],
	[14, 4, 12, 9, 10, 4, false], [16, 15, 16, 5, 1, 15, false],
]

static var mode: int = MODE_VS_CPU


## Mode name shown in the headers of the melee/VS screens.
static func mode_title(m: int) -> String:
	return "TRAINING MODE" if m == MODE_TRAINING else ("VERSUS MODE" if m == MODE_TWO_PLAYERS else "ARCADE MODE")


## Side tag of the pilot panels: PLAYER n, or DUMMY for the training opponent.
static func side_label(p: int, m: int) -> String:
	return "DUMMY" if (m == MODE_TRAINING and p == 1) else "PLAYER %d" % (p + 1)

## settings gameplay.difficulty (0..), default 1 as settings.c; AI uses difficulty + 1.
static var ai_difficulty: int = 1
static var pilot_ids: Array[int] = [0, 1]
static var har_ids: Array[int] = [0, 0]
static var arena: int = 0
## Pilot stats as edited on the melee screen (stat cheat), per player [power, agility, endurance].
static var stats: Array = [[], []]
static var configured: bool = false
static var wins: Array[int] = [0, 0]
## Set by the VS screen: the arena scene starts the fight immediately.
static var start_fight: bool = false
## Tournament: full sd_pilot dictionaries for both fighters (replaces the pilot table) and extra
## MatchSim match_settings (tournament formulas, one round). Empty outside tournament fights.
static var override_pilots: Array = []
## har_screencap.c: the last fight's newsroom captures [SCREENCAP_BLOW, SCREENCAP_POSE]
## (ImageTexture or null), taken by versus_proto at the KO hit and in the winner's victory pose.
static var screencaps: Array = [null, null]
static var settings: Dictionary = {}


static func pilot(player: int) -> Dictionary:
	if override_pilots.size() == 2:
		return override_pilots[player]
	var pid: int = pilot_ids[player]
	var info: Array = pilot_info(pid)
	var st: Array = stats[player] if stats[player].size() == 3 else [info[0], info[1], info[2]]
	return {"name": pilot_name(pid), "pilot_id": pid, "power": st[0], "agility": st[1],
		"endurance_level": st[2], "colors": [info[3], info[4], info[5]]}


# ---- OMF:2100 roster: original pilots 0..9 + new pilots from data/pilots/omf2100_pilots.json ----

const EXTRA_PILOTS_PATH: String = "res://data/pilots/omf2100_pilots.json"
static var _extra: Array = []
static var _extra_loaded: bool = false


## New pilots (ids 11..), provisional data; see the json header.
static func extra_pilots() -> Array:
	if not _extra_loaded:
		_extra_loaded = true
		var f: FileAccess = FileAccess.open(EXTRA_PILOTS_PATH, FileAccess.READ)
		if f != null:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_extra = (d as Dictionary).get("pilots", [])
	return _extra


static func _extra_for(pid: int) -> Dictionary:
	for e: Dictionary in extra_pilots():
		if int(e.id) == pid:
			return e
	return {}


## Default HAR colours of Tournament owner photo photo_id (0..5 -> P1..P6 in omf2100_pilots.json),
## [] when the original PLAYERS.PIC photos are in use (2D path / no owner portraits).
static func photo_colors(photo_id: int) -> Array:
	if photo_id < 0 or photo_id >= PilotPortraits.player_photo_count(HoloUi.hd):
		return []
	for e: Dictionary in extra_pilots():
		if String(e.get("name", "")) == "P%d" % (photo_id + 1) and (e.get("colors") as Array).size() == 3:
			return e.colors
	return []


## Selectable melee roster in grid order: the 10 original pilots, then the OMF:2100 ones.
static func roster() -> Array[int]:
	var r: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]
	for e: Dictionary in extra_pilots():
		if not bool(e.get("tournament_only", false)) and not bool(e.get("arcade_only", false)): # P1-P6: Tournament photo select only
			r.append(int(e.id))
	return r


static func is_extra(pid: int) -> bool:
	return pid >= PILOT_NAMES.size()


static func is_valid_pilot(pid: int) -> bool:
	return pid >= 0 and (pid < PILOT_NAMES.size() or not _extra_for(pid).is_empty())


## Same layout as PILOT_INFO rows: [power, agility, endurance, c1, c2, c3, female].
static func pilot_info(pid: int) -> Array:
	if pid >= 0 and pid < PILOT_INFO.size():
		return PILOT_INFO[pid]
	var e: Dictionary = _extra_for(pid)
	if e.is_empty():
		return PILOT_INFO[0]
	var c: Array = e.get("colors", [0, 0, 0])
	return [int(e.power), int(e.agility), int(e.endurance), int(c[0]), int(c[1]), int(c[2]), false]


## Display name (ENGLISH.DAT text 20+id for originals).
static func pilot_name(pid: int) -> String:
	if pid >= 0 and pid < PILOT_NAMES.size():
		return OmfLanguage.get_text(20 + pid, PILOT_NAMES[pid]).strip_edges()
	return String(_extra_for(pid).get("name", "?"))


## Bio (ENGLISH.DAT text 135+id for originals; provisional text for new pilots).
## OMF:2100 lore additions appended to the original ENGLISH.DAT bios (owner-confirmed canon).
const BIO_ADDENDA: Dictionary = {
	0: "Christian is her twin brother.", # Crystal
	3: "Crystal is his twin sister.", # Christian
}


static func pilot_bio(pid: int) -> String:
	if pid >= 0 and pid < PILOT_NAMES.size():
		var b: String = OmfLanguage.get_text(135 + pid).strip_edges()
		if BIO_ADDENDA.has(pid):
			b += ("\n" if not b.is_empty() else "") + String(BIO_ADDENDA[pid])
		return b
	return String(_extra_for(pid).get("bio", ""))


static func portrait_slug(pid: int) -> String:
	if pid >= 0 and pid < PILOT_NAMES.size():
		return PILOT_NAMES[pid].to_lower().replace("-", "_")
	return String(_extra_for(pid).get("slug", ""))


static func default_har(pid: int) -> int:
	return int(_extra_for(pid).get("har", 0)) if is_extra(pid) else 0


## AiController personality index: originals use their own, new pilots reuse an original's.
static func ai_profile(pid: int) -> int:
	if pid >= 0 and pid < PILOT_NAMES.size():
		return pid
	return int(_extra_for(pid).get("ai_profile", 0))


## VS screen pre-fight line (ENGLISH.DAT base + 11*speaker + target). The original table only
## covers the 11 original pilots: OMF:2100 pilots get no line yet (TODO story).
static func vs_quote(base: int, speaker: int, target: int) -> String:
	if is_extra(speaker) or is_extra(target):
		return ""
	return OmfLanguage.get_text(base + 11 * speaker + target)


static func reset_stats() -> void:
	stats = [[], []]


const HAR_COLS: int = 6 # HD HAR grid: 6 + 5 cells (Nova last)
const _A = preload("res://src/simulation/arena_const.gd")


## Reading-order grid walk shared by the pilot roster and the HAR grid (last row may be short):
## left/right run through the cells wrapping first <-> last, up/down stay in the column (a
## missing cell below clamps to the last one).
static func grid_move(old: int, n: int, cols: int, action: int) -> int:
	var rows: int = (n + cols - 1) / cols
	var row: int = old / cols
	var col: int = old % cols
	match action:
		_A.ACT_LEFT, _A.ACT_RIGHT:
			return (old + (1 if action == _A.ACT_RIGHT else -1) + n) % n
		_A.ACT_UP:
			row = maxi(0, row - 1)
		_A.ACT_DOWN:
			row = mini(rows - 1, row + 1)
	return mini(row * cols + col, n - 1)
