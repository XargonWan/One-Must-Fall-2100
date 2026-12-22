## SOUNDS.DAT / ENGLISH.DAT parsing and upstream audio maths. Data-dependent parts skip
## when the original files are absent (CI).
extends TestBase


func test_pitched_samplerate_matches_upstream() -> void:
	assert_eq(SoundBank.pitched_samplerate(8000, 0), 8000, "no pitch")
	assert_eq(SoundBank.pitched_samplerate(8000, 10), 8000 + 8000 * 30 / 100, "up")
	assert_eq(SoundBank.pitched_samplerate(8000, -10), 8000 - 8000 * 20 / 100, "down")
	assert_eq(SoundBank.pitched_samplerate(8000, -50), 8000 - 8000 * 40 / 100, "clamped -20")


func test_pan_gains_match_sdl_backend() -> void:
	assert_eq(SoundBank.pan_gains(0), Vector2(1, 1), "centre")
	assert_eq(SoundBank.pan_gains(100), Vector2(0, 1), "right")
	assert_eq(SoundBank.pan_gains(-100), Vector2(1, 0), "left")


func test_sounds_dat() -> void:
	var p: String = OriginalData.find("SOUNDS.DAT")
	if p.is_empty():
		print("     (skipped: SOUNDS.DAT not available)")
		return
	var sb: SoundBank = SoundBank.load_path(p)
	assert_eq(sb != null, true, "parsed")
	assert_eq(sb.has_sound(19) and sb.has_sound(20), true, "menu sounds 19/20")
	assert_eq(sb.get_freq(3), 8000, "freq key -> 8000 Hz")
	assert_eq(sb.get_data(19).size() > 0, true, "data")


func test_sim_sound_events_reference_existing_samples() -> void:
	var p: String = OriginalData.find("SOUNDS.DAT")
	if p.is_empty() or OriginalData.load_af(0) == null:
		return
	var sb: SoundBank = SoundBank.load_path(p)
	var pil: Dictionary = {"power": 10, "agility": 10, "endurance_level": 10}
	var sim: MatchSim = MatchSim.new([OriginalData.load_af(3), OriginalData.load_af(4)], [3, 4], [pil, pil], 3)
	var ais: Array = [AiController.new(0, 4, 1, 1), AiController.new(1, 4, 2, 2)]
	ais[0].attach(sim)
	ais[1].attach(sim)
	var c: Array = [InputController.new(), InputController.new()]
	var n: int = 0
	var missing: int = 0
	for t: int in 1500:
		sim.events.clear()
		sim.step([ais[0].poll(sim), ais[1].poll(sim)])
		for e: Dictionary in sim.events:
			if e.type == "sound":
				n += 1
				# id -1 (empty sound-table slot) is dropped by sound_tracker_play as upstream
				if e.id >= 0 and not sb.has_sound(e.id):
					missing += 1
					print("     missing sound id ", e.id)
				assert_eq(e.volume >= 0 and e.volume <= 127 and e.pan >= -100 and e.pan <= 100, true, "opts range")
	assert_eq(n > 0, true, "sound events emitted")
	assert_eq(missing, 0, "all sound ids exist")


func test_english_dat_strings() -> void:
	if OriginalData.find("ENGLISH.DAT").is_empty():
		return
	assert_eq(OmfLanguage.get_text(20).strip_edges(), "Crystal", "pilot name 20")
	assert_eq(OmfLanguage.get_text(186).strip_edges(), "CHOOSE YOUR ROBOT", "title 186")
	assert_eq(OmfLanguage.get_text(56).strip_edges(), "Stadium", "arena 0 name")


func test_match_setup_pilots() -> void:
	MatchSetup.pilot_ids = [0, 4]
	MatchSetup.reset_stats()
	var p: Dictionary = MatchSetup.pilot(1)
	assert_eq([p.power, p.agility, p.endurance_level, p.colors], [20, 1, 8, [4, 7, 14]], "Shirro (pilots.c)")
	MatchSetup.pilot_ids = [0, 1]
