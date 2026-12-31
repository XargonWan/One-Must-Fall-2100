## HAR-spawned projectile / attached effect object (tag `m<n>`).
## Logical port of OpenOMF src/game/objects/projectile.c (MIT, Copyright (C) OpenOMF Project).
class_name Projectile
extends SimObject

var owner: Har
var wall_bounce: bool = false
var ground_freeze: bool = false
var invincible: bool = false
var has_hit: bool = false
var spawn_mp: int = 0


func _init(w: MatchSim, p_owner: Har, x: int, y: int, vx: int, vy: int) -> void:
	super(w, x, y, vx, vy)
	owner = p_owner


func owner_har() -> SimObject:
	return owner


func on_finish() -> void:
	if (object_flags & A.FLAG_NEXT_ANIM_ON_ENEMY_HIT) != 0 and enemy != null:
		enemy.disable_d = true
	var move: AfFile.AfMove = owner.af.get_move(anim_id)
	if move != null and move.successor_id != 0:
		var nm: AfFile.AfMove = owner.af.get_move(move.successor_id)
		if nm != null:
			set_animation(nm)
			repeat = false
			vel_x = 0
			vel_y = 0
			set_finished(false)


func on_move() -> void:
	pos_x += vel_x + cvel_x
	vel_y += gravity
	pos_y += vel_y + cvel_y
	var dampen: int = 0xb3
	if wall_bounce:
		if pos_x < world.wall_left_pt():
			pos_x = world.wall_left_pt()
			vel_x = Fixedpt.mul(-vel_x, dampen)
		if pos_x > world.wall_right_pt():
			pos_x = world.wall_right_pt()
			vel_x = Fixedpt.mul(-vel_x, dampen)
	elif not invincible and not frame_isset(T.BH) and vel_x != 0:
		if pos_x < world.wall_left_pt():
			pos_x = world.wall_left_pt()
			set_finished(true)
			on_finish()
		if pos_x > world.wall_right_pt():
			pos_x = world.wall_right_pt()
			set_finished(true)
			on_finish()
	if pos_y > A.FLOOR_PT and wall_bounce:
		pos_y = A.FLOOR_PT
		vel_y = Fixedpt.mul(-vel_y, dampen)
		vel_x = Fixedpt.mul(vel_x, dampen)
	elif pos_y > A.FLOOR_PT:
		pos_y = A.FLOOR_PT
		set_finished(true)
		on_finish()
	if pos_y >= (A.FLOOR_PT - 0x500) and vel_x == 0 and absi(vel_y) < Fixedpt.mul(gravity, 0x11a) and ground_freeze:
		disable_d = true
	apply_controllable_velocity(true, owner.inputs[0])


func state_array() -> Array:
	var a: Array = super()
	a.append_array([has_hit, owner.player_id])
	return a
