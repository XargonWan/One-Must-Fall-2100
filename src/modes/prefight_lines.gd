## VS screen pre-fight exchange: P1 taunt + P2 reply.
## Port of the vs.c insult pair (749/870), with own 2100 text for every pilot from
## data/pilots/prefight_lines.json, priority:
## exact pair > wildcard pair ("*") > taunt of P1 + reply of P2 > generic pair.
## Deterministic for a given seed.
extends RefCounted

const PATH: String = "res://data/pilots/prefight_lines.json"

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var f: FileAccess = FileAccess.open(PATH, FileAccess.READ)
		if f != null:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_data = d
	return _data


## Lines for two pilot slugs. Returns [taunt, reply].
static func pick(a: String, b: String, seed_value: int, d: Dictionary = {}) -> Array:
	if d.is_empty():
		d = data()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var exact: Array = []
	var wild: Array = []
	for e: Dictionary in d.get("pairs", []):
		var ea: String = String(e.get("a", ""))
		var eb: String = String(e.get("b", ""))
		if ea == a and eb == b:
			exact.append_array(e.get("lines", []))
		elif (ea == a and eb == "*") or (ea == "*" and eb == b):
			wild.append_array(e.get("lines", []))
	for pool: Array in [exact, wild]:
		if not pool.is_empty():
			var l: Array = pool[rng.randi() % pool.size()]
			return [String(l[0]), String(l[1])]
	var generic: Array = d.get("generic", [["Let's fight.", "Let's."]])
	var g: Array = generic[rng.randi() % generic.size()]
	var pilots: Dictionary = d.get("pilots", {})
	var ta: Array = (pilots.get(a, {}) as Dictionary).get("taunts", [])
	var rb: Array = (pilots.get(b, {}) as Dictionary).get("replies", [])
	var taunt: String = String(ta[rng.randi() % ta.size()]) if not ta.is_empty() else String(g[0])
	var reply: String = String(rb[rng.randi() % rb.size()]) if not rb.is_empty() else String(g[1])
	return [taunt, reply]


## Lines for two pilot ids (MatchSetup ids). Original-roster pilots also use the OMF:2100
## lines: the 2097 insults (ENGLISH.DAT 749/870) no longer fit the 2100 story.
static func for_pilots(p1: int, p2: int, seed_value: int) -> Array:
	return pick(MatchSetup.portrait_slug(p1), MatchSetup.portrait_slug(p2), seed_value)


## Slug for a free-text name (tournament opponents), e.g. "Jean-Paul" -> "jean_paul".
static func slug_of(name: String) -> String:
	return name.strip_edges().to_lower().replace("-", "_").replace(" ", "_")
