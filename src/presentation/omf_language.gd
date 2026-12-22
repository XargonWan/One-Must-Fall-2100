## ENGLISH.DAT string table. Logical port of OpenOMF src/formats/language.c
## (sd_language_load: offset table of [u32 offset, 32-byte description], XOR-encoded strings
## with key len & 0xFF incrementing per byte, see memreader_xor) (MIT, (C) OpenOMF Project).
class_name OmfLanguage
extends RefCounted

static var _strings: PackedStringArray = []
static var _loaded: bool = false


static func parse(data: PackedByteArray) -> PackedStringArray:
	var out: PackedStringArray = []
	var size: int = data.size()
	var offsets: Array[int] = []
	var p: int = 0
	while p + 4 <= size:
		var off: int = data.decode_u32(p)
		if off >= size:
			break
		offsets.append(off)
		p += 36
	offsets.append(size)
	for i: int in offsets.size() - 1:
		var a: int = offsets[i]
		var n: int = offsets[i + 1] - a
		var buf: PackedByteArray = PackedByteArray()
		buf.resize(n)
		var key: int = n & 0xFF
		for k: int in n:
			buf[k] = data[a + k] ^ key
			key = (key + 1) & 0xFF
		var z: int = buf.find(0)
		if z >= 0:
			buf.resize(z)
		out.append(buf.get_string_from_ascii())
	return out


static func get_text(id: int, fallback: String = "") -> String:
	if not _loaded:
		_loaded = true
		var path: String = OriginalData.find("ENGLISH.DAT")
		if not path.is_empty():
			_strings = parse(FileAccess.get_file_as_bytes(path))
	if id >= 0 and id < _strings.size():
		return _strings[id]
	return fallback


## newsroom_fixup_capitalization(): upper-case the first letter and every letter after two spaces.
static func capitalize_fixup(t: String) -> String:
	if t.is_empty():
		return t
	var out: String = t.substr(0, 1).to_upper()
	var i: int = 1
	while i < t.length():
		var j: int = t.find("  ", i)
		if j < 0:
			out += t.substr(i)
			break
		out += t.substr(i, j + 2 - i)
		i = j + 2
		if i < t.length():
			out += t.substr(i, 1).to_upper()
			i += 1
	return out
