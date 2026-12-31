## Cosmetic BK overlays only. Sampling fighting ticks, not accumulating render time,
## handles pauses, hit stops, skipped frames and new rounds without touching MatchSim.
extends RefCounted

const TRACKS: Array[int] = [3, 12, 4, 1, 5, 2]
const INTERVAL: int = 160
const FIRST: int = 80
var _bk: BkFile
var _tracks: Dictionary = {}


func _init(file: BkFile) -> void:
	_bk = file


## Returns (track, local tick), or zero when no overlay is due. Only zero-damage
## flashes are whitelisted. Low quality spaces events twice as far apart.
static func cue(ticks: int, quality: int, hazards: bool, glow: bool) -> Vector2i:
	if not hazards or quality <= 0 or ticks < FIRST:
		return Vector2i.ZERO
	var interval: int = INTERVAL * (2 if quality == 1 else 1)
	var age: int = (ticks - FIRST) % interval
	if age >= 8:
		return Vector2i.ZERO
	@warning_ignore("integer_division")
	var id: int = TRACKS[((ticks - FIRST) / interval) % TRACKS.size()]
	if id == 12 and (not glow or age >= 6):
		return Vector2i.ZERO
	return Vector2i(id, age)


## Cache the short tracks lazily. Different script frames may use the same
## sprite with a different tint; the cache key must not be just the sprite ID.
func sample(at: Vector2i) -> Dictionary:
	if at.x not in TRACKS or _bk == null or _bk.palettes.is_empty() or not _bk.anims.has(at.x):
		return {}
	if not _tracks.has(at.x):
		var player: BkAmbient = BkAmbient.new(_bk)
		var move: AfFile.AfMove = _bk.anims[at.x]
		var obj: BkAmbient.Obj = player.add(at.x, Vector2(move.start_x, move.start_y))
		var frames: Array[Dictionary] = []
		var last: int = -1
		var frame: Dictionary = {}
		for tick: int in mini(8, obj.anim.total_ticks()):
			if obj.frame_idx != last:
				last = obj.frame_idx
				frame = player.indexed_frame(obj)
			frames.append(frame)
			player.step()
		_tracks[at.x] = frames
	var track: Array = _tracks[at.x]
	return track[at.y] if at.y >= 0 and at.y < track.size() else {}
