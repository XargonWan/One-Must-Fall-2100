## Dev tool: ANIMATED sprite-vs-3D comparison frames at game tick rate with a FIXED camera (no dynamic camera).
## For each requested move it drives a real MatchSim (so the AF animation script, frame durations, jump physics and
## move triggers are exactly the game's), then renders ONE image per sim tick (ms_per_tick = 28 -> 35.7 ticks/s):
##   panel 1 = the original 2D sprite (the ORIGINAL data, same path as the 2D fallback renderer, versus_proto._sprite_rect)
##   panel 2 = our 3D model through the real HarView3D.update path (pose by (anim, sprite) + the 50 ms pose blend,
##             emulated deterministically: elapsed = 28 ms * ticks since the sprite changed + 14 ms)
##   panel 3 = silhouette overlay (sprite orange, model grey, both light), per-tick IoU in meta.json
## Panels share the same 320x200 logical crop (X0..X1, Y0..Y1) at 3 px per logical px and the same floor line.
## Frames + meta.json are written to <out>/<har>_<move>/ ; tools/dev/har_anim_video.py adds the labels and builds mp4.
##   godot --path . --display-driver wayland -s tools/dev/har_anim_video.gd -- --har=jaguar --moves=idle,walk_fwd \
##       --out=/abs/dir [--colors=0,1,2] [--mirror] [--min-s=3] [--max-s=6]
## Move names: idle walk_fwd walk_back jump punch kick crouch block  (driven by controller actions, like the fight)
##   or an AF animation id (e.g. 20, 22 throws, 9 hit reaction, 48 victory, m42 = animation 42 played directly).
##   --scale-check=/abs/scale.json : instead measures sprite vs model idle bbox (logical px) for all 11 HARs.
## Needs a display (wayland), not headless. Original data must be present (reference/omf2097-data / assets/original).
extends SceneTree

const A = preload("res://src/simulation/arena_const.gd")
const X0: int = 70
const X1: int = 250
const Y0: int = 30
const Y1: int = 200
const S: int = 3 # output px per logical px
const BG: Color = Color(0.13, 0.13, 0.15)
const TICK_MS: float = 28.0
const NAMES: PackedStringArray = ["jaguar", "shadow", "thorn", "pyros", "electra", "katana", "shredder", "flail", "gargoyle", "chronos", "nova"]

var view: HarView3D
var cache: SpriteCache = SpriteCache.new()
var har: String = "jaguar"
var moves: PackedStringArray = ["idle"]
var out_dir: String = ""
var colors: Array = [0, 1, 2]
var mirror: bool = false
var min_s: float = 3.0
var max_s: float = 6.0
var scale_out: String = ""


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--har="):
			har = a.substr(6)
		elif a.begins_with("--moves="):
			moves = a.substr(8).split(",")
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--colors="):
			colors = []
			for c: String in a.substr(9).split(","):
				colors.append(int(c))
		elif a == "--mirror":
			mirror = true
		elif a.begins_with("--min-s="):
			min_s = float(a.substr(8))
		elif a.begins_with("--max-s="):
			max_s = float(a.substr(8))
		elif a.begins_with("--scale-check="):
			scale_out = a.substr(14)
	_run.call_deferred()


func _setup_view(name: String) -> void:
	if view != null:
		view.free_view()
	var bk: BkFile = BkFile.load_path(OriginalData.find("ARENA0.BK"))
	var pal: PackedColorArray = bk.palettes[0] if bk != null and not bk.palettes.is_empty() else PackedColorArray()
	cache = SpriteCache.new()
	cache.setup(pal, SpriteCache.load_altpal(), [colors, colors])
	view = HarView3D.new()
	view.setup(root, [name, name], cache.base_palette, "")
	view.models[1].visible = false


# ---- one tick -> images -------------------------------------------------------------------------

## The 2D original for the current sim state on a 320x200 transparent canvas (versus_proto._sprite_rect geometry).
func _sprite_canvas(h: Har) -> Image:
	var canvas: Image = Image.create(320, 200, false, Image.FORMAT_RGBA8)
	var s: AfFile.AfSprite = h.current_sprite()
	if s == null:
		return canvas
	var flip: int = h.flipmode
	if h.direction == A.FACE_LEFT:
		flip ^= A.FLIP_HORIZONTAL
	var w: int = s.w
	var hh: int = maxi(1, s.h * h.y_percent / 100)
	var x: int
	var y: int
	if (h.flipmode & A.FLIP_VERTICAL) != 0:
		y = h.py() - (s.y - h.o_correction_y) - hh
		if h.anim_id == Har.ANIM_JUMPING:
			y -= AfFile.JUMP_COORD_ADJUSTMENT * 2
	else:
		y = h.py() + (s.y + h.o_correction_y)
	if (flip & A.FLIP_HORIZONTAL) != 0:
		x = h.px() - (s.x + h.o_correction_x) - w
	else:
		x = h.px() + (s.x + h.o_correction_x)
	var tex: ImageTexture = cache.texture(0, "af", h.anim_id, h.cur_sprite_id, s, flip & (A.FLIP_HORIZONTAL | A.FLIP_VERTICAL))
	if tex == null:
		return canvas
	var img: Image = tex.get_image()
	img.convert(Image.FORMAT_RGBA8)
	if hh != s.h:
		img.resize(w, hh, Image.INTERPOLATE_NEAREST)
	canvas.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(x, y))
	return canvas


## 3D model image (4x viewport) for the sim state, via the same HarView3D.update call as versus_proto._update_3d.
func _model_image(h: Har, since_change: int) -> Image:
	var s: AfFile.AfSprite = h.current_sprite()
	if s == null:
		view.update(0, 0, 0, true, h.anim_id, h.cur_sprite_id, false, 0.0)
	else:
		var face_right: bool = (h.direction == A.FACE_RIGHT) != ((h.flipmode & A.FLIP_HORIZONTAL) != 0)
		var flip_v: bool = (h.flipmode & A.FLIP_VERTICAL) != 0
		var gy: float = h.py() + h.o_correction_y
		var top_y: float = h.py() + s.y + h.o_correction_y
		view.update(0, h.px() + h.o_correction_x * (1 if h.direction == A.FACE_RIGHT else -1),
				gy, face_right, h.anim_id, h.cur_sprite_id, true, 0.0, flip_v, h.y_percent / 100.0, top_y, h)
		# deterministic stand-in for the wall-clock 50 ms blend: time since the sprite changed (mid-tick)
		view._blend_t0[0] = Time.get_ticks_usec() - int((since_change * TICK_MS + TICK_MS * 0.5) * 1000.0)
		view._step_blend(0)
	if view.blobs[0] != null:
		(view.blobs[0] as MeshInstance3D).visible = false # ground shadows would pollute the silhouette
	if view.floor_sh[0] != null:
		(view.floor_sh[0] as Node3D).visible = false
	view.models[1].visible = false
	for _k: int in 3:
		await process_frame
	var img: Image = view.viewport.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


static func _crop3(img: Image, scale_in: int) -> Image:
	var c: Image = img.get_region(Rect2i(X0 * scale_in, Y0 * scale_in, (X1 - X0) * scale_in, (Y1 - Y0) * scale_in))
	c.resize((X1 - X0) * S, (Y1 - Y0) * S, Image.INTERPOLATE_NEAREST if scale_in == 1 else Image.INTERPOLATE_BILINEAR)
	return c


## Returns {sheet: Image, iou: float, spr_px: int, mod_px: int, spr_mask: PackedByteArray, mod_mask: PackedByteArray}.
func _panels(h: Har, since_change: int) -> Dictionary:
	var spr: Image = _crop3(_sprite_canvas(h), 1)
	var mod: Image = _crop3(await _model_image(h, since_change), 4)
	var w: int = spr.get_width()
	var ht: int = spr.get_height()
	var floor_row: int = (A.FLOOR - Y0) * S
	var sheet: Image = Image.create(w * 3 + 4, ht, false, Image.FORMAT_RGBA8)
	sheet.fill(BG)
	var smask: PackedByteArray = PackedByteArray()
	var mmask: PackedByteArray = PackedByteArray()
	smask.resize(w * ht)
	mmask.resize(w * ht)
	var inter: int = 0
	var uni: int = 0
	var ns: int = 0
	var nm: int = 0
	var p1: Image = Image.create(w, ht, false, Image.FORMAT_RGBA8)
	var p2: Image = Image.create(w, ht, false, Image.FORMAT_RGBA8)
	var p3: Image = Image.create(w, ht, false, Image.FORMAT_RGBA8)
	for img: Image in [p1, p2, p3]:
		img.fill(BG)
		img.fill_rect(Rect2i(0, floor_row, w, 1), Color(0.45, 0.45, 0.5))
		img.fill_rect(Rect2i((160 - X0) * S, floor_row - 6, 1, 12), Color(0.45, 0.45, 0.5))
	for yy: int in ht:
		for xx: int in w:
			var sc: Color = spr.get_pixel(xx, yy)
			var mc: Color = mod.get_pixel(xx, yy)
			var sa: bool = sc.a > 0.5
			var ma: bool = mc.a > 0.5
			var o: int = yy * w + xx
			smask[o] = 1 if sa else 0
			mmask[o] = 1 if ma else 0
			if sa:
				ns += 1
				p1.set_pixel(xx, yy, Color(sc.r, sc.g, sc.b))
			if ma:
				nm += 1
				p2.set_pixel(xx, yy, Color(mc.r, mc.g, mc.b))
			if sa and ma:
				inter += 1
				p3.set_pixel(xx, yy, Color(0.93, 0.88, 0.72))
			elif sa:
				p3.set_pixel(xx, yy, Color(1.0, 0.5, 0.0))
			elif ma:
				p3.set_pixel(xx, yy, Color(0.55, 0.57, 0.62))
			if sa or ma:
				uni += 1
	sheet.blit_rect(p1, Rect2i(0, 0, w, ht), Vector2i(0, 0))
	sheet.blit_rect(p2, Rect2i(0, 0, w, ht), Vector2i(w + 2, 0))
	sheet.blit_rect(p3, Rect2i(0, 0, w, ht), Vector2i(2 * w + 4, 0))
	return {"sheet": sheet, "iou": float(inter) / float(maxi(uni, 1)), "spr_px": ns, "mod_px": nm, "sm": smask, "mm": mmask}


static func _mask_change(a: PackedByteArray, b: PackedByteArray) -> float:
	if a.size() != b.size() or a.is_empty():
		return 0.0
	var x: int = 0
	var u: int = 0
	for i: int in a.size():
		var va: bool = a[i] != 0
		var vb: bool = b[i] != 0
		if va != vb:
			x += 1
		if va or vb:
			u += 1
	return float(x) / float(maxi(u, 1))


# ---- driving the sim ----------------------------------------------------------------------------

func _action_for(name: String, h: Har, t: int, idle_run: int) -> int:
	var fwd: int = A.ACT_LEFT if mirror else A.ACT_RIGHT
	var back: int = A.ACT_RIGHT if mirror else A.ACT_LEFT
	match name:
		"walk_fwd":
			return fwd
		"walk_back":
			return back
		"crouch", "block":
			return A.ACT_DOWN
		"jump":
			return A.ACT_UP if h.anim_id == Har.ANIM_IDLE and idle_run >= 10 else A.ACT_NONE
		"punch":
			return A.ACT_PUNCH if h.anim_id == Har.ANIM_IDLE and idle_run >= 6 else A.ACT_NONE
		"kick":
			return A.ACT_KICK if h.anim_id == Har.ANIM_IDLE and idle_run >= 6 else A.ACT_NONE
	return A.ACT_NONE


func _record_move(name: String, hid: int) -> void:
	var af: AfFile = OriginalData.load_af(hid)
	var sim: MatchSim = MatchSim.new([af, af], [hid, hid], [{}, {}], 3)
	sim.reset_positions()
	var h: Har = sim.hars[0]
	if mirror:
		h.direction = A.FACE_LEFT
	var e: Har = sim.hars[1]
	var direct_id: int = -1
	var nm: String = name
	if name.is_valid_int():
		direct_id = int(name)
	elif name.begins_with("m") and name.substr(1).is_valid_int():
		direct_id = int(name.substr(1))
	var dir: String = "%s/%s_%s" % [out_dir, har, name]
	DirAccess.make_dir_recursive_absolute(dir)
	var sk: Skeleton3D = view.skeletons[0]
	var bones: Array = []
	var parents: Array = []
	for b: int in sk.get_bone_count():
		bones.append(sk.get_bone_name(b))
		parents.append(sk.get_bone_parent(b))
	var bf: FileAccess = FileAccess.open("%s/%s_bones.json" % [out_dir, har], FileAccess.WRITE)
	bf.store_string(JSON.stringify({"bones": bones, "parent": parents}))
	bf.close()
	var meta: Array = []
	var min_t: int = int(min_s * 1000.0 / TICK_MS)
	var max_t: int = int(max_s * 1000.0 / TICK_MS)
	var idle_run: int = 0
	var since: int = 0
	var last_key: String = ""
	var prev_s: PackedByteArray = PackedByteArray()
	var prev_m: PackedByteArray = PackedByteArray()
	var cycle: int = 0
	var started: bool = false
	for settle: int in 12:
		sim.step([A.ACT_NONE, A.ACT_NONE])
		e.pos_x = Fixedpt.from_int(900)
		h.pos_x = Fixedpt.from_int(160)
	for t: int in max_t:
		var act: int = A.ACT_NONE
		if direct_id >= 0:
			var running: bool = started and h.anim_id == direct_id and not h.is_finished() and h.current_sprite() != null
			if not running:
				if started:
					cycle += 1
				if t >= min_t and cycle >= 1:
					break
				h.clear_rehits()
				h.set_ani(direct_id, false)
				h.executing_move = true
				started = true
		else:
			act = _action_for(name, h, t, idle_run)
			idle_run = idle_run + 1 if (h.anim_id == Har.ANIM_IDLE) else 0
		sim.step([act, A.ACT_NONE])
		e.pos_x = Fixedpt.from_int(900)
		h.pos_x = Fixedpt.from_int(160)
		var sid: int = h.cur_sprite_id
		var key: String = "%d:%d:%d" % [h.anim_id, sid, h.flipmode]
		if key != last_key:
			since = 0
			last_key = key
		else:
			since += 1
		var r: Dictionary = await _panels(h, since)
		(r.sheet as Image).save_png("%s/f%04d.png" % [dir, t])
		var spr_chg: float = _mask_change(prev_s, r.sm)
		var mod_chg: float = _mask_change(prev_m, r.mm)
		prev_s = r.sm
		prev_m = r.mm
		meta.append({"tick": t, "anim": h.anim_id, "sprite": sid, "flip": h.flipmode, "iou": r.iou, "spr_px": r.spr_px, "mod_px": r.mod_px,
				"spr_chg": spr_chg, "mod_chg": mod_chg, "has_pose": view.has_pose(0, h.anim_id, sid), "cycle": cycle})
		if direct_id < 0 and t >= min_t and h.anim_id == Har.ANIM_IDLE and idle_run > 4 and name in ["punch", "kick", "jump"]:
			break
	var f: FileAccess = FileAccess.open(dir + "/meta.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"har": har, "move": nm, "mirror": mirror, "colors": colors, "ms_per_tick": TICK_MS,
			"crop": [X0, Y0, X1, Y1], "scale": S, "ticks": meta}))
	f.close()
	print("MOVE ", name, " ticks=", meta.size())


func _run() -> void:
	if scale_out != "":
		await _scale_check()
		quit()
		return
	var hid: int = NAMES.find(har)
	_setup_view(har)
	for m: String in moves:
		await _record_move(m, hid)
	quit()


# ---- scale check ----------------------------------------------------------------------------------

func _opaque_bbox(s: AfFile.AfSprite) -> Rect2i:
	var x0: int = s.w
	var y0: int = s.h
	var x1: int = -1
	var y1: int = -1
	for y: int in s.h:
		for x: int in s.w:
			if s.pixels[y * s.w + x] != 0:
				x0 = mini(x0, x)
				x1 = maxi(x1, x)
				y0 = mini(y0, y)
				y1 = maxi(y1, y)
	if x1 < 0:
		return Rect2i()
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)


func _scale_check() -> void:
	var res: Array = []
	for hid: int in NAMES.size():
		_setup_view(NAMES[hid])
		var af: AfFile = OriginalData.load_af(hid)
		var sim: MatchSim = MatchSim.new([af, af], [hid, hid], [{}, {}], 3)
		sim.reset_positions()
		var h: Har = sim.hars[0]
		for _k: int in 12:
			sim.step([A.ACT_NONE, A.ACT_NONE])
			h.pos_x = Fixedpt.from_int(160)
		var mv: AfFile.AfMove = af.get_move(Har.ANIM_IDLE)
		# every distinct idle sprite: sprite bbox vs model silhouette bbox (logical px, fight view)
		var rows: Array = []
		var seen: Dictionary = {}
		for t: int in 200:
			sim.step([A.ACT_NONE, A.ACT_NONE])
			h.pos_x = Fixedpt.from_int(160)
			var sid: int = h.cur_sprite_id
			if h.anim_id != Har.ANIM_IDLE or seen.has(sid):
				continue
			seen[sid] = true
			var s: AfFile.AfSprite = h.current_sprite()
			var sb: Rect2i = _opaque_bbox(s)
			var img: Image = await _model_image(h, 5)
			var mb: Rect2i = _alpha_bbox(img)
			rows.append({"sprite": sid, "spr_w": sb.size.x, "spr_h": sb.size.y, "spr_x": s.x + sb.position.x, "spr_y": s.y + sb.position.y,
					"mod_w": mb.size.x / 4.0, "mod_h": mb.size.y / 4.0, "mod_x": mb.position.x / 4.0 - h.px(), "mod_y": mb.position.y / 4.0 - h.py(),
					"has_pose": view.has_pose(0, h.anim_id, sid), "sprite_wh_raw": [s.w, s.h]})
		res.append({"har": NAMES[hid], "idle": rows})
		print("SCALE ", NAMES[hid], " ", rows.size())
	var f: FileAccess = FileAccess.open(scale_out, FileAccess.WRITE)
	f.store_string(JSON.stringify(res))
	f.close()


func _alpha_bbox(img: Image) -> Rect2i:
	var x0: int = img.get_width()
	var y0: int = img.get_height()
	var x1: int = -1
	var y1: int = -1
	for y: int in img.get_height():
		for x: int in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				x0 = mini(x0, x)
				x1 = maxi(x1, x)
				y0 = mini(y0, y)
				y1 = maxi(y1, y)
	if x1 < 0:
		return Rect2i()
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)
