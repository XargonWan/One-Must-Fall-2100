extends TestBase

const Nav = preload("res://src/campaign/nav.gd")


func _new() -> Dictionary:
	var s := {"name": "TEST NAV", "photo": 0, "seed": 1, "time": 0, "location": "earth"}
	CampaignFleet.init(s)
	Nav.init(s)
	return s


func _select(s: Dictionary, dest: String, route: String) -> void:
	Nav.apply(s, "destination:" + dest)
	Nav.apply(s, "route:" + route)


func test_route_display_uses_distance_not_duration() -> void:
	var s := _new()
	s.location = "iolo"
	s.npcs = []
	var route: Dictionary = Nav.flights(s).filter(func(r): return r.action == "fly:orbit")[0]
	assert_true(route.detail.begins_with("54 LY"))
	Nav.depart(s, route.action)
	Nav.advance(s, 160)
	assert_true(Nav.map_data(s).status.contains("27.0 LY remaining"))


func test_express_needs_engine_upgrade() -> void:
	var s := _new()
	Nav.depart(s, "fly:express")
	assert_true(s.travel.is_empty())
	s.ship.power = 1
	Nav.depart(s, "fly:express")
	assert_eq(s.money, 2340)
	assert_eq(s.travel.destination, "ganymede")


func test_haven_wait_for_install_before_launch() -> void:
	var s := _new()
	s.location = "haven"
	s.time = 1260
	s.hars[0].integrity = 76
	s.hars[0].job = {"kind":"install", "field":"leg_speed", "target":1, "end":1285}
	var row: Dictionary = Nav.flights(s)[1]
	assert_true(row.enabled)
	assert_true(row.detail.contains("25 min"))
	assert_eq(s.time, 1260)
	var spare: Dictionary = s.hars[0].duplicate(true)
	spare.id = "backup"
	spare.job = {}
	var other := s.duplicate(true)
	other.hars.append(spare)
	var delayed := other.duplicate(true)
	Nav.depart(delayed, row.action, true)
	assert_eq(delayed.time, 1285)
	Nav.advance(delayed, -25)
	assert_eq(delayed.time, 1285)
	Nav.depart(other, row.action)
	assert_eq(other.time, 1260)
	Nav.depart(s, row.action)
	assert_eq(s.time, 1285)
	assert_eq(s.hars[0].upgrades.leg_speed, 1)
	assert_eq(s.hars[0].integrity, 76)
	assert_eq(s.travel.get("destination"), "ganymede")


func test_station_stop_with_basic_engine() -> void:
	for station in ["relay", "haven"]:
		var s := _new()
		s.npcs = []
		Nav.depart(s, "fly:earth_" + station)
		Nav.advance(s, 1000)
		assert_eq(s.location, station)
		var market := CampaignFleet.options(s, "market")
		assert_eq(market.filter(func(r): return r.action.begins_with("market:buy:")).size(), 2)
		Nav.depart(s, "fly:" + station + "_jovian")
		Nav.advance(s, 1000)
		assert_eq(s.location, "ganymede")


func test_dock_work_is_not_available() -> void:
	var s := _new()
	s.location = "enceladus"
	s.ship.power = 2
	s.money = 0
	Nav.depart(s, "fly:saturn_run")
	assert_true(s.travel.is_empty())
	Nav.apply(s, "work")
	assert_eq(s.money, 0)
	assert_eq(s.time, 0)


func test_saturn_round_trip_and_traffic() -> void:
	var s := _new()
	for id in Nav.cfg.routes:
		if Nav.cfg.routes[id].activity.is_empty(): continue # mission routes carry no civil traffic
		assert_true(s.npcs.any(func(ship): return ship.route == id), id)
	s.location = "ganymede"
	s.ship.power = 1
	Nav.depart(s, "fly:saturn_run")
	assert_true(s.travel.is_empty())
	s.ship.power = 2
	s.ship.efficiency = 2
	s.npcs = []
	for dest in ["enceladus", "ganymede"]:
		Nav.depart(s, "fly:saturn_run")
		Nav.advance(s, 1000)
		assert_eq(s.location, dest)
	assert_eq(s.money, 2340)


func test_lanes_clear_planetary_orbits() -> void:
	var chart := Nav.map_data(_new())
	var centres := {}
	for body in chart.locations: centres[body.id] = body.pos * Vector2(704, 386)
	var limits := {"sun":64, "mercury":16, "venus":27, "mars":20, "uranus":36, "neptune":34}
	for pair in [["earth", "luna"], ["jupiter", "ganymede"], ["saturn", "enceladus"]]:
		limits[pair[0]] = centres[pair[0]].distance_to(centres[pair[1]])
	for lane in chart.routes:
		var route: Dictionary = Nav.cfg.routes[lane.id]
		for id in limits:
			if id in [route.from, route.to]: continue
			for i in range(1, lane.points.size()):
				var point := Geometry2D.get_closest_point_to_segment(centres[id], lane.points[i-1] * Vector2(704, 386), lane.points[i] * Vector2(704, 386))
				assert_true(point.distance_to(centres[id]) + 0.01 >= limits[id], lane.id + " / " + id)


func test_map_speed_and_save() -> void:
	var s := _new()
	var start := Nav.map_data(s)
	assert_eq(start.locations.size(), 15)
	var centres := {}
	for body in start.locations: centres[body.id] = body.pos
	var previous := 0.0
	for id in ["mercury", "venus", "earth", "mars", "jupiter", "saturn", "uranus", "neptune"]:
		var radius := Nav.orbit_radius(centres[id], centres.sun)
		assert_true(radius > previous, id)
		previous = radius
	assert_eq(Nav.cfg.locations.iolo.parent, "luna")
	_select(s, "luna", "shuttle")
	s.ship.power = 1
	s.ship.efficiency = 1
	Nav.apply(s, "depart")
	assert_true(s.travel.minutes < 90 and s.travel.cost < 18)
	Nav.advance(s, 20)
	var snapshot := Nav.map_data(s)
	assert_true(snapshot.orion != start.orion and snapshot.npcs != start.npcs)
	var loaded: Dictionary = JSON.parse_string(JSON.stringify(s))
	for i in 10:
		Nav.advance(loaded, 1)
	Nav.advance(s, 10)
	assert_eq(Nav.map_data(s), Nav.map_data(loaded))


func _pirate() -> Dictionary:
	var s := _new()
	_select(s, "luna", "cut")
	Nav.apply(s, "depart")
	s.npcs = [{"route":"cut", "faction":"pirate", "cooldown":0, "offset":0}]
	s.seed = 1
	Nav.advance(s, 55)
	assert_eq(s.encounter.get("faction"), "pirate")
	assert_true(s.encounter.get("portrait") in ["pirate_m", "pirate_f"])
	return JSON.parse_string(JSON.stringify(s))


func test_combat_pause_and_loss() -> void:
	for balance in [-10, 0, 40, 10000]:
		var s := _pirate()
		s.money = balance
		var upgrades: Dictionary = s.hars[0].upgrades.duplicate(true)
		Nav.advance(s, 1000)
		assert_eq(int(s.time), 1)
		Nav.resolve(s, false, 120)
		assert_eq(s.money, balance - mini(90, maxi(0, balance / 10)))
		assert_eq(s.hars[0].integrity, 0)
		assert_eq(s.hars[0].upgrades, upgrades)
		Nav.advance(s, 1000)
		assert_eq(s.location, "earth")
		assert_true(s.travel.is_empty())
		assert_true(s.has("retreat"))
		assert_true(not Nav.flights(s)[0].enabled)


func test_transfer_direct_crossing_overrides_missed_detection() -> void:
	var s := _new()
	s.time = 55
	s.location = "luna"
	s.npcs = [{"route":"transfer", "faction":"pirate", "cooldown":0, "offset":118965}]
	s.seed = 3 # Miss the initial chance at detection range.
	Nav.depart(s, "fly:transfer")
	Nav.advance(s, 188)
	assert_true(s.encounter.is_empty())
	s = JSON.parse_string(JSON.stringify(s))
	Nav.advance(s, 1)
	assert_eq(s.encounter.get("faction"), "pirate")
	Nav.resolve(s, true, 0)
	s.npcs[0].cooldown = 0
	Nav.advance(s, 300)
	assert_eq(s.location, "ganymede")


func test_spare_har_prevents_retreat() -> void:
	var s := _pirate()
	var spare: Dictionary = s.hars[0].duplicate(true)
	spare.id = "backup"
	spare.integrity = 1
	s.hars.append(spare)
	Nav.resolve(s, false, 100)
	assert_eq(s.active, "backup")
	assert_true(not s.travel.is_empty())
	assert_true(not s.has("retreat"))


func test_retreat_near_moon_ignores_stored_har() -> void:
	var s := _pirate()
	s.travel.elapsed = 54
	var stored: Dictionary = s.hars[0].duplicate(true)
	stored.id = "stored"
	stored.location = "earth"
	s.hars.append(stored)
	Nav.resolve(s, false, 100)
	assert_eq(s.location, "luna")
	assert_true(s.travel.is_empty())
	assert_true(s.has("retreat"))


func _passing_ship(standing: int) -> Dictionary:
	var s := _new()
	s.rep.civilian = standing
	s.npcs = [{"route":"shuttle", "faction":"civilian", "cooldown":0, "offset":90000}]
	Nav.depart(s, "fly:shuttle")
	Nav.advance(s, 100)
	return s


func test_contact_trade_and_pass() -> void:
	var s := _passing_ship(0)
	assert_eq(s.encounter.get("contact"), "Neutral")
	var before: Dictionary = s.rep.duplicate()
	var offers := CampaignFleet.options(s, "trader")
	assert_true(offers.size() > 1)
	if offers.is_empty(): return
	var budget: int = s.money
	CampaignFleet.apply(s, offers[0].action)
	assert_true(s.money < budget)
	var paid: int = s.money
	CampaignFleet.apply(s, offers[0].action)
	assert_eq(s.money, paid)
	s.encounter = {}
	Nav.advance(s, 100)
	assert_eq(s.location, "luna")
	assert_eq(s.rep, before)


func test_challenge_pays_without_aggression_or_looting() -> void:
	for standing in [0, 21]:
		for won in [true, false]:
			var s := _passing_ship(standing)
			s.encounter.faction = "pirate"
			s.rep.pirate = standing
			var rep: Dictionary = s.rep.duplicate()
			var cash: int = s.money
			assert_true(Nav.challenge(s))
			assert_true(not Nav.attack(s))
			Nav.resolve(s, won, 5)
			Nav.resolve(s, won, 5)
			assert_eq(s.rep, rep)
			assert_eq(s.money, cash + (420 if won else 0))


func test_raid_changes_reputation_once_even_on_loss() -> void:
	for won in [true, false]:
		var s := _passing_ship(21)
		assert_eq(s.encounter.contact, "Friendly")
		var cash: int = s.money
		assert_true(Nav.attack(s))
		assert_true(not Nav.attack(s))
		assert_eq(s.rep.luna, -10)
		assert_eq(s.rep.colonial, -10)
		assert_eq(s.rep.war, -5)
		assert_eq(s.rep.iron_fist, 5)
		assert_eq(s.rep.pirate, -95)
		var snapshot: Dictionary = s.rep.duplicate()
		Nav.resolve(s, won, 5)
		assert_eq(s.rep, snapshot)
		assert_eq(s.money, cash + (270 if won else 0))


func test_victory_once() -> void:
	var s := _pirate()
	s.seed = 0
	var kits: Dictionary = s.kits.duplicate(true)
	Nav.resolve(s, true, 12)
	assert_true(s.kits != kits)
	assert_eq(s.hars[0].integrity, 88)
	assert_true(s.rep.pirate < 0)
	var after := JSON.stringify(s)
	Nav.resolve(s, true, 12)
	assert_eq(JSON.stringify(s), after)
	s.npcs[0].cooldown = 0
	Nav.advance(s, 1000)
	assert_eq(s.location, "luna")


func test_pirate_standing_boundaries() -> void:
	var s := _new()
	assert_eq(s.rep.pirate, -100)
	for score in [-100, -21, -20, 0, 20, 21, 100]:
		s.rep.pirate = score
		for npc in Nav.map_data(s).npcs:
			if npc.faction == "pirate":
				assert_eq(npc.hostile, score < -20)
				assert_eq(npc.get("stance"), "Hostile" if score < -20 else ("Neutral" if score <= 20 else "Friendly"))


func test_reputation_and_route_access() -> void:
	var s := _new()
	s.location = "luna"
	s.rep.war = -21
	s.rep.hydra = 100
	_select(s, "iolo", "bypass")
	assert_eq(s.route, "")
	var contacts: Array = Nav.map_data(s).npcs
	for npc in contacts:
		if npc.faction == "war": assert_true(npc.hostile)
		if npc.faction == "hydra": assert_true(not npc.hostile)
	s.rep.war = 0
	_select(s, "iolo", "bypass")
	assert_eq(s.route, "bypass")
	assert_true(not Nav.options(s, "reputation").is_empty())


func test_pay_once_on_departure() -> void:
	var s := _new()
	s.money = 13
	_select(s, "luna", "cut")
	Nav.apply(s, "depart")
	assert_true(s.travel.is_empty())
	assert_eq(s.money, 13)
	s.money = 14
	Nav.apply(s, "depart")
	Nav.apply(s, "work")
	Nav.apply(s, "depart")
	assert_eq(s.time, 0)
	assert_eq(s.money, 0)

func test_route_preview_is_read_only_until_confirmed() -> void:
	var s := _new()
	var before := s.duplicate(true)
	var flights := Nav.flights(s)
	assert_true(flights.size() > 1)
	for row in flights:
		assert_true(row.action.begins_with("fly:"))
		assert_true(not Nav.cfg.background.has(row.destination))
	assert_eq(s, before)
	Nav.depart(s, "fly:mars")
	assert_eq(s, before)
	Nav.depart(s, "fly:cut")
	assert_eq(s.travel.destination, "luna")
	assert_eq(Nav.cfg.locations[s.travel.destination].name, "Moon")
	assert_eq(s.money, 2486)
