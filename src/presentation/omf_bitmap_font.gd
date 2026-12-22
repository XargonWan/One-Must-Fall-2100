## OMF:2097-style bitmap text (GRAPHCHR.DAT / CHARSMAL.DAT atlases, 16 glyph columns,
## first glyph = char 32). Atlases come from tools/extraction/extract_local.py (local only).
class_name OmfBitmapFont
extends RefCounted

var texture: Texture2D
var cell_w: int = 8
var cell_h: int = 8
var advance: int = 8


static func load_font(path: String, glyph_h: int) -> OmfBitmapFont:
	if not ResourceLoader.exists(path):
		return null
	var f: OmfBitmapFont = OmfBitmapFont.new()
	f.texture = load(path)
	f.cell_h = glyph_h
	f.advance = glyph_h
	return f


func text_width(text: String) -> int:
	return text.length() * advance


func draw(canvas: CanvasItem, pos: Vector2, text: String, color: Color) -> void:
	var x: float = pos.x
	for i: int in text.length():
		var code: int = text.unicode_at(i) - 32
		if code > 0 and code < 224:
			var src: Rect2 = Rect2((code % 16) * cell_w, (code / 16) * cell_h, cell_w, cell_h)
			canvas.draw_texture_rect_region(texture, Rect2(x, pos.y, cell_w, cell_h), src, color)
		x += advance
