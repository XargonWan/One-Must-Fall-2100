## Startup sequence shown over the main menu on the first boot (replaces OMF:2097's EPIC MEGAGAMES /
## Diversions Entertainment logo screens): two own credit screens (fade in, hold, fade out), then the
## OMF:2100 logo struck by procedural lightning. Any key/click/touch skips to the next screen, ESC skips all.
## Not shown headless, with --no-intro, or with dev flags other than --shot/--shot-frames; --intro forces it,
## --intro-at=SECONDS jumps into the timeline, --intro-hold freezes it there (screenshots).
class_name IntroOverlay
extends CanvasLayer

signal finished
signal logo_struck ## owner: the OMF theme starts on the first strike on the logo

const LOGO_PATH: String = "res://assets/ui/logo/omf2100_logo.png"
const THUNDER: String = "res://assets/audio/sfx/thunder_strike.wav"
const ZAP: String = "res://assets/audio/sfx/zap_small.wav"
## Stage lengths (s): credit 1, credit 2, logo.
const STAGES: Array[float] = [2.4, 3.0, 3.8]
const FADE: float = 0.5

static var shown: bool = false

var _t: float = 0.0
var _stage: int = 0
var _view: Control
var _font: Font
var _logo: Texture2D
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## active strikes: {"t0": float, "bolts": Array, "w": float}
var _strikes: Array = []
var _fired: Dictionary = {}
var _player: AudioStreamPlayer
## dev: --intro-hold freezes the timeline after --intro-at (deterministic screenshots)
var _done: bool = false
var _hold: bool = "--intro-hold" in OS.get_cmdline_user_args()


static func should_show() -> bool:
	if shown or DisplayServer.get_name() == "headless":
		return false
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if "--intro" in args:
		return true
	for a: String in args:
		if a == "--no-intro":
			return false
		if not (a.begins_with("--shot=") or a.begins_with("--shot-frames=") or a.begins_with("--intro-at=")
				or a.begins_with("--window-size=") or a == "--intro-hold"):
			return false
	return true


func _ready() -> void:
	shown = true
	layer = 50
	_rng.seed = 2100
	_font = MenuHud.new().font
	_logo = load(LOGO_PATH) if ResourceLoader.exists(LOGO_PATH) else null
	_player = AudioStreamPlayer.new()
	_player.bus = &"SFX"
	_player.volume_db = 6.0 # owner: lightning louder
	add_child(_player)
	_view = Control.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_view.draw.connect(_draw_view)
	add_child(_view)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--intro-at="):
			_advance(float(a.get_slice("=", 1)))


func _process(delta: float) -> void:
	if not _hold:
		_advance(delta)
	_view.queue_redraw()


func _advance(dt: float) -> void:
	_t += dt
	while _stage < STAGES.size() and _t >= STAGES[_stage]:
		_t -= STAGES[_stage]
		_stage += 1
		_strikes.clear()
	if _stage >= STAGES.size():
		_finish()
		return
	if _stage < 2:
		_credit_events()
	if _stage == 2:
		_logo_events()


func _input(event: InputEvent) -> void:
	var press: bool = (event is InputEventKey and event.pressed and not event.echo) \
			or (event is InputEventMouseButton and event.pressed) \
			or (event is InputEventScreenTouch and event.pressed) \
			or (event is InputEventJoypadButton and event.pressed)
	if not press or _hold or _done:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.keycode == KEY_ESCAPE:
		_finish()
		return
	# skip to the next screen (the logo screen goes straight to the menu)
	_t = 0.0
	_stage += 1
	_strikes.clear()
	if _stage >= STAGES.size():
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	set_process(false)
	finished.emit()
	queue_free()


# ---------------------------------------------------------------- logo strikes

func _logo_events() -> void:
	# (time, key, bolts, width, sound)
	for ev: Array in [[0.35, "a", 3, 1.6, THUNDER], [1.55, "b", 2, 1.0, ZAP], [2.5, "c", 1, 0.7, ZAP]]:
		if _t >= ev[0] and not _fired.has(ev[1]):
			_fired[ev[1]] = true
			_strike(ev[0], ev[2], ev[3])
			_play(ev[4])
			if ev[1] == "a":
				logo_struck.emit()


## Owner: credit screens get the same lightning as the logo: thunder + white flash + bolts on the text
## as each screen opens, a smaller strike mid-screen, and a white flash on the transition out.
func _credit_events() -> void:
	var k: String = "c%d_" % _stage
	for ev: Array in [[0.0, "a", 2, 1.4, THUNDER], [1.2, "b", 1, 0.8, ZAP]]:
		if _t >= ev[0] and not _fired.has(k + ev[1]):
			_fired[k + ev[1]] = true
			_strike(ev[0], ev[2], ev[3], _credit_rect())
			_play(ev[4])


func _credit_rect() -> Rect2:
	var sz: Vector2 = _view.size
	var s: float = minf(sz.y / 720.0, sz.x / 1280.0)
	return Rect2(Vector2((sz.x - 560.0 * s) * 0.5, sz.y * 0.46 - 70 * s), Vector2(560.0 * s, 130 * s))


## White flash at the start of each screen and on the way out (transitions), 0..1.
func _transition_flash() -> float:
	var d: float = STAGES[_stage]
	var f: float = clampf(1.0 - _t / 0.22, 0.0, 1.0) # opening flash
	if _stage < 2:
		f = maxf(f, clampf(1.0 - (d - _t) / 0.18, 0.0, 1.0) * 0.8) # flash into the next screen
	return f


func _strike(t0: float, n: int, w: float, target: Rect2 = Rect2()) -> void:
	var sz: Vector2 = _view.size
	var lr: Rect2 = target if target.size != Vector2.ZERO else _logo_rect()
	var bolts: Array = []
	for i: int in n:
		var a: Vector2 = Vector2(_rng.randf_range(sz.x * 0.1, sz.x * 0.9), -10.0)
		var b: Vector2 = Vector2(lr.position.x + lr.size.x * _rng.randf_range(0.15, 0.85),
				lr.position.y + lr.size.y * _rng.randf_range(0.2, 0.7))
		bolts.append(LightningFx.make_bolt(_rng, a, b, 0.2, 7, 0.6))
	_strikes.append({"t0": t0, "bolts": bolts, "w": w})


## Owner: use the ORIGINAL intro lightning sounds for now: INTRO.BK sound table [1]=15, [2]=17
## (object.c plays table value - 1 -> SOUNDS.DAT 14 big strike, 16 smaller crackle). Own procedural
## wavs stay as the no-data fallback.
## Owner: the big strike uses the Pixabay thunder clap (assets/audio/sfx/thunder_clap.ogg); the small
## crackle keeps the original SOUNDS.DAT 16.
const THUNDER_CLAP: String = "res://assets/audio/sfx/thunder_clap.ogg"
const ORIGINAL_SOUND: Dictionary = {ZAP: 16}


func _play(path: String) -> void:
	if path == THUNDER and ResourceLoader.exists(THUNDER_CLAP):
		var p2: AudioStreamPlayer = AudioStreamPlayer.new() # own player: the clap rings across screens
		p2.bus = &"SFX"
		p2.stream = load(THUNDER_CLAP)
		get_tree().root.add_child(p2)
		p2.finished.connect(p2.queue_free)
		p2.play()
		return
	if ORIGINAL_SOUND.has(path) and Sfx.available():
		Sfx.play(ORIGINAL_SOUND[path], {"volume": 127})
		return
	if not ResourceLoader.exists(path):
		return
	_player.stream = load(path)
	_player.play()


func _logo_rect() -> Rect2:
	var sz: Vector2 = _view.size
	if _logo == null:
		return Rect2(sz * Vector2(0.2, 0.35), sz * Vector2(0.6, 0.3))
	var h: float = minf(sz.y * 0.55, sz.x * 0.8 * _logo.get_height() / _logo.get_width())
	var w: float = h * _logo.get_width() / _logo.get_height()
	return Rect2((sz - Vector2(w, h)) * 0.5, Vector2(w, h))


# ---------------------------------------------------------------- drawing

func _stage_alpha() -> float:
	var d: float = STAGES[_stage]
	if _stage == 2: # logo: no fade-in (the strike reveals it), fade out into the menu
		return clampf((d - _t) / FADE, 0.0, 1.0)
	return clampf(minf(_t / FADE, (d - _t) / FADE), 0.0, 1.0)


func _draw_view() -> void:
	if _stage >= STAGES.size():
		return
	var sz: Vector2 = _view.size
	var s: float = minf(sz.y / 720.0, sz.x / 1280.0)
	var a: float = _stage_alpha()
	# backdrop: black, fading out at the end of the logo screen to reveal the menu
	_view.draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, a if _stage == 2 else 1.0))
	match _stage:
		0:
			_credit(sz, s, a, "A GAME BY", "XARGON", [])
		1:
			_credit(sz, s, a, "BASED ON ONE MUST FALL 2097", "BY ROB ELAM AND RYAN ELAM",
					["Original game \u00a9 1994 Diversions Entertainment / Epic MegaGames", "Built on OpenOMF"])
		2:
			_logo_screen(sz, s, a)
	if _stage < 2:
		for st: Dictionary in _strikes:
			var f: float = LightningFx.flicker(_t - st["t0"], 0.5)
			for b: Dictionary in st["bolts"]:
				LightningFx.draw_bolt(_view, b, f, st["w"] * 2.2 * s)
	var wf: float = _transition_flash()
	if wf > 0.0:
		_view.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.95, 1.0, 0.97, wf * 0.85))


func _credit(sz: Vector2, s: float, a: float, small: String, big: String, notes: Array) -> void:
	var g: Color = MenuHud.GREEN
	var cy: float = sz.y * 0.46
	# faint scanlines
	var step: float = maxf(3.0, 4.0 * s)
	var y: float = 0.0
	while y < sz.y:
		_view.draw_line(Vector2(0, y), Vector2(sz.x, y), Color(g, 0.025 * a), 1.0)
		y += step
	var px_small: int = int(26 * s)
	var px_big: int = int((64 if big.length() < 12 else 40) * s)
	_glow_text(Vector2(0, cy - 34 * s), small, px_small, Color(g, 0.9 * a), sz.x, a * 0.5)
	_glow_text(Vector2(0, cy + 34 * s), big, px_big, Color(0.9, 1.0, 0.93, a), sz.x, a)
	# glowing rule lines with a sweep highlight
	var lw: float = 560.0 * s
	var x0: float = (sz.x - lw) * 0.5
	for ly: float in [cy - 82 * s, cy + 66 * s]:
		_view.draw_line(Vector2(x0, ly), Vector2(x0 + lw, ly), Color(g, 0.25 * a), 5.0 * s)
		_view.draw_line(Vector2(x0, ly), Vector2(x0 + lw, ly), Color(g, 0.8 * a), maxf(1.0, 1.2 * s))
		var hx: float = x0 + lw * fmod(_t * 0.45, 1.0)
		_view.draw_line(Vector2(hx - 40 * s, ly), Vector2(hx + 40 * s, ly), Color(1, 1, 1, 0.7 * a), 2.0 * s)
	var ny: float = cy + 120 * s
	for n: String in notes:
		_glow_text(Vector2(0, ny), n, int(15 * s), Color(MenuHud.GREEN_DIM.lightened(0.3), a), sz.x, 0.0)
		ny += 24 * s


func _glow_text(pos: Vector2, txt: String, px: int, col: Color, width: float, glow: float) -> void:
	if glow > 0.0:
		for o: Vector2 in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
			_view.draw_string(_font, pos + o * (px / 32.0), txt, HORIZONTAL_ALIGNMENT_CENTER, width, px,
					Color(MenuHud.GREEN, 0.18 * glow))
	_view.draw_string(_font, pos, txt, HORIZONTAL_ALIGNMENT_CENTER, width, px, col)


func _logo_screen(sz: Vector2, s: float, a: float) -> void:
	var first: float = 0.35
	var lr: Rect2 = _logo_rect()
	# logo appears on the first strike, fading in over 0.6 s, overbright while struck
	var la: float = clampf((_t - first) / 0.6, 0.0, 1.0) * a
	var flash: float = 0.0
	for st: Dictionary in _strikes:
		flash = maxf(flash, LightningFx.flicker(_t - st["t0"], 0.5) * st["w"] / 1.6)
	if _t < first: # pre-strike flicker in the dark
		la = 0.0
	if _logo != null and la > 0.0:
		_view.draw_texture_rect(_logo, lr, false, Color(1, 1, 1, la))
		if flash > 0.0: # white flash on the logo (additive copy)
			var m: Color = Color(4, 4, 4, flash * 0.7 * a)
			_view.draw_texture_rect(_logo, lr.grow(2.0 * s), false, m)
			_view.draw_texture_rect(_logo, lr, false, m)
	elif _logo == null:
		_glow_text(Vector2(0, sz.y * 0.5), "ONE MUST FALL 2100", int(64 * s), Color(1, 1, 1, la), sz.x, la)
	for st: Dictionary in _strikes:
		var f: float = LightningFx.flicker(_t - st["t0"], 0.5) * a
		for b: Dictionary in st["bolts"]:
			LightningFx.draw_bolt(_view, b, f, st["w"] * 2.2 * s)
	# full-screen flash at the moment of the big strike
	var big: float = clampf(1.0 - (_t - first) / 0.25, 0.0, 1.0) if _t >= first else 0.0
	if big > 0.0:
		_view.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.85, 1.0, 0.9, big * 0.7 * a))
