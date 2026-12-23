## Sound effect playback (autoload "Sfx"). Logical port of OpenOMF src/audio/audio.c
## (audio_play_source, pick_channel, audio_play_sound_simple) and the SDL backend's
## chunk volume / Mix_SetPanning mapping (MIT, (C) OpenOMF Project).
## 3 channels like SOUND_CHANNEL_COUNT; priority eviction, skip/stop duplicate and forced
## channel as upstream. Volume (0..127, MIX_MAX_VOLUME 128) and panning (incl. sweep) are
## baked into a 16-bit stereo copy of the unsigned 8-bit sample; pitch changes the mix rate.
## Silent when SOUNDS.DAT is missing (CI).
extends Node

const CHANNELS: int = 3

var bank: SoundBank
var players: Array[AudioStreamPlayer] = []
var ch_sound: Array[int] = []
var ch_prio: Array[int] = []
var played: Array = [] # [id, volume, pan, pitch] log, for tests/debug (last 32)


func _ready() -> void:
	bank = SoundBank.load_path(OriginalData.find("SOUNDS.DAT"))
	for i: int in CHANNELS:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = &"SFX" # Settings: effects volume
		add_child(p)
		players.append(p)
		ch_sound.append(-1)
		ch_prio.append(0)


func available() -> bool:
	return bank != null


## audio_play_sound_simple(): volume 64, given panning.
func play_simple(id: int, panning: int = 0) -> void:
	play(id, {"volume": 64, "pan": panning})


## opts keys (all optional, upstream sound_opts defaults): volume 127, pan 0, pan_end+sweep,
## pitch 0, priority 10, channel -1, skip_duplicate, stop_duplicate.
func play(id: int, opts: Dictionary = {}) -> void:
	if id < 0 or id > 299:
		return
	played.append([id, int(opts.get("volume", 127)), int(opts.get("pan", 0)), int(opts.get("pitch", 0))])
	if played.size() > 32:
		played.pop_front()
	if bank == null or not bank.has_sound(id):
		return
	var data: PackedByteArray = bank.get_data(id)
	if data.is_empty():
		return
	var ch: int = _pick_channel(opts, id)
	if ch < 0:
		return
	var volume: int = clampi(int(opts.get("volume", 127)), 0, 127)
	var pan: int = clampi(int(opts.get("pan", 0)), -100, 100)
	var pan_end: int = clampi(int(opts.get("pan_end", pan)), -100, 100) if opts.get("sweep", false) else pan
	if Settings.get_value("audio/stereo_reversed"): # original OMF option (menu_audio.c)
		pan = -pan
		pan_end = -pan_end
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.stereo = true
	stream.mix_rate = SoundBank.pitched_samplerate(bank.get_freq(id), int(opts.get("pitch", 0)))
	var n: int = data.size()
	var out: PackedByteArray = PackedByteArray()
	out.resize(n * 4)
	var gain: float = volume / 128.0
	var g: Vector2 = SoundBank.pan_gains(pan)
	for i: int in n:
		if pan_end != pan and (i & 63) == 0:
			g = SoundBank.pan_gains(pan + (pan_end - pan) * i / n)
		var s: float = (data[i] - 128) * 256.0 * gain
		out.encode_s16(i * 4, int(s * g.x))
		out.encode_s16(i * 4 + 2, int(s * g.y))
	stream.data = out
	players[ch].stream = stream
	players[ch].play()
	ch_sound[ch] = id
	ch_prio[ch] = int(opts.get("priority", 10))


func _playing(ch: int) -> bool:
	return players[ch].playing


func _pick_channel(opts: Dictionary, identity: int) -> int:
	var forced: int = int(opts.get("channel", -1))
	if forced >= 0:
		forced = mini(forced, CHANNELS - 1)
		players[forced].stop()
		return forced
	if identity != 0 and (opts.get("skip_duplicate", false) or opts.get("stop_duplicate", false)):
		for ch: int in CHANNELS:
			if not _playing(ch) or ch_sound[ch] != identity:
				continue
			if opts.get("skip_duplicate", false):
				return -1
			players[ch].stop()
			return ch
	for ch: int in CHANNELS:
		if not _playing(ch):
			return ch
	var prio: int = int(opts.get("priority", 10))
	for ch: int in CHANNELS:
		if ch_prio[ch] <= prio:
			players[ch].stop()
			return ch
	return -1


## Plays a sim "sound" event dictionary (see SimObject._emit_sound / Har.block).
func play_event(e: Dictionary) -> void:
	play(int(e.id), e)


func stop_all() -> void:
	for p: AudioStreamPlayer in players:
		p.stop()
