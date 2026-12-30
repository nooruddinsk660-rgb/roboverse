class_name BinZone
extends Control
## "Drop here to remove": covers the run controls while a program block is held.
## A metal crate whose lid lifts when the block is over it.

var label_text: String = ""
var hot: bool = false
var _lid: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func set_hot(value: bool) -> void:
	if hot != value:
		hot = value
		queue_redraw()


func _process(delta: float) -> void:
	var aim: float = 1.0 if hot else 0.0
	if not is_equal_approx(_lid, aim):
		_lid = move_toward(_lid, aim, delta * 7.0)
		queue_redraw()


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	var red := Color("ff6b6b")
	draw_rect(area, Color(0.34, 0.09, 0.09, 0.97) if hot else Color(0.2, 0.08, 0.08, 0.95))
	var corners := [area.position, Vector2(area.end.x, 0), area.end, Vector2(0, area.end.y)]
	for i: int in 4:
		draw_dashed_line(corners[i], corners[(i + 1) % 4], red, 4.0 if hot else 3.0, 14.0)
	var font: Font = get_theme_default_font()
	var font_size: int = 26
	var wide: float = font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var start: float = (size.x - (wide + 76.0)) * 0.5
	var c := Vector2(start + 28.0, size.y * 0.5 + 6.0)
	var steel := Color("c7d2e0")
	draw_colored_polygon(PackedVector2Array([c + Vector2(-20, -12), c + Vector2(20, -12), c + Vector2(16, 24), c + Vector2(-16, 24)]), steel)
	for x: float in [-8.0, 0.0, 8.0]:
		draw_line(c + Vector2(x, -6), c + Vector2(x * 0.85, 18), Color("5b6779"), 3.0, true)
	var hinge := c + Vector2(-23, -16)
	draw_set_transform(hinge, -0.75 * _lid)
	draw_rect(Rect2(0, -6, 46, 7), steel.lightened(0.2))
	draw_rect(Rect2(16, -12, 14, 6), steel)
	draw_set_transform(Vector2.ZERO)
	draw_string(font, Vector2(start + 76.0, size.y * 0.5 + font_size * 0.35), label_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)
