## Fight crowd player: crowd bed + rhythmic chant loops on the SFX bus (effects volume),
## levels from CrowdState. Owned by versus_proto; gameplay/crowd_cheering toggles it.
## Sources: Pixabay (voicebosch 198411, morganfilm 622821), see ASSET_LICENSES.md.
extends Node

const CrowdState = preload("res://src/audio/crowd_state.gd")
const BED_PATH: String = "res://assets/audio/crowd/crowd_bed.ogg"
const CHANT_PATH: String = "res://assets/audio/crowd/crowd_chant.ogg"
const MIN_DB: float = -60.0

var st = CrowdState.new()
var verbose: bool = false
var _players: Array[AudioStreamPlayer] = []
var _last_state: int = -1
var paused: bool = false # pause menu: crowd fades down (state frozen) and back
var _pause_mul: float = 1.0


func _ready() -> void:
	for p: String in [BED_PATH, CHANT_PATH]:
		var a: AudioStreamPlayer = AudioStreamPlayer.new()
		a.bus = &"SFX"
		a.volume_db = MIN_DB
		if ResourceLoader.exists(p):
			var s: AudioStream = load(p)
			if s is AudioStreamOggVorbis:
				(s as AudioStreamOggVorbis).loop = true
			a.stream = s
		add_child(a)
		_players.append(a)
		if a.stream != null:
			a.play()


func _process(delta: float) -> void:
	_pause_mul = move_toward(_pause_mul, 0.15 if paused else 1.0, delta * 1.5)
	if not paused:
		st.step(delta)
	if verbose and st.state != _last_state:
		print("[crowd] state=%s bed=%.2f chant=%.2f" % [CrowdState.STATE_NAMES[st.state], st.target_bed(), st.target_chant()])
	_last_state = st.state
	_players[0].volume_db = linear_to_db(st.bed * _pause_mul) if st.bed * _pause_mul > 0.001 else MIN_DB
	_players[1].volume_db = linear_to_db(st.chant * _pause_mul) if st.chant * _pause_mul > 0.001 else MIN_DB


func hit(damage: int, health_max: int) -> void:
	if st.on_hit(damage, health_max) and verbose:
		print("[crowd] surge damage=%d/%d" % [damage, health_max])
