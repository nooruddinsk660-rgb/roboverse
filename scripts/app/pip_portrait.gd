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
## idle, curious, proud, oops or think.
var mood: String = "idle"
var _since: float = 0.0
const HOLD: float = 3.0


## Shows a feeling for a few seconds, then settles.
func react(feeling: String) -> void:
	mood = feeling
	_since = 0.0
	queue_redraw()


func _init(paint: Color, size_px: float = 260.0) -> void:
	colour = paint
	custom_minimum_size = Vector2(size_px, size_px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_time += delta
	_since += delta
	if mood != "idle" and _since > HOLD:
		mood = "idle"
		queue_redraw()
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
	var origin: Vector2 = (size - Vector2(100, 100) * unit) * 0.5
	draw_set_transform(origin, 0.0, Vector2(unit, unit))
	draw_colored_polygon(_oval(Vector2(50, 92), Vector2(38, 5)), Color(0, 0, 0, 0.28))
	for x: float in [8.0, 74.0]:  # wheels
		_slab(Rect2(x, 56, 18, 34), Color("2a303a"), 6.0)
		draw_circle(Vector2(x + 9, 73), 5.5, Color("ee7b2d"), true, -1.0, true)
	var move := Vector2.ZERO
	var tilt: float = 0.0
	if not reduced_motion:
		move.y = sin(_time * 2.2) * 1.2 * awake
		match mood:
			"proud":
				move.y -= absf(sin(_since * 9.0)) * 9.0 * exp(-_since * 1.4)
			"oops":
				move.x = sin(_since * 38.0) * 4.0 * exp(-_since * 4.0)
			"curious":
				tilt = 0.11 * minf(_since * 5.0, 1.0)
	var pivot := Vector2(50, 60)
	draw_set_transform(origin + (pivot + move - pivot.rotated(tilt)) * unit, tilt, Vector2(unit, unit))
	var tip := Vector2(50, 8)
	var lamp := Color("ff5a4f")
	match mood:
		"curious":
			tip = Vector2(60, 10)
		"proud":
			tip = Vector2(50, 4)
			lamp = Color("ffd23f")
		"oops":
			tip = Vector2(36, 17)
		"think":
			lamp = Color("6fb8ff")
	draw_line(Vector2(50, 26), tip, Color("c7d2e0"), 2.0, true)
	draw_circle(tip, 4.5, lamp, true, -1.0, true)
	_slab(Rect2(19, 25, 62, 58), colour, 9.0)
	_slab(Rect2(25, 58, 50, 18), Color("efe0bd"), 4.0)
	_slab(Rect2(24, 33, 52, 20), Color("141c2b"), 6.0)
	_draw_eyes()
	for x: float in [30.0, 70.0]:
		draw_circle(Vector2(x, 67), 2.2, Color("8a99ad"), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)


## The eyes carry the feeling, by shape as well as movement.
func _draw_eyes() -> void:
	var cyan := Color("7ef6ff")
	var blink: float = 1.0 if reduced_motion or fmod(_time, 3.7) > 0.14 else 0.1
	var open: float = maxf(awake * blink, 0.06)
	for side: int in [-1, 1]:
		var eye := Vector2(50 + side * 13, 43)
		match mood:
			"proud":  # happy arches
				draw_arc(eye + Vector2(0, 3), 6.0, PI, TAU, 14, cyan, 3.2, true)
			"oops":  # squeezed shut: > <
				draw_polyline(PackedVector2Array([eye + Vector2(side * 5, -5), eye + Vector2(-side * 4, 0),
						eye + Vector2(side * 5, 5)]), cyan, 3.0, true)
			"curious":
				var wide: float = 7.2 if side < 0 else 4.8
				draw_colored_polygon(_oval(eye, Vector2(wide, wide * open)), cyan)
			"think":  # looking up
				draw_colored_polygon(_oval(eye + Vector2(2, -3), Vector2(5.0, 5.0 * open)), cyan)
			_:
				draw_colored_polygon(_oval(eye, Vector2(6.0, 6.0 * open)), cyan)


static func _oval(centre: Vector2, radius: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i: int in 20:
		points.append(centre + Vector2(cos(i * TAU / 20.0), sin(i * TAU / 20.0)) * radius)
	return points
