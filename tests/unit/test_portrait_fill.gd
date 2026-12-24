## PilotPortraits.fill_src: head-box fill crop shared by every portrait frame.
extends TestBase


func _check(tsz: Vector2, frame: Vector2, kind: String) -> void:
	var r: Rect2 = PilotPortraits.fill_src(tsz, frame, kind)
	var kb: Vector2 = PilotPortraits.KIND_BOX[kind]
	var tag: String = "%s %s %s" % [kind, tsz, frame]
	assert_eq(r.position.x >= -0.01 and r.position.y >= -0.01 and r.end.x <= tsz.x + 0.01 and r.end.y <= tsz.y + 0.01, true, "inside texture " + tag)
	assert_eq(absf(r.size.x / r.size.y - frame.x / frame.y) < 0.001, true, "frame aspect kept (fills, no letterbox) " + tag)
	assert_eq(absf(r.get_center().x - tsz.x * 0.5) < 0.01, true, "centred on the head " + tag)
	var head_top: float = kb.y * tsz.y
	var head_bot: float = head_top + kb.x * tsz.y
	assert_eq(r.position.y <= head_top + 0.01, true, "hair top visible " + tag)
	if r.size.y < tsz.y - 0.01 and r.size.x < tsz.x - 0.01:
		assert_eq(r.end.y >= head_bot - 0.01, true, "chin visible " + tag)
		assert_eq(r.size.y < tsz.y, true, "zoomed in (fills the frame) " + tag)


func test_fill_crop() -> void:
	_check(Vector2(256, 224), Vector2(44, 40), "vs") # fight HUD
	_check(Vector2(256, 224), Vector2(170, 148.75), "vs") # VS screen card
	_check(Vector2(256, 224), Vector2(64, 56), "vs") # mechlab photo
	_check(Vector2(320, 240), Vector2(300, 225), "hd") # melee big frame
	_check(Vector2(128, 192), Vector2(80, 120), "cell") # melee grid cell
	_check(Vector2(204, 144), Vector2(51, 36), "thumb")


func test_vs_hud_zoom() -> void:
	# fight HUD frame: same crop as the commit that made HUD portraits fill (head 70% * 1.12 tall)
	var r: Rect2 = PilotPortraits.fill_src(Vector2(256, 224), Vector2(44, 40), "vs")
	assert_eq(absf(r.size.y - 0.70 * 224.0 * 1.12) < 0.01, true, "HUD crop height")
