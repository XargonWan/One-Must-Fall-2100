class_name CampaignNav
extends RefCounted

const DATA = preload("res://data/campaign/nav.json")
const SCALE := 1000
const PLANETS := ["mercury", "venus", "earth", "mars", "jupiter", "saturn", "uranus", "neptune"]
const ORBIT_PLANE := Vector2(1.0, 0.84)
static var cfg: Dictionary = DATA.data
static var _paths := {}


static func init(s: Dictionary) -> void:
	s.merge({"money": int(cfg.start_money), "time": 0, "location": "earth",
		"seed": int(cfg.seed), "fuel": capacity(s), "rep": {}, "travel": {},
		"encounter": {}, "npcs": [], "destination": "", "route": "", "credit": false})
	for key in cfg.factions.keys() + cfg.locations.keys():
		s.rep[key] = int(cfg.factions.get(key, {}).get("initial", 0))
	populate_routes(s)


# Append missing traffic without changing saved encounter indices or cooldowns.
static func populate_routes(s: Dictionary) -> void:
	var occupied := {}
	for npc in s.npcs: occupied[npc.route] = true
	var rng := OmfRandom.new(int(s.seed))
	for id in cfg.routes:
		if occupied.has(id): continue
		var route: Dictionary = cfg.routes[id]
		for faction in route.activity:
			for i in int(route.activity[faction]):
				s.npcs.append({"route": id, "faction": faction, "cooldown": 0,
					"offset": rng.next_int(2 * int(route.minutes) * SCALE)})
	s.seed = rng.seed


static func capacity(s: Dictionary) -> int:
	return int(cfg.tank) + int(cfg.tank_step) * int(s.get("ship", {}).get("tank", 0))


static func _fuel(s: Dictionary, route: Dictionary) -> int:
	if route.get("max_tank", false):
		return int(cfg.tank) + int(cfg.tank_step) * CampaignFleet.tank_levels()
	if route.get("fixed_fuel", false): return int(route.fuel)
	var percent := maxi(1, 100 - int(s.ship.efficiency) * int(cfg.efficiency_step))
	# Deep-space burns use the weaker of the drive and efficiency upgrades.
	if route.get("deep_space", false):
		percent = 100 - mini(int(s.ship.power), int(s.ship.efficiency)) * int(cfg.efficiency_step)
	return (int(route.fuel) * percent + 99) / 100


static func _allowed(s: Dictionary, item: Dictionary) -> bool:
	for key in item.get("requires", {}):
		if int(s.rep.get(key, 0)) < int(item.requires[key]):
			return false
	return true


static func _links(s: Dictionary, origin: String) -> Dictionary:
	var links := {}
	for id in cfg.routes:
		var r: Dictionary = cfg.routes[id]
		if origin != r.from and origin != r.to:
			continue
		var dest: String = r.to if origin == r.from else r.from
		if _allowed(s, r) and _allowed(s, cfg.locations[dest]):
			links[id] = dest
	return links


# Cheapest path to a pump. Reserve only unconditional exits: combat can change rep.
static func _reserve(s: Dictionary, origin: String, visited: Array = []) -> int:
	if int(cfg.locations[origin].price) > 0:
		return 0
	var best := capacity(s) + 1
	var links := _links(s, origin)
	for id in links:
		var dest: String = links[id]
		var r: Dictionary = cfg.routes[id]
		if dest in visited or r.has("requires") or cfg.locations[dest].has("requires"):
			continue
		best = mini(best, _fuel(s, r) + _reserve(s, dest, visited + [origin]))
	return best


static func _quote(s: Dictionary, id: String, dest: String) -> Dictionary:
	var r: Dictionary = cfg.routes[id]
	var speed := 100 + int(s.ship.power) * int(cfg.power_step)
	var duration := (int(r.minutes) * 100 + speed - 1) / speed
	var fuel := _fuel(s, r)
	var reserve := _reserve(s, dest)
	return {"route": id, "destination": dest, "minutes": duration, "fuel": fuel,
		"required": fuel + reserve, "elapsed": 0, "seen": [],
		"detail": "%d LY | %d fuel + %d reserve | %s security" % [int(r.distance), fuel, reserve, r.security]}


static func _row(label: String, action: String, detail: String, enabled := true) -> Dictionary:
	return {"label": label, "action": action, "enabled": enabled, "detail": detail}


static func flights(s: Dictionary) -> Array:
	var rows := []
	if not s.travel.is_empty() or not s.encounter.is_empty(): return rows
	var operational: bool = s.hars.any(CampaignFleet.ready)
	var pending: Dictionary = {}
	for h: Dictionary in s.hars:
		if h.location != "ship" or h.job.is_empty(): continue
		if int(h.integrity) <= 0 and h.job.kind != "repair": continue
		if pending.is_empty() or int(h.job.end) < int(pending.end): pending = h.job
	var links := _links(s, s.location)
	for id in links:
		var dest: String = links[id]
		var q := _quote(s, id, dest)
		var ready := int(s.fuel) >= int(q.required)
		var label: String = cfg.locations[dest].name + " / " + cfg.routes[id].name
		var row := _row(label, "fly:" + id, q.detail if ready else "Insufficient fuel. " + q.detail, ready)
		if cfg.routes[id].get("max_tank", false) and not ready:
			row.detail = "Requires full Lv %d tank (%d fuel). Refuel via Atlas Relay or Haven Station." % [CampaignFleet.tank_levels(), q.required]
		if cfg.routes[id].get("deep_space", false) and not ready and dest == "enceladus":
			row.detail = "No fuel at Enceladus. Round trip: full tank, Power, Efficiency and Tank Lv 2."
		if not pending.is_empty() and ready:
			row.wait_minutes = maxi(0, int(pending.end) - int(s.time))
			row.optional_wait = operational
			var task := str(pending.kind).capitalize()
			if pending.has("field"): task += " " + str(pending.field).capitalize()
			row.detail = "%s: wait %d min, then depart?\n%s" % [task, row.wait_minutes, row.detail]
		elif not operational and pending.is_empty():
			row.enabled = false
			row.detail = "No operational HAR. Repair or deploy one in HAR Hangar."
		row.destination = dest
		rows.append(row)
	return rows


static func depart(s: Dictionary, action: String, wait_for_job := false) -> String:
	for row in flights(s):
		if row.action == action and row.enabled:
			if row.has("wait_minutes") and (wait_for_job or not row.optional_wait):
				if row.wait_minutes > 0: advance(s, row.wait_minutes)
				else: CampaignFleet.tick(s)
			s.destination = row.destination
			s.route = action.get_slice(":", 1)
			return apply(s, "depart")
	return "Route unavailable."


static func options(s: Dictionary, page: String) -> Array:
	var rows := []
	if page == "reputation":
		for key in cfg.factions.keys() + cfg.locations.keys():
			var info: Dictionary = cfg.factions.get(key, cfg.locations.get(key, {}))
			var stance := standing(s, key)
			rows.append(_row("%s %+d" % [info.name, int(s.rep.get(key, 0))], "", stance, false))
		return rows
	if page != "navigation" or not s.travel.is_empty() or not s.encounter.is_empty():
		return rows
	var links := _links(s, s.location)
	var listed := []
	var minimum := capacity(s) + 1
	var selected := {}
	for id in links:
		var dest: String = links[id]
		var q := _quote(s, id, dest)
		if int(cfg.locations[dest].price) > 0:
			minimum = mini(minimum, int(q.required))
		if dest not in listed:
			listed.append(dest)
			var marker := "> " if dest == s.destination else ""
			rows.append(_row(marker + cfg.locations[dest].name, "destination:" + dest, "Select destination"))
		if dest == s.destination and id == s.route:
			selected = q
	for id in links:
		if links[id] == s.destination:
			var marker := "> " if id == s.route else ""
			rows.append(_row(marker + cfg.routes[id].name, "route:" + id, _quote(s, id, links[id]).detail))
	var ready := not selected.is_empty() and int(s.fuel) >= int(selected.required)
	var warning := "Select a route" if selected.is_empty() else "Insufficient fuel including reserve"
	rows.append(_row("Depart", "depart", selected.detail if ready else warning, ready))
	var price := int(cfg.locations[s.location].price)
	if price > 0:
		var space := capacity(s) - int(s.fuel)
		var quantities := [1, space]
		if not selected.is_empty():
			quantities.append(int(selected.required) - int(s.fuel))
		var offered := {}
		for n in quantities:
			if n > 0 and n <= space and not offered.has(n):
				offered[n] = true
				rows.append(_row("Fuel +%d" % n, "fuel:%d" % n, "$%d at $%d/unit" % [n * price, price], int(s.money) >= n * price))
		var need := minimum - int(s.fuel)
		if need > 0 and need <= space and int(s.money) < need * price:
			var locked := bool(s.credit) and int(s.money) < 0
			rows.append(_row("Emergency fuel +%d" % need, "credit:%d" % need,
				"Repay outstanding credit first" if locked else "$%d | Minimum recovery flight" % (need * price), not locked))
		if int(s.money) < int(cfg.recovery_limit):
			rows.append(_row("Dock work", "work", "+$%d | %d min" % [int(cfg.shift_pay), int(cfg.shift_minutes)]))
	for minutes in cfg.wait:
		rows.append(_row("Wait %d min" % int(minutes), "wait:%d" % int(minutes), "Advance ship time"))
	return rows


static func apply(s: Dictionary, action: String) -> String:
	# Requote against live state; never accept arbitrary quantities from the UI.
	for row in options(s, "navigation"):
		if row.action != action or not row.enabled:
			continue
		var arg := action.get_slice(":", 1)
		match action.get_slice(":", 0):
			"destination":
				s.destination = arg
				s.route = ""
			"route": s.route = arg
			"depart":
				if not s.hars.any(CampaignFleet.ready): return "Repair a HAR before launch."
				s.travel = _quote(s, s.route, s.destination)
				s.travel.erase("detail")
				s.fuel = int(s.fuel) - int(s.travel.fuel)
			"fuel", "credit":
				s.money = int(s.money) - int(arg) * int(cfg.locations[s.location].price)
				s.fuel = int(s.fuel) + int(arg)
				s.credit = int(s.money) < 0
			"wait": advance(s, int(arg))
			"work":
				advance(s, int(cfg.shift_minutes))
				s.money = int(s.money) + int(cfg.shift_pay)
				if int(s.money) >= 0:
					s.credit = false
		return row.detail
	return "Unavailable: check route, fuel and balance."


static func standing(s: Dictionary, key: String) -> String:
	var score := int(s.rep.get(key, 0))
	if score < -20: return "Hostile"
	if score > 20: return "Friendly"
	return "Neutral"


# Integer along-track coordinates. NPCs shuttle between endpoints, even while docked.
static func _position(s: Dictionary, ship: Dictionary) -> int:
	var r: Dictionary = cfg.routes[ship.route]
	if ship.has("elapsed"):
		var progress := int(ship.elapsed) * SCALE / int(ship.minutes)
		return progress if ship.destination == r.to else SCALE - progress
	var leg := int(r.minutes) * SCALE
	var speed := int(cfg.factions[ship.faction].speed) * SCALE / 100
	var phase := (int(ship.offset) + int(s.time) * speed) % (2 * leg)
	return (leg - absi(phase - leg)) * SCALE / leg


static func _ready_har(h: Dictionary) -> bool:
	return h.location == "ship" and h.job.is_empty() and int(h.integrity) > 0


static func _intercept(s: Dictionary) -> void:
	var t: Dictionary = s.travel
	for i in s.npcs.size():
		var npc: Dictionary = s.npcs[i]
		var key: String = npc.faction
		if npc.route != t.route or int(npc.cooldown) > int(s.time):
			continue
		var f: Dictionary = cfg.factions[key]
		if str(i) in t.seen: continue
		var gap := _position(s, npc) - _position(s, t)
		var prev_time := {"time": int(s.time) - 1}
		var prev_leg := {"route": t.route, "destination": t.destination, "minutes": t.minutes, "elapsed": int(t.elapsed) - 1}
		var previous := _position(prev_time, npc) - _position(prev_time, prev_leg)
		var crossed := gap == 0 or previous * gap < 0
		if standing(s, key) != "Hostile":
			if not crossed and absi(gap) > 10: continue
			t.seen.append(str(i))
			s.encounter = {"contact": standing(s, key), "npc": i,
				"name": f.name, "faction": key, "portrait": f.portraits[i % f.portraits.size()],
				"har_id": int(f.hars[i % f.hars.size()])}
			return
		var check := "scan:%d" % i
		if not crossed and (check in t.seen or absi(gap) > int(f.range)): continue
		var rng := OmfRandom.new(int(s.seed))
		if not crossed:
			t.seen.append(check)
			var roll := rng.next_int(100)
			s.seed = rng.seed
			if roll >= int(f.chance): continue
		t.seen.append(str(i))
		npc.cooldown = int(s.time) + int(f.cooldown)
		var ready: Array = s.hars.filter(_ready_har)
		if not ready.is_empty():
			if not ready.any(func(h: Dictionary) -> bool: return h.id == s.active):
				s.active = ready[0].id
			s.encounter = {"faction": key, "name": f.name, "npc": i,
				"portrait": f.portraits[rng.next_int(f.portraits.size())],
				"har_id": int(f.hars[rng.next_int(f.hars.size())])}
			s.seed = rng.seed
			return
		# No deployable HAR: automatic retreat, never open an unwinnable selector.
		_settle(s, key, false)
		rescue(s)
		return


static func advance(s: Dictionary, minutes: int) -> void:
	if minutes <= 0 or not s.encounter.is_empty():
		return
	if s.travel.is_empty():
		s.time = int(s.time) + minutes
		CampaignFleet.tick(s)
		return
	for minute in minutes:
		s.time = int(s.time) + 1
		s.travel.elapsed = int(s.travel.elapsed) + 1
		CampaignFleet.tick(s)
		if int(s.travel.elapsed) >= int(s.travel.minutes):
			s.location = s.travel.destination
			s.travel = {}
			s.destination = ""
			s.route = ""
			return
		_intercept(s)
		if s.travel.is_empty() or not s.encounter.is_empty():
			return


static func aggression(s: Dictionary) -> Dictionary:
	var penalties: Dictionary = cfg.aggression.duplicate()
	var dest: String = s.travel.destination
	var authority: String = cfg.locations[dest].faction
	penalties[dest] = -10
	penalties[authority] = int(penalties.get(authority, 0)) - 5
	return penalties


static func attack(s: Dictionary) -> bool:
	if not s.encounter.has("contact") or not s.hars.any(CampaignFleet.ready): return false
	var changes := aggression(s)
	for key in changes:
		s.rep[key] = clampi(int(s.rep.get(key, 0)) + int(changes[key]), -100, 100)
	s.encounter.erase("contact")
	s.encounter.aggressor = true
	return true


static func resolve(s: Dictionary, won: bool, damage: int) -> void:
	if s.encounter.has("contact"): return
	if s.encounter.is_empty():
		return
	var key: String = s.encounter.faction
	for h in s.hars:
		if h.id != s.active or not _ready_har(h):
			continue
		h.integrity = maxi(0, int(h.integrity) - maxi(0, damage))
		var initiated: bool = s.encounter.get("aggressor", false)
		s.encounter = {}
		_settle(s, key, won, initiated)
		CampaignFleet.tick(s)
		if not s.hars.any(CampaignFleet.ready): rescue(s)
		return


# Emergency tow uses the current chart position, not the last docked port.
static func rescue(s: Dictionary) -> void:
	if s.travel.is_empty() or s.hars.any(CampaignFleet.ready): return
	var position: Vector2 = map_data(s).orion
	var closest := INF
	for id in cfg.locations:
		var port: Dictionary = cfg.locations[id]
		if int(port.price) <= 0: continue
		var distance := position.distance_squared_to(_point(port.pos))
		if distance < closest:
			closest = distance
			s.location = id
	s.travel = {}
	s.encounter = {}
	s.route = ""
	s.destination = ""
	s.retreat = s.location


static func _settle(s: Dictionary, key: String, won: bool, initiated := false) -> void:
	var f: Dictionary = cfg.factions[key]
	var changes: Dictionary = {} if initiated else (f.win if won else f.loss)
	for faction in changes:
		s.rep[faction] = clampi(int(s.rep[faction]) + int(changes[faction]), -100, 100)
	if won:
		s.money = int(s.money) + int(f.reward)
		var rng := OmfRandom.new(int(s.seed))
		var drop := rng.next_int(100) < int(f.loot)
		s.seed = rng.seed
		if drop:
			CampaignFleet.loot(s, key)
		if int(s.money) >= 0:
			s.credit = false
	else:
		s.money = int(s.money) - mini(maxi(0, int(s.money) / 10), int(f.get("theft", 0)))



static func orbit_radius(point: Vector2, sun: Vector2) -> float:
	return ((point - sun) / ORBIT_PLANE).length()


static func _point(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])


static func map_data(s: Dictionary) -> Dictionary:
	var origin: Dictionary = cfg.locations[s.location]
	var result := {"locations": [], "routes": [], "orion": _point(origin.pos), "angle": 0.0,
		"npcs": [], "status": "Docked at " + str(origin.name)}
	for id in cfg.locations:
		var loc: Dictionary = cfg.locations[id]
		result.locations.append({"id": id, "name": loc.name, "pos": _point(loc.pos)})
	for body in cfg.background:
		var item: Dictionary = cfg.background[body].duplicate()
		item.id = body
		item.pos = _point(item.pos)
		result.locations.append(item)
	for id in cfg.routes:
		var r: Dictionary = cfg.routes[id]
		if not _paths.has(id):
			var curve := Curve2D.new()
			curve.bake_interval = 0.005
			for pair in [cfg.locations[r.from].pos] + r.via + [cfg.locations[r.to].pos]:
				curve.add_point(_point(pair))
			_paths[id] = curve
		result.routes.append({"id": id, "points": _paths[id].get_baked_points(), "selected": id == s.route})
	for npc in s.npcs:
		var path: Curve2D = _paths[npc.route]
		result.npcs.append({"pos": path.sample_baked(path.get_baked_length() * _position(s, npc) / SCALE),
			"faction": npc.faction, "stance": standing(s, npc.faction), "hostile": standing(s, npc.faction) == "Hostile"})
	if not s.travel.is_empty():
		var t: Dictionary = s.travel
		var path: Curve2D = _paths[t.route]
		var offset := path.get_baked_length() * _position(s, t) / SCALE
		var direction := 1 if cfg.routes[t.route].to == t.destination else -1
		result.orion = path.sample_baked(offset)
		result.angle = (path.sample_baked(offset + direction * 0.001) - result.orion).angle()
		var remaining := float(cfg.routes[t.route].distance) * (1.0 - float(t.elapsed) / float(t.minutes))
		result.status = "%s > %s | %.1f LY remaining" % [cfg.routes[t.route].name, cfg.locations[t.destination].name, remaining]
	elif not s.route.is_empty():
		result.status = "%s > %s | %s" % [origin.name, cfg.locations[s.destination].name, cfg.routes[s.route].name]
	return result
