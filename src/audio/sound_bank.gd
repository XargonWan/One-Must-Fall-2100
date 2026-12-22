## SOUNDS.DAT reader: unsigned 8-bit mono PCM samples with a per-sample frequency key.
## Logical port of OpenOMF src/formats/sounds.c (sd_sounds_load) and
## src/resources/sounds_loader.c (freq = 1000000 / (256 - freq_key)) (MIT, (C) OpenOMF Project).
## Original data is never committed; parsed at runtime from OriginalData.
class_name SoundBank
extends RefCounted

const SOUNDS_MAX: int = 299 # SD_SOUNDS_MAX

## id -> [PackedByteArray u8 data, freq]
var sounds: Dictionary = {}


static func load_path(path: String) -> SoundBank:
	if path.is_empty() or not FileAccess.file_exists(path):
		return null
	return from_bytes(FileAccess.get_file_as_bytes(path))


static func from_bytes(data: PackedByteArray) -> SoundBank:
	var r: ByteReader = ByteReader.new(data)
	if r.u32() != 0:
		return null # SD_FILE_INVALID_TYPE
	var header_size: int = r.u32()
	var count: int = header_size / 4 - 2
	for i: int in count:
		r.u32() # block offsets, unused (blocks are sequential)
	var sb: SoundBank = SoundBank.new()
	for i: int in count + 1:
		if not r.ok():
			break
		var length: int = r.u16()
		if length > 0:
			var key: int = r.u8()
			var buf: PackedByteArray = r.bytes(length)
			sb.sounds[i] = [buf, 1000000 / (256 - key)]
	return sb


func has_sound(id: int) -> bool:
	return sounds.has(id)


func get_data(id: int) -> PackedByteArray:
	return sounds[id][0] if sounds.has(id) else PackedByteArray()


func get_freq(id: int) -> int:
	return sounds[id][1] if sounds.has(id) else 0


## audio.c pitched_samplerate().
static func pitched_samplerate(src_freq: int, pitch: int) -> int:
	if pitch < -20:
		pitch = -20
	if pitch > 0:
		return src_freq + (src_freq * pitch * 3) / 100
	if pitch < 0:
		return src_freq + (src_freq * pitch * 2) / 100
	return src_freq


## sdl_backend.c play_pcm_sound(): panning -100..100 -> Mix_SetPanning(left, right) 0..255.
static func pan_gains(panning: int) -> Vector2:
	var l: int = (100 - panning) * 255 / 100 if panning > 0 else 255
	var rr: int = (100 + panning) * 255 / 100 if panning < 0 else 255
	return Vector2(l / 255.0, rr / 255.0)
