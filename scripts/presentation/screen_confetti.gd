class_name ScreenConfetti
extends Control
## A confetti layer in front of the whole interface, so a win is celebrated even
## though the results panel covers part of the yard. Two cannons at the bottom
## corners of the picture area fire several volleys. Uses the same exact particle
## physics as the 3D effects, in screen pixels with y measured UP from the bottom.
## It never takes taps.

const VOLLEYS: int = 4
const VOLLEY_GAP: float = 0.16

var system := ParticleSystem.new(140, 21)
var _area := Rect2()
var _volleys_left: int = 0
var _until_next: float = 0.0
var _colour_index: int = 0


func _init() -> void:
	name = "ScreenConfetti"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	system.floor_y = -1000.0  # fall out of sight rather than pile up


## Starts the celebration over `area` (screen coordinates).
func burst(area: Rect2) -> void:
	_area = area
	_volleys_left = VOLLEYS
	_until_next = 0.0


func stop() -> void:
	_volleys_left = 0
	system.clear()
	queue_redraw()


func is_busy() -> bool:
	return _volleys_left > 0 or system.count > 0


func _process(delta: float) -> void:
	if not is_busy():
		return
	if _volleys_left > 0:
		_until_next -= delta
		if _until_next <= 0.0:
			_fire()
			_volleys_left -= 1
			_until_next = VOLLEY_GAP
	system.step(delta)
	queue_redraw()


func _fire() -> void:
	var height: float = size.y
	var y_up: float = height - _area.end.y + 8.0
	for side: float in [-1.0, 1.0]:
		var x: float = _area.position.x + 20.0 if side < 0.0 else _area.end.x - 20.0
		var direction := Vector3(-side * 0.45, 1.0, 0.0).normalized()
		var colour: Color = ParticlePresets.CONFETTI_COLOURS[_colour_index % ParticlePresets.CONFETTI_COLOURS.size()]
		_colour_index += 1
		system.emit(Vector3(x, y_up, 0.0), ParticlePresets.screen_confetti(direction, colour))


func _draw() -> void:
	var height: float = size.y
	for i: int in system.count:
		var at := Vector2(system.px[i], height - system.py[i])
		var half: float = system.size_of(i) * 0.5
		var angle: float = system.spin[i] * system.age[i]
		# Flutter: the paper's apparent width follows the cosine of its tumble.
		var width: float = maxf(absf(cos(angle * 1.7)), 0.25)
		var points := PackedVector2Array()
		for corner: Vector2 in [Vector2(-width, -0.6), Vector2(width, -0.6), Vector2(width, 0.6), Vector2(-width, 0.6)]:
			points.append(at + (corner * half).rotated(angle))
		draw_colored_polygon(points, system.colour_of(i))
