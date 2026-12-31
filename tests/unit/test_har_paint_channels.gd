extends TestBase
## Every HAR model carries all three paint channels (the recolour shader maps R/G/B of the vertex colour to the
## primary/secondary/tertiary ramps), each on a visible amount of geometry. Headless there is no renderer, so this
## counts vertices per channel in the GLB; the pixel version is tools/dev/har_chan_render.gd (red/green/blue ramps,
## prints CHANPX per channel; reviewed in docs/design/HAR_MATERIALS.md).

const HARS: Array = ["jaguar", "shadow", "thorn", "pyros", "electra", "katana", "shredder", "flail", "gargoyle", "nova", "chronos"]
const MIN_VERTS: int = 50


func _count(node: Node, n: Dictionary) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for s: int in mesh.get_surface_count():
			var arr: Array = mesh.surface_get_arrays(s)
			var cols: Variant = arr[Mesh.ARRAY_COLOR]
			if cols == null:
				continue
			for c: Color in (cols as PackedColorArray):
				var ch: String = HarMaterials.channel_of(c)
				if n.has(ch):
					n[ch] += 1
	for k: Node in node.get_children():
		_count(k, n)


func test_every_har_has_all_three_paint_channels() -> void:
	for har: String in HARS:
		var res: Resource = load("res://assets/hars/%s/models/%s.glb" % [har, har])
		assert_eq(res is PackedScene, true, "%s glb loads" % har)
		if not (res is PackedScene):
			continue
		var root: Node = (res as PackedScene).instantiate()
		var n: Dictionary = {"P": 0, "S": 0, "T": 0}
		_count(root, n)
		root.free()
		for ch: String in n:
			assert_eq(int(n[ch]) >= MIN_VERTS, true, "%s paint channel %s has %d vertices (>= %d)" % [har, ch, n[ch], MIN_VERTS])


func test_nova_has_fixed_red_and_navy_channels() -> void:
	var res: Resource = load("res://assets/hars/nova/models/nova.glb")
	var root: Node = (res as PackedScene).instantiate()
	var n: Dictionary = {"RED": 0, "NAVY": 0}
	_count(root, n)
	root.free()
	for ch: String in n:
		assert_eq(int(n[ch]) >= MIN_VERTS, true, "nova fixed channel %s has %d vertices (>= %d)" % [ch, n[ch], MIN_VERTS])
