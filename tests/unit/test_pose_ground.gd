extends TestBase

const Ground = preload("res://tools/dev/pose_ground.gd")


func test_single_pixel_contact_in_both_facings() -> void:
	for x: int in [1, 2]:
		var img := Image.create_empty(4, 5, false, Image.FORMAT_RGBA8)
		img.set_pixel(0, 1, Color.WHITE)
		img.set_pixel(x, 3, Color.WHITE)
		img.set_pixel(0, 4, Color(1, 1, 1, 0.4))
		assert_eq(Ground.lowest_row(img), 3, "contact column %d" % x)