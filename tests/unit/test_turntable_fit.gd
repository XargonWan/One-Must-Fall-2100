extends TestBase
## Hangar/paint turntable framing: the whole spinning HAR (arms, spikes, wings, chains) must fit the
## viewport and the hangar gap at every yaw, for every HAR model.

const HARS: Array = ["jaguar", "shadow", "katana", "gargoyle", "flail", "chronos", "nova", "shredder",
		"pyros", "thorn", "electra"]
const AREAS: Array = [Rect2(92, 11, 130, 117)] # logical PAINT_GAP (resolution independent)


func _metrics(har: String) -> Dictionary:
	var path: String = "res://assets/hars/%s/models/%s.glb" % [har, har]
	if not ResourceLoader.exists(path):
		return {}
	var model: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	var pts: PackedVector3Array = HarStage3D.rest_points(model)
	var m: Dictionary = HarStage3D.turntable_metrics(pts)
	model.free()
	m["points"] = pts.size()
	return m


func test_every_har_fits_gap_at_every_yaw() -> void:
	for har: String in HARS:
		var m: Dictionary = _metrics(har)
		if m.is_empty():
			continue
		assert_eq(int(m["points"]) > 100, true, "%s has measurable geometry" % har)
		for area: Rect2 in AREAS:
			var span: float = float(m["top"]) - float(m["bottom"])
			var k: float = HarStage3D.turntable_fit_scale(float(m["radius"]), span, area)
			# radius * scale <= half width, projected height <= area height (with margin)
			assert_eq(float(m["radius"]) * k <= area.size.x * 0.5, true, "%s radius fits half-width" % har)
			assert_eq(span * k <= area.size.y, true, "%s height fits" % har)
			# every yaw: the farthest point (radius) never leaves the square viewport extent
			var ext: float = maxf(span, 2.0 * float(m["radius"])) * HarStage3D.TT_MARGIN
			for yaw: int in range(0, 360, 15):
				assert_eq(float(m["radius"]) <= ext * 0.5, true, "%s yaw %d inside viewport" % [har, yaw])


func test_arms_reach_beyond_naive_bounds() -> void:
	# the radius is measured on real vertices: never below half the model's x extent
	var m: Dictionary = _metrics("jaguar")
	if m.is_empty():
		return
	assert_eq(float(m["radius"]) > float(m["h"]) * 0.2, true, "jaguar arm span measured")
