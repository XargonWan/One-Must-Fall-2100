## Fight crowd player: crowd bed + rhythmic chant loops on the Crowd bus (own volume row),
## levels from CrowdState. Owned by versus_proto; gameplay/crowd_cheering toggles it.
## Sources: Pixabay (voicebosch 198411, morganfilm 622821), see ASSET_LICENSES.md.
extends Node

const CrowdState = preload("res://src/audio/crowd_state.gd")
const BED_PATH: String = "res://assets/audio/crowd/crowd_bed.ogg"
const CHANT_PATH: String = "res://assets/audio/crowd/crowd_chant.ogg"
const MIN_DB: float = -60.0
## Fixed trim under the music: the cheer files are hot (bed mean -16 dB, music -11..-20 dB), so
## with the Crowd bus default (30% = -10.5 dB) the crowd sits ~12 dB under the music.
const TRIM_DB: float = -12.0

var st = CrowdState.new()
var verbose: bool = false
var _players: Array[AudioStreamPlayer] = []
var _last_state: int = -1
var enabled: bool = true
var paused: bool = false # pause menu: crowd fades down (state frozen) and back
var _pause_mul: float = 1.0


func _ready() -> void:
	for p: String in [BED_PATH, CHANT_PATH]:
		var a: AudioStreamPlayer = AudioStreamPlayer.new()
		a.bus = &"Crowd"
		a.volume_db = MIN_DB
		if ResourceLoader.exists(p):
			var s: AudioStream = load(p)
			if s is AudioStreamOggVorbis:
				(s as AudioStreamOggVorbis).loop = true
			a.stream = s
		add_child(a)
		_players.append(a)
	_apply_enabled()
	var settings: Node = get_node_or_null("/root/Settings")
	if settings != null:
		settings.changed.connect(_apply_enabled)


## gameplay/crowd_cheering, live: OFF stops the players (and Settings mutes the Crowd bus), ON restarts.
func _apply_enabled() -> void:
	var settings: Node = get_node_or_null("/root/Settings")
	enabled = settings == null or bool(settings.get_value("gameplay/crowd_cheering"))
	for a: AudioStreamPlayer in _players:
		if not enabled:
			a.stop()
		elif a.stream != null and not a.playing:
			a.play()


func _process(delta: float) -> void:
	if not enabled:
		return
	_pause_mul = move_toward(_pause_mul, 0.15 if paused else 1.0, delta * 1.5)
	if not paused:
		st.step(delta)
	if verbose and st.state != _last_state:
		print("[crowd] state=%s bed=%.2f chant=%.2f" % [CrowdState.STATE_NAMES[st.state], st.target_bed(), st.target_chant()])
	_last_state = st.state
	_players[0].volume_db = linear_to_db(st.bed * _pause_mul) + TRIM_DB if st.bed * _pause_mul > 0.001 else MIN_DB
	_players[1].volume_db = linear_to_db(st.chant * _pause_mul) + TRIM_DB if st.chant * _pause_mul > 0.001 else MIN_DB


func hit(damage: int, health_max: int) -> void:
	if st.on_hit(damage, health_max) and verbose:
		print("[crowd] surge damage=%d/%d" % [damage, health_max])
