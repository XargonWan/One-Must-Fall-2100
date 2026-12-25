## Background work noise of the hangar engineers (arc welder crackle, own procedural samples
## assets/audio/sfx/weld_N.wav, tools/audio/make_weld_sfx.py). OMF:2100 addition: MECHLAB.BK has no
## ambient sounds (its sound table only holds menu 19/20), the repair crew sounds exist only in the
## VS.BK plug report. Quiet random bursts with on the SFX bus; works in HD and 2D.
class_name EngineerAmbience
extends Node

const SAMPLES: int = 4
const PATH: String = "res://assets/audio/sfx/weld_%d.wav"
const VOLUME_DB: float = -14.0
const MIN_DELAY: float = 1.2
const MAX_DELAY: float = 4.0

## [sample index] of every burst, for tests and --log-sounds.
var played: Array = []
var enabled: bool = true
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _left: float = 0.8
var _n: int = 0
var _player: AudioStreamPlayer
var _log: bool = false


func _ready() -> void:
	_log = "--log-sounds" in OS.get_cmdline_user_args()
	_rng.randomize()
	_player = AudioStreamPlayer.new()
	_player.bus = &"SFX"
	_player.volume_db = VOLUME_DB
	add_child(_player)


func _process(d: float) -> void:
	if enabled:
		step(d)


## Advances the scheduler; plays a burst when the timer elapses.
func step(d: float) -> void:
	_left -= d
	if _left > 0.0:
		return
	_left = _rng.randf_range(MIN_DELAY, MAX_DELAY)
	burst()


func burst() -> void:
	var idx: int = _n % SAMPLES
	_n += 1
	played.append([idx])
	if _log:
		print("[engineers] weld_%d volume_db=%.1f" % [idx, VOLUME_DB])
	var path: String = PATH % idx
	if _player == null or not ResourceLoader.exists(path):
		return
	_player.stream = load(path)
	_player.play()
