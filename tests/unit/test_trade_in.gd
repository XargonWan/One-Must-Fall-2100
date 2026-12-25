extends TestBase

## OMF:2097-style trade-in (lab_menu_trade.c): money += 85 % of the old HAR price - new HAR price,
## upgrades of the traded HAR are lost, the traded entry leaves the hangar (new one takes its slot).

func _pilot(har: int, money: int) -> Dictionary:
	var p: Dictionary = TrnFormats.new_pilot()
	p.har_id = har
	p.money = money
	HarEconomy.ensure_hangar(p)
	return p


func test_value_is_85_percent_of_price_for_all_hars() -> void:
	for h: int in HarEconomy.HAR_PRICES.size():
		var e: Dictionary = {"har_id": h}
		assert_eq(HarEconomy.trade_in_value(e), (HarEconomy.HAR_PRICES[h] * 85) / 100, "value har %d" % h)


func test_trade_every_pair_matches_formula() -> void:
	for a: int in HarEconomy.HAR_PRICES.size():
		for b: int in HarEconomy.HAR_PRICES.size():
			var p: Dictionary = _pilot(a, 1000000)
			var before: int = int(p.money)
			var i: int = HarEconomy.trade_in(p, 0, b)
			if a == b:
				assert_eq(i, -1, "same model refused %d" % a)
				continue
			assert_eq(i, 0, "traded %d->%d" % [a, b])
			assert_eq(int(p.money), before + (HarEconomy.HAR_PRICES[a] * 85) / 100 - HarEconomy.HAR_PRICES[b], "money %d->%d" % [a, b])
			assert_eq(int(p.har_id), b, "active is new HAR")
			assert_eq((p.hangar as Array).size(), 1, "hangar size kept")


func test_upgrades_lost_and_traded_har_removed() -> void:
	var p: Dictionary = _pilot(0, 30000)
	p.arm_power = 3
	HarEconomy.buy_har(p, 2)  # katana
	p.money = 30000
	var sh: int = HarEconomy.trade_in(p, 0, 1)
	assert_eq(sh, 0, "slot reused")
	assert_eq(int(p.money), 30000 + 17000 - 36000, "money")
	assert_eq(int(p.hangar[0].har_id), 1, "shadow in slot 0")
	assert_eq(int(p.hangar[1].har_id), 2, "katana untouched")
	assert_eq(int(p.hangar[0].arm_power), 0, "no upgrades on new HAR")
	assert_eq(int(p.arm_power), 0, "active mirror reset")
	var ids: Array = []
	for e: Dictionary in p.hangar:
		ids.append(int(e.har_id))
	assert_eq(ids.has(0), false, "jaguar gone")


func test_inactive_har_trade_keeps_active() -> void:
	var p: Dictionary = _pilot(0, 100000)
	HarEconomy.buy_har(p, 2)
	p.arm_power = 2
	assert_eq(HarEconomy.trade_in(p, 1, 3), 1, "trade katana")
	assert_eq(int(p.har_id), 0, "jaguar still active")
	assert_eq(int(p.arm_power), 2, "active upgrades kept")
	assert_eq(int(p.hangar[1].har_id), 3, "new HAR in slot 1")


func test_blocked_when_too_poor_or_bad_index() -> void:
	var p: Dictionary = _pilot(0, 18999)
	# Nova 75000 - 17000 = 58000 > money
	assert_eq(HarEconomy.can_trade_in(p, 0, 10), false, "too poor")
	assert_eq(HarEconomy.trade_in(p, 0, 10), -1, "refused")
	assert_eq(int(p.money), 18999, "money untouched")
	assert_eq(int(p.har_id), 0, "har untouched")
	p.money = 58000
	assert_eq(HarEconomy.can_trade_in(p, 0, 10), true, "exactly affordable")
	assert_eq(HarEconomy.can_trade_in(p, 5, 1), false, "bad index")
	assert_eq(HarEconomy.can_trade_in(p, 0, 99), false, "bad har")
	assert_eq(HarEconomy.price_after_trade_in({"har_id": 0}, 10), 58000, "price after")


func test_save_round_trip() -> void:
	var trns: Array = TournamentRun.list_tournaments()
	if trns.is_empty():
		print("     (skipped: original TRN data not available)")
		return
	var keep: Array = [TournamentRun.chr, TournamentRun.active, TournamentRun.save_dir]
	var dir: String = "user://test_saves_trade_in/"
	TournamentRun.save_dir = dir
	TournamentRun.settings_path = "user://test_trade_in.cfg"
	TournamentRun.start_tournament(TournamentRun.new_pilot("TEST TRADE", 1, 1), trns[0])
	var p: Dictionary = TournamentRun.pilot()
	p.money = 100000
	HarEconomy.ensure_hangar(p)
	HarEconomy.buy_har(p, 4)
	var left: int = int(p.money) + HarEconomy.trade_in_value(p.hangar[0]) - HarEconomy.HAR_PRICES[10]
	assert_eq(HarEconomy.trade_in(p, 0, 10), 0, "trade jaguar for nova")
	assert_eq(int(p.money), left, "money")
	TournamentRun.save()
	var path: String = dir + "TEST_TRADE.json"
	TournamentRun.chr = {}
	TournamentRun.active = false
	TournamentRun.load_chr(TournamentRun._read(path))
	var q: Dictionary = TournamentRun.pilot()
	assert_eq((q.hangar as Array).size(), 2, "two owned after load")
	assert_eq(int(q.hangar[0].har_id), 10, "nova persisted")
	assert_eq(int(q.hangar[1].har_id), 4, "pyros persisted")
	assert_eq(int(q.har_id), 10, "active nova")
	assert_eq(int(q.money), left, "money persisted")
	var d: DirAccess = DirAccess.open(dir)
	if d != null:
		for fl: String in d.get_files():
			d.remove(fl)
	DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(TournamentRun.settings_path)
	TournamentRun.settings_path = TournamentRun.SETTINGS_PATH
	TournamentRun.chr = keep[0]
	TournamentRun.active = keep[1]
	TournamentRun.save_dir = keep[2]
