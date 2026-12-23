## Persistent music player (autoload). Menu music keeps playing across menu/selection/tournament
## scenes (owner request) and only changes when a different track is requested (e.g. a fight).
extends Node

var _player: AudioStreamPlayer
var _path: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	_player.bus = &"Music" # Settings creates the bus (music volume)
	add_child(_player)


## Plays `path` looping; if it is already the current track, playback continues uninterrupted.
func play(path: String, volume_db: float = -6.0) -> void:
	if path == _path and _player.playing:
		return # same track: keep playing, no volume jump
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_path = path
	_player.stream = stream
	_player.volume_db = volume_db
	_player.play()


func stop() -> void:
	_path = ""
	_player.stop()


func current() -> String:
	return _path
