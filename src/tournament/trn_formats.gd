## Tournament data formats. Logical ports of OpenOMF src/formats/pilot.c (sd_pilot_load_from_mem,
## 428-byte XOR block + 10 quotes), tournament.c (sd_tournament_load) and pic.c (sd_pic_load)
## (MIT, (C) OpenOMF Project). Pilots are Dictionaries with the sd_pilot field names so the
## economy / AI / HAR code can read them directly; floats stay floats (economy only, not sim).
class_name TrnFormats
extends RefCounted

const PILOT_BLOCK_LENGTH: int = 428
const MAX_TRN_LOCALES: int = 10
const MAX_TRN_ENDING_HARS: int = 11
const MAX_TRN_ENDING_PAGES: int = 10


static func xor_block(b: PackedByteArray, key: int) -> PackedByteArray:
	var out: PackedByteArray = b.duplicate()
	for k: int in out.size():
		out[k] = out[k] ^ (key & 0xFF)
		key += 1
	return out


static func _f32(r: ByteReader) -> float:
	var b: PackedByteArray = r.bytes(4)
	return b.decode_float(0) if b.size() == 4 else 0.0


static func _s16(v: int) -> int:
	return v - 0x10000 if v >= 0x8000 else v


static func new_pilot() -> Dictionary:
	return {
		"name": "", "wins": 0, "losses": 0, "rank": 0, "har_id": 0,
		"arm_power": 0, "leg_power": 0, "arm_speed": 0, "leg_speed": 0, "armor": 0, "stun_resistance": 0,
		"power": 1, "agility": 1, "endurance_level": 1, "offense": 0, "defense": 0, "money": 0,
		"color_1": 16, "color_2": 16, "color_3": 16, "trn_name": "", "trn_desc": "", "trn_image": "",
		"trn_rank_money": 0.0, "trn_winnings_mult": 0.0, "pilot_id": 0, "force_arena": 0, "difficulty": 0,
		"movement": 0, "enhancements": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "secret": 0, "only_fight_once": 0,
		"req_enemy": 0, "req_difficulty": 0, "req_rank": 0, "req_vitality": 0, "req_fighter": 0,
		"req_accuracy": 0, "req_avg_dmg": 0, "req_max_rank": 0, "req_scrap": 0, "req_destroy": 0,
		"att_normal": 0, "att_hyper": 0, "att_jump": 0, "att_def": 0, "att_sniper": 0,
		"ap_close": 0, "ap_throw": 0, "ap_special": 0, "ap_jump": 0, "ap_high": 0, "ap_low": 0, "ap_middle": 0,
		"pref_jump": 0, "pref_fwd": 0, "pref_back": 0, "learning": 0.0, "forget": 0.0,
		"enemies_inc_unranked": 0, "enemies_ex_unranked": 0, "har_trades": 0, "winnings": 0, "total_value": 0,
		"photo_id": 0, "quotes": [], "female": false,
	}


## sd_pilot_load_player_from_mem (43 bytes)
static func read_player(r: ByteReader, p: Dictionary) -> void:
	p.name = r.fixed_str(18).strip_edges()
	p.wins = r.u16()
	p.losses = r.u16()
	p.rank = r.u8()
	p.har_id = r.u8()
	var a: int = r.u16()
	var b: int = r.u16()
	var c: int = r.u16()
	var d: int = r.u8()
	p.arm_power = a & 0x1F
	p.leg_power = (a >> 5) & 0x1F
	p.arm_speed = (a >> 10) & 0x1F
	p.leg_speed = b & 0x1F
	p.armor = (b >> 5) & 0x1F
	p.stun_resistance = (b >> 10) & 0x1F
	p.agility = c & 0x7F
	p.power = (c >> 7) & 0x7F
	p.endurance_level = d & 0x7F
	r.skip(1)
	p.offense = r.u16()
	p.defense = r.u16()
	p.money = r.s32()
	p.color_3 = r.u8()
	p.color_2 = r.u8()
	p.color_1 = r.u8()


## sd_pilot_load_from_mem
static func read_pilot_block(r: ByteReader) -> Dictionary:
	var p: Dictionary = new_pilot()
	r.u32()
	read_player(r, p)
	p.trn_name = r.fixed_str(13)
	p.trn_desc = r.fixed_str(31)
	p.trn_image = r.fixed_str(13)
	p.trn_rank_money = _f32(r)
	p.trn_winnings_mult = _f32(r)
	r.skip(40)
	p.pilot_id = r.u8()
	r.u8()
	p.force_arena = r.u16()
	p.difficulty = (r.u8() >> 3) & 0x3
	r.skip(2)
	p.movement = r.u8()
	r.skip(6)
	var enh: Array = []
	for i: int in 11:
		enh.append(r.u8())
	p.enhancements = enh
	r.skip(1)
	var flags: int = r.u8()
	p.secret = 1 if (flags & 0x02) != 0 else 0
	p.only_fight_once = 1 if (flags & 0x08) != 0 else 0
	r.skip(1)
	var req: Array[int] = []
	for i: int in 5:
		req.append(r.u16())
	p.req_rank = req[0] & 0xFF
	p.req_max_rank = (req[0] >> 8) & 0xFF
	p.req_fighter = req[1] & 0x1F
	p.req_difficulty = (req[2] >> 8) & 0x0F
	p.req_enemy = req[2] & 0xFF
	p.req_vitality = req[3] & 0x7F
	p.req_accuracy = (req[3] >> 7) & 0x7F
	p.req_avg_dmg = req[4] & 0x7F
	p.req_scrap = 1 if (req[4] & 0x80) != 0 else 0
	p.req_destroy = 1 if ((req[4] >> 8) & 0x01) != 0 else 0
	var att: Array[int] = [r.u16(), r.u16(), r.u16()]
	p.att_normal = (att[0] >> 4) & 0x7F
	p.att_hyper = att[1] & 0x7F
	p.att_jump = (att[1] >> 7) & 0x7F
	p.att_def = att[2] & 0x7F
	p.att_sniper = (att[2] >> 7) & 0x7F
	r.skip(4)
	for k: String in ["ap_close", "ap_throw", "ap_special", "ap_jump", "ap_high", "ap_low", "ap_middle",
			"pref_jump", "pref_fwd", "pref_back"]:
		p[k] = _s16(r.u16())
	r.u32()
	p.learning = _f32(r)
	p.forget = _f32(r)
	r.skip(6) # sounds
	r.skip(8)
	p.enemies_inc_unranked = r.u16()
	p.enemies_ex_unranked = r.u16()
	r.u16()
	p.har_trades = r.u32()
	p.winnings = r.u32()
	p.total_value = r.u32()
	r.s16()
	r.s16()
	_f32(r)
	r.skip(8)
	r.skip(48 * 3) # photo palette
	r.u16()
	p.photo_id = r.u16() & 0x3FF
	return p


## sd_pilot_load: XOR'd block + quotes
static func read_pilot(r: ByteReader) -> Dictionary:
	var block: PackedByteArray = xor_block(r.bytes(PILOT_BLOCK_LENGTH), PILOT_BLOCK_LENGTH & 0xFF)
	var p: Dictionary = read_pilot_block(ByteReader.new(block))
	var q: Array = []
	for m: int in 10:
		q.append(r.padded_str())
	p.quotes = q
	return p


static func skip_sprite(r: ByteReader) -> void:
	# sd_sprite_load: len, x, y, w, h, index, missing, data
	var length: int = r.u16()
	r.skip(8)
	r.u8()
	var missing: int = r.u8()
	if missing == 0 and length != 0:
		r.skip(length)


## sd_tournament_load -> Dictionary (enemies, locale 0 title/description, end texts, header fields)
static func load_trn(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {}
	var data: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if data.size() < 1582:
		return {}
	var r: ByteReader = ByteReader.new(data)
	var enemy_count: int = r.u16()
	if enemy_count == 0 or enemy_count >= 256:
		return {}
	r.u16()
	var victory_text_offset: int = r.s32()
	var t: Dictionary = {"filename": path.get_file().to_upper(), "enemy_count": enemy_count}
	t.bk_name = r.fixed_str(14)
	t.winnings_multiplier = _f32(r)
	r.s32()
	t.registration_fee = r.s32()
	t.assumed_initial_value = r.s32()
	t.tournament_id = r.s32()
	r.pos = 300
	var offsets: Array[int] = []
	for i: int in enemy_count + 1:
		offsets.append(r.s32())
	var enemies: Array = []
	for i: int in enemy_count:
		r.pos = offsets[i]
		enemies.append(read_pilot(r))
		if not r.ok():
			return {}
	t.enemies = enemies
	r.pos = offsets[enemy_count]
	t.logo = read_sprite(r)
	for i: int in MAX_TRN_LOCALES - 1:
		skip_sprite(r)
	var tpal: PackedColorArray = PackedColorArray()
	for c: int in 40:
		var rgb: PackedByteArray = r.bytes(3)
		tpal.append(Color8(PalTex.c6to8(rgb[0] & 0x3F), PalTex.c6to8(rgb[1] & 0x3F), PalTex.c6to8(rgb[2] & 0x3F)))
	t.pal = tpal # palette indices 128..167
	var pic_len: int = r.u16()
	t.pic_file = ByteReader._cstr(r.bytes(pic_len))
	var titles: Array = []
	var descs: Array = []
	for i: int in MAX_TRN_LOCALES:
		titles.append(r.padded_str())
		descs.append(r.padded_str())
	t.title = titles[0]
	t.description = strip_description(descs[0])
	t.desc_meta = description_meta(descs[0])
	var end_texts: Array = []
	if r.pos == victory_text_offset:
		for h: int in MAX_TRN_ENDING_HARS:
			var pages: Array = []
			for pg: int in MAX_TRN_ENDING_PAGES:
				pages.append(r.padded_str())
			end_texts.append(pages)
	t.end_texts = end_texts
	return t


static func read_sprite(r: ByteReader, size_fix: int = 0) -> Dictionary:
	var length: int = r.u16()
	var sx: int = r.s16()
	var sy: int = r.s16()
	var w: int = r.u16() + size_fix
	var h: int = r.u16() + size_fix
	r.u8()
	var missing: int = r.u8()
	var px: PackedByteArray = PackedByteArray()
	if missing == 0 and length != 0:
		px = AfFile.decode_sprite(r.bytes(length), w, h)
	return {"x": sx, "y": sy, "w": w, "h": h, "pixels": px}


## {WIDTH n}{CENTER n}{VMOVE n}{COLOR n} values (defaults as parse_tournament_description).
static func description_meta(desc: String) -> Dictionary:
	var m: Dictionary = {"width": 320, "center": 0, "vmove": 0, "color": -1}
	for k: String in m.keys():
		var tag: String = "{" + k.to_upper() + " "
		var i: int = desc.find(tag)
		if i >= 0:
			var j: int = desc.find("}", i)
			if j > i:
				m[k] = desc.substr(i + tag.length(), j - i - tag.length()).to_int()
	return m


## parse_tournament_description(): drop the {WIDTH ..}{CENTER ..} style metadata.
static func strip_description(desc: String) -> String:
	var start: int = 0
	var last: int = -1
	for tag: String in ["{WIDTH ", "{CENTER ", "{VMOVE ", "{SIZE ", "{COLOR "]:
		var k: int = desc.find(tag)
		if k > last:
			last = k
	if last >= 0:
		var close: int = desc.find("}", last)
		if close >= 0:
			start = close + 1
	var out: String = desc.substr(start)
	var brace: int = out.find("{")
	if brace >= 0:
		out = out.substr(0, brace)
	return out


## sd_pic_load -> [{is_player, sex, pal (48 colours), sprite {x,y,w,h,pixels}}]
static func load_pic(path: String) -> Array:
	if path.is_empty() or not FileAccess.file_exists(path):
		return []
	var data: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if data.size() < 200:
		return []
	var r: ByteReader = ByteReader.new(data)
	var count: int = r.s32()
	if count < 0 or count >= 256:
		return []
	r.pos = 200
	var offs: Array[int] = []
	for i: int in count:
		offs.append(r.s32())
	var out: Array = []
	for i: int in count:
		r.pos = offs[i]
		var ph: Dictionary = {"is_player": r.u8(), "sex": r.u16()}
		var pal: PackedColorArray = PackedColorArray()
		for c: int in 48:
			var rgb: PackedByteArray = r.bytes(3)
			pal.append(Color8(PalTex.c6to8(rgb[0] & 0x3F), PalTex.c6to8(rgb[1] & 0x3F), PalTex.c6to8(rgb[2] & 0x3F)))
		ph.pal = pal
		ph.has_photo = r.u8()
		ph.sprite = read_sprite(r, 1) # pic.c: height++ / width++ after load
		out.append(ph)
	return out
