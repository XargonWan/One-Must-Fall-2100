## Builds HAR sprite textures from palette indices: arena palette with the two players'
## colour ranges (3 x 16 shades each) loaded from ALTPALS.DAT palette 0, as OpenOMF does
## (formats/palette.c palette_load_altpal_player_color, shaders/palette.frag offset/limit).
class_name SpriteCache
extends RefCounted

var base_palette: PackedColorArray
var _tex: Dictionary = {}


## colors: per player [primary, secondary, tertiary] altpal colour ids (0..15).
## ramps: optional per player 48 resolved shades (photo palette colours, TournamentRun.har_ramp).
func setup(arena_palette: PackedColorArray, altpal: PackedColorArray, colors: Array, ramps: Array = []) -> void:
	base_palette = arena_palette.duplicate()
	var n_players: int = maxi(2, colors.size()) # AssaultSim: one colour set per fighter
	if base_palette.size() < 256:
		base_palette.resize(256)
		for i: int in 256:
			base_palette[i] = Color8(i, i, i)
	if base_palette.size() < n_players * 48:
		base_palette.resize(n_players * 48)
	if altpal.size() == 256:
		for p: int in colors.size():
			var cols: Array = colors[p]
			# player_color enum: TERTIARY = 0, SECONDARY = 1, PRIMARY = 2 (dst range index)
			var by_dst: Array = [cols[2], cols[1], cols[0]]
			for dst: int in 3:
				var src: int = int(by_dst[dst])
				var sig: PackedColorArray = PaintJob.signature_ramp(src) if src > 16 else PackedColorArray()
				if sig.is_empty():
					src = posmod(src, 16)
				for k: int in 16:
					var di: int = dst * 16 + p * 48 + k
					if di == 0:
						continue # colors[0] is preserved
					base_palette[di] = sig[k] if not sig.is_empty() else altpal[src * 16 + k]
	for p: int in mini(n_players, ramps.size()):
		var rp: PackedColorArray = ramps[p]
		if rp.size() >= 48:
			for i: int in range(1, 48):
				base_palette[p * 48 + i] = rp[i]
	_tex.clear()


static func load_altpal() -> PackedColorArray:
	var p: String = OriginalData.find("ALTPALS.DAT")
	if p.is_empty():
		return PackedColorArray()
	var r: ByteReader = ByteReader.new(FileAccess.get_file_as_bytes(p))
	return BkFile.read_palette(r)


func texture(player: int, owner_key: String, move_id: int, sprite_id: int, s: AfFile.AfSprite, flip: int = 0) -> ImageTexture:
	var key: String = "%d/%s/%d/%d/%d" % [player, owner_key, move_id, sprite_id, flip]
	if _tex.has(key):
		return _tex[key]
	var t: ImageTexture = null
	if s.w > 0 and s.h > 0 and s.pixels.size() >= s.w * s.h:
		var off: int = player * 48
		var lim: int = (player + 1) * 48
		var data: PackedByteArray = PackedByteArray()
		data.resize(s.w * s.h * 4)
		for i: int in s.w * s.h:
			var v: int = s.pixels[i]
			if v == 0:
				continue
			if player >= 0 and v <= lim: # player < 0: BK sprite, no player palette offset
				v = mini(v + off, lim)
			var c: Color = base_palette[v]
			data[i * 4] = c.r8
			data[i * 4 + 1] = c.g8
			data[i * 4 + 2] = c.b8
			data[i * 4 + 3] = 255
		var img: Image = Image.create_from_data(s.w, s.h, false, Image.FORMAT_RGBA8, data)
		if (flip & 1) != 0:
			img.flip_x()
		if (flip & 2) != 0:
			img.flip_y()
		t = ImageTexture.create_from_image(img)
	_tex[key] = t
	return t
