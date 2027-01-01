class_name GearButton
extends Button
## The settings button: a cog drawn in code.


func _draw() -> void:
	var c: Vector2 = size * 0.5 - Vector2(0, 2)
	var ink: Color = GameTheme.INK
	for i: int in 8:
		draw_set_transform(c, i * PI / 4.0)
		draw_rect(Rect2(-4.0, -18.0, 8.0, 9.0), ink)
	draw_set_transform(Vector2.ZERO)
	draw_arc(c, 9.5, 0.0, TAU, 32, ink, 7.0, true)
