## Campaign-only ownership and transactions. No Tournament save or shared RNG state.
class_name CampaignFleet
extends RefCounted

static var _rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign/fleet.json"))


static func init(s: Dictionary) -> void:
	s.ship = {}
	for key in _rules.ship:
		s.ship[key] = 0
	s.active = "starter"
	s.hars = [_instance(s, s.active, [0, 100])]
	s.storage = {}
	s.kits = {}
	s.markets = {}
	tick(s)


static func _instance(s: Dictionary, id: String, spec: Array) -> Dictionary:
	var colors := MatchSetup.photo_colors(int(s.get("photo", 0))).duplicate()
	if colors.is_empty():
		colors = [0, 1, 2]
	var upgrades := {}
	for u: Array in HarEconomy.UPGRADES:
		upgrades[u[0]] = int(spec[2].get(u[0], 0)) if spec.size() > 2 else 0
	return {"id": id, "har_id": int(spec[0]), "integrity": int(spec[1]), "location": "ship",
		"colors": colors, "upgrades": upgrades, "job": {}}


static func tank_levels() -> int:
	return _rules.ship.tank.size()


static func ready(h: Dictionary) -> bool:
	return h.location == "ship" and int(h.integrity) > 0 and h.job.is_empty()


static func _select(s: Dictionary) -> void:
	var fallback: String = ""
	for h: Dictionary in s.hars:
		if ready(h):
			if s.active == h.id:
				return
			fallback = h.id
	if not fallback.is_empty():
		s.active = fallback
	else:
		for h: Dictionary in s.hars:
			if h.location == "ship":
				s.active = h.id
				return


static func _add(s: Dictionary, key: String, delta: int = 1) -> void:
	s.kits[key] = int(s.kits.get(key, 0)) + delta
	if s.kits[key] == 0:
		s.kits.erase(key)


static func loot(s: Dictionary, faction: String) -> void:
	var encounter: Dictionary = s.get("encounter", {})
	if encounter.get("fleet_looted", false):
		return
	var pool: Array = _rules.loot.get(faction, _rules.loot.pirate)
	var rng := OmfRandom.new(int(s.seed))
	_add(s, pool[rng.next_int(pool.size())])
	s.seed = rng.seed
	if not encounter.is_empty():
		encounter.fleet_looted = true


static func tick(s: Dictionary) -> void:
	for h: Dictionary in s.hars:
		var job: Dictionary = h.job
		if job.is_empty() or int(job.end) > int(s.time):
			continue
		match job.kind:
			"repair":
				h.integrity = 100
				h.erase("patched")
			"install", "remove":
				h.upgrades[job.field] = int(job.target)
				if job.kind == "remove":
					_add(s, job.kit)
		h.job = {}
	_select(s)
	for loc: String in _rules.ports:
		var port: Dictionary = _rules.ports[loc]
		var period: int = int(s.time) / int(port.refresh)
		if int(s.markets.get(loc, {}).get("period", -1)) != period:
			s.markets[loc] = {"period": period, "sold": [], "bought": {}}


## Rebuild the exact offer on confirmation. Never accept UI prices or indices.
static func options(s: Dictionary, page: String) -> Array:
	var rows := _offers(s, page)
	for row: Dictionary in rows:
		row.erase("commit")
		row.erase("cost")
	return rows


static func apply(s: Dictionary, action: String) -> String:
	for row: Dictionary in _offers(s, action.get_slice(":", 0)):
		if row.action == action and row.enabled:
			s.money = int(s.money) - int(row.cost)
			row.commit.call()
			_select(s)
			return row.label + " confirmed."
	return "Unavailable. Check funds, capacity and HAR status."


static func _row(rows: Array, s: Dictionary, action: String, label: String, detail: String,
		allowed: bool = false, cost: int = 0, commit: Callable = Callable()) -> void:
	if cost > 0 and int(s.money) < cost:
		allowed = false
		detail += " | Insufficient funds"
	if cost != 0:
		label += " %s$%d" % ["+" if cost < 0 else "", absi(cost)]
	rows.append({"label": label, "action": action, "enabled": allowed, "detail": detail,
		"cost": cost, "commit": commit})


static func _title(h: Dictionary) -> String:
	return "%s %d%%" % [MatchSetup.HAR_NAMES[int(h.har_id)], int(h.integrity)]


static func _info(h: Dictionary) -> String:
	var text := ("" if h.id == "starter" else str(h.id) + " | ") + ("Moon" if h.location == "luna" else str(h.location))
	for field in h.upgrades:
		if int(h.upgrades[field]) > 0:
			text += " | %s %d" % [field.capitalize(), int(h.upgrades[field])]
	if not h.job.is_empty():
		text += " | %s until T+%d" % [h.job.kind, int(h.job.end)]
	return text


static func _offers(s: Dictionary, page: String) -> Array:
	var rows := []
	var loc: String = s.location
	var port: Dictionary = _rules.ports.get(loc, {})
	var onboard: Array = s.hars.filter(func(h): return h.location == "ship")
	var local: Array = s.hars.filter(func(h): return h.location == loc)
	var space: bool = onboard.size() < 1 + mini(2, int(s.ship.bays))
	var spare: bool = local.size() < int(s.storage.get(loc, 0))
	var operational := onboard.filter(ready)
	if page == "trader" and s.encounter.has("contact"):
		var index := int(s.encounter.npc)
		var trader: Dictionary = s.npcs[index]
		var period := int(s.time) / 1440
		if int(trader.get("stock", {}).get("period", -1)) != period:
			trader.stock = {"period": period, "bought": {}, "fuel": 30}
		var stock: Dictionary = trader.stock
		var units := mini(int(stock.fuel), CampaignNav.capacity(s) - int(s.fuel))
		var friendly: bool = s.encounter.contact == "Friendly"
		if units > 0:
			_row(rows, s, "trader:fuel:%d:%d" % [index, stock.fuel], "Fuel +%d" % units,
				"Ship supply: %d units" % stock.fuel, true, units * (5 if friendly else 7), func():
					s.fuel = int(s.fuel) + units
					stock.fuel = int(stock.fuel) - units)
		_kit_offers(rows, s, {"kit_percent": 95 if friendly else 115, "kit_stock":1,
			"categories":[float(index % 6)]}, stock, "ship-%d-%d" % [index, period], "trader")
		return rows
	if page == "hangar":
		for h: Dictionary in s.hars:
			_row(rows, s, "hangar:select:" + h.id, ("* " if h.id == s.active else "") + _title(h),
				_info(h), ready(h), 0, func(): s.active = h.id)
	elif not s.encounter.is_empty():
		if page == "workshop" and operational.is_empty():
			for h: Dictionary in onboard:
				if h.job.is_empty():
					_emergency(rows, s, h)
		return rows
	elif page == "workshop":
		for h: Dictionary in onboard:
			_workshop(rows, s, h, operational.is_empty())
	elif port.is_empty() or not s.travel.is_empty():
		_row(rows, s, "", "No local services", "Dock at a serviced port.")
	elif page == "ship":
		for key: String in _rules.ship:
			var level := int(s.ship[key])
			var prices: Array = _rules.ship[key]
			var available := level < prices.size() and (key != "bays" or level < 2)
			if key in port.get("unavailable", []):
				continue
			_row(rows, s, "ship:%s:%s:%d" % [key, loc, level], "%s Lv %d" % [key.capitalize(), level],
				_rules.ship_effects[key] if available else "Maximum level", available,
				int(prices[level]) if available else 0, func(): s.ship[key] = level + 1)
	elif page == "storage":
		_row(rows, s, "storage:buy:" + loc, "Hangar at " + loc, "%d/%d bays occupied" % [local.size(), int(port.capacity)],
			not s.storage.has(loc), int(port.bay_price), func(): s.storage[loc] = int(port.capacity))
		for stored: Dictionary in local:
			_row(rows, s, "storage:get:" + stored.id, "Retrieve " + _title(stored), _info(stored), space, 0,
				func(): stored.location = "ship")
		for h: Dictionary in onboard:
			if not h.job.is_empty():
				continue
			var safe := operational.size() > int(ready(h))
			_row(rows, s, "storage:put:" + h.id, "Store " + _title(h), _info(h) if safe else "Keep one operational HAR aboard.",
				spare and safe, 0, func(): h.location = loc)
			for stored: Dictionary in local:
				_row(rows, s, "storage:swap:%s:%s" % [h.id, stored.id], "Swap %s for %s" % [_title(h), _title(stored)],
					_info(stored), safe or int(stored.integrity) > 0, 0, func():
						h.location = loc
						stored.location = "ship")
	elif page == "market":
		_market(rows, s, port, space, spare)
		for h: Dictionary in onboard + local:
			var safe: bool = h.job.is_empty() and operational.size() > int(ready(h))
			_row(rows, s, "market:sell:%s:%s" % [h.id, loc], "Sell " + _title(h),
				_info(h) if safe else "Keep one operational HAR aboard; finish jobs first.", safe,
				-_value(h, port, true), func(): s.hars.erase(h))
	return rows


static func _pilot(h: Dictionary) -> Dictionary:
	return h.upgrades.merged({"har_id": int(h.har_id)})


static func _kit(field: String, level: int) -> String:
	return "%s-%d" % [field, level]


static func _price(category: int, level: int) -> int:
	var field: String = HarEconomy.UPGRADES[category][0]
	var p := {"har_id": int(_rules.kit_reference_model)}
	p[field] = level
	return HarEconomy.current_level_price(p, category)


static func _fee(price: int) -> int:
	return price * int(_rules.kit_fee_percent) / 100


static func _value(h: Dictionary, port: Dictionary, selling: bool) -> int:
	# Price the same universal components on every chassis. No resale premium for a patch.
	var condition := 0 if h.get("patched", false) else int(h.integrity)
	var base: int = HarEconomy.calculate_trade_value(h) if selling else HarEconomy.HAR_PRICES[int(h.har_id)]
	var value := base * (15 + 85 * condition / 100) / 100
	for c in HarEconomy.UPGRADES.size():
		for level in range(1, HarEconomy.level(h.upgrades, c) + 1):
			var price := _price(c, level)
			value += (price - _fee(price)) * int(_rules.kit_resale_percent) / 100 if selling else price
	return value * int(port.price_percent) / 100


static func _market(rows: Array, s: Dictionary, port: Dictionary, space: bool, spare: bool) -> void:
	var market: Dictionary = s.markets[s.location]
	var batch := "%s-%d" % [s.location, int(market.period)]
	for i in port.stock.size():
		var id := "%s-%d" % [batch, i]
		if id in market.sold:
			continue
		var h := _instance(s, id, port.stock[i])
		if not space:
			h.location = s.location
		_row(rows, s, "market:buy:" + id, "Buy " + _title(h), _info(h) if space or spare else "No free bay.",
			space or spare, _value(h, port, false), func():
				market.sold.append(id)
				s.hars.append(h))
	_kit_offers(rows, s, port, market, batch, "market")


static func _kit_offers(rows: Array, s: Dictionary, port: Dictionary, market: Dictionary, batch: String, prefix: String) -> void:
	for c in HarEconomy.UPGRADES.size():
		var u: Array = HarEconomy.UPGRADES[c]
		for level in range(1, int(u[1].max()) + 1):
			var key := _kit(u[0], level)
			var price := _price(c, level)
			var ask := (price - _fee(price)) * int(port.kit_percent) / 100
			var count := int(s.kits.get(key, 0))
			var sold := int(market.bought.get(key, 0))
			var left := int(port.kit_stock) - sold
			if count > 0:
				_row(rows, s, prefix + ":cash:%s:%s" % [key, batch], "Sell " + key.capitalize(),
					"Owned: %d" % count, true, -int(ask * int(_rules.kit_resale_percent) / 100),
					func(): _add(s, key, -1))
			if float(c) in port.categories and left > 0:
				_row(rows, s, prefix + ":kit:%s:%s:%d" % [key, batch, sold], "Buy " + key.capitalize(),
					"Owned: %d | Stock: %d | Installation $%d" % [count, left, _fee(price)], true, ask, func():
						market.bought[key] = sold + 1
						_add(s, key))


static func _schedule(rows: Array, s: Dictionary, h: Dictionary, job: Dictionary,
		cost: int, minutes: int, allowed: bool = true) -> void:
	var key: String = job.get("kit", "")
	job.end = int(s.time) + minutes
	var detail := "%d min | Complete T+%d" % [minutes, job.end]
	if not key.is_empty():
		detail += " | Kits: %d" % int(s.kits.get(key, 0))
	_row(rows, s, "workshop:%s:%s:%s" % [job.kind, h.id, key],
		"%s %s %s" % [job.kind.capitalize(), _title(h), key.capitalize()], detail, allowed, cost, func():
			if job.kind == "install":
				_add(s, key, -1)
			h.job = job)


static func _emergency(rows: Array, s: Dictionary, h: Dictionary) -> void:
	_row(rows, s, "workshop:emergency:" + h.id, "Emergency patch " + _title(h),
		"Minimum integrity only. No added resale value.", true, 0, func():
			h.integrity = clampi(int(_rules.emergency_integrity), 1, 99)
			h.patched = true)


static func _workshop(rows: Array, s: Dictionary, h: Dictionary, stranded: bool) -> void:
	_row(rows, s, "", _title(h), _info(h))
	if not h.job.is_empty():
		return
	var percent := int(_rules.workshop_percent[int(s.ship.workshop)])
	var p := _pilot(h)
	var damage := 100 if h.get("patched", false) else 100 - int(h.integrity)
	if damage > 0:
		var cost := HarEconomy.calculate_repair_cost(p, damage * int(_rules.repair_scale))
		var minutes := ceili(damage * int(_rules.repair_minutes) * HarEconomy.REPAIR_COST_MULTIPLIERS[int(h.har_id)] * percent / 100.0)
		_schedule(rows, s, h, {"kind": "repair"}, maxi(1, cost * percent / 100), minutes)
		if stranded and damage == 100 and int(s.money) < maxi(1, cost * percent / 100):
			_emergency(rows, s, h)
	for c in HarEconomy.UPGRADES.size():
		var field: String = HarEconomy.UPGRADES[c][0]
		var level := HarEconomy.level(p, c)
		if level > 0:
			_schedule(rows, s, h, {"kind": "remove", "kit": _kit(field, level), "field": field,
				"target": level - 1}, int(_rules.removal_fee), int(_rules.removal_minutes))
		var key := _kit(field, level + 1)
		if HarEconomy.har_can_upgrade(p, c) and float(h.har_id) not in _rules.kit_exclusions.get(key, []):
			_schedule(rows, s, h, {"kind": "install", "kit": key, "field": field,
				"target": level + 1}, _fee(_price(c, level + 1)), int(_rules.kit_minutes) * (level + 1),
				int(s.kits.get(key, 0)) > 0)
	for channel in 3:
		_row(rows, s, "workshop:paint:%s:%d" % [h.id, channel], "Paint %s channel %d" % [_title(h), channel + 1],
			"Cycle palette | " + str(h.colors), true, 0, func(): h.colors[channel] = (int(h.colors[channel]) + 1) % 16)
