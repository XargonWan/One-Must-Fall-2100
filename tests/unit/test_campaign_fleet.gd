extends TestBase


func fresh() -> Dictionary:
	var s := {"money": 9000000, "location": "earth", "time": 0, "seed": 42,
		"photo": 0, "travel": {}, "encounter": {}}
	CampaignFleet.init(s)
	return s


func act(s: Dictionary, prefix: String) -> String:
	for row: Dictionary in CampaignFleet.options(s, prefix.get_slice(":", 0)):
		if row.enabled and row.action.begins_with(prefix):
			CampaignFleet.apply(s, row.action)
			return row.action
	assert_true(false, prefix)
	return ""


func test_storage_and_market() -> void:
	var s := fresh()
	assert_eq(s.hars.size(), 1)
	assert_eq(s.hars[0].har_id, 0)
	act(s, "storage:buy")
	var buy := act(s, "market:buy:earth-0-1")
	assert_eq(s.hars[1].location, "earth")
	act(s, "storage:swap")
	assert_eq(s.active, s.hars[1].id)
	s.location = "luna"
	act(s, "ship:bays")
	act(s, "ship:bays")
	CampaignFleet.apply(s, "storage:get:starter")
	assert_eq(s.hars[0].location, "earth")
	s.location = "earth"
	act(s, "storage:get")
	CampaignFleet.apply(s, buy)
	assert_eq(s.hars.size(), 2)
	s.time = 99999
	CampaignFleet.tick(s)
	CampaignFleet.apply(s, buy)
	assert_eq(s.hars.size(), 2)
	var cost: int = s.money
	act(s, "workshop:repair")
	assert_true(s.money < cost)
	s.time += 9999
	CampaignFleet.tick(s)
	assert_eq(s.hars[1].integrity, 100)
	act(s, "market:sell:" + s.hars[1].id)
	assert_eq(s.hars.size(), 1)


func test_jobs_survive_json_once() -> void:
	var s := fresh()
	act(s, "market:kit:arm_power-1")
	var job := act(s, "workshop:install")
	var cash: int = s.money
	CampaignFleet.apply(s, job)
	assert_eq(s.money, cash)
	assert_eq(s.kits.get("arm_power-1", 0), 0)
	s = JSON.parse_string(JSON.stringify(s))
	s.travel = {"destination": "luna"}
	s.time = int(s.hars[0].job.end) - 1
	CampaignFleet.tick(s)
	assert_eq(int(s.hars[0].upgrades.arm_power), 0)
	s.time += 1
	CampaignFleet.tick(s)
	assert_eq(s.hars[0].upgrades.arm_power, 1)
	s.travel = {}
	act(s, "workshop:remove")
	s.time += 500
	CampaignFleet.tick(s)
	CampaignFleet.tick(s)
	assert_eq(s.kits["arm_power-1"], 1)
	assert_eq(s.hars[0].upgrades.arm_power, 0)


func test_debt_and_loot() -> void:
	var s := fresh()
	var action: String = CampaignFleet.options(s, "ship")[0].action
	s.money = -900
	CampaignFleet.apply(s, action)
	assert_eq(s.money, -900)
	s.hars[0].integrity = 0
	act(s, "workshop:emergency")
	assert_true(s.hars[0].integrity > 0 and s.hars[0].integrity < 100)
	s.encounter = {"faction": "pirate"}
	CampaignFleet.loot(s, "pirate")
	CampaignFleet.loot(s, "pirate")
	assert_eq(s.kits.values(), [1])
	s.encounter = {}
	act(s, "market:cash")
	assert_true(s.money > -900)
	s.location = "ganymede"
	for page in ["market", "ship", "storage"]:
		for row: Dictionary in CampaignFleet.options(s, page):
			assert_true(not row.enabled)

func test_equipment_and_standard_fee() -> void:
	var s := fresh()
	s.hars[0].integrity = 50
	s.kits = {"armor-1": 1, "arm_power-2": 1}
	var normal := s.duplicate(true)
	act(s, "ship:workshop")
	var better := s.duplicate(true)
	var budget: int = s.money
	act(s, "workshop:repair")
	act(normal, "workshop:repair")
	assert_true(budget - s.money < 9000000 - normal.money)
	assert_true(s.hars[0].job.end < normal.hars[0].job.end)
	var other := better.duplicate(true)
	other.location = "iolo"
	other.ship.workshop = 0
	act(other, "workshop:install")
	act(better, "workshop:install")
	assert_eq(other.money, better.money)
	assert_true(other.money < budget)
	assert_eq(other.hars[0].job.kit, "armor-1")


func test_no_resale_loop_or_last_sale() -> void:
	var s := fresh()
	act(s, "ship:bays")
	var before: int = s.money
	act(s, "market:buy:earth-0-0")
	act(s, "market:sell:earth-0-0")
	assert_true(s.money < before)
	CampaignFleet.apply(s, "market:sell:starter:earth")
	assert_eq(s.hars.size(), 1)
	before = s.money
	act(s, "market:kit:arm_power-1")
	act(s, "market:cash")
	assert_true(s.money < before)
	assert_true(s.kits.is_empty())
