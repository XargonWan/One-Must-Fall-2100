extends TestBase
## Dev flags --menu-har / --menu-pilot (tools/dev/regen_showcase.sh): Jaguar in Crystal's real colours.


func test_no_flags_means_no_override() -> void:
	assert_eq(MenuHarPreference.dev_override(PackedStringArray(["--no-intro"])).size(), 0, "no flags")


func test_jaguar_crystal_uses_pilot_colours() -> void:
	var o: Dictionary = MenuHarPreference.dev_override(PackedStringArray(["--menu-har=jaguar", "--menu-pilot=crystal"]))
	var info: Array = MatchSetup.pilot_info(MatchSetup.PILOT_CRYSTAL)
	assert_eq(int(o.har_id), 0, "jaguar id")
	assert_eq(o.colors, [info[3], info[4], info[5]], "crystal colours")


func test_numeric_ids() -> void:
	var o: Dictionary = MenuHarPreference.dev_override(PackedStringArray(["--menu-har=10", "--menu-pilot=1"]))
	assert_eq(int(o.har_id), 10, "nova id")
	assert_eq(o.colors, [10, 15, 7], "steffan colours")
