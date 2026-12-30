## OMF:2097 Tournament Mode state (the CHR "career" file) and its rules. Logical port of OpenOMF
## (MIT, (C) OpenOMF Project): formats/chr.c (sd_chr_from_trn, simulate_enemy_competition,
## reset_enemy_ranks), scenes/mechlab.c (new pilot, mechlab_next_opponent, registration fee),
## mechlab/lab_menu_main.c (difficulty mapping for the AI), scenes/arena.c arena_end() tournament
## branch (ranks, repair cost, winnings, bonuses, Plug texts, selling parts when in debt), vs.c
## (calculate_available_trades before the Plug report) and resources/sgmanager.c (one save per pilot).
## Deviation: saves are JSON in user://saves/ instead of the binary .CHR format (KNOWN_ISSUES).
## This class is the seam the future OMF:2100 career mode replaces/extends; scenes only call it.
class_name TournamentRun
extends RefCounted

const SAVE_DIR: String = "user://saves/"
## Tests point this at a scratch dir so they never touch the player's real saves.
static var save_dir: String = SAVE_DIR
## docs/design/SAVES.md: 2 = slim (player + tournament id + per-enemy progress); none = old fat CHR dict.
const SAVE_VERSION: int = 2
const SETTINGS_PATH: String = "user://tournament.cfg"
## Tests point this elsewhere so they never overwrite the player's last-pilot setting.
static var settings_path: String = SETTINGS_PATH
const TRN_FILES: PackedStringArray = ["NORTH_AM.TRN", "KATUSHAI.TRN", "WAR.TRN", "WORLD.TRN"]
const PLUG_TEXT_START: int = 587
enum { PLUG_ENHANCEMENT = 0, PLUG_FORFEIT = 1, PLUG_LOSE = 2, PLUG_WIN = 7, PLUG_WIN_OK = 10, PLUG_WIN_BIG = 13,
	PLUG_WARNING = 16, PLUG_KICK_OUT = 17, PLUG_SOLD_UPGRADE = 18 }
## lab_menu_main_arena: pilot difficulty (Aluminium, Iron, Steel, Heavy Metal) -> AI difficulty
## (VETERAN, CHAMPION, DEADLY, ULTIMATE = settings scale 2, 4, 5, 6).
const AI_DIFFICULTY_FOR: Array[int] = [2, 4, 5, 6]

## Running tournament session (game_player->chr != NULL)
static var active: bool = false
## Save value of `tournament` for a pilot who is not in a tournament (free play / hangar only).
const NO_TOURNAMENT: String = "none"
static var chr: Dictionary = {}
static var enemy_idx: int = -1
static var fight: Dictionary = {}
static var last_winner: int = -1
static var last_health: int = 0
static var just_became_champion: bool = false
## lab_dash_sim / match_settings.sim: practice fight, arena_end goes straight back to the mechlab.
static var sim_fight: bool = false
static var rng: OmfRandom = OmfRandom.new(7)
static var _pic_cache: Dictionary = {}


# ---- pilots & photos ---------------------------------------------------------------

static func pic(file: String) -> Array:
	var key: String = file.to_upper()
	if not _pic_cache.has(key):
		_pic_cache[key] = TrnFormats.load_pic(OriginalData.find(key))
	return _pic_cache[key]


static func players_pic() -> Array:
	return pic("PLAYERS.PIC")


## Photo entry for the player pilot or an enemy: {pal, sprite, sex} or {}.
static func photo_for(p: Dictionary, is_player: bool) -> Dictionary:
	var list: Array = players_pic() if is_player else pic(String(chr.get("pilot", {}).get("trn_image", "")))
	var id: int = int(p.get("photo_id", 0))
	return list[id] if id >= 0 and id < list.size() else {}


## lab_dash newplayer: memset 0, 2000 credits, Jaguar, colours from the photo (16).
static func new_pilot(pname: String, photo_id: int, difficulty: int) -> Dictionary:
	var p: Dictionary = TrnFormats.new_pilot()
	p.name = pname
	p.power = 0
	p.agility = 0
	p.endurance_level = 0
	p.money = 2000
	p.har_id = 0
	p.color_1 = 16
	p.color_2 = 16
	p.color_3 = 16
	# OMF:2100 owner photos P1..P6: the HAR starts in the photo pilot's portrait colours
	# (omf2100_pilots.json, tools/conversion/portrait_colours.py) instead of photo palette 16.
	var photo_cols: Array = MatchSetup.photo_colors(photo_id)
	if photo_cols.size() == 3:
		p.color_1 = int(photo_cols[0])
		p.color_2 = int(photo_cols[1])
		p.color_3 = int(photo_cols[2])
	p.photo_id = photo_id
	p.difficulty = difficulty
	var ph: Array = players_pic()
	p.female = photo_id < ph.size() and int(ph[photo_id].sex) != 0
	PaintJob.ensure(p)
	return p


## OMF:2100 circuit (data/tournaments/omf2100_tournaments.json): the six tournaments in order.
const CIRCUIT_PATH: String = "res://data/tournaments/omf2100_tournaments.json"
const STAT_KEYS: PackedStringArray = ["power", "agility", "endurance_level", "arm_power", "leg_power",
	"arm_speed", "leg_speed", "armor", "stun_resistance"]


static func circuit() -> Dictionary:
	var f: FileAccess = FileAccess.open(CIRCUIT_PATH, FileAccess.READ)
	if f == null:
		return {}
	var d: Variant = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


## Info block under the description (registration fee, competitors, difficulty, winnings).
static func info_text(c: Dictionary) -> String:
	var fee: int = int(c.fee)
	return "FEE: %s - WINNINGS: %s\n%d COMPETITORS - %s (%d/6)" % [
		"FREE" if fee == 0 else "%sK" % _fmt_k(fee), String(c.winnings),
		int(c.competitors), String(c.difficulty_label), int(c.difficulty)]


static func _fmt_k(v: int) -> String:
	return ("%d,%03d" % [v / 1000, v % 1000]) if v >= 1000 else str(v)


## Original description without its trailing Winnings/Competitors/Fee lines.
static func _story_part(desc: String) -> String:
	var keep: PackedStringArray = []
	for line: String in desc.split("\n"):
		var u: String = line.strip_edges().to_upper()
		if u.begins_with("WINNINGS:") or u.begins_with("COMPETITORS:") or u.begins_with("REGISTRATION FEE:"):
			continue
		keep.append(line)
	return "\n".join(keep).strip_edges()


static func _scaled_enemy(src: Dictionary, scale: float) -> Dictionary:
	var e: Dictionary = src.duplicate(true)
	for k: String in STAT_KEYS:
		e[k] = int(round(int(e[k]) * scale))
	e.money = int(int(e.money) * scale)
	e.winnings = int(int(e.winnings) * scale)
	e.secret = 0
	e.movement = 1
	return e


static func list_tournaments() -> Array:
	var out: Array = []
	var c: Dictionary = circuit()
	var rename: Dictionary = c.get("rename", {})
	var trn_cache: Dictionary = {}
	for f: String in TRN_FILES:
		trn_cache[f] = TrnFormats.load_trn(OriginalData.find(f))
	for ct: Dictionary in c.get("tournaments", []):
		var base: Dictionary = trn_cache.get(String(ct.trn), {})
		if base.is_empty():
			continue
		var t: Dictionary = base.duplicate(true)
		t.circuit = ct
		t.filename = String(ct.id).to_upper()
		t.title = String(ct.name)
		t.registration_fee = int(ct.fee)
		t.winnings_multiplier = float(ct.winnings_multiplier)
		var story: String = String(ct.description) if String(ct.description) != "" else _story_part(String(base.description))
		t.description = story
		t.info = info_text(ct)
		t.logo_tex = null
		if String(ct.logo) != "" and ResourceLoader.exists(String(ct.logo)):
			t.logo_tex = load(String(ct.logo))
		if ct.opponents is Array:
			var en: Array = []
			for o: Dictionary in ct.opponents:
				for e: Dictionary in (trn_cache.get(String(o.from), {}) as Dictionary).get("enemies", []):
					if String(e.name) == String(o.name):
						var ne: Dictionary = _scaled_enemy(e, float(o.scale))
						ne.name = String(o.get("as", e.name))
						en.append(ne)
						break
			t.enemies = en
			t.enemy_count = en.size()
			t.assumed_initial_value = 0
			t.end_texts = [] # the original TRN's champion texts belong to the original tournament
		for e: Dictionary in t.enemies:
			if rename.has(String(e.name)):
				e.name = String(rename[String(e.name)])
		_apply_edits(t, ct, trn_cache)
		for e: Dictionary in t.enemies:
			_apply_identity(e, c.get("identity", {}))
		out.append(t)
	return out


## OMF:2100 pilots keep one HAR, paint and gender in every tournament they appear in
## (circuit `identity`: name -> {har_id, colors [c1,c2,c3], female}); stats stay per tournament.
static func _apply_identity(e: Dictionary, identity: Dictionary) -> void:
	var id: Dictionary = identity.get(String(e.name), {})
	if id.is_empty():
		return
	e.har_id = int(id.har_id)
	var cols: Array = id.colors
	e.color_1 = int(cols[0])
	e.color_2 = int(cols[1])
	e.color_3 = int(cols[2])
	if id.has("female"):
		e.female = bool(id.female)


## Per-tournament `edits` (circuit json): [{name, stats [power, agility, endurance], after, template}].
## An existing opponent gets the new stats and, with `after`, moves behind that opponent (2097
## logic: a champion of one tournament reappears in the others at a rank that fits his stats).
## A new pilot is cloned from `template` ({from TRN, name, scale}, like the `opponents` entries)
## and inserted behind `after`. Rank = list position, so the stats decide where each one goes.
static func _apply_edits(t: Dictionary, ct: Dictionary, trn_cache: Dictionary) -> void:
	var edits: Array = ct.get("edits", [])
	if edits.is_empty():
		return
	var en: Array = t.enemies
	for ed: Dictionary in edits:
		var nm: String = String(ed.name)
		var e: Dictionary = {}
		for i: int in en.size():
			if String(en[i].name) == nm:
				e = en[i]
				if ed.has("after"):
					en.remove_at(i)
				break
		if e.is_empty():
			var tp: Dictionary = ed.template
			for src: Dictionary in (trn_cache.get(String(tp.from), {}) as Dictionary).get("enemies", []):
				if String(src.name) == String(tp.name):
					e = _scaled_enemy(src, float(tp.get("scale", 1.0)))
					break
			e.name = nm
		if ed.has("stats"):
			e.power = int(ed.stats[0])
			e.agility = int(ed.stats[1])
			e.endurance_level = int(ed.stats[2])
		if ed.has("after"):
			var at: int = en.size() - 1
			for i: int in en.size():
				if String(en[i].name) == String(ed.after):
					at = i
					break
			en.insert(at + 1, e)
		elif not en.has(e):
			en.append(e)
	t.enemies = en
	t.enemy_count = en.size()


## mechlab_tick DASHBOARD_SELECT_TOURNAMENT + sd_chr_from_trn()
static func start_tournament(pilot: Dictionary, trn: Dictionary) -> void:
	var p: Dictionary = pilot.duplicate(true)
	p.money = 0 if int(p.money) < int(trn.registration_fee) else int(p.money) - int(trn.registration_fee)
	p.trn_name = trn.filename
	p.trn_desc = trn.title
	p.trn_image = String(trn.pic_file).to_upper()
	p.wins = 0
	p.losses = 0
	HarEconomy.ensure_hangar(p)
	var total: int = HarEconomy.calculate_upgrades_value(p) + int(p.money)
	var enemies: Array = []
	var ranked: int = 0
	for e: Dictionary in static_enemies(trn):
		e.money = int(e.money) + total / 2
		if int(e.har_id) == 255:
			HarEconomy.purchase_random_har(e)
		if int(e.secret) == 0:
			ranked += 1
		enemies.append(e)
	p.enemies_inc_unranked = trn.enemy_count
	p.enemies_ex_unranked = ranked
	p.rank = ranked + 1
	chr = _static_chr(trn, int(p.har_id))
	chr.pilot = p
	chr.enemies = enemies
	_rebuild_rank_index()
	var surplus: int = (total - int(trn.assumed_initial_value)) / 320
	var sim_rounds: int = clampi((surplus * 5) / 3, 0, 1500)
	for i: int in sim_rounds:
		simulate_enemy_competition(false)
	for i: int in 60:
		for e: Dictionary in enemies:
			HarEconomy.enemy_handle_money(e)
	for e: Dictionary in enemies:
		e.money = clampi(int(e.money), 0, 10000)
	p.trn_rank_money = (ranked + 10) * 0.5 + (sim_rounds / 15)
	active = true
	save()


## OMF:2100: a new pilot who chose NO TOURNAMENT. Same pilot record, no enemies, rank 0; the
## tournament can be entered later (NEW TOURNAMENT / ENTER TOURNAMENT in the mechlab).
static func start_without_tournament(pilot: Dictionary) -> void:
	var p: Dictionary = pilot.duplicate(true)
	p.trn_name = ""
	p.trn_desc = ""
	p.trn_image = ""
	p.rank = 0
	p.wins = 0
	p.losses = 0
	p.enemies_inc_unranked = 0
	p.enemies_ex_unranked = 0
	HarEconomy.ensure_hangar(p)
	chr = _none_chr(int(p.har_id))
	chr.pilot = p
	_rebuild_rank_index()
	active = true
	save()


static func _none_chr(cutscene_har: int) -> Dictionary:
	return {"tournament": NO_TOURNAMENT, "cutscene_har": cutscene_har, "bk_name": "", "tournament_id": 0,
		"winnings_multiplier": 1.0, "cutscene_text": [], "end_texts": [], "enemies": []}


## True when the loaded pilot is registered in a tournament (false for NO TOURNAMENT pilots
## and when nothing is loaded).
static func has_tournament() -> bool:
	if chr.is_empty():
		return false
	var t: String = String(pilot().get("trn_name", "")).to_lower()
	return not t.is_empty() and t != NO_TOURNAMENT


## Entry 0 of the tournament list: no logo, no TRN data; the mechlab draws it like a tournament.
static func none_entry() -> Dictionary:
	var pal: PackedColorArray = PackedColorArray()
	pal.resize(40)
	pal.fill(Color(0.4, 1, 0.4))
	return {"none": true, "filename": NO_TOURNAMENT.to_upper(), "title": "NO TOURNAMENT", "pal": pal,
		"logo": {"pixels": PackedByteArray(), "w": 0, "h": 0, "x": 0, "y": 0}, "logo_tex": null,
		"desc_meta": {"width": 300, "center": 160, "vmove": 40, "color": -1},
		"description": "NO TOURNAMENT\n\nFREE PLAY: GO TO THE HANGAR AND TUNE YOUR ROBOT. ENTER A TOURNAMENT LATER FROM THE MECHLAB (ENTER TOURNAMENT).",
		"info": "NO REGISTRATION FEE"}


## Enemy records exactly as the tournament definition gives them at registration (before the
## money / random HAR / pre-simulation steps): the base slim saves diff against.
static func static_enemies(trn: Dictionary) -> Array:
	var out: Array = []
	var photos: Array = pic(String(trn.pic_file).to_upper())
	var ranked: int = 0
	for i: int in int(trn.enemy_count):
		var e: Dictionary = (trn.enemies[i] as Dictionary).duplicate(true)
		e.trn_index = i
		if int(e.secret) == 0:
			ranked += 1
			e.rank = ranked
		else:
			e.rank = 0
		var pid: int = int(e.photo_id)
		e.female = pid < photos.size() and int(photos[pid].sex) != 0
		out.append(e)
	return out


## The static (definition-derived) part of a running tournament; cutscene_har = player's HAR at registration.
static func _static_chr(trn: Dictionary, cutscene_har: int) -> Dictionary:
	return {"tournament": String(trn.filename), "cutscene_har": cutscene_har,
		"bk_name": String(trn.bk_name).to_upper(),
		"tournament_id": trn.tournament_id, "winnings_multiplier": float(trn.winnings_multiplier),
		"cutscene_text": (trn.end_texts[cutscene_har] if trn.end_texts.size() > cutscene_har else []),
		"end_texts": trn.end_texts}


static var _def_cache: Dictionary = {}


## Tournament definition by filename (circuit id like NARA_OPEN, or an original TRN like NORTH_AM.TRN).
static func tournament_def(fname: String) -> Dictionary:
	var key: String = fname.to_upper()
	if key.is_empty() or key == NO_TOURNAMENT.to_upper():
		return {}
	if not _def_cache.has(key):
		var found: Dictionary = {}
		for t: Dictionary in list_tournaments():
			if String(t.filename) == key:
				found = t
				break
		if found.is_empty():
			found = TrnFormats.load_trn(OriginalData.find(key))
		_def_cache[key] = found
	return _def_cache[key]


static func pilot() -> Dictionary:
	return chr.get("pilot", {})


static func enemies() -> Array:
	return chr.get("enemies", [])


## Full standings of the current tournament (ranked enemies + the player), sorted by rank:
## [{rank, name, har_id, player, index}] (index = enemies() index, -1 for the player).
static func standings() -> Array:
	var out: Array = []
	var p: Dictionary = pilot()
	if p.is_empty():
		return out
	for i: int in enemies().size():
		var e: Dictionary = enemies()[i]
		if int(e.rank) > 0:
			out.append({"rank": int(e.rank), "name": String(e.name), "har_id": int(e.har_id), "player": false, "index": i})
	if int(p.rank) > 0:
		out.append({"rank": int(p.rank), "name": String(p.name), "har_id": int(p.har_id), "player": true, "index": -1})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.rank) < int(b.rank))
	return out


static func _rebuild_rank_index() -> void:
	var idx: Array = []
	idx.resize(int(pilot().enemies_ex_unranked) + 3)
	idx.fill(-1)
	for i: int in int(pilot().enemies_ex_unranked):
		var r: int = int(enemies()[i].rank)
		if r >= 0 and r < idx.size():
			idx[r] = i
	chr.rank_to_index = idx


static func simulate_enemy_competition(after_match: bool) -> void:
	var ranked: int = int(pilot().enemies_ex_unranked)
	var en: Array = enemies()
	var idx: Array = chr.rank_to_index
	var excluded: Dictionary = {}
	if after_match and int(pilot().rank) >= 2:
		excluded[idx[int(pilot().rank) - 1]] = true
	var mult: float = float(chr.winnings_multiplier)
	for r: int in range(ranked + 1, 1, -1):
		var ia: int = idx[r]
		var ib: int = idx[r - 1]
		if ia < 0 or ib < 0:
			continue
		var a: Dictionary = en[ia]
		var b: Dictionary = en[ib]
		if HarEconomy.rand_int(100) < 65:
			if int(a.movement) != 0 and not excluded.has(ia) and not excluded.has(ib):
				excluded[ia] = true
				excluded[ib] = true
				var ar: int = HarEconomy.enemy_strength_rating(a)
				var br: int = HarEconomy.enemy_strength_rating(b)
				var ac: int = (ar * 17) / 10 + HarEconomy.rand_int(maxi(1, (ar * 3) / 2))
				var bc: int = (br * 12) / 10 + HarEconomy.rand_int(maxi(1, (br * 13) / 10))
				if (bc < ac or HarEconomy.rand_int(10) == 0) and int(b.movement) != 0:
					var ls: int = HarEconomy.enemy_strength_rating(b)
					var purse: float = (ls * 6 + int(b.winnings)) * sqrt(mult)
					a.money = int(a.money) + int((purse * 3) / 5)
					b.money = int(b.money) - (ls * 3) / 5
					a.wins = int(a.wins) + 1
					b.losses = int(b.losses) + 1
					var tmp: int = int(a.rank)
					a.rank = b.rank
					b.rank = tmp
					idx[r] = ib
					idx[r - 1] = ia
				else:
					var ls2: int = HarEconomy.enemy_strength_rating(a)
					var purse2: int = ls2 * 6 + int(a.winnings)
					b.money = int(b.money) + purse2 * 6
					a.money = int(a.money) - ls2 * 6
					b.wins = int(b.wins) + 1
					a.losses = int(a.losses) + 1
				HarEconomy.enemy_handle_money(a)
				HarEconomy.enemy_handle_money(b)
			if int(b.movement) == 0 and not excluded.has(ib) and HarEconomy.rand_int(5) == 0:
				b.losses = int(b.losses) + 1
	for i: int in ranked:
		en[i].money = int(en[i].money) + 800
		HarEconomy.enemy_handle_money(en[i])


static func reset_enemy_ranks() -> void:
	var idx: Array = chr.rank_to_index
	var rank: int = 1
	for r: int in range(1, int(pilot().enemies_ex_unranked) + 2):
		var i: int = idx[r] if r < idx.size() else -1
		if i < 0:
			continue
		elif rank == int(pilot().rank):
			rank += 1
		enemies()[i].rank = rank
		rank += 1
	_rebuild_rank_index()


## mechlab_next_opponent(): the enemy one rank above the player.
static func next_opponent() -> int:
	var p: Dictionary = pilot()
	if p.is_empty() or int(p.rank) == 1:
		return -1
	for i: int in enemies().size():
		if int(enemies()[i].rank) == int(p.rank) - 1:
			return i
	return -1


static func fight_pilot(player: int) -> Dictionary:
	if player == 0:
		return pilot()
	return enemies()[enemy_idx] if enemy_idx >= 0 and enemy_idx < enemies().size() else {}


## lab_menu_main_arena(): set up the VS / arena for the next ranked opponent.
static func prepare_fight(idx: int) -> void:
	enemy_idx = idx
	var e: Dictionary = enemies()[idx]
	setup_duel(pilot(), e, AI_DIFFICULTY_FOR[clampi(int(pilot().difficulty), 0, 3)], rng.next_int(5))
	fight = {}


## Shared one-round combat setup, independent of Tournament progression.
static func setup_duel(player: Dictionary, e: Dictionary, difficulty: int, arena: int) -> void:
	MatchSetup.mode = MatchSetup.MODE_VS_CPU
	MatchSetup.configured = true
	MatchSetup.pilot_ids = [0, int(e.pilot_id)]
	MatchSetup.har_ids = [int(player.har_id), int(e.har_id)]
	MatchSetup.ai_difficulty = difficulty
	MatchSetup.arena = arena
	MatchSetup.override_pilots = [sim_pilot(player, true), sim_pilot(e, false)]
	MatchSetup.settings = {"tournament": true, "rounds": 0, "power1": 5, "power2": 5, "vitality": 100}


## Pilot dictionary as Har reads it (tournament fields + display colours).
static func sim_pilot(p: Dictionary, is_player: bool = false) -> Dictionary:
	var d: Dictionary = p.duplicate(true)
	d.colors = [_fight_color(int(p.color_1)), _fight_color(int(p.color_2)), _fight_color(int(p.color_3))]
	d.ramp = har_ramp(p, is_player)
	return d


## palette_load_player_colors: the 48 shades (tertiary 0-15, secondary 16-31, primary 32-47) of a
## pilot's HAR scheme. Colour 16 = the pilot's own photo palette (PIC), which an ALTPALS row cannot
## express, so fights/VS/hangar use this ramp. Empty when no photo palette applies (no colour is 16
## or the PIC is missing); then the plain ALTPALS indices are exact.
static func har_ramp(p: Dictionary, is_player: bool) -> PackedColorArray:
	var cols: Array = [int(p.get("color_3", 0)), int(p.get("color_2", 0)), int(p.get("color_1", 0))]
	if not (PaintJob.PHOTO in cols):
		return PackedColorArray()
	var ph: Dictionary = photo_for(p, is_player)
	var alt: PackedColorArray = SpriteCache.load_altpal()
	if ph.is_empty() or alt.size() != 256:
		return PackedColorArray()
	var out: PackedColorArray = PackedColorArray()
	out.resize(48)
	for dst: int in 3:
		var rr: PackedColorArray = PaintJob.ramp(int(cols[dst]), dst, alt, ph.pal)
		for k: int in 16:
			out[dst * 16 + k] = rr[k]
	return out


## 16 (photo palette) keeps the old % 16 fallback; OMF:2100 signature ids (17+) pass through to SpriteCache.
static func _fight_color(c: int) -> int:
	return c if c >= PaintJob.PHOTO else c % 16


## arena.c arena_end(), tournament branch. hp/max_hp of each HAR at the end.
static func record_result(winner: int, hp: Array, max_hp: Array, hits: Array, attacks: Array) -> void:
	var p: Dictionary = pilot()
	var e: Dictionary = enemies()[enemy_idx]
	var fs: Dictionary = {"winner": winner, "winnings": 0, "bonuses": 0, "repair_cost": 0, "profit": 0,
		"plug_text": PLUG_LOSE, "sold": "", "hits": hits, "attacks": attacks}
	just_became_champion = false
	if int(p.rank) > 2:
		simulate_enemy_competition(true)
	if winner == 0:
		# secret players have no rank and don't move the player's rank
		if int(e.rank) > 0:
			p.rank = maxi(int(p.rank) - 1, 1)
		fs.repair_cost = HarEconomy.calculate_repair_cost(p, int(max_hp[0]) - int(hp[0]))
		fs.winnings = HarEconomy.calculate_winnings(p, e, float(chr.winnings_multiplier))
	else:
		if int(p.rank) <= int(p.enemies_ex_unranked) and int(e.rank) > 0:
			p.rank = mini(int(p.rank) + 1, int(p.enemies_ex_unranked) + 1)
		fs.repair_cost = HarEconomy.calculate_repair_cost(p, int(max_hp[0]) - int(hp[0]))
	reset_enemy_ranks()
	# newsroom: beating rank 2 while ranked 1 means new champion
	just_became_champion = winner == 0 and int(p.rank) == 1 and int(e.rank) == 2
	if winner == 0:
		fs.paint_unlocked = PaintJob.unlock_for_defeat(p, String(e.name)) # OMF:2100 signature colours
		p.wins = int(p.wins) + 1
		e.losses = int(e.losses) + 1
	else:
		p.losses = int(p.losses) + 1
		e.wins = int(e.wins) + 1
	# score/1000 bonuses: the arcade score counter is not ported -> 0 (KNOWN_ISSUES)
	fs.profit = int(fs.bonuses) + int(fs.winnings) - int(fs.repair_cost)
	var warning_given: bool = int(p.money) < 0
	p.money = int(p.money) + int(fs.profit)
	var pct: int = (int(hp[0]) * 100 / maxi(1, int(max_hp[0]))) if winner == 0 else 0
	if winner == 0:
		if pct >= 70:
			fs.plug_text = PLUG_WIN_BIG + HarEconomy.rand_int(3)
		elif pct >= 30:
			fs.plug_text = PLUG_WIN_OK + HarEconomy.rand_int(3)
		else:
			fs.plug_text = PLUG_WIN + HarEconomy.rand_int(3)
	else:
		var sold: String = HarEconomy.sell_highest_value_upgrade(p) if int(p.money) < 0 else ""
		if not sold.is_empty():
			fs.plug_text = PLUG_SOLD_UPGRADE
			fs.sold = sold
		elif warning_given and int(p.money) < 0:
			fs.plug_text = PLUG_KICK_OUT
			p.money = 0
			p.rank = 0 # sd_pilot_exit_tournament
			p.trn_name = ""
		elif int(p.money) < 0:
			fs.plug_text = PLUG_WARNING
		else:
			fs.plug_text = PLUG_LOSE + HarEconomy.rand_int(5)
	last_winner = winner
	last_health = int(hp[winner]) * 100 / maxi(1, int(max_hp[winner])) if winner >= 0 else 0
	fight = fs
	save()


## newsroom -> (TRN cutscene for a new champion) -> VS Plug report -> mechlab
static func after_newsroom_scene() -> String:
	if just_became_champion and not (chr.get("cutscene_text", []) as Array).is_empty():
		var cs: GDScript = load("res://scenes/modes/cutscene.gd")
		cs.stage = 3
		cs.trn_bk = String(chr.bk_name)
		var pages: PackedStringArray = []
		for s: String in chr.cutscene_text:
			if not s.is_empty():
				pages.append(s)
		cs.trn_pages = pages
		cs.trn_next = "res://scenes/tournament/plug_report.tscn"
		return "res://scenes/modes/cutscene.tscn"
	return "res://scenes/tournament/plug_report.tscn"


## vs.c before the Plug report.
static func refresh_trades() -> void:
	if pilot().is_empty():
		return
	pilot().har_trades = HarEconomy.calculate_available_trades(pilot())


## OMF:2100: Dr. Lynn Yarr replaces Plug McEllis as the mechanic (original Plug lines kept for now).
const MECHANIC_NAME: String = "DR. LYNN YARR"


## Lynn's expression for a Plug text: good news / clean win -> happy, narrow win -> neutral,
## loss / forfeit / debt -> unimpressed.
static func mechanic_mood(pt: int) -> String:
	if pt == PLUG_ENHANCEMENT or (pt >= PLUG_WIN_OK and pt < PLUG_WIN_BIG + 3):
		return "happy"
	if pt >= PLUG_WIN and pt < PLUG_WIN_OK:
		return "neutral"
	return "unimpressed"


static var _lynn_lines: Array = []


## Dr. Lynn Yarr's line for this result (data/tournaments/lynn_lines.json), falling back to
## Plug's original ENGLISH.DAT text.
static func plug_text() -> String:
	var idx: int = int(fight.get("plug_text", PLUG_LOSE))
	if _lynn_lines.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/tournaments/lynn_lines.json"))
		if d is Dictionary:
			_lynn_lines = (d as Dictionary).get("lines", [])
	var t: String = String(_lynn_lines[idx]) if idx >= 0 and idx < _lynn_lines.size() \
		else OmfLanguage.get_text(PLUG_TEXT_START + idx)
	var pn: String = String(pilot().get("name", "PILOT")).capitalize() if not chr.is_empty() else "Pilot"
	return t.replace("%s", String(fight.get("sold", ""))).replace("{name}", pn)


# ---- save / load (sgmanager) --------------------------------------------------------------

static func sanitized(pname: String) -> String:
	var out: String = ""
	for c: String in pname:
		out += c.to_upper() if (c.unicode_at(0) < 128 and (c.is_valid_identifier() or c.is_valid_int())) and c != "_" else "_"
	return out


static func save() -> void:
	if chr.is_empty():
		return
	HarEconomy.sync_active(pilot()) # OMF:2100 hangar: the active HAR's entry follows the pilot fields
	DirAccess.make_dir_recursive_absolute(save_dir)
	var f: FileAccess = FileAccess.open(save_dir + sanitized(String(pilot().name)) + ".json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(to_slim(chr), "\t"))
	var pn: String = String(pilot().name)
	if pn == "DEV PILOT" or ((pn.begins_with("TEST ") or pn == "TESTPILOT") and settings_path == SETTINGS_PATH):
		return # dev/unit-test saves never become the player's "last pilot" (the owner's TEST pilot does)
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("tournament", "last_name", pn)
	cfg.save(settings_path)


## Pilot keys always written (player state the owner reads); others are dropped when equal to the
## TrnFormats.new_pilot() default. Static/derivable strings never go into a save.
const PILOT_KEEP: PackedStringArray = ["name", "wins", "losses", "rank", "har_id", "money", "power", "agility",
	"endurance_level", "arm_power", "leg_power", "arm_speed", "leg_speed", "armor", "stun_resistance",
	"color_1", "color_2", "color_3", "difficulty", "photo_id", "enhancements", "trn_name", "hangar", "hangar_active"]
const PILOT_DERIVED: PackedStringArray = ["trn_desc", "trn_image", "quotes"]


## In-memory chr -> slim save dict (docs/design/SAVES.md).
static func to_slim(c: Dictionary) -> Dictionary:
	var tname: String = String(c.get("tournament", c.get("pilot", {}).get("trn_name", "")))
	var trn: Dictionary = tournament_def(tname)
	var def: Dictionary = TrnFormats.new_pilot()
	var sp: Dictionary = {}
	for k: String in (c.pilot as Dictionary).keys():
		var v: Variant = c.pilot[k]
		if k in PILOT_DERIVED:
			continue
		if not (k in PILOT_KEEP) and def.has(k) and typeof(def[k]) == typeof(v) and def[k] == v:
			continue
		sp[k] = v
	if tname.is_empty():
		tname = NO_TOURNAMENT # pilot without a tournament
	var out: Dictionary = {"version": SAVE_VERSION, "tournament": tname,
		"cutscene_har": int(c.get("cutscene_har", c.pilot.get("har_id", 0))), "pilot": sp}
	var en: Array = c.get("enemies", [])
	var base: Array = static_enemies(trn) if not trn.is_empty() else []
	if base.size() != en.size():
		# definition unavailable (no original data): keep the full records so nothing is lost
		out.enemies_embedded = true
		out.enemies = en.duplicate(true)
		for k: String in ["bk_name", "tournament_id", "winnings_multiplier", "cutscene_text", "end_texts"]:
			if c.has(k):
				out[k] = c[k]
		return out
	var prog: Array = []
	for i: int in en.size():
		var d: Dictionary = {}
		var e: Dictionary = en[i]
		for k: String in e.keys():
			if k == "quotes":
				continue
			var b: Variant = (base[i] as Dictionary).get(k)
			if b is float and e[k] is float and is_equal_approx(float(b), float(e[k])):
				continue # f32 TRN values lose digits through JSON: the definition's value is exact
			if b == null or typeof(b) != typeof(e[k]) or b != e[k]:
				d[k] = e[k]
		prog.append(d)
	out.enemies = prog
	return out


## Slim save dict -> full in-memory chr: static parts rebuilt from the definition, progress applied.
static func from_slim(s: Dictionary) -> Dictionary:
	var p: Dictionary = TrnFormats.new_pilot()
	p.merge(s.pilot, true)
	var tname: String = String(s.get("tournament", p.trn_name))
	var trn: Dictionary = tournament_def(tname)
	if (tname.is_empty() or tname.to_lower() == NO_TOURNAMENT) and not bool(s.get("enemies_embedded", false)):
		p.trn_name = ""
		var cn: Dictionary = _none_chr(int(s.get("cutscene_har", p.har_id)))
		cn.pilot = p
		return cn
	if bool(s.get("enemies_embedded", false)) or trn.is_empty():
		var c: Dictionary = s.duplicate(true)
		c.erase("version")
		c.erase("enemies_embedded")
		c.pilot = p
		return c
	var c2: Dictionary = _static_chr(trn, int(s.get("cutscene_har", 0)))
	p.trn_desc = String(trn.title)
	p.trn_image = String(trn.pic_file).to_upper()
	c2.pilot = p
	var en: Array = static_enemies(trn)
	var prog: Array = s.get("enemies", [])
	if prog.size() != en.size():
		prog = [] # the opponent list changed since the save (pilots added): progress is by index, start fresh
	for i: int in mini(en.size(), prog.size()):
		(en[i] as Dictionary).merge(prog[i], true)
	c2.enemies = en
	return c2


## Old fat saves (no version): the full CHR-like dict. Keep only player + progress, rebuild the rest.
static func migrate(c: Dictionary) -> Dictionary:
	var tname: String = String(c.pilot.get("trn_name", ""))
	var trn: Dictionary = tournament_def(tname)
	if trn.is_empty() or (c.get("enemies", []) as Array).size() != int(trn.enemy_count):
		return c # cannot rebuild: keep as is (saved embedded next time)
	var m: Dictionary = c.duplicate(true)
	m.tournament = tname
	var ct: Array = c.get("cutscene_text", [])
	m.cutscene_har = int(c.pilot.get("har_id", 0))
	for h: int in (trn.end_texts as Array).size():
		if trn.end_texts[h] == ct:
			m.cutscene_har = h
			break
	return from_slim(to_slim(m))


static func list_saves() -> Array:
	var out: Array = []
	var d: DirAccess = DirAccess.open(save_dir)
	if d == null:
		return out
	for fn: String in d.get_files():
		if fn.ends_with(".json"):
			var c: Dictionary = _read(save_dir + fn)
			if not c.is_empty():
				out.append(c)
	return out


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (v is Dictionary) or not (v as Dictionary).has("pilot"):
		return {}
	var c: Dictionary = v
	# JSON numbers come back as floats: keep integer fields integral
	for p: Dictionary in [c.pilot] + Array(c.get("enemies", [])):
		_fix_ints(p)
	if c.has("cutscene_har"):
		c.cutscene_har = int(c.cutscene_har)
	c = from_slim(c) if c.has("version") else migrate(c)
	PaintJob.ensure(c.pilot) # OMF:2100 paint job: unlock/owned sets + preset slots
	HarEconomy.ensure_hangar(c.pilot) # migrates pre-hangar saves: the current HAR becomes the first owned
	return c


static func _fix_ints(p: Dictionary) -> void:
	for k: String in p.keys():
		if p[k] is float and not (k in ["trn_rank_money", "trn_winnings_mult", "learning", "forget"]):
			p[k] = int(p[k])
	if p.has("enhancements"):
		p.enhancements = (p.enhancements as Array).map(func(x: Variant) -> int: return int(x))


static func load_chr(c: Dictionary) -> void:
	chr = c
	if c.has("pilot"):
		HarEconomy.ensure_hangar(c.pilot)
	_rebuild_rank_index()
	active = true


## mechlab_find_last_player()
static func load_last() -> bool:
	if active and not chr.is_empty():
		return true
	var cfg: ConfigFile = ConfigFile.new()
	var last: String = String(cfg.get_value("tournament", "last_name", "")) if cfg.load(settings_path) == OK else ""
	var c: Dictionary = _read(save_dir + sanitized(last) + ".json") if not last.is_empty() else {}
	if c.is_empty():
		# owner: always preload the last used pilot -> fall back to the most recently saved one
		var best: String = ""
		var best_t: int = -1
		var d: DirAccess = DirAccess.open(save_dir)
		if d != null:
			for fn: String in d.get_files():
				if fn.ends_with(".json") and not fn.begins_with("DEV_PILOT") and not fn.begins_with("TEST"):
					var t: int = FileAccess.get_modified_time(save_dir + fn)
					if t > best_t:
						best_t = t
						best = fn
		if best.is_empty():
			return false
		c = _read(save_dir + best)
	if c.is_empty():
		return false
	load_chr(c)
	return true


static func delete_save(pname: String) -> void:
	DirAccess.remove_absolute(save_dir + sanitized(pname) + ".json")


static func leave() -> void:
	active = false
	MatchSetup.override_pilots = []
	MatchSetup.settings = {}
