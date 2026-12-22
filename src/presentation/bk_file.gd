## Arena (.BK) reader: background image, palettes and animations (presentation use).
## Logical port of OpenOMF src/formats/{bk,palette}.c (MIT, Copyright (C) OpenOMF Project).
class_name BkFile
extends RefCounted

const MAX_BK_ANIMS: int = 50
const REMAP_COUNT: int = 19

var file_id: int = 0
var width: int = 0
var height: int = 0
var background: PackedByteArray = PackedByteArray()
var palettes: Array[PackedColorArray] = []
var anims: Dictionary = {} # id -> AfFile.AfMove (animation part only)
var sound_table: PackedByteArray = PackedByteArray() # 30 entries, sound id + 1


## Parsed BKs are cached across scenes (read-only after parse); AssetPreload warms it at boot.
static var _cache: Dictionary = {}
static var _mutex: Mutex = Mutex.new()
var _bg_tex: Dictionary = {} # palette hash -> ImageTexture


static func load_path(path: String) -> BkFile:
	if path.is_empty():
		return null
	_mutex.lock()
	var hit: BkFile = _cache.get(path)
	_mutex.unlock()
	if hit != null:
		return hit
	var bk: BkFile = _parse(path)
	if bk != null:
		_mutex.lock()
		if _cache.has(path):
			bk = _cache[path]
		else:
			_cache[path] = bk
		_mutex.unlock()
	return bk


static func _parse(path: String) -> BkFile:
	if not FileAccess.file_exists(path):
		return null
	var r: ByteReader = ByteReader.new(FileAccess.get_file_as_bytes(path))
	var bk: BkFile = BkFile.new()
	bk.file_id = r.u32()
	r.u8()
	bk.width = r.u16()
	bk.height = r.u16()
	var table: Dictionary = {}
	while r.ok():
		r.skip(4)
		var no: int = r.u8()
		if no >= MAX_BK_ANIMS:
			break
		r.u8()
		r.u8()
		r.u8()
		r.u8()
		r.u16()
		r.u8()
		r.padded_str()
		var m: AfFile.AfMove = AfFile.AfMove.new()
		m.id = no
		AfFile._read_animation(r, m, table)
		bk.anims[no] = m
	bk.background = r.bytes(bk.width * bk.height)
	var npal: int = r.u8()
	for i: int in npal:
		bk.palettes.append(read_palette(r))
		r.skip(256 * REMAP_COUNT)
	bk.sound_table = r.bytes(30)
	if not r.ok():
		return null
	return bk


## 256 x 6-bit RGB -> Color (COLOR_6TO8).
static func read_palette(r: ByteReader) -> PackedColorArray:
	var raw: PackedByteArray = r.bytes(768)
	var out: PackedColorArray = PackedColorArray()
	out.resize(256)
	for i: int in 256:
		var c: Array[int] = []
		for k: int in 3:
			var v: int = raw[i * 3 + k] & 0x3F if raw.size() == 768 else 0
			c.append((v << 2) | ((v & 0x30) >> 4))
		out[i] = Color8(c[0], c[1], c[2])
	return out


## Cached per palette (texture builds are main-thread work on scene entry).
func background_texture(pal: PackedColorArray) -> ImageTexture:
	var key: int = hash(pal)
	if _bg_tex.has(key):
		return _bg_tex[key]
	var t: ImageTexture = ImageTexture.create_from_image(background_image(pal))
	_bg_tex[key] = t
	return t


func background_image(pal: PackedColorArray) -> Image:
	var img: Image = Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	var data: PackedByteArray = PackedByteArray()
	data.resize(width * height * 4)
	for i: int in width * height:
		var c: Color = pal[background[i]]
		data[i * 4] = c.r8
		data[i * 4 + 1] = c.g8
		data[i * 4 + 2] = c.b8
		data[i * 4 + 3] = 255
	img.set_data(width, height, false, Image.FORMAT_RGBA8, data)
	return img
