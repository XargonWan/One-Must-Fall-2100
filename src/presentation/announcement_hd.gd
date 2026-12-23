## HD (4x) own-art replacements for the arena BK announcement sprites (READY, ROUND, digits, FIGHT,
## YOU WIN, YOU LOSE). The BK animation player still drives everything (frame timing, x/y zoom
## percent, position, blend, sounds); the fight scene queues each announcement draw here with the
## logical rect the original sprite would cover, and this child layer draws the HD frame of the same
## (bk anim, sprite index) with linear+mipmap filtering. Missing HD frames fall back to the sprite.
## Art: tools/art/announcements/build_announcements.py -> assets/ui/announcements/bk<anim>_<sprite>.png
class_name AnnouncementHd
extends Control

const DIR_DEFAULT: String = "res://assets/ui/announcements/"
## --announce-green: owner test variant with a green chrome ramp.
static var DIR: String = "res://assets/ui/announcements_green/" if "--announce-green" in OS.get_cmdline_user_args() else DIR_DEFAULT

static var _tex: Dictionary = {} # "bk<a>_<s>" -> Texture2D or null

var xform: Transform2D = Transform2D.IDENTITY
var _queue: Array = [] # [tex, rect, flip, color]


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


static func texture(anim_id: int, sprite_id: int) -> Texture2D:
	var key: String = "bk%d_%d" % [anim_id, sprite_id]
	if not _tex.has(key):
		var t: Texture2D = null
		var path: String = DIR + key + ".png"
		if ResourceLoader.exists(path):
			var src: Texture2D = load(path) as Texture2D
			var img: Image = src.get_image() if src != null else null
			if img != null:
				img = img.duplicate()
				if img.is_compressed():
					img.decompress()
				img.convert(Image.FORMAT_RGBA8)
				img.generate_mipmaps()
				t = ImageTexture.create_from_image(img)
		_tex[key] = t
	return _tex[key]


func begin(p_xform: Transform2D) -> void:
	xform = p_xform
	_queue.clear()


## Queue an HD frame; returns false when there is none (caller draws the original sprite).
func add(anim_id: int, sprite_id: int, rect: Rect2, flip_h: bool, flip_v: bool, mod: Color) -> bool:
	var t: Texture2D = texture(anim_id, sprite_id)
	if t == null:
		return false
	_queue.append([t, rect, flip_h, flip_v, mod])
	return true


func _draw() -> void:
	draw_set_transform_matrix(xform)
	for q: Array in _queue:
		var r: Rect2 = q[1]
		var t: Texture2D = q[0]
		# mirrored frames: flip via the transform (negative rect sizes do not mirror)
		var sx: float = -1.0 if q[2] else 1.0
		var sy: float = -1.0 if q[3] else 1.0
		var c: Vector2 = r.get_center()
		draw_set_transform_matrix(xform * Transform2D(0.0, Vector2(sx, sy), 0.0, c))
		draw_texture_rect(t, Rect2(-r.size * 0.5, r.size), false, q[4])
	draw_set_transform_matrix(Transform2D.IDENTITY)
