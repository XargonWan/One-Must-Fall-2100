## CODEX page model (docs/design/CODEX.md): categories -> pages from data/codex/pages.json, robot
## texts from data/codex/robots_en.json (owner-editable drafts), unlock state in user://codex.cfg.
## Robots are always unlocked; pilot/event pages carry `unlocked_by` ({type:"pilot_met"|"event", id}).
class_name CodexData
extends RefCounted

const PAGES_PATH: String = "res://data/codex/pages.json"
const ROBOTS_PATH: String = "res://data/codex/robots_en.json"
const ROBOT_DATA_TEXT: int = 492 # ENGLISH.DAT: special moves of HAR n (same text as the select screen)
const STORY_WORDS: Vector2i = Vector2i(60, 140)
const DESC_WORDS: Vector2i = Vector2i(40, 100)

## Tests redirect this like TournamentRun.save_dir; the player's file holds only discoveries.
static var state_path: String = "user://codex.cfg"


static func _json(path: String) -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


static func categories() -> Array:
	return _json(PAGES_PATH).get("categories", [])


static func category(id: String) -> Dictionary:
	for c: Dictionary in categories():
		if c.id == id:
			return c
	return {}


## Unlock state: {"pilots_met": [ids], "events": [ids], "counters": {name: int}} (counters feed CodexEvents rules).
static func state() -> Dictionary:
	var cf: ConfigFile = ConfigFile.new()
	cf.load(state_path)
	var cs: Dictionary = {}
	for k: String in (cf.get_section_keys("counters") if cf.has_section("counters") else PackedStringArray()):
		cs[k] = int(cf.get_value("counters", k))
	return {"pilots_met": Array(cf.get_value("codex", "pilots_met", [])), "events": Array(cf.get_value("codex", "events", [])), "counters": cs}


static func save_state(st: Dictionary) -> void:
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value("codex", "pilots_met", st["pilots_met"])
	cf.set_value("codex", "events", st["events"])
	for k: String in st.get("counters", {}):
		cf.set_value("counters", k, int(st.counters[k]))
	cf.save(state_path)


## Records a discovery (type "pilot_met" or "event"); other systems call this when it happens.
static func discover(type: String, id: String) -> void:
	var st: Dictionary = state()
	var key: String = "pilots_met" if type == "pilot_met" else "events"
	if id in st[key]:
		return
	st[key].append(id)
	save_state(st)


## Title for the 'CODEX UPDATED' toast: the detail or page whose unlocked_by is this id, else the id.
static func title_of(id: String) -> String:
	for c: Dictionary in categories():
		for pg: Dictionary in c.get("pages", []):
			for d: Dictionary in pg.get("details", []):
				if String((d.get("unlocked_by", {}) as Dictionary).get("id", "")) == id:
					return "%s: %s" % [String(MatchSetup.HAR_NAMES[int(pg.har_id)]) if pg.has("har_id") else String(pg.id).to_upper(), String(d.get("title", id))]
			if String((pg.get("unlocked_by", {}) as Dictionary).get("id", "")) == id:
				return String(pg.get("title", pg.id)).to_upper()
	return id.replace("_", " ").to_upper()


## Hidden details of a page: [{id, title, text, locked}] (text empty while locked; the view draws '??? NOT DISCOVERED').
static func details(page: Dictionary, st: Dictionary) -> Array:
	return (page.get("details", []) as Array).map(func(d: Dictionary) -> Dictionary:
		var open: bool = is_unlocked(d.get("unlocked_by"), st)
		return {"id": d.id, "title": String(d.get("title", "")), "text": String(d.get("text", "")) if open else "", "locked": not open})


static func is_unlocked(unlocked_by: Variant, st: Dictionary) -> bool:
	if not (unlocked_by is Dictionary) or (unlocked_by as Dictionary).is_empty():
		return true
	var ub: Dictionary = unlocked_by
	match String(ub.get("type", "")):
		"pilot_met":
			return String(ub.get("id", "")) in st.get("pilots_met", [])
		"event":
			return String(ub.get("id", "")) in st.get("events", [])
	return false


static func unlocked_pages(cat: Dictionary, st: Dictionary) -> Array:
	return (cat.get("pages", []) as Array).filter(func(p: Dictionary) -> bool: return is_unlocked(p.get("unlocked_by"), st))


## A category with no unlocked page shows the NOT DISCOVERED YET placeholder.
static func category_unlocked(cat: Dictionary, st: Dictionary) -> bool:
	return is_unlocked(cat.get("unlocked_by"), st) and not unlocked_pages(cat, st).is_empty()


## The merged STORY tab text: story first, then description, never the same text twice.
static func story_block(pg: Dictionary) -> String:
	var st: String = String(pg.get("story", "")).strip_edges()
	var de: String = String(pg.get("description", "")).strip_edges()
	if de == "" or st.contains(de):
		return st
	if st == "" or de.contains(st):
		return de
	return st + "\n\n" + de


## The merged STATS tab text: class, the stats table (ROBOT DATA lines), known pilots, then the unlocked/locked details.
static func stats_block(pg: Dictionary, raw: Dictionary, st: Dictionary) -> String:
	var lines: PackedStringArray = pg.get("stats", PackedStringArray())
	var txt: String = "CLASS: %s\n" % String(pg.get("role", "")).to_upper()
	txt += "\n".join(lines) if not lines.is_empty() else "Move data not available in this build."
	var pil: Array = pg.get("pilots", [])
	if not pil.is_empty():
		txt += "\n\nKNOWN PILOT: " + ", ".join(PackedStringArray(pil))
	var det: String = ""
	for d: Dictionary in details(raw, st):
		det += "%s\n%s\n\n" % [String(d.title) if not d.locked else "???", "??? NOT DISCOVERED" if d.locked else String(d.text)]
	if det != "":
		txt += "\n\nDETAILS\n" + det.strip_edges() # blank rows collapse in HoloUi.paragraph: a label separates the sections
	return txt


## Display model of one robot page: name, role, story, description, stats (ROBOT DATA lines), pilots.
static func robot_page(page: Dictionary) -> Dictionary:
	var hid: int = int(page.har_id)
	var t: Dictionary = (_json(ROBOTS_PATH).get("robots", {}) as Dictionary).get(String(page.id), {})
	return {"name": MatchSetup.HAR_NAMES[hid], "har_id": hid, "role": String(t.get("role", "")), "story": String(t.get("story", "")),
		"description": String(t.get("description", "")), "pilots": Array(t.get("known_pilots", [])), "stats": stats_lines(hid)}


## ROBOT DATA of the select screen (OmfLanguage 492+har): header + one line per special move.
static func stats_lines(har_id: int) -> PackedStringArray:
	var out: PackedStringArray = []
	for l: String in OmfLanguage.get_text(ROBOT_DATA_TEXT + har_id).split("\n"):
		if not l.strip_edges().is_empty():
			out.append(l.strip_edges())
	return out


static func words(s: String) -> int:
	return s.split(" ", false).size()
