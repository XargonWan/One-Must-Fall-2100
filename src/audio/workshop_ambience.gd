## Random workshop ambience (OMF:2100 addition, not in the original): metal hits, bolts, hammer on anvil,
## drill and screwdriver bursts at random intervals while the repair bay / hangar is on screen.
## Child node of the scene: plays on the SFX bus (so the effects volume applies) and dies with the scene.
## Clips: assets/audio/sfx/workshop/*.ogg (tools/audio/make_workshop_sfx.py from art_source/workshop,
## Pixabay Content License, see ASSET_LICENSES.md). WeldSync keeps driving the welder flares separately.
## Scheduling is pure (`plan_event`, seeded RandomNumberGenerator) so tests can check it; --log-sounds prints each clip.
class_name WorkshopAmbience
extends Node

const DIR: String = "res://assets/audio/sfx/workshop/"
const SINGLES: Array[String] = ["metal_hit_12", "metal_hit_15", "bolt_drop", "hammer_1", "hammer_2", "hammer_3",
	"hammer_4", "hammer_5", "screwdriver_1", "screwdriver_2", "screwdriver_3", "screwdriver_5",
	"drill_1", "drill_2", "drill_3", "drill_4", "drill_5", "drill_6"]
const HAMMERS: Array[String] = ["hammer_1", "hammer_2", "hammer_3", "hammer_4", "hammer_5"]
const DRILLS: Array[String] = ["drill_1", "drill_2", "drill_3", "drill_4", "drill_5", "drill_6",
	"screwdriver_1", "screwdriver_2", "screwdriver_3", "screwdriver_5"]
const MIN_INTERVAL: float = 2.0
const MAX_INTERVAL: float = 7.0
const FIRST_MIN: float = 1.0
const FIRST_MAX: float = 3.0
const CLUSTER_CHANCE: float = 0.22
const HAMMER_GAP: Vector2 = Vector2(0.30, 0.55) # between hits of a hammer cluster
const DRILL_GAP: Vector2 = Vector2(0.15, 0.40) # between the clips of a drill burst
const PITCH_RANGE: float = 0.05
const BASE_DB: float = -6.0 # below the welder (0 dB) so the flares stay the lead sound
const DB_JITTER: float = 3.0

## [[clip, gap_before_s], ...] played back to back by one event (gap 0 for the first clip).
var events_log: Array = []
var log_sounds: bool = false
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var last_clip: String = ""
var clock: float = 0.0
var _queue: Array = [] # pending [time, clip]
var _streams: Dictionary = {}


## Plans one event after `last` was the previous clip: {"delay": s until it starts, "clips": [[name, gap], ...]}.
## The first clip never equals `last`, and no clip follows an identical one inside the event.
static func plan_event(r: RandomNumberGenerator, last: String, first: bool = false) -> Dictionary:
	var delay: float = r.randf_range(FIRST_MIN, FIRST_MAX) if first else r.randf_range(MIN_INTERVAL, MAX_INTERVAL)
	var clips: Array = []
	var roll: float = r.randf()
	if roll < CLUSTER_CHANCE * 0.5:
		var n: int = r.randi_range(3, 4) # hammer-hammer-hammer
		var prev: String = last
		for i: int in n:
			var c: String = _pick(r, HAMMERS, prev)
			clips.append([c, 0.0 if i == 0 else r.randf_range(HAMMER_GAP.x, HAMMER_GAP.y)])
			prev = c
	elif roll < CLUSTER_CHANCE:
		var n2: int = r.randi_range(2, 3) # drill burst
		var prev2: String = last
		for i: int in n2:
			var c2: String = _pick(r, DRILLS, prev2)
			clips.append([c2, 0.0 if i == 0 else r.randf_range(DRILL_GAP.x, DRILL_GAP.y)])
			prev2 = c2
	else:
		clips.append([_pick(r, SINGLES, last), 0.0])
	return {"delay": delay, "clips": clips}


static func _pick(r: RandomNumberGenerator, pool: Array, avoid: String) -> String:
	var c: String = pool[r.randi() % pool.size()]
	while c == avoid:
		c = pool[r.randi() % pool.size()]
	return c


func _ready() -> void:
	log_sounds = "--log-sounds" in OS.get_cmdline_user_args()
	rng.randomize()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--workshop-seed="):
			rng.seed = a.trim_prefix("--workshop-seed=").to_int()
	_plan(true)


func _plan(first: bool = false) -> void:
	var ev: Dictionary = plan_event(rng, last_clip, first)
	var t: float = clock + float(ev["delay"])
	for c: Array in ev["clips"]:
		t += float(c[1])
		_queue.append([t, String(c[0])])
		last_clip = String(c[0])


func _process(delta: float) -> void:
	step(delta)


## Advances the clock; plays due clips and plans the next event when the queue is empty.
func step(delta: float) -> void:
	clock += delta
	while not _queue.is_empty() and float(_queue[0][0]) <= clock:
		var q: Array = _queue.pop_front()
		_play(String(q[1]))
	if _queue.is_empty():
		_plan()


func _play(clip: String) -> void:
	var pitch: float = rng.randf_range(1.0 - PITCH_RANGE, 1.0 + PITCH_RANGE)
	var db: float = BASE_DB + rng.randf_range(-DB_JITTER, DB_JITTER)
	events_log.append([clock, clip, db, pitch])
	if log_sounds:
		print("[workshop] t=%.2f clip=%s vol=%.1fdB pitch=%.3f" % [clock, clip, db, pitch])
	var s: AudioStream = _stream(clip)
	if s == null or not is_inside_tree():
		return
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _stream(clip: String) -> AudioStream:
	if not _streams.has(clip):
		var path: String = DIR + clip + ".ogg"
		_streams[clip] = load(path) if ResourceLoader.exists(path) else null
	return _streams[clip]
