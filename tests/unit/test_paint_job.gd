extends TestBase

## OMF:2100 PAINT JOB (PaintJob): colour states, unlock on defeat, buying, applying, presets,
## save migration and JSON round-trip. Pure dictionaries, no save files.

func _pilot(money: int = 1000) -> Dictionary:
	var p: Dictionary = TrnFormats.new_pilot()
	p.money = money
	p.color_1 = 16
	p.color_2 = 16
	p.color_3 = 16
	PaintJob.ensure(p)
	return p


func _sig_of(owner: String) -> int:
	for s: Dictionary in PaintJob.data().signature:
		if owner in (s.owners as Array):
			return int(s.id)
	return -1


func test_base_and_own_colours_owned_from_start() -> void:
	var p: Dictionary = _pilot()
	for id: int in 17:
		assert_eq(PaintJob.state(p, id), PaintJob.OWNED, "base/photo colour %d owned" % id)
	assert_eq(PaintJob.visible_ids(p).size(), 17, "only base + own colours visible")
	assert_eq(PaintJob.locked_count(p) > 0, true, "signature colours hidden")


func test_signature_unlocks_on_defeat_then_must_be_bought() -> void:
	var p: Dictionary = _pilot(1000)
	var ice: int = _sig_of("ICEMAN")
	assert_eq(ice > 16, true, "ICEMAN has a signature colour")
	assert_eq(PaintJob.state(p, ice), PaintJob.LOCKED, "locked before the fight")
	assert_eq(PaintJob.apply(p, 0, ice), false, "locked colour cannot be applied")
	assert_eq(PaintJob.unlock_for_defeat(p, "Jack").has(ice), false, "other owner does not unlock it")
	assert_eq(PaintJob.unlock_for_defeat(p, "iceman"), [ice], "defeat unlocks (case-insensitive)")
	assert_eq(PaintJob.state(p, ice), PaintJob.FOR_SALE, "unlocked = for sale")
	assert_eq(PaintJob.unlock_for_defeat(p, "ICEMAN"), [], "second defeat unlocks nothing new")
	assert_eq(PaintJob.apply(p, 0, ice), false, "unbought colour cannot be applied")
	assert_eq(PaintJob.visible_ids(p).has(ice), true, "for-sale colour is shown")
	var price: int = PaintJob.price(ice)
	assert_eq(PaintJob.buy(p, ice), true, "buy")
	assert_eq(int(p.money), 1000 - price, "paid the price")
	assert_eq(PaintJob.state(p, ice), PaintJob.OWNED, "owned after buying")
	assert_eq(PaintJob.buy(p, ice), false, "bought only once")
	assert_eq(PaintJob.apply(p, 1, ice), true, "apply")
	assert_eq(int(p.color_2), ice, "secondary = color_2")


func test_buy_needs_money() -> void:
	var p: Dictionary = _pilot(0)
	var id: int = _sig_of("Ian Tavares")
	PaintJob.unlock_for_defeat(p, "Ian Tavares")
	assert_eq(PaintJob.buy(p, id), false, "no money")
	assert_eq(PaintJob.state(p, id), PaintJob.FOR_SALE, "still for sale")


func test_presets_round_trip_through_json() -> void:
	var p: Dictionary = _pilot()
	PaintJob.apply(p, 0, 3)
	PaintJob.apply(p, 1, 7)
	PaintJob.apply(p, 2, 16)
	PaintJob.save_preset(p, 5)
	assert_eq(PaintJob.save_preset(p, 0), false, "locked slot cannot be saved")
	var q: Dictionary = JSON.parse_string(JSON.stringify(p))
	PaintJob.ensure(q)
	assert_eq((q.paint_presets as Array).size(), PaintJob.PRESET_SLOTS, "9 slots")
	assert_eq(q.paint_presets[1], null, "empty slot")
	PaintJob.apply(q, 0, 1)
	assert_eq(PaintJob.load_preset(q, 5), true, "load")
	assert_eq(PaintJob.colors(q), [3, 7, 16], "colours restored as ints")
	assert_eq(PaintJob.load_preset(q, 1), false, "empty slot loads nothing")
	PaintJob.delete_preset(q, 5)
	assert_eq(q.paint_presets[5], null, "deleted")


func test_preset_with_unowned_colour_skips_it() -> void:
	var p: Dictionary = _pilot()
	p.paint_presets[1] = {"name": "X", "colors": [_sig_of("Angel"), 4, 5]}
	PaintJob.load_preset(p, 1)
	assert_eq(PaintJob.colors(p), [16, 4, 5], "locked colour not applied")


func test_old_save_migration() -> void:
	var p: Dictionary = TrnFormats.new_pilot()
	p.erase("paint_unlocked")
	p.paint_owned = [20.0, 20.0]
	PaintJob.ensure(p)
	assert_eq(p.paint_unlocked, [], "unlocked set added")
	assert_eq(p.paint_owned, [20], "ints, deduped")
	assert_eq((p.paint_presets as Array).size(), PaintJob.PRESET_SLOTS, "slots added")


func test_signature_ramp_and_fight_colours() -> void:
	var id: int = _sig_of("Raven")
	var r: PackedColorArray = PaintJob.ramp(id, 2, PackedColorArray())
	assert_eq(r.size(), 16, "16 shades")
	assert_eq(r[15].get_luminance() > r[0].get_luminance(), true, "dark -> light")
	var p: Dictionary = _pilot()
	p.color_1 = id
	assert_eq(int(TournamentRun.sim_pilot(p).colors[0]), id, "signature id reaches the fight")
	assert_eq(int(TournamentRun.sim_pilot(p).colors[1]), 16, "16 (photo palette) passes through")
	var sc: SpriteCache = SpriteCache.new()
	var alt: PackedColorArray = PackedColorArray()
	alt.resize(256)
	sc.setup(PackedColorArray(), alt, [[id, 0, 0], [0, 0, 0]])
	assert_eq(sc.base_palette[2 * 16 + 15], r[15], "SpriteCache paints the primary range")
	for s: Dictionary in PaintJob.data().signature:
		assert_eq(int(s.price) > 0 and (s.owners as Array).size() > 0, true, "%s has owner + price" % s.name)


func test_preset_preview_is_non_destructive() -> void:
	var p: Dictionary = _pilot(1000)
	var ang: int = _sig_of("Angel")
	p.paint_presets[1] = {"name": "A", "colors": [3, 7, 9]}
	p.paint_presets[2] = {"name": "B", "colors": [ang, 4, 5]}
	var before: String = JSON.stringify(p)
	var a: Dictionary = PaintJob.preset_preview(p, 1)
	assert_eq(a.colors, [3, 7, 9], "preview returns the preset colours")
	assert_eq(a.blocked, [], "owned preset has no blocked colours")
	var b: Dictionary = PaintJob.preset_preview(p, 2)
	assert_eq(b.colors, [ang, 4, 5], "locked preset still previews its colours")
	assert_eq(b.blocked, [ang], "locked colour reported")
	assert_eq(PaintJob.preset_preview(p, 3).colors, [], "empty slot previews nothing")
	assert_eq(JSON.stringify(p), before, "hover leaves pilot untouched (colours, money, unlocks)")
	assert_eq(PaintJob.colors(p), [16, 16, 16], "applied scheme unchanged after hover/cancel")
	PaintJob.unlock_for_defeat(p, "Angel")
	before = JSON.stringify(p)
	assert_eq(PaintJob.preset_preview(p, 2).cost, PaintJob.price(ang), "for-sale colour shows its price")
	assert_eq(JSON.stringify(p), before, "price preview spends nothing")
