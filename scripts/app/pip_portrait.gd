class_name PipPortrait
extends Control
## Pip seen from the front, drawn from shapes. Blinks, and can wake up.

var colour: Color = Color("3d7fe0"):
	set(value):
		colour = value
		queue_redraw()
var awake: float = 1.0
var reduced_motion: bool = false
var _time: float = 0.0


func _init(paint: Color, size_px: float = 260.0) -> void:
	colour = paint
	custom_minimum_size = Vector2(size_px, size_px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_time += delta
	if not reduced_motion or awake < 1.0:
		queue_redraw()


func _slab(rect: Rect2, fill: Color, cut: float) -> void:
	var points := PackedVector2Array([rect.position + Vector2(cut, 0), Vector2(rect.end.x - cut, rect.position.y),
			Vector2(rect.end.x, rect.position.y + cut), rect.end - Vector2(0, cut), rect.end - Vector2(cut, 0),
			Vector2(rect.position.x + cut, rect.end.y), Vector2(rect.position.x, rect.end.y - cut),
			rect.position + Vector2(0, cut)])
	draw_colored_polygon(BlockArt.shifted(points, Vector2(0, 3)), fill.darkened(0.45))
	var shades := PackedColorArray()
	for point: Vector2 in points:
		shades.append(fill.lightened(0.22).lerp(fill.darkened(0.1), (point.y - rect.position.y) / rect.size.y))
	draw_polygon(points, shades)
	points.append(points[0])
	draw_polyline(points, fill.darkened(0.35), 1.0, true)


func _draw() -> void:
	var unit: float = minf(size.x, size.y) / 100.0
	draw_set_transform((size - Vector2(100, 100) * unit) * 0.5, 0.0, Vector2(unit, unit))
	var bob: float = 0.0 if reduced_motion else sin(_time * 2.2) * 1.2 * awake
	draw_colored_polygon(_oval(Vector2(50, 92), Vector2(38, 5)), Color(0, 0, 0, 0.28))
	for x: float in [8.0, 74.0]:  # wheels
		_slab(Rect2(x, 56, 18, 34), Color("2a303a"), 6.0)
		draw_circle(Vector2(x + 9, 73), 5.5, Color("ee7b2d"), true, -1.0, true)
	draw_set_transform((size - Vector2(100, 100) * unit) * 0.5 + Vector2(0, bob) * unit, 0.0, Vector2(unit, unit))
	draw_line(Vector2(50, 26), Vector2(50, 9), Color("c7d2e0"), 2.0, true)
	draw_circle(Vector2(50, 8), 4.5, Color("ff5a4f"), true, -1.0, true)
	_slab(Rect2(19, 25, 62, 58), colour, 9.0)
	_slab(Rect2(25, 58, 50, 18), Color("efe0bd"), 4.0)
	_slab(Rect2(24, 33, 52, 20), Color("141c2b"), 6.0)
	var blink: float = 1.0 if reduced_motion or fmod(_time, 3.7) > 0.14 else 0.1
	var open: float = maxf(awake * blink, 0.06)
	for x: float in [37.0, 63.0]:
		draw_colored_polygon(_oval(Vector2(x, 43), Vector2(6.0, 6.0 * open)), Color("7ef6ff"))
	for x: float in [30.0, 70.0]:
		draw_circle(Vector2(x, 67), 2.2, Color("8a99ad"), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)


static func _oval(centre: Vector2, radius: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i: int in 20:
		points.append(centre + Vector2(cos(i * TAU / 20.0), sin(i * TAU / 20.0)) * radius)
	return points
