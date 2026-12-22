## Arena announcement object (READY, ROUND + number, FIGHT, YOU WIN, YOU LOSE) played from the
## arena BK animations with the BK sound translation table. Logical port of OpenOMF
## src/game/scenes/arena.c (arena_create_roundstart_anim, scene_*_anim_start/_done) (MIT).
class_name Announcement
extends SimObject

enum { KIND_READY, KIND_ROUND, KIND_NUMBER, KIND_FIGHT, KIND_YOUWIN, KIND_YOULOSE }

var kind: int = KIND_READY
var has_finish_cb: bool = false


func _init(w: MatchSim, p_kind: int, m: AfFile.AfMove, p_stl: PackedByteArray) -> void:
	super(w, m.start_x, m.start_y)
	kind = p_kind
	group = A.GROUP_ANNOUNCEMENT
	stl = p_stl
	set_animation(m)


## object_set_finish_cb callbacks; a custom finisher must mark the object finished itself.
func on_finish() -> void:
	if not has_finish_cb:
		return
	world.on_announcement_done(self)
	set_finished(true)
