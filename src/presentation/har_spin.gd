class_name HarSpin
extends SkeletonModifier3D
## Presentation-only spin for HAR parts on `x_*_spin` bones (Chronos' chest crystal): every frame, after the
## pose library has set the skeleton, the bone is reset to its rest transform under its parent and turned about
## its own axis (vertical in the T-pose) by wall time, so it spins in every animation, menu and screen. Poses
## never store it. Attach once per loaded model with `HarSpin.attach(skeleton)`.

const SPEED := 0.9  # rad/s, slow

var _bones: PackedInt32Array = PackedInt32Array()


static func attach(sk: Skeleton3D) -> void:
	if sk == null:
		return
	var ids := PackedInt32Array()
	for bi: int in sk.get_bone_count():
		if sk.get_bone_name(bi).ends_with("_spin"):
			ids.append(bi)
	if ids.is_empty():
		return
	for c: Node in sk.get_children():
		if c is HarSpin:
			return
	var m := HarSpin.new()
	m._bones = ids
	sk.add_child(m)


func _process_modification() -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null:
		return
	var a: float = fmod(Time.get_ticks_msec() * 0.001 * SPEED, TAU)
	for bi: int in _bones:
		var r: Transform3D = sk.get_bone_rest(bi)
		sk.set_bone_pose(bi, Transform3D(r.basis * Basis(Vector3.UP, a), r.origin))
