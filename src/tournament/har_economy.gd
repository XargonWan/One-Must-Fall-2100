## Tournament economy. Logical port of OpenOMF src/game/scenes/mechlab/har_economy.c/.h and the
## enemy simulation in src/formats/chr.c (MIT, (C) OpenOMF Project). Money is in thousands
## ("$ 2,000K"). Pilots are TrnFormats dictionaries. Uses its own OmfRandom (upstream: rand_int).
class_name HarEconomy
extends RefCounted

enum { ARM_POWER, ARM_SPEED, LEG_POWER, LEG_SPEED, ARMOR, STUN_RES }

const MAX_ARM_SPEED: Array[int] = [6, 8, 4, 6, 9, 7, 8, 6, 9, 6, 7]
const MAX_LEG_SPEED: Array[int] = [8, 9, 5, 6, 8, 8, 7, 6, 7, 5, 6]
const MAX_ARM_POWER: Array[int] = [5, 5, 9, 8, 4, 6, 6, 5, 5, 6, 7]
const MAX_LEG_POWER: Array[int] = [6, 6, 8, 4, 5, 7, 5, 7, 6, 7, 7]
const MAX_STUN_RES: Array[int] = [8, 6, 8, 6, 7, 6, 6, 7, 7, 7, 6]
const MAX_ARMOR: Array[int] = [5, 7, 7, 8, 6, 8, 6, 9, 6, 6, 7]
const HAR_PRICES: Array[int] = [20000, 36000, 26000, 28000, 29000, 32000, 25000, 30000, 24000, 22000, 34000]
## Nova is a normal HAR in 2100 (2097: price 75000, upgrade 700, repair 1.42 as a boss-only HAR).
## It now sits in the top price tier with the others (Shadow 36000, Electra 32000).
const NO_TRADE_IN_PERCENT: int = 130 # 2100 tournament: buying WITHOUT a trade-in costs 2097 x 1.30
const HAR_UPGRADE_PRICE: Array[int] = [380, 400, 350, 400, 500, 330, 420, 370, 450, 360, 400]
const UPGRADE_LEVEL_MULTIPLIER: Array[int] = [0, 1, 3, 7, 12, 18, 30, 50, 75, 120]
const TRAINING_PRICES: Array[int] = [50, 80, 120, 180, 240, 300, 450, 600, 800, 1100, 1500, 2500, 4000, 7000,
	10000, 14000, 20000, 28000, 40000, 55000, 75000, 100000, 140000, 200000, 300000]
const ARM_LEG_MULTIPLIER: int = 2
const STUN_RES_MULTIPLIER: int = 3
const ARMOR_MULTIPLIER: int = 5
const RANK_ADDITIONS: Array[int] = [500, 200, 160, 120, 100, 90, 80, 70, 60, 55, 50, 45, 40, 35, 30, 25, 20,
	17, 15, 14, 13, 12, 11, 11, 10, 9, 8, 8, 7, 7, 6, 6, 5, 0]
const REPAIR_COST_MULTIPLIERS: Array[float] = [1.05, 1.1, 1.0, 1.25, 1.12, 1.14, 1.05, 1.1, 1.2, 1.27, 1.2]

## upgrade -> [pilot key, max table, multiplier]
const UPGRADES: Array = [
	["arm_power", MAX_ARM_POWER, ARM_LEG_MULTIPLIER], ["arm_speed", MAX_ARM_SPEED, ARM_LEG_MULTIPLIER],
	["leg_power", MAX_LEG_POWER, ARM_LEG_MULTIPLIER], ["leg_speed", MAX_LEG_SPEED, ARM_LEG_MULTIPLIER],
	["armor", MAX_ARMOR, ARMOR_MULTIPLIER], ["stun_resistance", MAX_STUN_RES, STUN_RES_MULTIPLIER],
]

static var rng: OmfRandom = OmfRandom.new(0x1234)


static func rand_int(n: int) -> int:
	return rng.next_int(n)


static func _mult(level: int) -> int:
	return UPGRADE_LEVEL_MULTIPLIER[clampi(level, 0, UPGRADE_LEVEL_MULTIPLIER.size() - 1)] if level < 10 else 0


static func level(p: Dictionary, upg: int) -> int:
	return int(p[UPGRADES[upg][0]])


static func max_level(p: Dictionary, upg: int) -> int:
	return int((UPGRADES[upg][1] as Array)[int(p.har_id)])


static func har_can_upgrade(p: Dictionary, upg: int) -> bool:
	return level(p, upg) < max_level(p, upg)


## Price of the next level (upgrade_price) and of the current level (sell price base).
static func upgrade_price(p: Dictionary, upg: int) -> int:
	return HAR_UPGRADE_PRICE[int(p.har_id)] * _mult(level(p, upg) + 1) * int(UPGRADES[upg][2])


static func current_level_price(p: Dictionary, upg: int) -> int:
	return HAR_UPGRADE_PRICE[int(p.har_id)] * _mult(level(p, upg)) * int(UPGRADES[upg][2])


static func can_buy(p: Dictionary, upg: int) -> bool:
	return upgrade_price(p, upg) <= int(p.money) and level(p, upg) + 1 <= max_level(p, upg)


## lab_menu_customize_*: buy one level.
static func buy(p: Dictionary, upg: int) -> void:
	p.money = int(p.money) - upgrade_price(p, upg)
	p[UPGRADES[upg][0]] = level(p, upg) + 1


## lab_menu_customize_*: sell one level for 70 %.
static func sell(p: Dictionary, upg: int) -> void:
	var price: int = current_level_price(p, upg)
	if price > 0:
		p.money = int(p.money) + (price * 70) / 100
		p[UPGRADES[upg][0]] = level(p, upg) - 1


static func training_price(p: Dictionary, stat: String) -> int:
	return TRAINING_PRICES[clampi(int(p[stat]), 0, TRAINING_PRICES.size() - 1)]


static func can_train(p: Dictionary, stat: String) -> bool:
	return int(p[stat]) <= 23 and training_price(p, stat) <= int(p.money)


static func train(p: Dictionary, stat: String) -> void:
	p.money = int(p.money) - training_price(p, stat)
	p[stat] = int(p[stat]) + 1


static func calculate_trade_value(p: Dictionary) -> int:
	return (HAR_PRICES[int(p.har_id)] * 85) / 100


static func calculate_upgrades_value(p: Dictionary) -> int:
	var value: int = 0
	for u: Array in UPGRADES:
		for i: int in range(1, int(p[u[0]]) + 1):
			value += HAR_UPGRADE_PRICE[int(p.har_id)] * _mult(i) * int(u[2])
	return (value * 85) / 100


static func update_total_value(p: Dictionary) -> void:
	p.total_value = calculate_trade_value(p) + calculate_upgrades_value(p)


## calculate_available_trades(): up to 5 random affordable HARs other than the current one.
static func calculate_available_trades(p: Dictionary) -> int:
	var tv: int = calculate_trade_value(p)
	var trades: Array[int] = []
	for i: int in 11:
		if i == int(p.har_id):
			continue
		if HAR_PRICES[i] <= tv + int(p.money):
			trades.append(i)
	var n: int = trades.size()
	var out: int = 0
	var picked: int = 0
	while picked < mini(5, n):
		var c: int = rand_int(n)
		if trades[c] != -1:
			out |= 1 << trades[c]
			trades[c] = -1
			picked += 1
	return out


static func can_trade_for(p: Dictionary, har: int) -> bool:
	return har != int(p.har_id) and ((int(p.har_trades) >> har) & 1) != 0 and \
		HAR_PRICES[har] <= calculate_trade_value(p) + int(p.money)


## confirm_trade(): trade value minus new HAR price, all upgrades reset.
static func trade(p: Dictionary, har: int) -> void:
	p.money = int(p.money) + calculate_trade_value(p) - HAR_PRICES[har]
	p.har_id = har
	for u: Array in UPGRADES:
		p[u[0]] = 0


static func purchase_random_har(p: Dictionary) -> void:
	var options: Array[int] = []
	for i: int in 10:
		if int(p.money) >= HAR_PRICES[i]:
			options.append(i)
	if options.is_empty():
		p.har_id = 0
		return
	p.har_id = options[rand_int(options.size())]
	p.money = int(p.money) - HAR_PRICES[int(p.har_id)]


static func rank_scale(rank: int) -> float:
	var r: int = maxi(rank, 1) - 1
	var a: float = r * 0.1 + 1.0
	var b: float = r * 0.2 + 1.0
	return b * a * a


static func rank_bonus(rank: int) -> float:
	var r: int = maxi(rank, 1) - 1
	return float(RANK_ADDITIONS[r]) if r < RANK_ADDITIONS.size() else 5.0


static func calculate_repair_cost(p: Dictionary, damage: int) -> int:
	var w: int = int(p.arm_power) * 8 + int(p.arm_speed) * 8 + int(p.leg_power) * 8 + int(p.leg_speed) * 8 + \
		int(p.armor) * 4 + int(p.stun_resistance) * 10
	var t: float = (w * (1.0 / 37.0) + 0.77) * REPAIR_COST_MULTIPLIERS[int(p.har_id)]
	return int(t * (damage * 0.55))


static func calculate_winnings(winner: Dictionary, loser: Dictionary, winnings_multiplier: float) -> int:
	update_total_value(winner)
	update_total_value(loser)
	var adjusted: int = int(winner.total_value) - (HAR_PRICES[0] * 85) / 100 - 500
	var loser_value: int = (int(loser.total_value) + int(loser.money)) / 45 + int(loser.winnings)
	var w: int = int(loser_value + (adjusted / rank_scale(int(winner.rank)) / 30.0))
	w = int(w + float(winner.trn_rank_money) * rank_bonus(int(winner.rank)))
	w = int(w * 0.7)
	w = int(w * winnings_multiplier)
	return w


## sell_highest_value_upgrade(): returns the sold label ("" if nothing).
static func sell_highest_value_upgrade(p: Dictionary) -> String:
	var order: Array[int] = [ARM_POWER, ARM_SPEED, LEG_POWER, LEG_SPEED, STUN_RES, ARMOR]
	var names: Array[String] = ["ARM POWER", "ARM SPEED", "LEG POWER", "LEG SPEED", "STUN RES.", "ARMOR PLATE"]
	var best: int = -1
	var best_price: int = 0
	for i: int in order.size():
		var pr: int = current_level_price(p, order[i])
		if pr > best_price:
			best_price = pr
			best = i
	if best < 0:
		return ""
	var upg: int = order[best]
	p.money = int(p.money) + (best_price * 70) / 100
	var label: String = "LEVEL %d %s" % [level(p, upg) + 1, names[best]]
	p[UPGRADES[upg][0]] = level(p, upg) - 1
	return label


static func enemy_handle_money(p: Dictionary) -> void:
	var costs: Array[int] = []
	for u: int in 6:
		costs.append(upgrade_price(p, u))
	var chances: Dictionary = {ARM_SPEED: 6, LEG_SPEED: 6, ARM_POWER: 6, LEG_POWER: 6, ARMOR: 10, STUN_RES: 8}
	for u: int in [ARM_SPEED, LEG_SPEED, ARM_POWER, LEG_POWER, ARMOR, STUN_RES]:
		if har_can_upgrade(p, u) and rand_int(chances[u]) == 0 and costs[u] < int(p.money):
			p[UPGRADES[u][0]] = level(p, u) + 1
			p.money = int(p.money) - costs[u]
	for st: String in ["power", "agility", "endurance_level"]:
		if int(p[st]) < 24 and rand_int(3) == 0 and TRAINING_PRICES[int(p[st])] < int(p.money):
			p[st] = int(p[st]) + 1
			p.money = int(p.money) - TRAINING_PRICES[int(p[st])]
	if int(p.money) < 0:
		sell_highest_value_upgrade(p)


static func enemy_strength_rating(p: Dictionary) -> int:
	return int(p.power) * 2 + int(p.endurance_level) * 2 + int(p.agility) * 2 + int(p.arm_speed) * 8 + \
		int(p.leg_speed) * 8 + int(p.arm_power) * 8 + int(p.leg_power) * 8 + int(p.armor) * 14 + \
		int(p.stun_resistance) * 10 + int(p.winnings) / 50


# ---- OMF:2100 hangar (deliberate deviation, docs/design/HANGAR.md) --------------------------
# The pilot owns several HARs. p.hangar is an Array of entries (har_id, the six upgrade levels,
# colours, damage); p.hangar_active indexes the entry mirrored in the pilot's own fields (which
# the whole 2097 economy/fight code keeps reading). Damage is kept for the format; the 2097 flow
# repairs after every fight, so it stays 0 for now.

const HANGAR_KEYS: Array[String] = ["har_id", "arm_power", "arm_speed", "leg_power", "leg_speed", "armor",
	"stun_resistance", "color_1", "color_2", "color_3", "damage"]


static func snapshot(p: Dictionary) -> Dictionary:
	var e: Dictionary = {}
	for k: String in HANGAR_KEYS:
		e[k] = int(p.get(k, 0))
	return e


## Save migration: a pilot without a hangar owns exactly its current HAR.
static func ensure_hangar(p: Dictionary) -> void:
	if not (p.get("hangar") is Array) or (p.hangar as Array).is_empty():
		p.hangar = [snapshot(p)]
		p.hangar_active = 0
	var out: Array = []
	for e: Variant in p.hangar:
		var d: Dictionary = {}
		for k: String in HANGAR_KEYS:
			d[k] = int((e as Dictionary).get(k, 0))
		out.append(d)
	p.hangar = out
	p.hangar_active = clampi(int(p.get("hangar_active", 0)), 0, out.size() - 1)


## Copies the active HAR (pilot fields) back into its hangar entry.
static func sync_active(p: Dictionary) -> void:
	ensure_hangar(p)
	p.hangar[int(p.hangar_active)] = snapshot(p)


static func _apply(p: Dictionary, e: Dictionary) -> void:
	for k: String in HANGAR_KEYS:
		p[k] = int(e[k])


static func switch_har(p: Dictionary, idx: int) -> bool:
	sync_active(p)
	if idx < 0 or idx >= (p.hangar as Array).size():
		return false
	p.hangar_active = idx
	_apply(p, p.hangar[idx])
	return true


## Sale value of an owned HAR: the original trade value (85 % of the HAR price) plus the
## original upgrade value (85 % of the paid level prices) = har_economy.c total value.
static func har_value(e: Dictionary) -> int:
	return calculate_trade_value(e) + calculate_upgrades_value(e)


static func can_sell_har(p: Dictionary, idx: int) -> bool:
	ensure_hangar(p)
	return idx >= 0 and idx < (p.hangar as Array).size() and (p.hangar as Array).size() > 1


## Selling the active HAR first switches to the next owned one.
static func sell_har(p: Dictionary, idx: int) -> bool:
	if not can_sell_har(p, idx):
		return false
	sync_active(p)
	var act: int = int(p.hangar_active)
	if idx == act:
		switch_har(p, 0 if idx != 0 else 1)
		act = int(p.hangar_active)
	p.money = int(p.money) + har_value(p.hangar[idx])
	(p.hangar as Array).remove_at(idx)
	p.hangar_active = act - 1 if act > idx else act
	return true


## TRADE-IN (OMF:2097 lab_menu_trade.c: money += calculate_trade_value - har_value, upgrades lost).
## Part-exchange value of an owned HAR entry: 85 % of its base price; upgrades are NOT refunded
## (SELL does refund them). OMF:2100 lets the pilot trade ANY owned HAR, not only the active one.
static func trade_in_value(e: Dictionary) -> int:
	return calculate_trade_value(e)


## Price of `har` after trading in entry `e`, never below 0.
static func price_after_trade_in(e: Dictionary, har: int) -> int:
	return maxi(har_price(har, true) - trade_in_value(e), 0)


## Money left after the trade (negative = cannot afford).
static func money_after_trade_in(p: Dictionary, idx: int, har: int) -> int:
	return int(p.money) + trade_in_value(p.hangar[idx]) - har_price(har, true)


## Owned entry idx can be exchanged for `har` (a different model) if the money covers the
## difference. The hangar size never changes, so the player always keeps at least one HAR.
static func can_trade_in(p: Dictionary, idx: int, har: int) -> bool:
	ensure_hangar(p)
	if idx < 0 or idx >= (p.hangar as Array).size() or har < 0 or har >= HAR_PRICES.size():
		return false
	return int(p.hangar[idx].har_id) != har and money_after_trade_in(p, idx, har) >= 0


## Exchanges entry idx for a stock `har` (no upgrades, pilot colours) in the same slot, so an
## active HAR stays active. Returns the hangar index, or -1 if not allowed.
static func trade_in(p: Dictionary, idx: int, har: int) -> int:
	if not can_trade_in(p, idx, har):
		return -1
	sync_active(p)
	p.money = money_after_trade_in(p, idx, har)
	var e: Dictionary = snapshot(p)
	e.har_id = har
	e.damage = 0
	for u: Array in UPGRADES:
		e[u[0]] = 0
	p.hangar[idx] = e
	if idx == int(p.hangar_active):
		_apply(p, e)
	return idx


## THE single HAR price function. trade_in=false (plain purchase): 2097 price x 1.30, rounded half
## up to whole $K (all 2097 prices are multiples of 1000, so the result is exact). trade_in=true:
## the unmodified 2097 table price (credit/difference then computed as 2097, see price_after_trade_in).
static func har_price(har: int, trade_in: bool = false) -> int:
	var base: int = HAR_PRICES[har]
	return base if trade_in else (base * NO_TRADE_IN_PERCENT + 50) / 100


static func can_buy_har(p: Dictionary, har: int) -> bool:
	return har >= 0 and har < HAR_PRICES.size() and int(p.money) >= har_price(har)


## Buys a stock HAR (no upgrades, the pilot's colours); returns its hangar index or -1.
static func buy_har(p: Dictionary, har: int) -> int:
	if not can_buy_har(p, har):
		return -1
	sync_active(p)
	p.money = int(p.money) - har_price(har)
	var e: Dictionary = snapshot(p)
	e.har_id = har
	e.damage = 0
	for u: Array in UPGRADES:
		e[u[0]] = 0
	(p.hangar as Array).append(e)
	return (p.hangar as Array).size() - 1


## TUNING: a level can be sold when it is above 0 (refund = 70 % like lab_menu_customize sell).
static func can_sell(p: Dictionary, upg: int) -> bool:
	return level(p, upg) > 0 and current_level_price(p, upg) > 0


static func sell_refund(p: Dictionary, upg: int) -> int:
	return (current_level_price(p, upg) * 70) / 100
