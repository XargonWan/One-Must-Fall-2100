## Hit-point vs sprite-pixel intersection.
## Logical port of OpenOMF src/game/protos/intersect.c (MIT, Copyright (C) OpenOMF Project).
class_name Intersect
extends RefCounted


## Returns [x, y] of the hit (arena coordinates) or [] when no hit pixel of `obj`
## lands on a non-transparent pixel of `target`. is_har: only indices < 96 count.
static func hitpoint(obj: SimObject, target: SimObject, is_har: bool) -> Array:
	if obj.cur_sprite_id < 0 or target.cur_sprite_id < 0:
		return []
	if obj.anim == null or obj.anim.coords.is_empty():
		return []
	var cs: AfFile.AfSprite = obj.current_sprite()
	var ts: AfFile.AfSprite = target.current_sprite()
	if cs == null or ts == null:
		return []
	var ox: int = obj.px()
	var oy: int = obj.py()
	var tx: int = target.px()
	var ty: int = target.py()
	var pos_a_x: int = ox + cs.x
	var pos_a_y: int = oy + cs.y
	var pos_b_x: int = tx + ts.x
	var pos_b_y: int = ty + ts.y
	var size_a_x: int = cs.w
	var size_a_y: int = cs.h
	var size_b_x: int = ts.w
	var size_b_y: int = ts.h
	var object_left: bool = false
	var target_left: bool = false
	var obj_r: bool = obj.frame_isset(ScriptTag.R)
	if (obj.direction == ArenaConst.FACE_LEFT and not obj_r) or (obj.direction == ArenaConst.FACE_RIGHT and obj_r):
		object_left = true
		pos_a_x = ox + ((cs.x * -1) - size_a_x)
	var tgt_r: bool = target.frame_isset(ScriptTag.R)
	if (target.direction == ArenaConst.FACE_LEFT and not tgt_r) or (target.direction == ArenaConst.FACE_RIGHT and tgt_r):
		target_left = true
		pos_b_x = tx + ((ts.x * -1) - size_b_x)
	var pix: PackedByteArray = ts.pixels
	for cc: Array in obj.anim.coords:
		if cc[2] != obj.cur_sprite_id:
			continue
		var t: int
		if not object_left:
			t = pos_a_x + cc[0] - cs.x
		else:
			t = pos_a_x + (size_a_x - cc[0]) + cs.x
		var xcoord: int = t - pos_b_x
		var ycoord: int = (pos_a_y + size_a_y + cc[1]) - pos_b_y
		ycoord -= (cs.y + size_a_y)
		if xcoord < 0 or xcoord >= size_b_x:
			continue
		if ycoord < 0 or ycoord >= size_b_y:
			continue
		var hp: int = ycoord * ts.w + xcoord
		if target_left:
			hp = ycoord * ts.w + (ts.w - xcoord)
		if hp >= ts.w * ts.h or hp >= pix.size():
			continue
		var v: int = pix[hp]
		if v != 0 and (v < 96 or not is_har):
			# found == 1: average of one point == that point
			return [xcoord + pos_b_x, ycoord + pos_b_y]
	return []


static func har_sprite_hitpoint(obj: SimObject, target: SimObject) -> Array:
	return hitpoint(obj, target, true)
