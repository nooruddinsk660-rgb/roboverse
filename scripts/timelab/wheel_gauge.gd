class_name WheelGauge
extends Control
## One motor: the bar grows right for forward and left for back, and says so.

var words: Array = ["", "", ""]  # back, still, forward
var value: float = 0.0:
	set(speed):
		value = speed
		queue_redraw()


func _init(back: String, still: String, forward: String) -> void:
	words = [back, still, forward]
	custom_minimum_size = Vector2(0, 40)


func word() -> String:
	return words[int(signf(value)) + 1]


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("1b2230"))
	var middle: float = size.x * 0.5
	if value != 0.0:
		var reach: float = signf(value) * (middle - 4.0)
		draw_rect(Rect2(middle, 4.0, reach, size.y - 8.0).abs(), Color("45d6c8") if value > 0.0 else GameTheme.WARN)
	draw_line(Vector2(middle, 0), Vector2(middle, size.y), Color.WHITE, 3.0)
	var font: Font = get_theme_default_font()
	var wide: float = font.get_string_size(word(), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var x: float = (size.x * 0.25 if value > 0.0 else size.x * 0.75) - wide * 0.5
	draw_string(font, Vector2(x, size.y * 0.5 + 7.0), word(), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
