## Animation string ("A5-B4-jn15C4...") parser and queries.
## Logical port of OpenOMF src/formats/script.c + tag_list_helpers.c
## (MIT, Copyright (C) OpenOMF Project: Tuomas Virtanen, Andrew Thompson and others).
class_name AnimScript
extends RefCounted

const MAX_TAG_LEN: int = 3


class Frame:
	extends RefCounted
	var sprite: int = 0
	var tick_len: int = 0
	## Ordered [key, value] pairs (value 0 when the tag has no parameter).
	var tags: Array = []
	## key -> value of the LAST occurrence (script_get_tag_by_id searches in reverse).
	var lookup: Dictionary = {}

	func has(tag: int) -> bool:
		return lookup.has(tag)

	func get_value(tag: int) -> int:
		return int(lookup.get(tag, 0))


var frames: Array[Frame] = []
var source: String = ""

static var _name_to_id: Dictionary = {}


static func _ids() -> Dictionary:
	if _name_to_id.is_empty():
		for i: int in ScriptTag.TABLE.size():
			_name_to_id[ScriptTag.TABLE[i][0]] = i
	return _name_to_id


static func parse(text: String) -> AnimScript:
	var s: AnimScript = AnimScript.new()
	s.source = text
	s._decode(text.to_ascii_buffer())
	return s


static func _is_value_start(c: int) -> bool:
	return (c >= 48 and c <= 57) or c == 45 or c == 43


## sstream_read_long: optional sign + digits, clamped to int16. Returns [value, new_pos].
static func _read_long(b: PackedByteArray, p: int) -> Array:
	var sign: int = 1
	if p < b.size() and b[p] == 45:
		sign = -1
		p += 1
	elif p < b.size() and b[p] == 43:
		p += 1
	var acc: int = 0
	while p < b.size() and b[p] >= 48 and b[p] <= 57:
		acc = acc * 10 + (b[p] - 48)
		p += 1
	return [clampi(sign * acc, -32768, 32767), p]


func _decode(b: PackedByteArray) -> void:
	var ids: Dictionary = _ids()
	var p: int = 0
	var n: int = b.size()
	while p < n:
		var prev: int = p
		var frame: Frame = Frame.new()
		var ok: bool = false
		while p < n:
			var c: int = b[p]
			# parse_frame
			if c >= 65 and c <= 90:
				frame.sprite = c - 65
				var r: Array = _read_long(b, p + 1)
				frame.tick_len = r[0]
				p = r[1] + 1 # skip separator
				ok = true
				break
			# parse_tag
			if c >= 97 and c <= 122:
				var found: bool = false
				var max_len: int = mini(n - p, MAX_TAG_LEN)
				for l: int in range(max_len, 0, -1):
					var name: String = b.slice(p, p + l).get_string_from_ascii()
					if not ids.has(name):
						continue
					var id: int = ids[name]
					var has_param: bool = ScriptTag.TABLE[id][1] == 1
					var next_c: int = b[p + l] if p + l < n else 0
					if not has_param and _is_value_start(next_c):
						continue
					p += l
					var value: int = 0
					if has_param:
						var r2: Array = _read_long(b, p)
						value = r2[0]
						p = r2[1]
					frame.tags.append([id, value])
					frame.lookup[id] = value
					found = true
					break
				if found:
					continue
				# parse_invalid_tag
				if c == 99 or c == 111 or c == 112 or c == 122:
					frame.tags.append([ScriptTag.INVALID, c])
					frame.lookup[ScriptTag.INVALID] = c
					p += 1
					continue
			# on_fail_seek_end
			while p < n and b[p] != 45:
				p += 1
			p += 1
			break
		if ok:
			frames.append(frame)
		if p == prev:
			return


func total_ticks() -> int:
	return tick_pos_at_frame(frames.size())


func tick_pos_at_frame(frame_id: int) -> int:
	var t: int = 0
	for i: int in mini(frame_id, frames.size()):
		t += frames[i].tick_len
	return t


func frame_count() -> int:
	return frames.size()


func get_frame(i: int) -> Frame:
	if i < 0 or i >= frames.size():
		return null
	return frames[i]


## script_get_frame_index_at; -1 when out of range.
func frame_index_at(ticks: int) -> int:
	if ticks < 0:
		return -1
	var pos: int = 0
	for i: int in frames.size():
		var nxt: int = pos + frames[i].tick_len
		if pos <= ticks and ticks < nxt:
			return i
		pos = nxt
	return -1


func frame_at(ticks: int) -> Frame:
	var i: int = frame_index_at(ticks)
	return frames[i] if i >= 0 else null


## script_get_next_frame_with_tag_id
func next_frame_with_tag(tag: int, current_tick: int) -> int:
	if current_tick > total_ticks():
		return -1
	var pos: int = 0
	for i: int in frames.size():
		if current_tick < pos and frames[i].has(tag):
			return i
		pos += frames[i].tick_len
	return -1


## Debug helper: re-encode (script_encode).
func encode() -> String:
	var parts: PackedStringArray = []
	for f: Frame in frames:
		var s: String = ""
		for t: Array in f.tags:
			if t[0] == ScriptTag.INVALID:
				s += char(t[1])
			else:
				s += ScriptTag.TABLE[t[0]][0]
				if ScriptTag.TABLE[t[0]][1] == 1:
					s += str(t[1])
		s += char(65 + f.sprite) + str(f.tick_len)
		parts.append(s)
	return "-".join(parts)
