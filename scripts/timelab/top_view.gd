class_name TopView
extends Control
## The yard seen from straight above: walls, flag, bolt, Pip, its ghost trail and
## the child's guess. Also where a guess is picked.

signal square_picked(square: Vector2i)

const NONE := Vector2i(-1, -1)

var replay: Replay = null
var grid: WorldGrid = null
var time: float = 0.0
var guess: Vector2i = NONE
var picking: bool = false
## The yard builder picks crates too, and shows which way Pip starts.
var any_square: bool = false
var start_angle: float = 0.0
var paint: Color = Color("3d7fe0")


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(420, 360)


func show_world(world: WorldGrid, run: Replay, at: float = 0.0) -> void:
	grid = world
	replay = run
	time = at
	queue_redraw()


func cell_size() -> float:
	return floorf(minf(size.x / grid.get_width(), size.y / grid.get_height()))


## Top-left corner of a square, centred in the view.
func corner(square: Vector2) -> Vector2:
	var cell: float = cell_size()
	return (size - Vector2(grid.get_width(), grid.get_height()) * cell) * 0.5 + square * cell


func square_at(point: Vector2) -> Vector2i:
	var local: Vector2 = (point - corner(Vector2.ZERO)) / cell_size()
	var square := Vector2i(floori(local.x), floori(local.y))
	if not grid.is_in_bounds(square.x, square.y) or (grid.is_wall(square.x, square.y) and not any_square):
		return NONE
	return square


func _gui_input(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if not picking or grid == null or press == null or not press.pressed or press.button_index != MOUSE_BUTTON_LEFT:
		return
	var square: Vector2i = square_at(press.position)
	if square != NONE:
		square_picked.emit(square)


func _draw() -> void:
	if grid == null:
		return
	var cell: float = cell_size()
	var half := Vector2.ONE * cell * 0.5
	for y: int in grid.get_height():
		for x: int in grid.get_width():
			var rect := Rect2(corner(Vector2(x, y)), Vector2.ONE * cell).grow(-2.0)
			if grid.is_wall(x, y):
				draw_rect(rect, Color("5b6779"))
				draw_rect(rect.grow(-cell * 0.14), Color("707e92"))
			else:
				draw_rect(rect, Color("d89a55"))
				draw_line(rect.position + Vector2(0, rect.size.y * 0.5), rect.position + Vector2(rect.size.x, rect.size.y * 0.5),
						Color("b97c3c"), 2.0)
	var goal: Vector2 = corner(Vector2(grid.get_goal())) + half
	draw_rect(Rect2(goal - half * 0.7, half * 1.4), GameTheme.GOOD)
	draw_line(goal + Vector2(-cell * 0.15, cell * 0.25), goal + Vector2(-cell * 0.15, -cell * 0.3), Color.WHITE, 4.0)
	draw_colored_polygon(PackedVector2Array([goal + Vector2(-cell * 0.15, -cell * 0.3),
			goal + Vector2(cell * 0.25, -cell * 0.16), goal + Vector2(-cell * 0.15, -cell * 0.02)]), Color.WHITE)
	if grid.has_bonus() and (replay == null or not replay.bolt_taken(time)):
		var bolt: Vector2 = corner(Vector2(grid.get_bonus())) + half
		draw_circle(bolt, cell * 0.18, Color("e0ad28"), true, -1.0, true)
		draw_circle(bolt, cell * 0.07, Color("6b4f10"), true, -1.0, true)
	if guess != NONE:  # a dashed ring with a question mark: never colour alone
		var at: Vector2 = corner(Vector2(guess)) + half
		for i: int in 8:
			draw_arc(at, cell * 0.38, i * TAU / 8.0, i * TAU / 8.0 + TAU / 14.0, 6, Color("fff35c"), 5.0, true)
		draw_string(get_theme_default_font(), at + Vector2(-cell * 0.1, cell * 0.14), "?",
				HORIZONTAL_ALIGNMENT_LEFT, -1, int(cell * 0.45), Color("fff35c"))
	var pos := Vector2(grid.get_start())
	var angle: float = start_angle
	if replay != null:
		var pose: Dictionary = replay.pose_at(time)
		pos = pose["pos"]
		angle = pose["angle"]
		var trail: PackedVector2Array = replay.trail(time)
		for i: int in range(1, trail.size()):
			var a: Vector2 = corner(trail[i - 1]) + half
			var b: Vector2 = corner(trail[i]) + half
			draw_dashed_line(a, b, Color("1b2a4a"), 6.0, 12.0)
			var along: Vector2 = (b - a).normalized()
			draw_colored_polygon(PackedVector2Array([a.lerp(b, 0.62) + along * 11.0, a.lerp(b, 0.62) + along.orthogonal() * 10.0,
					a.lerp(b, 0.62) - along.orthogonal() * 10.0]), Color("1b2a4a"))
		if pose["bumped"]:
			var hit: Vector2 = corner(pos) + half + Vector2.from_angle(angle) * cell * 0.42
			var star := PackedVector2Array()
			for i: int in 14:
				star.append(hit + Vector2.from_angle(i * TAU / 14.0) * cell * (0.24 if i % 2 == 0 else 0.11))
			draw_colored_polygon(star, GameTheme.BAD)
	# Pip from above: a body with wheels and an arrow nose
	var centre: Vector2 = corner(pos) + half
	draw_set_transform(centre, angle)
	var s: float = cell * 0.32
	for side: float in [-1.0, 1.0]:
		draw_rect(Rect2(-s * 0.9, side * s * 0.95 - s * 0.22, s * 1.7, s * 0.44), Color("2a303a"))
	draw_rect(Rect2(-s, -s * 0.8, s * 2.0, s * 1.6), paint)
	draw_colored_polygon(PackedVector2Array([Vector2(s * 1.25, 0), Vector2(s * 0.25, -s * 0.6), Vector2(s * 0.25, s * 0.6)]),
			Color("fff4da"))
	draw_set_transform(Vector2.ZERO)
