## Versus match configuration handed from the selection screens (melee -> vs -> arena).
## Mirrors what OpenOMF keeps in game_player->pilot (pilot_id, har_id, colours) and gs->arena.
## Pilot table: resources/pilots.c pilot_get_info(); names: game/common_defines.c.
class_name MatchSetup
extends RefCounted

enum { MODE_VS_CPU = 0, MODE_TWO_PLAYERS = 1, MODE_DEMO = 2 }

const HAR_NAMES: PackedStringArray = ["JAGUAR", "SHADOW", "THORN", "PYROS", "ELECTRA", "KATANA", "SHREDDER",
	"FLAIL", "GARGOYLE", "CHRONOS", "NOVA"]
const PILOT_NAMES: PackedStringArray = ["CRYSTAL", "STEFFAN", "MILANO", "CHRISTIAN", "SHIRRO", "JEAN-PAUL",
	"IBRAHIM", "ANGEL", "COSSETTE", "RAVEN", "KREISSACK"]
const PILOT_CRYSTAL: int = 0
const PILOT_SHIRRO: int = 4
const PILOT_KREISSACK: int = 10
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
static var settings: Dictionary = {}


static func pilot(player: int) -> Dictionary:
	if override_pilots.size() == 2:
		return override_pilots[player]
	var pid: int = pilot_ids[player]
	var info: Array = PILOT_INFO[pid]
	var st: Array = stats[player] if stats[player].size() == 3 else [info[0], info[1], info[2]]
	return {"name": PILOT_NAMES[pid], "pilot_id": pid, "power": st[0], "agility": st[1],
		"endurance_level": st[2], "colors": [info[3], info[4], info[5]]}


static func reset_stats() -> void:
	stats = [[], []]
