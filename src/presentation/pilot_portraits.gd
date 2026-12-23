## Owner-made OMF:2100 pilot portraits (assets/pilots/portraits, project-licensed),
## built by tools/conversion/build_pilot_portraits.py at 4x UI size.
## Kinds: "big" (melee frame), "thumb" (melee grid), "vs" (VS screen bust).
## Returns null when missing so callers fall back to the original portraits.
class_name PilotPortraits
extends RefCounted

static var enabled: bool = true
## Owner-made Tournament player photos: photo_id 0..5 -> p1..p6 (P5/P6 synths).
const PLAYER_PHOTO_FEMALE: Array[bool] = [false, true, false, true, false, true]


## Number of player photos the new-pilot photo select offers: the 6 owner photos in HD,
## the original PLAYERS.PIC count in the 2D (--menu-2d) path or without owner portraits.
static func player_photo_count(hd: bool) -> int:
	if hd and enabled and by_slug("p%d" % PLAYER_PHOTO_FEMALE.size(), "vs") != null:
		return PLAYER_PHOTO_FEMALE.size()
	return -1
static var _cache: Dictionary = {}


static func slug_for(pilot_id: int) -> String:
	return MatchSetup.portrait_slug(pilot_id)


static func get_tex(pilot_id: int, kind: String) -> Texture2D:
	if not enabled or not MatchSetup.is_valid_pilot(pilot_id):
		return null
	return by_slug(slug_for(pilot_id), kind)


## Tournament: enemies by TRN name ("Steel Claw" -> steel_claw), custom pilots by photo id (0..5 -> P1..P6).
static func for_tournament(p: Dictionary, is_player: bool) -> Texture2D:
	if not enabled:
		return null
	if is_player:
		return by_slug("p%d" % (int(p.get("photo_id", 0)) + 1), "vs")
	var n: String = String(p.get("name", "")).strip_edges().to_lower()
	var s: String = ""
	for ch: String in n:
		s += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	while s.contains("__"):
		s = s.replace("__", "_")
	return by_slug(s.strip_edges().trim_prefix("_").trim_suffix("_"), "vs")


static func by_slug(slug: String, kind: String) -> Texture2D:
	if not enabled:
		return null
	var key: String = "%s_%s" % [slug, kind]
	if not _cache.has(key):
		var path: String = "res://assets/pilots/portraits/%s_%s.png" % [slug, kind]
		var ct: CanvasTexture = null
		if ResourceLoader.exists(path):
			ct = CanvasTexture.new()
			ct.diffuse_texture = load(path)
			ct.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_cache[key] = ct
	return _cache[key]


## Draws a texture into rect, optionally mirrored horizontally (mirrored copy is cached,
## negative source rects are unreliable with CanvasTexture).
static func draw(canvas: CanvasItem, t: Texture2D, rect: Rect2, mirror: bool = false,
		modulate: Color = Color.WHITE) -> void:
	if mirror:
		t = _mirrored(t)
	canvas.draw_texture_rect(t, rect, false, modulate)


static var _mirror_cache: Dictionary = {}


static func _mirrored(t: Texture2D) -> Texture2D:
	var id: int = t.get_instance_id()
	if not _mirror_cache.has(id):
		var src: Texture2D = (t as CanvasTexture).diffuse_texture if t is CanvasTexture else t
		var img: Image = src.get_image()
		img.decompress()
		img.flip_x()
		img.generate_mipmaps()
		var ct: CanvasTexture = CanvasTexture.new()
		ct.diffuse_texture = ImageTexture.create_from_image(img)
		ct.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_mirror_cache[id] = ct
	return _mirror_cache[id]
