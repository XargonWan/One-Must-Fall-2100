extends TestBase


func test_intro_pages_and_speakers() -> void:
	var pages: Array = StoryPlayer.load_story("campaign").pages
	assert_eq(pages.size(), 33)
	for p: Dictionary in pages:
		assert_eq(p.image, "res://assets/ui/story/N%02d.webp" % p.scene)
		if p.scene == 3 or (p.scene == 1 and p != pages[3]):
			assert_eq(p.speaker, "")
			assert_eq(p.portrait, "")
		else:
			assert_true(not p.speaker.is_empty())
			assert_true(ResourceLoader.exists("res://assets/pilots/portraits/%s_vs.png" % p.portrait))


func test_cheshire_transmission() -> void:
	var pages: Array = StoryPlayer.load_story("cheshire").pages
	assert_true(pages.size() >= 4)
	for line in pages:
		assert_true(line.speaker in ["Cheshire", "Lynn"])
		assert_true(ResourceLoader.exists("res://assets/pilots/portraits/%s_vs.png" % line.portrait))


func test_campaign_profile_roundtrip() -> void:
	var old: Dictionary = CampaignRun.s
	var dir: String = CampaignRun.save_dir
	var scratch: String = "user://test_campaign_%d/" % Time.get_ticks_usec()
	CampaignRun.save_dir = scratch
	var tournament: String = TournamentRun.save_dir
	assert_true(CampaignRun.create("TEST PILOT", 5))
	assert_true(not CampaignRun.s.has("fuel"))
	assert_true(not CampaignRun.create("TEST PILOT", 0))
	# Ignore interrupted writes and future versions without touching either file.
	var future: FileAccess = FileAccess.open(scratch + "future.json", FileAccess.WRITE)
	future.store_string(JSON.stringify({"version": CampaignRun.VERSION + 1, "state": CampaignRun.s}))
	future.close()
	var partial: FileAccess = FileAccess.open(scratch + "partial.json", FileAccess.WRITE)
	partial.store_string("{")
	partial.close()
	var first: Array = CampaignRun.list_saves()
	assert_eq(first.size(), 1)
	if not first.is_empty():
		assert_eq(first[0].intro, false)
		assert_eq(first[0].photo, 5)
		assert_eq(first[0].hars.size(), 1)
		assert_eq(first[0].hars[0].har_id, 0)
		CampaignRun.s.money = -150
		CampaignRun.s.travel = {"elapsed": 7, "ratio": 0.125}
		CampaignRun.s.encounter = {"name": "Test"}
		CampaignRun.s.hars[0].job = {"end": 500}
		assert_true(CampaignRun.complete_intro())
		assert_true(not CampaignRun.list_saves()[0].get("cheshire_done", false))
		CampaignRun.s.cheshire_done = true
		assert_true(CampaignRun.save())
		var loaded: Dictionary = CampaignRun.list_saves()[0]
		assert_true(loaded.intro)
		assert_true(loaded.cheshire_done)
		assert_eq(loaded.money, -150)
		assert_eq(loaded.travel.ratio, 0.125)
		assert_eq(typeof(loaded.travel.elapsed), TYPE_INT)
		assert_eq(loaded.encounter.name, "Test")
		assert_eq(loaded.hars[0].job.end, 500)
		assert_eq(loaded.seed, first[0].seed)
		assert_true(not CampaignRun.delete_profile(first[0]))
		assert_true(CampaignRun.create("OTHER", 0))
		assert_eq(CampaignRun.list_saves()[0].name, "OTHER")
		CampaignRun.s = loaded
		assert_true(CampaignRun.save())
		assert_eq(CampaignRun.list_saves()[0].name, "TEST PILOT")
		CampaignRun.s = CampaignRun.list_saves()[1]
		assert_true(CampaignRun.delete_profile(loaded))
		assert_true(not CampaignRun.delete_profile(loaded))
		assert_eq(CampaignRun.list_saves().size(), 1)
		assert_eq(CampaignRun.s.name, "OTHER")
		assert_true(CampaignRun.delete_profile(CampaignRun.list_saves()[0]))
		assert_true(CampaignRun.s.is_empty())
	assert_eq(TournamentRun.save_dir, tournament)
	CampaignRun.s = old
	CampaignRun.save_dir = dir
	for file: String in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch + file)
	DirAccess.remove_absolute(scratch)
