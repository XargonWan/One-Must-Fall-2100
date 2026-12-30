## OMF:2100 PAINT JOB (docs/design/PAINT_JOB.md): colour catalogue, ownership/unlocks and presets
## of the Tournament mechlab paint menu. Pure dictionaries (the pilot save), no scene code.
## Colour ids: 0-15 ALTPALS, 16 = pilot photo palette, 17+ = signature colours
## (data/tournaments/paint_unlocks.json). States: LOCKED (owner not defeated yet, hidden),
## FOR_SALE (owner defeated, buy once), OWNED (applicable).
class_name PaintJob
extends RefCounted

const DATA_PATH: String = "res://data/tournaments/paint_unlocks.json"
const PHOTO: int = 16
## Slot 0 is the locked PILOT'S COLORS preset (the pilot's original colours); 1..8 are user presets.
const PRESET_SLOTS: int = 9
const PILOT_SLOT: int = 0
const PILOT_PRESET_NAME: String = "PILOT'S COLORS"
const PRESETS_VERSION: int = 2
enum { LOCKED, FOR_SALE, OWNED }

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) if FileAccess.file_exists(DATA_PATH) else null
		_data = v if v is Dictionary else {"locked_base": [], "signature": []}
	return _data


static func signature(id: int) -> Dictionary:
	for s: Dictionary in data().get("signature", []):
		if int(s.id) == id:
			return s
	return {}


static func locked_base() -> Array:
	return (data().get("locked_base", []) as Array).map(func(x: Variant) -> int: return int(x))


## Every colour id in menu order: base 0-15, photo 16, then signatures.
static func all_ids() -> Array:
	var out: Array = range(17)
	for s: Dictionary in data().get("signature", []):
		out.append(int(s.id))
	return out


static func price(id: int) -> int:
	return int(signature(id).get("price", 0))


static func color_name(id: int) -> String:
	if id == PHOTO:
		return "PILOT COLOURS"
	if id < 16:
		return "STANDARD %d" % (id + 1)
	return String(signature(id).get("name", "COLOUR %d" % id))


## Signature colour definition for ids that are not plain ALTPALS rows (17+, or locked base entries
## given as {"id": n, ...} in signature for future use).
static func is_signature(id: int) -> bool:
	return id > PHOTO or id in locked_base()


## Save migration: unlock/ownership sets and preset slots on every pilot.
static func ensure(p: Dictionary) -> void:
	for k: String in ["paint_unlocked", "paint_owned"]:
		var a: Array = []
		for x: Variant in (p.get(k, []) if p.get(k) is Array else []):
			if not (int(x) in a):
				a.append(int(x))
		p[k] = a
	var pr: Array = []
	var src: Array = (p.get("paint_presets", []) as Array).duplicate() if p.get("paint_presets") is Array else []
	if int(p.get("paint_presets_v", 1)) < PRESETS_VERSION:
		src.push_front(null) # old saves: user presets move down, slot 0 is the locked pilot preset
	for i: int in PRESET_SLOTS:
		var e: Variant = src[i] if i < src.size() else null
		if e is Dictionary and (e as Dictionary).get("colors") is Array and ((e as Dictionary).colors as Array).size() == 3:
			pr.append({"name": String((e as Dictionary).get("name", "PRESET %d" % i)),
				"colors": ((e as Dictionary).colors as Array).map(func(c: Variant) -> int: return int(c))})
		else:
			pr.append(null)
	pr[PILOT_SLOT] = pilot_preset(p) # always regenerated: never stored data, cannot be tampered with
	p.paint_presets = pr
	p.paint_presets_v = PRESETS_VERSION


static func state(p: Dictionary, id: int) -> int:
	if not is_signature(id):
		return OWNED
	var s: Dictionary = signature(id)
	if id in (p.get("paint_owned", []) as Array):
		return OWNED
	if int(p.get("photo_id", -1)) in (s.get("starter_photos", []) as Array).map(func(x: Variant) -> int: return int(x)):
		return OWNED # the player's own character's colours
	if id in (p.get("paint_unlocked", []) as Array):
		return FOR_SALE
	return LOCKED


## Ids shown in the swatch grid (locked ones hidden) and the hidden count.
static func visible_ids(p: Dictionary) -> Array:
	return all_ids().filter(func(id: int) -> bool: return state(p, id) != LOCKED)


static func locked_count(p: Dictionary) -> int:
	return all_ids().size() - visible_ids(p).size()


## arena.c win hook: defeating an owner unlocks its signature colours. Returns the new ids.
static func unlock_for_defeat(p: Dictionary, enemy_name: String) -> Array:
	ensure(p)
	var out: Array = []
	for s: Dictionary in data().get("signature", []):
		var owners: Array = (s.get("owners", []) as Array).map(func(n: Variant) -> String: return String(n).to_upper())
		var id: int = int(s.id)
		if enemy_name.to_upper() in owners and state(p, id) == LOCKED:
			(p.paint_unlocked as Array).append(id)
			out.append(id)
	return out


static func can_buy(p: Dictionary, id: int) -> bool:
	return state(p, id) == FOR_SALE and int(p.get("money", 0)) >= price(id)


static func buy(p: Dictionary, id: int) -> bool:
	if not can_buy(p, id):
		return false
	p.money = int(p.money) - price(id)
	(p.paint_owned as Array).append(id)
	return true


## Paints one channel (0 = primary/color_1, 1 = secondary/color_2, 2 = tertiary/color_3); owned only.
static func apply(p: Dictionary, channel: int, id: int) -> bool:
	if state(p, id) != OWNED or channel < 0 or channel > 2:
		return false
	p["color_%d" % (channel + 1)] = id
	return true


static func colors(p: Dictionary) -> Array:
	return [int(p.get("color_1", 0)), int(p.get("color_2", 0)), int(p.get("color_3", 0))]


## The pilot's original HAR colours: the owner photo's scheme (P1-P6), else the photo palette (16).
static func original_colors(p: Dictionary) -> Array:
	var c: Array = MatchSetup.photo_colors(int(p.get("photo_id", -1)))
	if c.size() == 3:
		return c.map(func(x: Variant) -> int: return int(x))
	return [PHOTO, PHOTO, PHOTO]


static func pilot_preset(p: Dictionary) -> Dictionary:
	return {"name": PILOT_PRESET_NAME, "colors": original_colors(p), "locked": true}


static func is_locked(slot: int) -> bool:
	return slot == PILOT_SLOT


## Returns false (and does nothing) for the locked slot.
static func save_preset(p: Dictionary, slot: int) -> bool:
	ensure(p)
	if slot < 0 or slot >= PRESET_SLOTS or is_locked(slot):
		return false
	p.paint_presets[slot] = {"name": "PRESET %d" % slot, "colors": colors(p)}
	return true


## Loads a slot; colours the pilot no longer owns (e.g. preset from an older save) are skipped.
static func load_preset(p: Dictionary, slot: int) -> bool:
	ensure(p)
	var e: Variant = p.paint_presets[slot]
	if e == null:
		return false
	for ch: int in 3:
		apply(p, ch, int((e as Dictionary).colors[ch]))
	return true


## Non-destructive hover preview of a preset slot: returns {colors: [c1,c2,c3] or [] for an empty
## slot, blocked: ids that are not OWNED (locked or for sale), cost: total price of the for-sale
## ones}. Never mutates `p`; loading still goes through load_preset (which skips unowned colours).
static func preset_preview(p: Dictionary, slot: int) -> Dictionary:
	ensure(p)
	var out: Dictionary = {"colors": [], "blocked": [], "cost": 0}
	var e: Variant = p.paint_presets[slot]
	if e == null:
		return out
	for ch: int in 3:
		var id: int = int((e as Dictionary).colors[ch])
		(out.colors as Array).append(id)
		var st: int = state(p, id)
		if st != OWNED and not (out.blocked as Array).has(id):
			(out.blocked as Array).append(id)
			if st == FOR_SALE:
				out.cost = int(out.cost) + price(id)
	return out


static func delete_preset(p: Dictionary, slot: int) -> bool:
	ensure(p)
	if slot < 0 or slot >= PRESET_SLOTS or is_locked(slot):
		return false
	p.paint_presets[slot] = null
	return true


static func _hex(s: Variant, fallback: Color) -> Color:
	return Color.html(String(s)) if s != null and Color.html_is_valid(String(s)) else fallback


## 16-shade ramp of a signature colour (dark -> mid -> light), empty for ALTPALS/photo ids.
static func signature_ramp(id: int) -> PackedColorArray:
	var s: Dictionary = signature(id)
	var out: PackedColorArray = PackedColorArray()
	if s.is_empty():
		return out
	var d: Color = _hex(s.get("dark"), Color.BLACK)
	var m: Color = _hex(s.get("mid"), Color.GRAY)
	var l: Color = _hex(s.get("light"), Color.WHITE)
	for k: int in 16:
		var t: float = k / 15.0
		out.append(d.lerp(m, t * 2.0) if t <= 0.5 else m.lerp(l, (t - 0.5) * 2.0))
	return out


## 16 shades of colour id for paint channel dst (palette range 0 = tertiary, 1 = secondary,
## 2 = primary, as palette_load_player_colors): ALTPALS row, photo palette range, or signature.
static func ramp(id: int, dst: int, altpal: PackedColorArray, photo_pal: PackedColorArray = PackedColorArray()) -> PackedColorArray:
	if id > PHOTO:
		var r: PackedColorArray = signature_ramp(id)
		if r.size() == 16:
			return r
		id = 0
	var out: PackedColorArray = PackedColorArray()
	for k: int in 16:
		if id < 16 and altpal.size() == 256:
			out.append(altpal[id * 16 + k])
		elif photo_pal.size() >= 48:
			out.append(photo_pal[dst * 16 + k])
		elif altpal.size() == 256:
			out.append(altpal[k])
		else:
			out.append(Color(k / 15.0, k / 15.0, k / 15.0))
	return out
