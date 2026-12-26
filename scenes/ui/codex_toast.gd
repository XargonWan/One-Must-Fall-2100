## Holographic 'CODEX UPDATED: <title>' toast. Queue = CodexEvents.pending; scenes OUTSIDE matches (main menu,
## melee select, newsroom/plug report, mechlab) call `CodexToast.show_pending(self)`; never during a fight.
class_name CodexToast
extends Control

const SLIDE_S: float = 0.35
const HOLD_S: float = 3.0
const FADE_S: float = 0.5

var title: String = ""
var _t: float = 0.0


## Shows the queued titles one after the other (no-op when the queue is empty or a toast is already up).
static func show_pending(parent: Node) -> CodexToast:
	if CodexEvents.pending.is_empty() or parent.has_node("CodexToast"):
		return null
	var t: CodexToast = CodexToast.new()
	t.name = "CodexToast"
	t.title = CodexEvents.pending.pop_front()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.z_index = 100
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(t)
	return t


func message() -> String:
	return "CODEX UPDATED: " + title


func _process(delta: float) -> void:
	_t += delta
	if _t >= SLIDE_S + HOLD_S + FADE_S:
		var parent: Node = get_parent()
		parent.remove_child(self)
		queue_free()
		show_pending(parent) # next queued title
		return
	queue_redraw()


func _draw() -> void:
	var s: float = HoloUi.scale(size)
	var w: float = minf(size.x * 0.5, 460.0 * s)
	var h: float = 44.0 * s
	var slide: float = clampf(_t / SLIDE_S, 0.0, 1.0)
	var fade: float = 1.0 - clampf((_t - SLIDE_S - HOLD_S) / FADE_S, 0.0, 1.0)
	var r: Rect2 = Rect2(size.x - w - 18.0 * s + (1.0 - slide) * (w + 30.0 * s), 70.0 * s, w, h)
	modulate = Color(1, 1, 1, fade)
	HoloUi.panel(self, r, s)
	HoloUi.text(self, Vector2(r.position.x + 14.0 * s, r.position.y + h - 15.0 * s), message(), int(15 * s), HoloUi.GREEN, HORIZONTAL_ALIGNMENT_LEFT, w - 28.0 * s)
