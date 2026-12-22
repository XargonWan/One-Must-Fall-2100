## Little-endian reader for original OMF data files (port of formats/internal/reader.c semantics).
class_name ByteReader
extends RefCounted

var data: PackedByteArray
var pos: int = 0
var _ok: bool = true


func _init(d: PackedByteArray) -> void:
	data = d


func ok() -> bool:
	return _ok and pos <= data.size()


func _need(n: int) -> bool:
	if pos + n > data.size():
		_ok = false
		pos = data.size()
		return false
	return true


func u8() -> int:
	if not _need(1):
		return 0
	pos += 1
	return data[pos - 1]


func u16() -> int:
	if not _need(2):
		return 0
	var v: int = data.decode_u16(pos)
	pos += 2
	return v


func s16() -> int:
	if not _need(2):
		return 0
	var v: int = data.decode_s16(pos)
	pos += 2
	return v


func u32() -> int:
	if not _need(4):
		return 0
	var v: int = data.decode_u32(pos)
	pos += 4
	return v


func s32() -> int:
	if not _need(4):
		return 0
	var v: int = data.decode_s32(pos)
	pos += 4
	return v


func skip(n: int) -> void:
	if _need(n):
		pos += n


func bytes(n: int) -> PackedByteArray:
	if not _need(n):
		return PackedByteArray()
	pos += n
	return data.slice(pos - n, pos)


static func _cstr(b: PackedByteArray) -> String:
	var end: int = b.find(0)
	if end >= 0:
		b = b.slice(0, end)
	var s: String = ""
	for c: int in b:
		s += char(c)
	return s


## u16 length + n bytes + NUL
func terminated_str() -> String:
	var n: int = u16()
	var b: PackedByteArray = bytes(n + 1)
	return _cstr(b.slice(0, n))


## u16 length + n bytes (may contain trailing NUL)
func padded_str() -> String:
	var n: int = u16()
	return _cstr(bytes(n))


func fixed_str(n: int) -> String:
	return _cstr(bytes(n))
