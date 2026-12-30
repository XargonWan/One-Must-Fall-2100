extends TestBase

## Tournament HARs use the pilots' configured colours in the fight/VS/hangar: for every tournament
## opponent and every player photo the colour indices handed to the HAR renderer equal the pilot's
## own (colour 16 = pilot photo palette, resolved into a 48-shade ramp). docs/design/PAINT_JOB.md


func _scheme(p: Dictionary) -> Array:
	return [int(p.color_1), int(p.color_2), int(p.color_3)]


func test_fight_colours_equal_configured_for_every_pilot_and_opponent() -> void:
	var built: Array = TournamentRun.list_tournaments()
	var keep: Array = [MatchSetup.override_pilots, MatchSetup.configured]
	var checked: int = 0
	for photo: int in 6:
		var pl: Dictionary = TournamentRun.new_pilot("T%d" % photo, photo, 1)
		for t: Dictionary in built:
			for e: Dictionary in t.enemies:
				TournamentRun.setup_duel(pl, e, 1, 0)
				var ops: Array = MatchSetup.override_pilots
				assert_eq(ops[0].colors, _scheme(pl), "own HAR colours (photo %d)" % photo)
				assert_eq(ops[1].colors, _scheme(e), "%s colours in %s" % [e.name, t.title])
				for i: int in 2:
					if (ops[i].ramp as PackedColorArray).size() > 0:
						assert_eq(ops[i].ramp.size(), 48, "ramp is 48 shades")
				checked += 1
	if not built.is_empty():
		assert_eq(checked > 0, true, "checked fights")
	MatchSetup.override_pilots = keep[0]
	MatchSetup.configured = keep[1]


func test_photo_palette_reaches_the_sprite_palette() -> void:
	var alt: PackedColorArray = SpriteCache.load_altpal()
	if alt.size() != 256:
		return
	var ramp: PackedColorArray = PackedColorArray()
	ramp.resize(48)
	for i: int in 48:
		ramp[i] = Color8(i * 5, 3, 200)
	var sc: SpriteCache = SpriteCache.new()
	sc.setup(PackedColorArray(), alt, [[16, 16, 16], [1, 2, 3]], [ramp, PackedColorArray()])
	for i: int in range(1, 48):
		assert_eq(sc.base_palette[i], ramp[i], "player 0 range %d is the photo ramp, not ALTPALS row 0" % i)
	assert_eq(sc.base_palette[48 + 32 + 3], alt[1 * 16 + 3], "player 1 unaffected")
