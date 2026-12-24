## Story slideshow data (StoryPlayer.load_story / resolve_pages): prologue JSON pagination,
## image fallback to the previous scene's art, mixed-case prose.
extends TestBase

const StoryPlayerScript = preload("res://scenes/ui/story_player.gd")


func test_prologue_loads() -> void:
	var d: Dictionary = StoryPlayerScript.load_story("prologue")
	var pages: Array = d.pages
	assert_eq(pages.size(), 88, "88 textboxes in the owner's storyboard")
	assert_eq(pages[0].text.begins_with("Long before giant machines"), true, "first page text")
	assert_eq(pages[0].image != "", true, "scene 1 has art")
	for p: Dictionary in pages:
		if p.text.length() > 24: # the closing title card is uppercase by design
			assert_eq(p.text != p.text.to_upper(), true, "prose keeps mixed case: " + p.text.left(30))


func test_missing_story_is_empty() -> void:
	assert_eq(StoryPlayerScript.load_story("no_such_story").pages.size(), 0, "missing story -> no pages")


func test_image_fallback() -> void:
	var img: String = "res://assets/ui/story/prologue_01.webp"
	var raw: Array = [
		{"text": "A", "image": img},
		{"text": "B", "image": ""},
		{"text": "", "image": img},
		{"text": "C", "image": "res://missing.webp"},
	]
	var out: Array = StoryPlayerScript.resolve_pages(raw)
	assert_eq(out.size(), 3, "empty text pages dropped")
	assert_eq(out[1].image, img, "no image -> previous image")
	assert_eq(out[2].image, img, "missing file -> previous image")
	assert_eq(StoryPlayerScript.resolve_pages([{"text": "X", "image": ""}])[0].image, "", "no art at all -> holo backdrop")
