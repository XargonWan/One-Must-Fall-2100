extends TestBase
## VS screen HD layout: robots close to the centre facing each other, portraits on the outer
## sides, one centred dialogue column, FIGHT below VS, at 20:9 / 16:9 / 16:10 / 4:3.

const SIZES: Array[Vector2] = [Vector2(2400, 1080), Vector2(1920, 1080), Vector2(1280, 800), Vector2(1024, 768)]


func test_layout_all_aspects() -> void:
	for sz: Vector2 in SIZES:
		var s: float = HoloUi.scale(sz)
		var L: Dictionary = VsLayout.hd_layout(sz, s)
		var r0: Rect2 = L.robot[0]
		var r1: Rect2 = L.robot[1]
		var c0: float = r0.get_center().x / sz.x
		var c1: float = r1.get_center().x / sz.x
		assert_true(c0 >= 0.25 and c0 <= 0.45, "player robot x %s" % sz)
		assert_true(c1 >= 0.55 and c1 <= 0.75, "opponent robot x %s" % sz)
		assert_true(absf((1.0 - c1) - c0) < 0.001, "mirrored %s" % sz)
		assert_true(Rect2(Vector2.ZERO, sz).encloses(r0) and Rect2(Vector2.ZERO, sz).encloses(r1), "robots on screen %s" % sz)
		assert_true(r0.end.x <= sz.x * 0.5 + 1.0 and r1.position.x >= sz.x * 0.5 - 1.0, "robots do not cross the centre %s" % sz)
		var pr0: Rect2 = L.portrait[0]
		var pr1: Rect2 = L.portrait[1]
		assert_true(pr0.end.x < c0 * sz.x and pr1.position.x > c1 * sz.x, "portraits on the outer sides %s" % sz)
		var fb: Rect2 = L.fight
		assert_true(fb.position.y > L.vs_y, "FIGHT below VS %s" % sz)
		assert_true(absf(fb.get_center().x - sz.x * 0.5) < 1.0, "FIGHT centred %s" % sz)
		var d: Rect2 = L.dialog
		assert_true(d.size.x <= sz.x * 0.55, "dialogue column <= ~50%% width %s" % sz)
		assert_true(absf(d.get_center().x - sz.x * 0.5) < 1.0, "dialogue centred %s" % sz)
		assert_true(d.end.y <= sz.y, "dialogue on screen %s" % sz)
