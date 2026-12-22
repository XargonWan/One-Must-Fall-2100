## Non-interacting animated effect owned by a HAR (e.g. ANIM_BLOCKING_SCRAPE from har_block).
## Uses the generic object/player logic only (OpenOMF object.c / player.c; MIT).
class_name FxObject
extends SimObject

var owner: Har


func _init(w: MatchSim, p_owner: Har, x: int, y: int) -> void:
	super(w, x, y)
	owner = p_owner
	group = A.GROUP_UNKNOWN


func owner_har() -> SimObject:
	return owner
