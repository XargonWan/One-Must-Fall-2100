## Ambient BK animation objects for non-fight scenes and isolated arena probes.
## Logical port of the parts of OpenOMF src/game/protos/player.c (player_run: 'd' re-entry, 'm'
## spawn with mx/my, x=/y= slides, 'r' flip, 'br' glow, end-of-script removal) and the VS scene
## spawn callback cb_vs_spawn_object (src/game/scenes/vs.c) (MIT, (C) OpenOMF Project).
## Scenes tick at STATIC_TICKS = 10 ms. Presentation only: no sim state.
class_name BkAmbient
extends RefCounted

const MS_PER_TICK: float = 10.0
const T = preload("res://src/simulation/script_tag.gd")

class Obj:
	extends RefCounted
	var anim_id: int = 0
	var anim: AnimScript
	var pos: Vector2 = Vector2.ZERO
	var start: Vector2 = Vector2.ZERO
	var dir: int = 1
	var tick: int = 0
	var started: bool = false
	var frame_idx: int = -1
	var slide_v: Vector2 = Vector2.ZERO
	var slide_t: Vector2i = Vector2i.ZERO
	var sprite: int = 0
	var flip: bool = false
	var glow: bool = false
	var layer: int = 0 # 0 middle, 1 top
	var spawns: bool = false
	var dead: bool = false

var bk: BkFile
var objs: Array[Obj] = []
var gs_tick: int = 0
var _acc: float = 0.0
## Called with (obj, frame) when a spawning object enters a frame with an 'm' tag (scene hooks, e.g. sounds).
var on_spawn: Callable
## Called at the end of every scene tick (sound hooks: WeldSync).
var on_step: Callable
var log_ticks: bool = false


func _init(file: BkFile) -> void:
	bk = file


## object_create + object_set_animation (+ object_set_spawn_cb when spawns).
func add(anim_id: int, at: Vector2, face_left: bool = false, layer: int = 0, spawns: bool = false) -> Obj:
	if bk == null or not bk.anims.has(anim_id):
		return null
	var o: Obj = Obj.new()
	o.anim_id = anim_id
	o.anim = AnimScript.parse((bk.anims[anim_id] as AfFile.AfMove).anim_string)
	o.pos = at
	o.start = at
	o.dir = -1 if face_left else 1
	o.layer = layer
	o.spawns = spawns
	objs.append(o)
	_enter(o) # ANIM_PHASE_HOLD: tick 0 is applied first
	return o


func update(delta: float) -> void:
	_acc += delta * 1000.0
	var n: int = 0
	while _acc >= MS_PER_TICK and n < 10:
		_acc -= MS_PER_TICK
		n += 1
		step()
	if n == 10:
		_acc = 0.0


## One STATIC_TICKS scene tick for every object.
func step() -> void:
	gs_tick += 1
	for o: Obj in objs.duplicate():
		if o.dead:
			continue
		# slides (object_move -> slide_state)
		if o.slide_t.x > 0:
			o.pos.x += o.slide_v.x
			o.slide_t.x -= 1
		if o.slide_t.y > 0:
			o.pos.y += o.slide_v.y
			o.slide_t.y -= 1
		var f: AnimScript.Frame = o.anim.frame_at(o.tick)
		if f != null and f.has(T.D):
			var v: int = f.get_value(T.D)
			o.tick = v + 1 if v >= 0 else o.anim.total_ticks() + v
		else:
			o.tick += 1
		if o.anim.frame_at(o.tick) == null:
			o.dead = true
			continue
		_enter(o)
	objs = objs.filter(func(x: Obj) -> bool: return not x.dead)
	if on_step.is_valid():
		on_step.call()


func _enter(o: Obj) -> void:
	var idx: int = o.anim.frame_index_at(o.tick)
	var f: AnimScript.Frame = o.anim.get_frame(idx)
	if f == null:
		return
	var entered: bool = idx != o.frame_idx
	o.frame_idx = idx
	if not entered:
		return
	o.sprite = f.sprite
	o.glow = f.has(T.BR)
	o.flip = (o.dir < 0) != f.has(T.R)
	if f.has(T.X_EQ) or f.has(T.Y_EQ):
		var cur: int = o.anim.tick_pos_at_frame(idx)
		for axis: int in 2:
			var tag: int = T.X_EQ if axis == 0 else T.Y_EQ
			if not f.has(tag):
				continue
			var mul: int = o.dir if axis == 0 else 1
			o.pos[axis] = o.start[axis] + f.get_value(tag) * mul
			var nid: int = o.anim.next_frame_with_tag(tag, cur)
			if nid >= 0:
				var r: int = o.anim.tick_pos_at_frame(nid) - cur - f.tick_len
				var target: float = o.start[axis] + o.anim.get_frame(nid).get_value(tag) * mul
				var dur: int = maxi(1, f.tick_len + r)
				if target != o.pos[axis]:
					o.slide_v[axis] = (target - o.pos[axis]) / dur
					o.slide_t[axis] = dur
	var mp: int = f.get_value(T.MP) if f.has(T.MP) else 0
	if o.spawns and mp != -1 and f.has(T.M):
		var m: Vector2 = Vector2.ZERO
		if f.has(T.MX):
			m.x = o.start.x + f.get_value(T.MX) * o.dir
		if f.has(T.MY):
			m.y = o.start.y + f.get_value(T.MY)
		var child: Obj = add(f.get_value(T.M), m + o.pos, false, o.layer, true)
		if log_ticks:
			print("[bk_ambient] tick=%d anim=%d spawn=%d at=%s" % [gs_tick, o.anim_id, f.get_value(T.M), m + o.pos])
		if on_spawn.is_valid():
			on_spawn.call(o, f, child)


## Constant 'bz' tint on an indexed BK frame (OpenOMF player.c, object.c and
## video/vga_palette.c). A sprite can repeat while its palette changes.
## Opt in only for indexed overlays; never recolour the cached BK or 3D world.
func frame_palette(o: Obj) -> PackedColorArray:
	var base: PackedColorArray = bk.palettes[0]
	var f: AnimScript.Frame = o.anim.get_frame(o.frame_idx)
	if f == null or not f.has(T.BZ) or not f.has(T.BPP):
		return base
	var start: int = f.get_value(T.BPS)
	var end: int = start + f.get_value(T.BPN)
	var ref: int = f.get_value(T.BPD)
	if start < 0 or end > base.size() or ref < 0 or ref >= base.size():
		return base
	var strength: int = clampi(PalTex.c6to8(f.get_value(T.BPP)), 0, 255)
	var pal: PackedColorArray = base.duplicate()
	var target: Color = base[ref]
	for i: int in range(start, end):
		var c: Color = base[i]
		var u: int = (strength * maxi(c.r8, maxi(c.g8, c.b8))) >> 8
		pal[i] = Color8(c.r8 + ((u * (target.r8 - c.r8)) >> 8),
			c.g8 + ((u * (target.g8 - c.g8)) >> 8), c.b8 + ((u * (target.b8 - c.b8)) >> 8))
	return pal


## Snapshot a single-track overlay for live presentation and the static phase probe.
func indexed_frame(o: Obj) -> Dictionary:
	var draws: Array = draw_list()
	if o.dead or draws.is_empty() or objs.size() != 1:
		return {}
	var d: Array = draws[0]
	var cache: SpriteCache = SpriteCache.new()
	cache.setup(frame_palette(o), PackedColorArray(), [])
	var tex: Texture2D = cache.texture(-1, "bk", o.anim_id, o.sprite, bk.anims[o.anim_id].sprites[o.sprite], int(o.flip))
	return {"texture": tex, "position": d[2]} if tex != null else {}


## [anim_id, sprite_idx, top-left logical position, flip, glow, layer] for every visible object.
func draw_list() -> Array:
	var out: Array = []
	for o: Obj in objs:
		var m: AfFile.AfMove = bk.anims.get(o.anim_id)
		if m == null or o.sprite < 0 or o.sprite >= m.sprites.size():
			continue
		var s: AfFile.AfSprite = m.sprites[o.sprite]
		if s.w > 320 or s.h > 200:
			continue
		out.append([o.anim_id, o.sprite, PalTex.sprite_pos(s, int(o.pos.x), int(o.pos.y), o.flip), o.flip, o.glow, o.layer, Vector2(s.w, s.h)])
	return out
