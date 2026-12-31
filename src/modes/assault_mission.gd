## ASSAULT mission data and roster. A mission lives in data/assault/<id>.json; `build()` turns it into
## waves of scaled-down enemies with a seeded roster:
##  - every enemy is a pilot with a HAR and the pilot's own HAR colours;
##  - GENERIC pilots (pirates, HYDRA, WAR) may appear many times, NAMED pilots at most once per run;
##  - pilot stats and HP are divided by `stat_divisor` (1/3 of a normal HAR).
class_name AssaultMission
extends RefCounted

const DIR: String = "res://data/assault/%s.json"
const DEFAULT_ID: String = "2034vf9"


static func load_mission(id: String = DEFAULT_ID) -> Dictionary:
	var f: FileAccess = FileAccess.open(DIR % id, FileAccess.READ)
	if f == null:
		return {}
	var d: Variant = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


## Waves [{x, enemies: [entry]}]; entry = {name, pilot_id, har_id, colors, generic, faction, portrait, pilot}.
## `entry.pilot` is the ready Har pilot dictionary.
static func build(mission: Dictionary, seed: int) -> Array:
	var rng: OmfRandom = OmfRandom.new(seed)
	var divisor: int = maxi(1, int(mission.get("stat_divisor", 3)))
	var generic: Dictionary = mission.get("generic", {})
	var pool: Array = (mission.get("unique_pool", []) as Array).duplicate()
	var length: int = int(mission.get("length", 6400))
	var x: int = int(mission.get("first_wave_x", 380))
	var spacing: int = int(mission.get("wave_spacing", 470))
	var sizes: Array = mission.get("wave_size", [2, 4])
	var waves: Array = []
	var last_har: int = -1
	while x < length - 400:
		var n: int = int(sizes[0]) + rng.next_int(int(sizes[1]) - int(sizes[0]) + 1)
		var enemies: Array = []
		for k: int in n:
			var entry: Dictionary
			if not pool.is_empty() and rng.next_int(100) < int(mission.get("unique_chance", 40)):
				var pid: int = int(pool.pop_at(rng.next_int(pool.size()))) # a named pilot never comes back
				entry = named_entry(pid, rng, last_har)
			else:
				entry = generic_entry(generic, rng, last_har)
			last_har = int(entry.har_id)
			entry.pilot = enemy_pilot(entry, mission, divisor)
			enemies.append(entry)
		waves.append({"x": x, "enemies": enemies})
		x += spacing
	return waves


static func named_entry(pid: int, rng: OmfRandom, last_har: int) -> Dictionary:
	var info: Array = MatchSetup.pilot_info(pid)
	var har: int = rng.next_int(MatchSetup.HAR_NAMES.size())
	if har == last_har:
		har = (har + 1) % MatchSetup.HAR_NAMES.size()
	return {"name": MatchSetup.pilot_name(pid), "pilot_id": pid, "har_id": har, "generic": false, "faction": "",
		"colors": [int(info[3]), int(info[4]), int(info[5])], "stats": [int(info[0]), int(info[1]), int(info[2])],
		"portrait": MatchSetup.portrait_slug(pid)}


static func generic_entry(generic: Dictionary, rng: OmfRandom, last_har: int) -> Dictionary:
	var total: int = 0
	for key: String in generic:
		total += int(generic[key].weight)
	var roll: int = rng.next_int(maxi(1, total))
	var faction: String = ""
	for key: String in generic:
		roll -= int(generic[key].weight)
		faction = key
		if roll < 0:
			break
	var f: Dictionary = generic[faction]
	var hars: Array = f.hars
	var har: int = int(hars[rng.next_int(hars.size())])
	if har == last_har and hars.size() > 1:
		har = int(hars[(hars.find(har) + 1) % hars.size()])
	var ports: Array = f.portraits
	return {"name": String(f.name), "pilot_id": 0, "har_id": har, "generic": true, "faction": faction,
		"colors": (f.colors as Array).map(func(c: Variant) -> int: return int(c)), "stats": [], "portrait": String(ports[rng.next_int(ports.size())])}


## sd_pilot dictionary as Har reads it: stats and HP at 1/divisor (HP through `vitality_percent`).
static func enemy_pilot(entry: Dictionary, mission: Dictionary, divisor: int) -> Dictionary:
	var stats: Array = entry.stats if not (entry.stats as Array).is_empty() else mission.get("generic_stats", [8, 8, 8])
	var p: Dictionary = TrnFormats.new_pilot()
	p.name = entry.name
	p.har_id = int(entry.har_id)
	p.pilot_id = int(entry.pilot_id)
	p.power = maxi(1, int(stats[0]) / divisor)
	p.agility = maxi(1, int(stats[1]) / divisor)
	p.endurance_level = maxi(1, int(stats[2]) / divisor)
	p.color_1 = int(entry.colors[0])
	p.color_2 = int(entry.colors[1])
	p.color_3 = int(entry.colors[2])
	p.vitality_percent = maxi(1, 100 / divisor)
	return TournamentRun.sim_pilot(p, false)


## The player's pilot from the Campaign state (HAR, upgrades, colours, CURRENT integrity), or a stock
## Jaguar pilot for dev runs. Returns a Har pilot dictionary.
static func player_pilot(state: Dictionary = {}) -> Dictionary:
	var p: Dictionary
	if state.is_empty():
		p = TournamentRun.new_pilot("DEV PILOT", 0, 0)
		p.har_id = 0
		p.power = 8
		p.agility = 8
		p.endurance_level = 8
		p.color_1 = 4
		p.color_2 = 9
		p.color_3 = 13
		return TournamentRun.sim_pilot(p, true)
	var har: Dictionary = fighter(state)
	if not har.is_empty():
		p = TournamentRun.new_pilot(state.name, int(state.photo), 0)
		p.har_id = int(har.har_id)
		p.starting_hp_percent = clampi(int(har.integrity), 1, 100) # a mission is entered with the HAR's real health
		for u: Array in HarEconomy.UPGRADES:
			p[u[0]] = int(har.upgrades.get(u[0], 0))
		for i: int in mini(3, har.colors.size()):
			p["color_%d" % (i + 1)] = int(har.colors[i])
		return TournamentRun.sim_pilot(p, true)
	return player_pilot({})


## The Campaign HAR that flies a mission: the active one if it can fly, else the first ready HAR aboard.
static func fighter(state: Dictionary) -> Dictionary:
	var ready: Array = state.get("hars", []).filter(CampaignFleet.ready)
	for h: Dictionary in ready:
		if h.id == state.get("active", ""):
			return h
	return ready[0] if not ready.is_empty() else {}
