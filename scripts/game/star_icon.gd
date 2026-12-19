class_name StarIcon
extends Control
## A five-point star drawn from shapes (no font glyph needed): gold when earned,
## a dark outline when not.

var earned: bool = false:
	set(value):
		earned = value
		queue_redraw()


func _init(size_px: float = 28.0, is_earned: bool = false) -> void:
	custom_minimum_size = Vector2(size_px, size_px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	earned = is_earned


func _draw() -> void:
	var centre: Vector2 = size * 0.5
	var outer: float = minf(size.x, size.y) * 0.5
	var inner: float = outer * 0.42
	var points := PackedVector2Array()
	for i: int in 10:
		var radius: float = outer if i % 2 == 0 else inner
		var angle: float = -PI * 0.5 + i * PI / 5.0
		points.append(centre + Vector2(cos(angle), sin(angle)) * radius)
	if earned:
		draw_colored_polygon(points, Color("ffc233"))
		draw_polyline(points + PackedVector2Array([points[0]]), Color("b3811a"), 2.0)
	else:
		draw_colored_polygon(points, Color("2b3441"))
		draw_polyline(points + PackedVector2Array([points[0]]), Color("56657a"), 2.0)
