extends TestBase

## 2100 economy: plain purchase = 2097 price x 1.30; trade-in path = 2097 table; upgrade/repair 2097.
const P2097: Array[int] = [20000, 36000, 26000, 28000, 29000, 32000, 25000, 30000, 24000, 22000]


func test_all_11_hars_both_paths() -> void:
	assert_eq(HarEconomy.HAR_PRICES.size(), 11, "11 hars")
	for h: int in 11:
		var base: int = P2097[h] if h < 10 else HarEconomy.HAR_PRICES[10]
		assert_eq(HarEconomy.har_price(h, true), base, "trade-in path 2097 table %d" % h)
		assert_eq(HarEconomy.har_price(h), (base * 130 + 50) / 100, "no trade-in +30%% %d" % h)
		assert_eq(HarEconomy.har_price(h) * 100 >= base * 130 - 50, true, "rounding %d" % h)


func test_trade_in_path_as_2097() -> void:
	for a: int in 11:
		for b: int in 11:
			if a == b:
				continue
			var p: Dictionary = TrnFormats.new_pilot()
			p.har_id = a
			p.money = 1000000
			HarEconomy.ensure_hangar(p)
			var e: Dictionary = p.hangar[0]
			assert_eq(HarEconomy.price_after_trade_in(e, b), maxi(HarEconomy.HAR_PRICES[b] - HarEconomy.HAR_PRICES[a] * 85 / 100, 0), "after %d>%d" % [a, b])
			assert_eq(HarEconomy.money_after_trade_in(p, 0, b), 1000000 + HarEconomy.HAR_PRICES[a] * 85 / 100 - HarEconomy.HAR_PRICES[b], "money")


func test_upgrade_and_repair_unchanged() -> void:
	var p: Dictionary = {"har_id": 2, "arm_power": 0, "armor": 0, "stun_resistance": 0}
	assert_eq(HarEconomy.upgrade_price(p, HarEconomy.ARM_POWER), 350 * 1 * 2, "arm power lvl1")
	assert_eq(HarEconomy.upgrade_price(p, HarEconomy.ARMOR), 350 * 1 * 5, "armor lvl1")
	assert_eq(HarEconomy.upgrade_price(p, HarEconomy.STUN_RES), 350 * 1 * 3, "stun lvl1")
	var q: Dictionary = {"har_id": 0, "arm_power": 0, "arm_speed": 0, "leg_power": 0, "leg_speed": 0, "armor": 0, "stun_resistance": 0}
	assert_eq(HarEconomy.calculate_repair_cost(q, 100), int((0 * (1.0 / 37.0) + 0.77) * 1.05 * 55.0), "repair")


func test_mini_tournament_purchase_flow_both_paths() -> void:
	# path A: buy without trade-in (Katana 26000 -> 33800)
	var p: Dictionary = TrnFormats.new_pilot()
	p.har_id = 0
	p.money = 40000
	HarEconomy.ensure_hangar(p)
	assert_eq(HarEconomy.can_buy_har(p, 2), true, "affordable")
	assert_eq(HarEconomy.buy_har(p, 2), 1, "bought")
	assert_eq(int(p.money), 40000 - 33800, "balance after purchase")
	assert_eq(HarEconomy.can_buy_har(p, 1), false, "36000*1.3 = 46800 too expensive")
	# path B: trade the Jaguar (value 17000) for Shadow at the 2097 price 36000
	p.money = 20000
	assert_eq(HarEconomy.can_trade_in(p, 0, 1), true, "trade ok 20000+17000>=36000")
	assert_eq(HarEconomy.trade_in(p, 0, 1), 0, "traded")
	assert_eq(int(p.money), 20000 + 17000 - 36000, "balance after trade-in")
	assert_eq(HarEconomy.price_after_trade_in({"har_id": 0}, 1), 19000, "shown price")
	# Nova buyable like the others
	p.money = 100000
	assert_eq(HarEconomy.buy_har(p, 10) >= 0, true, "nova buyable")
	assert_eq(int(p.money), 100000 - 44200, "nova 34000*1.3")


func test_nova_in_line_with_other_hars() -> void:
	var prices: Array = HarEconomy.HAR_PRICES.slice(0, 10)
	assert_eq(HarEconomy.HAR_PRICES[10] <= prices.max() and HarEconomy.HAR_PRICES[10] >= prices.min(), true, "price in range")
	var up: Array = HarEconomy.HAR_UPGRADE_PRICE.slice(0, 10)
	assert_eq(HarEconomy.HAR_UPGRADE_PRICE[10] <= up.max() and HarEconomy.HAR_UPGRADE_PRICE[10] >= up.min(), true, "upgrade price in range")
	assert_eq(HarEconomy.REPAIR_COST_MULTIPLIERS[10] <= 1.27, true, "repair mult in range")
