extends TestBase

## Katana repair-bay stage 2 (docs/comparison/KATANA_DETAILS.md): the parts source carries the two dark segmented torso
## bands (BORE slab + alternating T/P ribs) and the flat visor as real geometry, and the torso mesh in the GLB grew with them.

func test_katana_has_band_and_visor_parts() -> void:
	var f: FileAccess = FileAccess.open("res://tools/blender/hars/katana_parts.py", FileAccess.READ)
	assert_true(f != null, "katana_parts.py readable")
	if f == null:
		return
	var txt: String = f.get_as_text()
	for n: String in ["\"yoke\"", "\"chest_plate\"", "abdomen_seg", "\"belt\"", "\"hip_plate\"", "\"visor\""]:
		assert_true(txt.find(n) >= 0, "katana_parts.py defines " + n)
	var g: FileAccess = FileAccess.open("res://assets/hars/katana/models/katana.glb", FileAccess.READ)
	assert_true(g != null and g.get_length() > 210000, "katana.glb rebuilt with the band ribs")
