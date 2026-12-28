## Full-screen holographic UPDATE SCREEN (docs/design/UPDATER.md): shows the UpdateProgress state machine
## (checking scan line, up to date, update available, downloading with a smooth progress bar, verifying,
## installing, error, cancelled, disabled in local builds). Used as an overlay by the main menu
## (auto-prompt and CONFIGURATION > CHECK FOR UPDATE) and runnable alone for previews:
## `res://scenes/ui/update_screen.tscn -- --update-screen=downloading --progress=0.42 [--shot=...]`.
## Pure texts/buttons come from UpdateView. Keys: arrows/stick move focus, ENTER/A activates, ESC/B = LATER / CANCEL / CLOSE.
class_name UpdateScreen
extends Control

## `later` = the player postponed the offer (the main menu then never re-prompts this session).
signal closed(later: bool)

const S = UpdateProgress.S

var prog: UpdateProgress
var updater: Updater
var focus: int = 0
var _t: float = 0.0
var _shown: float = 0.0
var _btns: Array = []
var _rects: Array[Rect2] = []
var _last_key: String = ""
var _last_state: int = -1
## Opened by the main menu at launch: a tap/key skips the CHECKING state, UP TO DATE closes itself after 2 s.
var startup: bool = false
var _ok_t: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 200
	if prog == null:
		var name: String = "available"
		var ratio: float = 0.42
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("--update-screen="):
				name = a.get_slice("=", 1)
			elif a.begins_with("--progress="):
				ratio = a.get_slice("=", 1).to_float()
		prog = UpdateView.fake(name, ratio)
	if updater != null:
		updater.progress_changed.connect(func(_p: UpdateProgress) -> void: queue_redraw())
	_refresh()
	_shown = _target() if _target() >= 0.0 else 0.0


## Called by the main menu when its Updater is attached.
func bind(u: Updater) -> void:
	updater = u
	prog = u.prog


func _ready_to_install() -> bool:
	return updater != null and updater.state in [Updater.St.READY, Updater.St.COUNTDOWN]


func _target() -> float:
	return UpdateView.download_texts(prog).ratio


func _refresh() -> void:
	var key: String = "%d/%s/%s" % [prog.state, str(_ready_to_install()), str(prog.android)]
	if key != _last_key:
		_last_key = key
		_btns = UpdateView.buttons(prog.state, _ready_to_install(), prog.state == S.ERROR and prog.android)
		focus = clampi(focus, 0, maxi(_btns.size() - 1, 0)) if _last_state == prog.state else 0
		_last_state = prog.state


func _process(delta: float) -> void:
	_t += delta
	if startup and prog.state == S.UP_TO_DATE:
		_ok_t += delta
		if _ok_t >= 2.0:
			_close(false)
			return
	_refresh()
	var tg: float = _target()
	if prog.state == S.VERIFYING or prog.state == S.INSTALLING:
		tg = 1.0
	if tg >= 0.0:
		_shown = lerpf(_shown, tg, 1.0 - exp(-delta * 9.0))
	queue_redraw()


func _activate(id: String) -> void:
	Sfx.play_simple(20)
	match id:
		UpdateView.B_UPDATE:
			if updater != null:
				updater.accept_update()
		UpdateView.B_LATER:
			if updater != null:
				updater.decline()
			_close(true)
		UpdateView.B_CANCEL:
			if updater != null:
				updater.cancel()
			else:
				prog.cancel()
		UpdateView.B_RETRY:
			if updater != null:
				if prog.install_error:
					updater.retry_install()
				else:
					updater.retry()
			else:
				prog.retry()
		UpdateView.B_SETTINGS:
			if updater != null:
				updater.android_open_settings()
		UpdateView.B_FOLDER:
			if updater != null:
				updater.android_open_folder()
		UpdateView.B_ABORT:
			if updater != null:
				updater.abort_install()
			_close(false)
		UpdateView.B_INSTALL:
			if updater != null:
				updater.install_now()
		UpdateView.B_CLOSE:
			_close(false)


func _close(later: bool) -> void:
	closed.emit(later)
	queue_free()


func _input(event: InputEvent) -> void:
	if startup and prog.state == S.CHECKING and ((event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
			or (event is InputEventKey and event.pressed) or (event is InputEventJoypadButton and event.pressed)):
		_close(false) # skipped: the check keeps running silently, the menu stays free
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		for i: int in _rects.size():
			if _rects[i].has_point((event as InputEventMouseMotion).position):
				focus = i
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		for i: int in _rects.size():
			if _rects[i].has_point((event as InputEventMouseButton).position):
				focus = i
				_activate(String(_btns[i][0]))
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	if event.is_action_pressed("ui_cancel"):
		var c: String = UpdateView.cancel_action(prog.state, _ready_to_install())
		if c != "":
			_activate(c)
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up"):
		focus = UpdateView.nav(focus, _btns.size(), -1)
		Sfx.play_simple(19)
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down"):
		focus = UpdateView.nav(focus, _btns.size(), 1)
		Sfx.play_simple(19)
	elif event.is_action_pressed("ui_accept") and focus < _btns.size():
		_activate(String(_btns[focus][0]))
	get_viewport().set_input_as_handled() # the menu underneath never sees keys while this screen is up


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	var s: float = HoloUi.scale(size)
	var e: float = HoloUi.edge(size)
	var f: Font = HoloUi.font()
	var ready: bool = _ready_to_install()
	HoloUi.backdrop(self, size, _t)
	HoloUi.header(self, size, s, "UPDATE", _sub())
	var avail_top: float = 96.0 * s
	var avail_bot: float = size.y - e - 32.0 * s - 14.0 * s
	var ph: float = minf(avail_bot - avail_top, 500.0 * s)
	var pw: float = minf(size.x - 2.0 * e, 1000.0 * s)
	var P: Rect2 = Rect2((size.x - pw) * 0.5, avail_top + (avail_bot - avail_top - ph) * 0.5, pw, ph)
	var warn: bool = prog.state == S.ERROR or prog.state == S.NEED_INSTALL_PERMISSION
	var col: Color = HoloUi.AMBER if warn else HoloUi.GREEN
	HoloUi.panel(self, P, s, "UPDATE", col)
	var pad: float = 30.0 * s
	var x0: float = P.position.x + pad
	var w: float = P.size.x - 2.0 * pad
	var y: float = P.position.y + 28.0 * s
	var title: String = UpdateView.title(prog.state, ready)
	if ready and updater.countdown_left() >= 0.0:
		title = "RESTARTING IN %d" % int(ceil(updater.countdown_left()))
	HoloUi.text(self, Vector2(x0, y + 24.0 * s), title, TextFit.fit_px(f, title, int(30.0 * s), w), col, HORIZONTAL_ALIGNMENT_LEFT, w)
	y += 44.0 * s
	var msg: String = UpdateView.message(prog.state, ready)
	if prog.state == S.ERROR:
		msg = UpdateView.error_text(prog.error)
	if not msg.is_empty():
		var mr: Rect2 = Rect2(x0, y, w, 46.0 * s)
		HoloUi.paragraph(self, mr, msg, int(16.0 * s), HoloUi.GREEN_DIM if not warn else HoloUi.AMBER)
		y += 52.0 * s
	var btn_h: float = maxf(48.0 * s, 44.0)
	var btn_top: float = P.end.y - pad * 0.7 - btn_h
	var body: Rect2 = Rect2(x0, y, w, btn_top - y - 12.0 * s)
	if ready:
		pass
	else:
		match prog.state:
			S.CHECKING: _draw_scan(body, s)
			S.AVAILABLE: _draw_available(body, s)
			S.DOWNLOADING: _draw_download(body, s)
			S.VERIFYING, S.INSTALLING: _draw_bar_only(body, s)
			S.CONFIRM_ANDROID: _draw_bar(Rect2(body.position.x, body.position.y + 18.0 * s, body.size.x, 28.0 * s), -1.0, s, false)
			S.UP_TO_DATE: _draw_versions(body, s, false)
			S.CANCELLED: _draw_versions(body, s, true)
	_draw_buttons(P, btn_top, btn_h, s)
	var hints: Array = [["ENTER", "SELECT"], ["ARROWS", "MOVE"]]
	var c: String = UpdateView.cancel_action(prog.state, ready)
	if c != "":
		hints.append(["ESC", {UpdateView.B_LATER: "LATER", UpdateView.B_CANCEL: "CANCEL", UpdateView.B_ABORT: "CANCEL"}.get(c, "CLOSE")])
	HoloUi.hint_bar(self, size, s, hints)


func _sub() -> String:
	if prog.new_version != "" and prog.state != S.UP_TO_DATE:
		return "%s  >  %s" % [prog.current, prog.new_version]
	return prog.current


func _kv(x: float, y: float, w: float, label: String, value: String, s: float) -> void:
	var f: Font = HoloUi.font()
	HoloUi.text(self, Vector2(x, y), label, int(12.0 * s), HoloUi.GREEN_DIM, HORIZONTAL_ALIGNMENT_LEFT, w)
	HoloUi.text(self, Vector2(x, y + 26.0 * s), value, TextFit.fit_px(f, value, int(22.0 * s), w), HoloUi.GREEN, HORIZONTAL_ALIGNMENT_LEFT, w)


func _draw_versions(r: Rect2, s: float, partial: bool) -> void:
	if prog.current == "" and prog.new_version == "":
		return
	var cw: float = r.size.x / 3.0
	_kv(r.position.x, r.position.y + 14.0 * s, cw - 10.0 * s, "INSTALLED", prog.current, s)
	if partial:
		_kv(r.position.x + cw, r.position.y + 14.0 * s, cw - 10.0 * s, "AVAILABLE", prog.new_version, s)
	_kv(r.position.x + cw * 2.0, r.position.y + 14.0 * s, cw - 10.0 * s, "CHANNEL", prog.channel.to_upper() if prog.channel != "" else "ROLLING", s)


func _draw_available(r: Rect2, s: float) -> void:
	var cw: float = r.size.x / 4.0
	var f: Font = HoloUi.font()
	var y: float = r.position.y + 6.0 * s
	_kv(r.position.x, y, cw - 10.0 * s, "INSTALLED", prog.current, s)
	_kv(r.position.x + cw, y, cw - 10.0 * s, "NEW VERSION", prog.new_version, s)
	_kv(r.position.x + cw * 2.0, y, cw - 10.0 * s, "CHANNEL", prog.channel.to_upper(), s)
	_kv(r.position.x + cw * 3.0, y, cw - 10.0 * s, "DOWNLOAD SIZE", UpdateProgress.format_bytes(float(prog.size_bytes)) if prog.size_bytes > 0 else "UNKNOWN", s)
	var ny: float = y + 62.0 * s
	HoloUi.text(self, Vector2(r.position.x, ny + 12.0 * s), "RELEASE NOTES", int(12.0 * s), HoloUi.GREEN_DIM)
	draw_line(Vector2(r.position.x, ny + 20.0 * s), Vector2(r.end.x, ny + 20.0 * s), HoloUi.dim(HoloUi.GREEN, 0.3), 1.0)
	var notes: String = UpdateView.notes_excerpt(prog.notes)
	if notes.is_empty():
		notes = "No release notes were published for this build."
	HoloUi.paragraph(self, Rect2(r.position.x, ny + 28.0 * s, r.size.x, maxf(r.end.y - ny - 28.0 * s, 20.0 * s)), notes, int(15.0 * s), HoloUi.GREEN)
	if f == null:
		return


func _draw_scan(r: Rect2, s: float) -> void:
	var box: Rect2 = Rect2(r.position.x, r.position.y + 10.0 * s, r.size.x, maxf(r.size.y - 20.0 * s, 40.0 * s))
	draw_rect(box, HoloUi.dim(HoloUi.GREEN, 0.05))
	draw_rect(box, HoloUi.dim(HoloUi.GREEN, 0.5), false, 1.0)
	var k: float = fmod(_t * 0.55, 1.0)
	var yy: float = box.position.y + box.size.y * (1.0 - absf(k * 2.0 - 1.0))
	for i: int in 8:
		draw_line(Vector2(box.position.x, yy - i * 2.0 * s), Vector2(box.end.x, yy - i * 2.0 * s), HoloUi.dim(HoloUi.GREEN, 0.5 - i * 0.06), maxf(1.0, 2.0 * s))
	var dots: String = ".".repeat(int(_t * 3.0) % 4)
	HoloUi.text(self, box.get_center() + Vector2(0, 8.0 * s), "SCANNING" + dots, int(22.0 * s), HoloUi.GREEN, HORIZONTAL_ALIGNMENT_CENTER, 0.0)


func _draw_bar_only(r: Rect2, s: float) -> void:
	_draw_bar(Rect2(r.position.x, r.position.y + 18.0 * s, r.size.x, 28.0 * s), 1.0 if prog.state == S.INSTALLING else _shown, s, prog.state == S.INSTALLING)


func _draw_download(r: Rect2, s: float) -> void:
	var tx: Dictionary = UpdateView.download_texts(prog)
	var f: Font = HoloUi.font()
	var bar_r: Rect2 = Rect2(r.position.x, r.position.y + 44.0 * s, r.size.x, 30.0 * s)
	var p: String = String(tx.pct)
	HoloUi.text(self, Vector2(r.position.x, r.position.y + 34.0 * s), "DOWNLOADING", int(13.0 * s), HoloUi.GREEN_DIM)
	HoloUi.text(self, Vector2(r.position.x, r.position.y + 38.0 * s), p, int(40.0 * s), HoloUi.GREEN, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x)
	_draw_bar(bar_r, _shown if float(tx.ratio) >= 0.0 else -1.0, s, false)
	var cw: float = r.size.x / 3.0
	var y: float = bar_r.end.y + 34.0 * s
	_kv(r.position.x, y, cw - 10.0 * s, "DOWNLOADED", String(tx.size), s)
	_kv(r.position.x + cw, y, cw - 10.0 * s, "SPEED", String(tx.speed), s)
	_kv(r.position.x + cw * 2.0, y, cw - 10.0 * s, "TIME LEFT", String(tx.eta), s)
	if f == null:
		return


## Smooth segment-free holographic bar; value < 0 = indeterminate shimmer.
func _draw_bar(r: Rect2, value: float, s: float, pulse: bool) -> void:
	var cut: float = 8.0 * s
	draw_colored_polygon(MenuHud.cut_rect(r, cut), Color(0, 0.06, 0.03, 0.9))
	var inner: Rect2 = r.grow(-3.0 * s)
	var g: Color = HoloUi.GREEN
	if value >= 0.0:
		var fw: float = inner.size.x * clampf(value, 0.0, 1.0)
		if fw > 1.0:
			var fr: Rect2 = Rect2(inner.position, Vector2(fw, inner.size.y))
			draw_rect(fr, HoloUi.dim(g, 0.55 + (0.15 * sin(_t * 6.0) if pulse else 0.0)))
			draw_rect(Rect2(fr.position, Vector2(fw, fr.size.y * 0.42)), HoloUi.dim(Color.WHITE, 0.14))
			var sw: float = 70.0 * s
			var sx: float = fr.position.x + fmod(_t * 260.0 * s, fw + sw * 2.0) - sw
			var x1: float = clampf(sx, fr.position.x, fr.end.x)
			var x2: float = clampf(sx + sw, fr.position.x, fr.end.x)
			if x2 > x1:
				draw_rect(Rect2(x1, fr.position.y, x2 - x1, fr.size.y), HoloUi.dim(Color.WHITE, 0.22))
			draw_rect(Rect2(fr.end.x - 3.0 * s, fr.position.y - 2.0 * s, 3.0 * s, fr.size.y + 4.0 * s), g)
	else:
		var bw: float = inner.size.x * 0.28
		var k: float = fmod(_t * 0.7, 1.0)
		var sx2: float = inner.position.x + (inner.size.x + bw) * k - bw
		var a: float = clampf(sx2, inner.position.x, inner.end.x)
		var b: float = clampf(sx2 + bw, inner.position.x, inner.end.x)
		if b > a:
			draw_rect(Rect2(a, inner.position.y, b - a, inner.size.y), HoloUi.dim(g, 0.7))
			draw_rect(Rect2(a, inner.position.y, b - a, inner.size.y * 0.42), HoloUi.dim(Color.WHITE, 0.16))
	for i: int in range(1, 10): # tick marks
		var tx: float = inner.position.x + inner.size.x * i / 10.0
		draw_line(Vector2(tx, r.end.y - 5.0 * s), Vector2(tx, r.end.y), HoloUi.dim(g, 0.6), 1.0)
	MenuHud.glow_line(self, MenuHud.cut_rect(r, cut), g, maxf(1.0, 1.3 * s))


func _draw_buttons(P: Rect2, top: float, h: float, s: float) -> void:
	_rects.clear()
	var f: Font = HoloUi.font()
	var px: int = int(18.0 * s)
	var gap: float = 16.0 * s
	var widths: Array[float] = []
	var total: float = 0.0
	for b: Array in _btns:
		var bw: float = maxf(200.0 * s, TextFit.text_w(f, String(b[1]), px) + 48.0 * s)
		widths.append(bw)
		total += bw + gap
	var x: float = P.end.x - 30.0 * s - maxf(total - gap, 0.0)
	for i: int in _btns.size():
		var r: Rect2 = Rect2(x, top, widths[i], h)
		_rects.append(r)
		var on: bool = i == focus
		var bc: Color = HoloUi.AMBER if (prog.state == S.ERROR and String(_btns[i][0]) == UpdateView.B_RETRY) else HoloUi.GREEN
		if on:
			HoloUi.highlight(self, r, s, _t, bc)
		else:
			draw_colored_polygon(MenuHud.cut_rect(r, 7.0 * s), HoloUi.dim(bc, 0.08))
			MenuHud.glow_line(self, MenuHud.cut_rect(r, 7.0 * s), HoloUi.dim(bc, 0.6), maxf(1.0, 1.2 * s))
		var label: String = String(_btns[i][1])
		HoloUi.text(self, Vector2(r.position.x, r.position.y + h * 0.5 + px * 0.36), label, TextFit.fit_px(f, label, px, r.size.x - 20.0 * s),
				HoloUi.TEXT_DARK if on else bc, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		x += widths[i] + gap
