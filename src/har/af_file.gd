## Fighter (.AF) file reader: header, moves, animations, collision coords, sprites.
## Logical port of OpenOMF src/formats/{af,move,animation,sprite}.c and
## src/resources/{af,af_move,animation}.c (MIT, Copyright (C) OpenOMF Project).
## HAR-agnostic: any FIGHTR<n>.AF (0..10). Original data is never committed.
class_name AfFile
extends RefCounted

const MAX_AF_MOVES: int = 70
const JUMP_COORD_ADJUSTMENT: int = 60 # resources/af_move.h
const ANIM_JUMPING: int = 1


class AfSprite:
	extends RefCounted
	var x: int = 0
	var y: int = 0
	var w: int = 0
	var h: int = 0
	var index: int = 0
	var missing: int = 0
	## Palette indices, w*h, 0 = transparent (surface->transparent == 0).
	var pixels: PackedByteArray = PackedByteArray()


class AfMove:
	extends RefCounted
	var id: int = 0
	var start_x: int = 0
	var start_y: int = 0
	## [x, y, frame_index]
	var coords: Array = []
	var anim_string: String = ""
	var extra_strings: PackedStringArray = []
	var sprites: Array[AfSprite] = []
	var ai_flags: int = 0
	var pos_constraints: int = 0
	var next_move: int = 0 # play_if_hit
	var category: int = 0
	var block_damage: int = 0
	var block_stun: int = 0
	var successor_id: int = 0
	var damage: int = 0
	var throw_duration: int = 0
	var extra_string_selector: int = 0
	var points: int = 0
	var move_string: String = ""
	var footer_string: String = ""

	func get_sprite(i: int) -> AfSprite:
		if i < 0 or i >= sprites.size():
			return null
		return sprites[i]


var fighter_id: int = 0
var exec_window: int = 0
var endurance: int = 0
var jump_frame_limit: int = 0
var health: int = 0
var forward_speed: int = 0
var reverse_speed: int = 0
var jump_speed: int = 0
var fall_speed: int = 0
var sound_table: PackedByteArray = PackedByteArray()
var moves: Dictionary = {} # id -> AfMove


func get_move(id: int) -> AfMove:
	return moves.get(id, null)


static func load_path(path: String) -> AfFile:
	if not FileAccess.file_exists(path):
		return null
	var data: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if data.is_empty():
		return null
	return from_bytes(data)


static func from_bytes(data: PackedByteArray) -> AfFile:
	var r: ByteReader = ByteReader.new(data)
	var af: AfFile = AfFile.new()
	af.fighter_id = r.u16()
	af.exec_window = r.u16()
	af.endurance = r.s32()
	af.jump_frame_limit = r.u8()
	af.health = r.u16()
	af.forward_speed = r.s32()
	af.reverse_speed = r.s32()
	af.jump_speed = r.s32()
	af.fall_speed = r.s32()
	r.u8()
	r.u8()
	var table: Dictionary = {} # sprite index -> AfSprite with data (sd_af_postprocess)
	while r.ok():
		var no: int = r.u8()
		if no >= MAX_AF_MOVES or not r.ok():
			break
		var m: AfMove = AfMove.new()
		m.id = no
		_read_animation(r, m, table)
		m.ai_flags = r.u16()
		m.pos_constraints = r.u16()
		r.skip(8)
		m.next_move = r.u8()
		m.category = r.u8()
		m.block_damage = r.u8()
		m.block_stun = r.u8()
		m.successor_id = r.u8()
		m.damage = r.u8()
		m.throw_duration = r.u8()
		m.extra_string_selector = r.u8()
		m.points = r.u8() * 400
		m.move_string = r.fixed_str(21)
		m.footer_string = r.padded_str()
		if not r.ok():
			return null
		if no == ANIM_JUMPING:
			for s: AfSprite in m.sprites:
				s.y -= JUMP_COORD_ADJUSTMENT
			for c: Array in m.coords:
				c[1] -= JUMP_COORD_ADJUSTMENT
		af.moves[no] = m
	af.sound_table = r.bytes(30)
	# af.c: master.dat defaults
	if af.sound_table.size() == 30:
		af.sound_table[25] = 0
		af.sound_table[26] = 0
		af.sound_table[27] = 0
	return af


static func _read_animation(r: ByteReader, m: AfMove, table: Dictionary) -> void:
	m.start_x = r.s16()
	m.start_y = r.s16()
	r.u32()
	var ncoord: int = r.u16()
	var nspr: int = r.u8()
	for i: int in ncoord:
		var t: int = r.u32()
		var a: int = t & 0xFFFF
		var b: int = (t >> 16) & 0xFFFF
		m.coords.append([((a & 0x3FF) ^ 0x200) - 0x200, ((b & 0x3FF) ^ 0x200) - 0x200, b >> 10])
	m.anim_string = r.terminated_str()
	var nextra: int = r.u8()
	for i: int in nextra:
		m.extra_strings.append(r.terminated_str())
	for i: int in nspr:
		var s: AfSprite = AfSprite.new()
		var ln: int = r.u16()
		s.x = r.s16()
		s.y = r.s16()
		s.w = r.u16()
		s.h = r.u16()
		s.index = r.u8()
		s.missing = r.u8()
		if s.missing == 0 and ln > 0:
			s.pixels = decode_sprite(r.bytes(ln), s.w, s.h)
			table[s.index] = s
		elif s.missing > 0 and table.has(s.index):
			s.pixels = (table[s.index] as AfSprite).pixels
		if s.pixels.is_empty():
			s.pixels.resize(maxi(s.w * s.h, 1) if s.w * s.h <= MAX_SPRITE_PIXELS else 1)
		m.sprites.append(s)


## sd_sprite_vga_decode: RLE-ish op stream into palette indices.
## Sprites larger than this are corrupt headers; they decode to a 1-byte (transparent) buffer.
const MAX_SPRITE_PIXELS: int = 320 * 200 * 4


static func decode_sprite(d: PackedByteArray, w: int, h: int) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	if w == 0 or h == 0:
		out.resize(1)
		return out
	var dst_size: int = w * h
	if dst_size > MAX_SPRITE_PIXELS:
		# garbage headers (e.g. 60537x60537 in VS.BK/MECHLAB.BK/FIGHTR5.AF) would allocate GBs
		out.resize(1)
		return out
	var written: int = 0 # out.size() while runs arrive in order
	var i: int = 0
	var x: int = 0
	var y: int = 0
	var n: int = d.size()
	while i + 1 < n:
		var c: int = d[i] | (d[i + 1] << 8)
		var op: int = c % 4
		var val: int = c / 4
		i += 2
		if op == 0:
			x = val
		elif op == 2:
			y = val
		elif op == 1:
			# fast path: runs written in increasing order are appended in one block
			var pos0: int = y * w + x
			var cnt: int = mini(mini(val, n - i), dst_size - pos0)
			if pos0 >= written and cnt > 0:
				if pos0 > written:
					out.resize(pos0) # zero-filled gap (transparent)
				out.append_array(d.slice(i, i + cnt))
				written = pos0 + cnt
				i += cnt
				if cnt < val and pos0 + cnt >= dst_size:
					break
				x = 0
				continue
			if written < dst_size:
				out.resize(dst_size)
				written = dst_size
			while val > 0 and i < n:
				var pos: int = y * w + x
				if pos >= dst_size:
					return out
				out[pos] = d[i]
				i += 1
				x += 1
				val -= 1
			x = 0
		else:
			break
	if out.size() < dst_size:
		out.resize(dst_size)
	return out
