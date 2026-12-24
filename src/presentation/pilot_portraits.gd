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
			_kind_of[ct.get_instance_id()] = kind
		_cache[key] = ct
	return _cache[key]


## Portrait standard (tools/conversion/build_pilot_portraits.py KIND_BOX): per crop kind,
## head (hair top -> chin) share of the crop height and air above the hair; head centred.
const KIND_BOX: Dictionary = {"big": Vector2(0.74, 0.07), "thumb": Vector2(0.80, 0.06), "vs": Vector2(0.70, 0.07),
	"hd": Vector2(0.70, 0.07), "cell": Vector2(0.66, 0.06)}
static var _kind_of: Dictionary = {} # texture instance id -> crop kind (from by_slug)


## Source rect (texture px) that fills a frame of `frame` size from the head box: the whole
## head plus a small margin, frame aspect kept, centred on the head, hair top near the top.
## Only background/shoulders/hair ends are cropped; never letterboxed.
static func fill_src(tsz: Vector2, frame: Vector2, kind: String = "vs") -> Rect2:
	var kb: Vector2 = KIND_BOX.get(kind, KIND_BOX["vs"])
	var asp: float = frame.x / maxf(frame.y, 0.001)
	var head_h: float = kb.x * tsz.y
	var sh: float = maxf(head_h * 1.12, head_h * 0.8 * 1.2 / asp)
	sh = minf(sh, tsz.y)
	var sw: float = sh * asp
	if sw > tsz.x:
		sw = tsz.x
		sh = sw / asp
	var top: float = clampf(kb.y * tsz.y - head_h * 0.06, 0.0, tsz.y - sh)
	return Rect2((tsz.x - sw) * 0.5, top, sw, sh)


## THE pilot-face draw: fill `rect` with the head-box crop (fill_src), clipped to `poly`
## (frame outline in the same space; empty = the rect itself), mirrored for the P2 side.
## Kind is known for textures from by_slug/get_tex/for_tournament, else `kind`.
static func draw_fill(canvas: CanvasItem, t: Texture2D, rect: Rect2, poly: PackedVector2Array = PackedVector2Array(),
		mirror: bool = false, modulate: Color = Color.WHITE, kind: String = "") -> void:
	if t == null or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	if poly.is_empty():
		poly = PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	elif poly.size() > 3 and poly[0].is_equal_approx(poly[poly.size() - 1]):
		poly = poly.slice(0, poly.size() - 1) # closed outline -> polygon
	var tsz: Vector2 = t.get_size()
	var src: Rect2 = fill_src(tsz, rect.size, kind if kind != "" else String(_kind_of.get(t.get_instance_id(), "vs")))
	var uvs: PackedVector2Array = PackedVector2Array()
	for v: Vector2 in poly:
		var uv: Vector2 = (v - rect.position) / rect.size
		if mirror:
			uv.x = 1.0 - uv.x
		uvs.append((src.position + uv * src.size) / tsz)
	canvas.draw_colored_polygon(poly, modulate, uvs, t)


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
