extends TestBase
## Tournament selection tabs: equal-width tabs fully on screen, the content panel starts at the
## tab bar's bottom edge, art and details inside the panel and not overlapping, all aspects.

const SIZES: Array[Vector2] = [Vector2(2400, 1080), Vector2(1920, 1080), Vector2(1280, 800), Vector2(1024, 768)]


func test_layout_all_aspects() -> void:
	for sz: Vector2 in SIZES:
		for n: int in [1, 6, 7]:
			var u: float = minf((sz.x - 20.0) / 320.0, (sz.y - 20.0) / 200.0)
			var area: Rect2 = Rect2(8, 8, sz.x - 16, 129.0 * u)
			var L: Dictionary = TrnTabs.layout(area, n, u)
			var screen: Rect2 = Rect2(Vector2.ZERO, sz)
			var tabs: Array = L.tabs
			assert_eq(tabs.size(), n, "tab count %s" % sz)
			for i: int in n:
				var r: Rect2 = tabs[i]
				assert_true(screen.encloses(r), "tab %d on screen %s n=%d" % [i, sz, n])
				assert_true(absf(r.size.x - (tabs[0] as Rect2).size.x) < 0.5, "equal widths %s" % sz)
				if i > 0:
					assert_true(r.position.x >= (tabs[i - 1] as Rect2).end.x, "tabs do not overlap %s" % sz)
			var panel: Rect2 = L.panel
			assert_true(absf(panel.position.y - (tabs[0] as Rect2).end.y) < 0.5, "panel starts at tab bottom %s" % sz)
			assert_true(screen.encloses(panel), "panel on screen %s" % sz)
			var art: Rect2 = L.art
			var det: Rect2 = L.det
			assert_true(panel.encloses(art) and panel.encloses(det), "content inside panel %s" % sz)
			assert_true(art.position.y - (tabs[0] as Rect2).end.y >= 12.0, "12 px gap tabs -> art %s" % sz)
			assert_true(art.end.x < det.position.x, "art and details side by side %s" % sz)
			assert_true((L.rows as Rect2).end.y <= (L.btn as Rect2).position.y and (L.desc as Rect2).end.y <= (L.rows as Rect2).position.y, "details stack %s" % sz)


func test_short_names() -> void:
	assert_eq(TrnTabs.short_name("Katushai Challenge"), "KATUSHAI", "short")
	assert_eq(TrnTabs.short_name("World Championship"), "WORLD CHAMP.", "short")
	assert_eq(TrnTabs.short_name("Custom Cup"), "CUSTOM CUP", "fallback")
