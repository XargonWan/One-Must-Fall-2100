extends TestBase

## OMF:2100 hangar + tuning economy (HarEconomy): buy/sell/switch owned HARs, buy/sell upgrade
## levels, migration of pre-hangar saves and JSON round-trip. Pure dictionaries, no save files.

func _pilot(har: int, money: int) -> Dictionary:
	var p: Dictionary = TrnFormats.new_pilot()
	p.har_id = har
	p.money = money
	return p


func test_migration_makes_current_har_first_owned() -> void:
	var p: Dictionary = _pilot(3, 100)
	p.arm_power = 2
	p.color_1 = 5
	assert_eq(p.has("hangar"), false, "old save has no hangar")
	HarEconomy.ensure_hangar(p)
	assert_eq((p.hangar as Array).size(), 1, "one owned HAR")
	assert_eq(int(p.hangar[0].har_id), 3, "current HAR owned")
	assert_eq(int(p.hangar[0].arm_power), 2, "upgrades kept")
	assert_eq(int(p.hangar[0].color_1), 5, "colours kept")
	assert_eq(int(p.hangar_active), 0, "active index")


func test_buy_har_costs_original_price_stock_upgrades() -> void:
	var p: Dictionary = _pilot(0, 40000)
	p.leg_power = 3
	assert_eq(HarEconomy.can_buy_har(p, 1), false, "Shadow 36000 too expensive")
	var i: int = HarEconomy.buy_har(p, 2)
	assert_eq(i, 1, "appended")
	assert_eq(int(p.money), 40000 - 33800, "paid 2097 price x1.30")
	assert_eq(int(p.hangar[1].leg_power), 0, "stock levels")
	assert_eq(int(p.har_id), 0, "active unchanged")
	assert_eq(HarEconomy.buy_har(p, 10), -1, "cannot afford Nova (44200)")


func test_switch_keeps_each_hars_upgrades() -> void:
	var p: Dictionary = _pilot(0, 40000)
	p.arm_power = 4
	HarEconomy.buy_har(p, 2)
	HarEconomy.switch_har(p, 1)
	assert_eq(int(p.har_id), 2, "switched")
	assert_eq(int(p.arm_power), 0, "new HAR stock")
	p.armor = 1
	HarEconomy.switch_har(p, 0)
	assert_eq(int(p.har_id), 0, "back")
	assert_eq(int(p.arm_power), 4, "jaguar upgrades back")
	assert_eq(int(p.hangar[1].armor), 1, "katana upgrade kept in hangar")


func test_sell_har_value_and_rules() -> void:
	var p: Dictionary = _pilot(0, 0)
	HarEconomy.ensure_hangar(p)
	assert_eq(HarEconomy.can_sell_har(p, 0), false, "last HAR cannot be sold")
	p.money = 40000
	HarEconomy.buy_har(p, 2)
	p.hangar[1].arm_power = 1
	var value: int = (26000 * 85) / 100 + (HarEconomy.HAR_UPGRADE_PRICE[2] * 1 * 2 * 85) / 100
	assert_eq(HarEconomy.har_value(p.hangar[1]), value, "trade value + upgrade value")
	# selling the active one switches to the other first
	assert_eq(HarEconomy.sell_har(p, 0), true, "sell active")
	assert_eq(int(p.har_id), 2, "now katana")
	assert_eq(int(p.arm_power), 1, "katana levels applied")
	assert_eq((p.hangar as Array).size(), 1, "one left")
	assert_eq(int(p.hangar_active), 0, "active reindexed")
	assert_eq(int(p.money), 40000 - 33800 + (20000 * 85) / 100, "jaguar sold at trade value")


func test_tuning_buy_and_sell_levels() -> void:
	var p: Dictionary = _pilot(0, 10000)
	var price: int = HarEconomy.upgrade_price(p, HarEconomy.ARMOR)
	assert_eq(HarEconomy.can_sell(p, HarEconomy.ARMOR), false, "nothing to sell")
	HarEconomy.buy(p, HarEconomy.ARMOR)
	HarEconomy.buy(p, HarEconomy.ARMOR)
	assert_eq(HarEconomy.level(p, HarEconomy.ARMOR), 2, "level 2")
	var refund: int = HarEconomy.sell_refund(p, HarEconomy.ARMOR)
	assert_eq(refund, (HarEconomy.current_level_price(p, HarEconomy.ARMOR) * 70) / 100, "70 % refund")
	var m: int = int(p.money)
	HarEconomy.sell(p, HarEconomy.ARMOR)
	assert_eq(HarEconomy.level(p, HarEconomy.ARMOR), 1, "level down")
	assert_eq(int(p.money), m + refund, "refunded")
	assert_eq(price, HarEconomy.HAR_UPGRADE_PRICE[0] * 1 * 5, "level 1 armor original price")


func test_hangar_json_round_trip() -> void:
	var p: Dictionary = _pilot(0, 50000)
	HarEconomy.buy_har(p, 5)
	HarEconomy.switch_har(p, 1)
	p.leg_speed = 2
	HarEconomy.sync_active(p)
	var back: Dictionary = JSON.parse_string(JSON.stringify({"pilot": p}))
	var q: Dictionary = back.pilot
	HarEconomy.ensure_hangar(q)
	assert_eq((q.hangar as Array).size(), 2, "two owned")
	assert_eq(q.hangar[1].leg_speed is int, true, "ints restored")
	assert_eq(int(q.hangar[1].leg_speed), 2, "level kept")
	assert_eq(int(q.hangar_active), 1, "active kept")
	assert_eq(q.hangar[1], p.hangar[1], "entry identical")
