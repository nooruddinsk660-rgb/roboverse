class_name MapView
extends Control
## The yard map: mission pads along a rail on a wooden table. Drawn flat on
## purpose, so it cannot come up blank on a phone with weak 3D.

signal pad_pressed(index: int)

const SPOTS: Array[Vector2] = [Vector2(0.11, 0.68), Vector2(0.30, 0.32), Vector2(0.50, 0.66),
		Vector2(0.70, 0.30), Vector2(0.89, 0.64)]
const PAD := Vector2(128, 128)

var pads: Array[Button] = []


class Pad extends Button:
	var number: int = 1
	var locked: bool = false
	var stars: int = 0
	var here: bool = false
	var reduced_motion: bool = false
	var _time: float = 0.0

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())

	func _process(delta: float) -> void:
		if here and not reduced_motion:
			_time += delta
			queue_redraw()

	func _octagon(centre: Vector2, radius: float) -> PackedVector2Array:
		var points := PackedVector2Array()
		for i: int in 8:
			points.append(centre + Vector2.from_angle(PI / 8.0 + i * PI / 4.0) * radius)
		return points

	func _draw() -> void:
		var down: float = 6.0 if button_pressed else 0.0
		var centre := Vector2(size.x * 0.5, 54.0 + down)
		var fill: Color = Color("6c7686") if locked else (GameTheme.GOOD if stars > 0 else GameTheme.WARN)
		if here:
			var ring: PackedVector2Array = _octagon(centre, 60.0 + 3.0 * sin(_time * 4.0))
			ring.append(ring[0])
			draw_polyline(ring, Color("fff35c"), 4.0, true)
		draw_colored_polygon(_octagon(Vector2(size.x * 0.5, 64.0), 52.0), fill.darkened(0.55))
		draw_colored_polygon(_octagon(centre, 52.0), fill.darkened(0.15))
		draw_colored_polygon(_octagon(centre - Vector2(0, 2), 43.0), fill.lightened(0.12))
		if locked:  # a padlock, so it never relies on grey alone
			draw_arc(centre + Vector2(0, -8), 12.0, PI, TAU, 20, Color("20262f"), 6.0, true)
			draw_line(centre + Vector2(-12, -8), centre + Vector2(-12, 2), Color("20262f"), 6.0)
			draw_line(centre + Vector2(12, -8), centre + Vector2(12, 2), Color("20262f"), 6.0)
			draw_rect(Rect2(centre + Vector2(-18, 0), Vector2(36, 26)), Color("20262f"))
		else:
			var font: Font = get_theme_default_font()
			var words: String = str(number)
			var wide: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
			draw_string(font, centre + Vector2(-wide * 0.5, 16), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, GameTheme.BLOCK_INK)


## Shows the five missions that start at `first`.
func _init(session: GameSession, reduced_motion: bool, first: int = 0) -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(900, 320)
	var next: int = Progress.next_to_play(session)
	for i: int in range(first, mini(first + 5, session.get_mission_ids().size())):
		var pad := Pad.new()
		pad.number = i + 1
		pad.locked = not Progress.unlocked(session, i)
		pad.stars = session.get_best_stars(session.get_mission_ids()[i])
		pad.here = i == next
		pad.reduced_motion = reduced_motion
		pad.disabled = pad.locked
		pad.custom_minimum_size = PAD
		pad.size = PAD
		pad.pressed.connect(func() -> void: pad_pressed.emit(i))
		add_child(pad)
		pads.append(pad)
		for star: int in 3:
			var icon := StarIcon.new(28.0, star < pad.stars)
			icon.position = Vector2(20 + star * 30, 128)
			icon.size = Vector2(28, 28)
			pad.add_child(icon)


func _spot(index: int) -> Vector2:
	return SPOTS[index % SPOTS.size()] * size


func _notification(what: int) -> void:
	if what != NOTIFICATION_RESIZED:
		return
	for i: int in pads.size():
		pads[i].position = _spot(i) - Vector2(PAD.x * 0.5, 64)
	queue_redraw()


func _draw() -> void:
	draw_style_box(UiSkin.bench(), Rect2(Vector2.ZERO, size))
	if pads.size() < 2:
		return
	var curve := Curve2D.new()
	for i: int in pads.size():
		var lean := Vector2(size.x * 0.08, 0)
		curve.add_point(_spot(i), -lean, lean)
	var track: PackedVector2Array = curve.get_baked_points()
	draw_polyline(track, Color("23150c"), 34.0, true)
	draw_polyline(track, Color("c9853f"), 24.0, true)
	draw_polyline(track, Color("3b261a"), 12.0, true)
	var length: float = curve.get_baked_length()
	for step: int in int(length / 30.0):  # sleepers
		var at: Vector2 = curve.sample_baked(step * 30.0)
		var ahead: Vector2 = curve.sample_baked(step * 30.0 + 4.0)
		var across: Vector2 = (ahead - at).orthogonal().normalized() * 11.0
		draw_line(at - across, at + across, Color("8a99ad"), 5.0, true)
