## Story slideshow (THE STORY SO FAR, reusable for story mode): full-screen cover-fit scene
## art with a slow calm Ken Burns drift, cross-fade between pages, the page text typed into a
## green holo lower-third box (mixed case, like the newsroom). Any key / click reveals the whole
## text, then advances; ESC skips the whole story. Data: data/story/<id>.json built by
## tools/conversion/build_story.py (docs/design/STORY.md).
##   StoryPlayer.play(parent, "prologue", func() -> void: ...)
## Dev: main menu `-- --story=prologue [--story-page=N]` (N 1-based, text fully revealed).
class_name StoryPlayer
extends CanvasLayer

signal finished

const DATA_DIR: String = "res://data/story/"
const REVEAL_CPS: float = 40.0
const FADE_S: float = 0.9
const KB_PERIOD: float = 28.0 # Ken Burns cycle: slow, small range (owner gets motion-sick)
const KB_ZOOM: float = 0.06

var pages: Array = []
var title: String = ""
var page: int = 0
var reveal: float = 0.0
## Owner: on a new image show the picture alone (no text box) until a key press or 10 s.
const IMAGE_HOLD_S: float = 10.0
var _image_only: bool = true
var _hold_t: float = 0.0
var _t: float = 0.0
var _fade: float = 1.0 # 0..1 cross-fade from _prev_tex to the current page image
var _prev_tex: Texture2D
var _tex_cache: Dictionary = {}
var _view: Control
var _hud: MenuHud = MenuHud.new()
var _done_cb: Callable


## Adds a player for `story_id` to `parent`; `on_done` runs after the last page or ESC.
static func play(parent: Node, story_id: String, on_done: Callable = Callable(), start_page: int = 0) -> StoryPlayer:
	var sp: StoryPlayer = StoryPlayer.new()
	sp.layer = 50
	sp._done_cb = on_done
	var d: Dictionary = load_story(story_id)
	sp.pages = d.get("pages", [])
	sp.title = d.get("title", "")
	sp.page = clampi(start_page, 0, maxi(sp.pages.size() - 1, 0))
	if start_page > 0:
		sp._fade = 1.0
		sp.reveal = 1e9
		sp._image_only = false
	parent.add_child(sp)
	return sp


## Loads data/story/<id>.json; every page gets `image` resolved to the last available image
## (pages without art keep the previous scene's image, "" = dark holo backdrop) and `text`.
static func load_story(story_id: String) -> Dictionary:
	var p: String = DATA_DIR + story_id + ".json"
	if not FileAccess.file_exists(p):
		return {"id": story_id, "title": "", "pages": []}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	if not d is Dictionary:
		return {"id": story_id, "title": "", "pages": []}
	return {"id": story_id, "title": str(d.get("title", "")), "pages": resolve_pages(d.get("pages", []), d.get("portraits", {}))}


static func resolve_pages(raw: Array, portraits: Dictionary = {}) -> Array:
	var out: Array = []
	var last: String = ""
	for r: Variant in raw:
		if not r is Dictionary or str(r.get("text", "")).strip_edges() == "":
			continue
		var img: String = str(r.get("image", ""))
		if img != "" and ResourceLoader.exists(img):
			last = img
		var speaker: String = str(r.get("speaker", ""))
		out.append({"speaker": speaker, "portrait": str(portraits.get(speaker, "")), "text": str(r.text), "image": last, "chapter": str(r.get("chapter", "")),
				"title": str(r.get("title", "")), "scene": int(r.get("scene", 0))})
	return out


func _ready() -> void:
	_view = Control.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_view.draw.connect(_draw_view)
	add_child(_view)
	_start_music()
	if pages.is_empty():
		_finish.call_deferred()


## OMF:2097 cutscenes play END.PSM (upstream cutscene.c: music_tracker_play(PSM_END)); the
## local original rip end.ogg is a temporary fallback. The previous track is restored at the end.
const MUSIC_STORY: Array[String] = ["res://assets/audio/story_theme.ogg", "res://assets/audio/unlicensed/original/end.ogg"]
var _music_restore: String = ""
var _music_restore_db: float = 0.0


func _start_music() -> void:
	var music: Node = get_node_or_null("/root/Music")
	if music == null:
		return
	_music_restore = music.current()
	_music_restore_db = music._player.volume_db
	for m: String in MUSIC_STORY:
		if ResourceLoader.exists(m):
			music.stop()
			music.play(m, 6.0) # owner: END.PSM rip is quiet, play it louder than the menu
			return


func _tex(path: String) -> Texture2D:
	if path == "":
		return null
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path)
	return _tex_cache[path]


func _process(delta: float) -> void:
	_t += delta
	_fade = minf(1.0, _fade + delta / FADE_S)
	if _image_only:
		_hold_t += delta
		if _hold_t >= IMAGE_HOLD_S:
			_image_only = false
	elif _fade > 0.5 and not pages.is_empty():
		reveal += delta * REVEAL_CPS
	_view.queue_redraw()


func _input(event: InputEvent) -> void:
	var press: bool = (event is InputEventKey or event is InputEventJoypadButton or
			event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed() and not event.is_echo()
	if not press:
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.keycode == KEY_ESCAPE):
		_finish()
		return
	advance()


## Key press: reveal the whole page, or go to the next page (end -> finish).
func advance() -> void:
	if pages.is_empty():
		return
	if _image_only: # first key on a new image brings in the text
		_image_only = false
		return
	if reveal < str(pages[page].text).length():
		reveal = 1e9
		return
	if page + 1 >= pages.size():
		_finish()
		return
	var old: String = pages[page].image
	page += 1
	reveal = 0.0
	if pages[page].image != old:
		_prev_tex = _tex(old)
		_fade = 0.0
		_image_only = true
		_hold_t = 0.0
	var sfx: Node = get_node_or_null("/root/Sfx") # autoload ids do not compile in -s test runs
	if sfx != null:
		sfx.play_simple(19)


func _finish() -> void:
	if is_queued_for_deletion():
		return
	var music: Node = get_node_or_null("/root/Music")
	if music != null:
		music.stop()
		if _music_restore != "":
			music.play(_music_restore, _music_restore_db)
	finished.emit()
	if _done_cb.is_valid():
		_done_cb.call()
	queue_free()


func _draw_cover(tex: Texture2D, size: Vector2, alpha: float, drift: float) -> void:
	var ts: Vector2 = tex.get_size()
	# owner: no pan/zoom movement, still image cover-fitted and centred
	var sc: float = maxf(size.x / ts.x, size.y / ts.y)
	var ds: Vector2 = ts * sc
	var slack: Vector2 = ds - size
	var pan: Vector2 = Vector2(0.5, 0.5)
	_view.draw_texture_rect(tex, Rect2(-slack * pan, ds), false, Color(1, 1, 1, alpha))


func _draw_view() -> void:
	var size: Vector2 = _view.size
	if size.x < 160 or size.y < 120: # minimized or headless viewport
		return
	var s: float = maxf(size.y / 720.0, 0.5)
	_view.draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.03, 0.015))
	# dark holo backdrop grid (shows when a page has no art yet)
	var g: Color = MenuHud.GREEN_DIM
	g.a = 0.18
	var step: float = 48.0 * s
	var x: float = fmod(_t * 4.0 * s, step)
	while x < size.x:
		_view.draw_line(Vector2(x, 0), Vector2(x, size.y), g, 1.0)
		x += step
	var y: float = 0.0
	while y < size.y:
		_view.draw_line(Vector2(0, y), Vector2(size.x, y), g, 1.0)
		y += step
	if pages.is_empty():
		return
	var drift: float = _t * TAU / KB_PERIOD + page * 1.7
	var cur: Texture2D = _tex(pages[page].image)
	if _prev_tex != null and _fade < 1.0:
		_draw_cover(_prev_tex, size, 1.0, drift)
	if cur != null:
		_draw_cover(cur, size, _fade, drift)
	if _image_only:
		return
	# bottom shade for the lower-third text box
	var shade: PackedColorArray = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.7), Color(0, 0, 0, 0.7)])
	_view.draw_polygon(PackedVector2Array([Vector2(0, size.y * 0.55), Vector2(size.x, size.y * 0.55),
			Vector2(size.x, size.y), Vector2(0, size.y)]), shade)
	var m: float = 24.0 * s
	var box: Rect2 = Rect2(m, size.y * 0.75, size.x - 2.0 * m, size.y * 0.25 - m)
	_view.draw_colored_polygon(MenuHud.cut_rect(box, 14.0 * s), MenuHud.PANEL)
	MenuHud.glow_line(_view, MenuHud.cut_rect(box, 14.0 * s), MenuHud.GREEN, maxf(1.0, 1.4 * s))
	var f: Font = _hud.font
	var p: Dictionary = pages[page]
	var head: String = (p.chapter + "  //  " + p.title).to_upper() if p.title != "" else p.chapter.to_upper()
	if p.speaker != "":
		var side: float = box.size.y - 16 * s
		var face: Rect2 = Rect2(box.position + Vector2.ONE * 8 * s, Vector2(side * 8 / 7, side))
		HoloUi.portrait(_view, PilotPortraits.by_slug(p.portrait, "vs"), face, s, false)
		box = box.grow_side(SIDE_LEFT, -face.size.x - 8 * s)
		head = str(p.speaker).to_upper() + "    //    " + head
	TextFit.draw(_view, f, box.position + Vector2(20.0 * s, 26.0 * s), head, int(15 * s), MenuHud.GREEN, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 40.0 * s)
	var txt: String = str(p.text)
	var shown: String = txt.substr(0, int(reveal))
	var tw: float = box.size.x - 40.0 * s
	# the page text (wrapped like _draw_wrapped, 1.35 line pitch) must fit above the hint line: shrink the font if needed
	var fb: Dictionary = TextFit.fit_block(f, txt, int(24 * s), tw, box.size.y - 62.0 * s - 22.0 * s + 24.0 * s, mini(TextFit.MIN_PX, int(24 * s)), 1.35)
	var fs: int = fb.px
	_draw_wrapped(f, shown, txt, box.position + Vector2(20.0 * s, 62.0 * s), tw, fs, Color(0.88, 1.0, 0.92))
	var hint: String = "%d / %d    ANY KEY: NEXT    ESC: SKIP" % [page + 1, pages.size()]
	var hw: float = f.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s)).x
	_view.draw_string(f, Vector2(box.end.x - hw - 20.0 * s, box.end.y - 12.0 * s), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s), MenuHud.GREEN_DIM.lightened(0.3))


## Word-wraps the FULL text (so lines do not jump while typing) and draws its revealed prefix.
func _draw_wrapped(f: Font, shown: String, full: String, pos: Vector2, width: float, fs: int, col: Color) -> void:
	var lines: Array[String] = []
	var cur: String = ""
	for w: String in full.split(" "):
		var t: String = w if cur == "" else cur + " " + w
		if cur != "" and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
			lines.append(cur)
			cur = w
		else:
			cur = t
	lines.append(cur)
	var left: int = shown.length()
	for i: int in lines.size():
		if left <= 0:
			break
		var ln: String = lines[i]
		_view.draw_string(f, pos + Vector2(0, i * fs * 1.35), ln.substr(0, left), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		left -= ln.length() + 1
