## Palette-indexed sprite -> texture helpers for the BK-driven menu scenes (melee, vs).
## Offset/limit follow OpenOMF's palette shader (object_set_pal_offset / pal_limit), the
## transparent index follows surface->transparent.
class_name PalTex
extends RefCounted


static func make(pixels: PackedByteArray, w: int, h: int, pal: PackedColorArray, transparent: int = 0,
		offset: int = 0, limit: int = 255, flip_x: bool = false) -> ImageTexture:
	if w <= 0 or h <= 0 or pixels.size() < w * h:
		return null
	var data: PackedByteArray = PackedByteArray()
	data.resize(w * h * 4)
	for i: int in w * h:
		var v: int = pixels[i]
		if v == transparent:
			continue
		if offset != 0 and v <= limit:
			v = mini(v + offset, limit)
		var c: Color = pal[v]
		data[i * 4] = c.r8
		data[i * 4 + 1] = c.g8
		data[i * 4 + 2] = c.b8
		data[i * 4 + 3] = 255
	var img: Image = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)
	if flip_x:
		img.flip_x()
	return ImageTexture.create_from_image(img)


## Top-left draw position of sprite s for an object at (ox, oy) (object_render, facing).
static func sprite_pos(s: AfFile.AfSprite, ox: int, oy: int, face_left: bool = false) -> Vector2:
	if face_left:
		return Vector2(ox - s.x - s.w, oy + s.y)
	return Vector2(ox + s.x, oy + s.y)


## 6-bit VGA component -> 8-bit (COLOR_6TO8).
static func c6to8(v: int) -> int:
	return (v << 2) | ((v & 0x30) >> 4)


## Word-wrapped, aligned text in a w x h box (game/gui/text: FONT_SMALL, center/middle options,
## one-pixel glyph shadow in the given directions).
static func draw_text(canvas: CanvasItem, font: OmfBitmapFont, rect: Rect2, s: String, color: Color,
		shadow: Color = Color(0, 0, 0, 0), shadow_dir: Vector2 = Vector2(1, 1), halign: int = 1,
		valign: int = 1, margin_x: int = 0) -> void:
	if font == null or s.is_empty():
		return
	var max_chars: int = maxi(1, int((rect.size.x - margin_x * 2) / font.advance))
	var lines: PackedStringArray = []
	for para: String in s.split("\n"):
		var line: String = ""
		for word: String in para.split(" ", false):
			if line.is_empty():
				line = word
			elif line.length() + 1 + word.length() <= max_chars:
				line += " " + word
			else:
				lines.append(line)
				line = word
		if not line.is_empty():
			lines.append(line)
	var lh: int = font.cell_h + 1
	var total: int = lines.size() * lh - 1
	var y: float = rect.position.y
	if valign == 1:
		y += floorf((rect.size.y - total) / 2.0)
	for line: String in lines:
		var x: float = rect.position.x + margin_x
		var tw: int = font.text_width(line)
		if halign == 1:
			x = rect.position.x + floorf((rect.size.x - tw) / 2.0)
		elif halign == 2:
			x = rect.position.x + rect.size.x - tw - margin_x
		if shadow.a > 0:
			font.draw(canvas, Vector2(x, y) + shadow_dir, line, shadow)
		font.draw(canvas, Vector2(x, y), line, color)
		y += lh
