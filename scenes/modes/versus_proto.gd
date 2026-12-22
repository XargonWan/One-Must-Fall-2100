## VERSUS prototype test mode. The real Versus mode will plug in here once the
## combat simulation (Phase 3) and Jaguar (Phase 2) exist. ESC / B returns to the menu.
extends Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.03, 0.06))
	var f: Font = ThemeDB.fallback_font
	var lines: PackedStringArray = [
		"VERSUS - PROTOTYPE TEST MODE",
		"Jaguar vs Jaguar: combat simulation in development (Phase 3).",
		"ESC / B: back to main menu",
	]
	for i: int in lines.size():
		draw_string(f, Vector2(40, 80 + i * 40), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 28 if i == 0 else 20,
				Color("#ffc779") if i == 0 else Color(0.75, 0.75, 0.8))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
