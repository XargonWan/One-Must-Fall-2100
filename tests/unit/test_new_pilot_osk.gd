extends TestBase
## Tournament NEW PILOT order (character before name) and on-screen keyboard policy/navigation.

func test_step_order_character_before_name() -> void:
	assert_eq(NewPilotFlow.first(), NewPilotFlow.PHOTO, "first step is the character")
	assert_eq(NewPilotFlow.next(NewPilotFlow.PHOTO), NewPilotFlow.NAME, "name after character")
	assert_eq(NewPilotFlow.next(NewPilotFlow.NAME), NewPilotFlow.DIFFICULTY, "difficulty after name")
	assert_eq(NewPilotFlow.next(NewPilotFlow.DIFFICULTY), NewPilotFlow.TOURNAMENT, "tournament after difficulty")
	assert_eq(NewPilotFlow.next(NewPilotFlow.TOURNAMENT), NewPilotFlow.DONE, "done after tournament")


func test_back_navigation() -> void:
	assert_eq(NewPilotFlow.back(NewPilotFlow.NAME), NewPilotFlow.PHOTO, "ESC from name -> character")
	assert_eq(NewPilotFlow.back(NewPilotFlow.PHOTO), NewPilotFlow.EXIT, "ESC from character -> main menu")
	assert_eq(NewPilotFlow.back(NewPilotFlow.DIFFICULTY), NewPilotFlow.NAME, "ESC from difficulty -> name")


func test_name_rules() -> void:
	var r: Dictionary = NewPilotFlow.apply_key("AB", "c")
	assert_eq(r.name, "ABC", "upper-cased")
	assert_eq(NewPilotFlow.apply_key("AB", "!").name, "AB", "symbols rejected")
	assert_eq(NewPilotFlow.apply_key("AB", "SPACE").name, "AB ", "space")
	assert_eq(NewPilotFlow.apply_key("AB", "BACK").name, "A", "backspace")
	assert_eq(NewPilotFlow.apply_key("", "BACK").name, "", "backspace on empty")
	assert_true(not NewPilotFlow.apply_key("", "OK").confirm, "empty name cannot be confirmed")
	assert_true(not NewPilotFlow.apply_key("  ", "OK").confirm, "blank name cannot be confirmed")
	assert_true(NewPilotFlow.apply_key("X", "OK").confirm, "name confirms")
	var full: String = "A".repeat(NewPilotFlow.MAX_NAME)
	assert_eq(NewPilotFlow.apply_key(full, "B").name, full, "max length")


func test_needs_osk() -> void:
	var none: Dictionary = {"android": false, "steam_deck": false}
	assert_true(HoloOsk.needs_osk({"android": true, "steam_deck": false}, true, false, false), "android")
	assert_true(HoloOsk.needs_osk({"android": false, "steam_deck": true}, true, false, true), "steam deck")
	assert_true(HoloOsk.needs_osk({"android": true, "steam_deck": false}, true, true, false), "android even with keyboard")
	assert_true(not HoloOsk.needs_osk(none, false, true, false), "desktop with keyboard")
	assert_true(not HoloOsk.needs_osk(none, true, true, false), "touch laptop with keyboard")
	assert_true(HoloOsk.needs_osk(none, true, false, false), "touch, no keyboard")
	assert_true(HoloOsk.needs_osk(none, false, false, true), "gamepad only")
	assert_true(not HoloOsk.needs_osk(none, false, false, false), "nothing connected: keep desktop default")


func test_osk_mode_and_native() -> void:
	var none: Dictionary = {"android": false, "steam_deck": false}
	assert_eq(HoloOsk.parse_mode("ON"), HoloOsk.MODE_ON, "parse on")
	assert_eq(HoloOsk.parse_mode("zzz"), -1, "parse bad")
	assert_true(HoloOsk.should_show(HoloOsk.MODE_ON, none, false, true, false), "forced on")
	assert_true(not HoloOsk.should_show(HoloOsk.MODE_OFF, {"android": true, "steam_deck": false}, true, false, false), "forced off")
	assert_true(HoloOsk.use_native({"android": true, "steam_deck": false}, true), "android native first")
	assert_true(not HoloOsk.use_native({"android": true, "steam_deck": false}, false), "android without native")
	assert_true(not HoloOsk.use_native({"android": false, "steam_deck": true}, true), "deck uses holo")
	assert_true(HoloOsk.is_steam_deck("1", "", ""), "env SteamDeck")
	assert_true(HoloOsk.is_steam_deck("", "", "NAME=\"SteamOS\"\nID=steamos"), "os-release")
	assert_true(not HoloOsk.is_steam_deck("", "", "ID=fedora"), "fedora")


func test_navigation_and_pad() -> void:
	var c: Vector2i = Vector2i(0, 1)
	assert_eq(HoloOsk.key_at(c), "Q", "start on Q")
	assert_eq(HoloOsk.key_at(HoloOsk.move(c, Vector2i(1, 0))), "W", "right")
	assert_eq(HoloOsk.key_at(HoloOsk.move(c, Vector2i(-1, 0))), "P", "left wraps")
	assert_eq(HoloOsk.key_at(HoloOsk.move(c, Vector2i(0, -1))), "1", "up")
	for r: int in HoloOsk.ROWS.size():
		for x: int in (HoloOsk.ROWS[r] as Array).size():
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = HoloOsk.move(Vector2i(x, r), d)
				assert_true(n.y >= 0 and n.y < HoloOsk.ROWS.size() and n.x >= 0 and n.x < (HoloOsk.ROWS[n.y] as Array).size(), "move stays on grid")
	assert_eq(HoloOsk.pad_key(JOY_BUTTON_A, c), "Q", "A types")
	assert_eq(HoloOsk.pad_key(JOY_BUTTON_B, c), "BACK", "B backspace")
	assert_eq(HoloOsk.pad_key(JOY_BUTTON_START, c), "OK", "Start confirms")
	assert_eq(HoloOsk.pad_key(JOY_BUTTON_Y, c), "", "unmapped")


func test_layout_fits_area() -> void:
	var area: Rect2 = Rect2(100, 400, 1000, 360)
	var keys: Array = HoloOsk.layout(area)
	var n: int = 0
	for r: Array in HoloOsk.ROWS:
		n += r.size()
	assert_eq(keys.size(), n, "every key has a rect")
	for k: Array in keys:
		assert_true(area.grow(1.0).encloses(k[0]), "key %s inside area" % k[1])
