class_name FlatYardView
extends Control
## A top-down picture of the yard, drawn with plain 2D shapes. It exists so the
## game is NEVER a blank box: it needs no 3D graphics support at all, so if a phone
## cannot show the 3D yard, this is shown instead. It follows the simulation exactly
## like the 3D view does and decides nothing.
##
## Same look as the 3D yard: wooden floor, bevelled steel walls, glowing goal, gold
## bolt, and Pip with turning wheels.

const WHEEL_RADIUS: float = 0.16

var _grid: WorldGrid = null
var _start_heading: int = Heading.EAST
var _kernel: SimKernel = null
var _pose := Vector3(0.0, 0.0, 0.0)  # x, y in tiles, theta in radians
var _time: float = 0.0
var _feel: FeelDirector = null
var _view_xf := Transform2D.IDENTITY
var _wheel_left: float = 0.0
var _wheel_right: float = 0.0
var _bolt_visible: bool = true
var _bolt_pop: float = 0.0
var _bolt_tile := Vector2i(-1, -1)


func _init() -> void:
	name = "FlatYardView"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func show_mission(grid: WorldGrid, start_heading: int) -> void:
	_grid = grid
	_start_heading = start_heading
	_bolt_tile = Vector2i(-1, -1)
	for y: int in grid.get_height():
		for x: int in grid.get_width():
			if grid.is_bonus(x, y):
				_bolt_tile = Vector2i(x, y)
	_bolt_visible = true
	_bolt_pop = 0.0
	var start: Vector2i = grid.get_start()
	_pose = Vector3(start.x, start.y, Heading.angle(start_heading))
	queue_redraw()


func bind_kernel(kernel: SimKernel) -> void:
	_kernel = kernel


func set_feel(director: FeelDirector) -> void:
	_feel = director


## A knock to Pip's body (used when Pip bumps).
func wobble() -> void:
	if _feel != null:
		_feel.body.impulse(-1.7, 0.8)


## Where tiles go for a picture area: {tile: size of one tile, origin: top-left of the map}.
static func layout(area: Vector2, columns: int, rows: int) -> Dictionary:
	var tile: float = minf(area.x / (columns + 1.2), area.y / (rows + 1.2))
	tile = maxf(tile, 1.0)
	var origin := Vector2((area.x - columns * tile) * 0.5, (area.y - rows * tile) * 0.5)
	return {"tile": tile, "origin": origin}


## The screen position of the middle of the tile at pose coordinates (x, y).
static func tile_centre(origin: Vector2, tile: float, x: float, y: float) -> Vector2:
	return origin + (Vector2(x, y) + Vector2(0.5, 0.5)) * tile


func get_layout() -> Dictionary:
	if _grid == null:
		return {"tile": 1.0, "origin": Vector2.ZERO}
	return layout(size, _grid.get_width(), _grid.get_height())


func _process(delta: float) -> void:
	if _grid == null or not is_visible_in_tree():
		return
	_time += delta
	if _kernel != null and _kernel.get_grid() != null:
		_pose = Vector3(_kernel.get_animation_x(), _kernel.get_animation_y(), _kernel.get_animation_theta())
		var speeds: Vector2 = _kernel.get_wheel_speeds()
		_wheel_left += speeds.x * delta
		_wheel_right += speeds.y * delta
		var collected: bool = _kernel.is_bonus_collected()
		if collected and _bolt_visible:
			_bolt_pop += delta * 5.0
			if _bolt_pop >= 1.0:
				_bolt_visible = false
		elif not collected:
			_bolt_visible = true
			_bolt_pop = 0.0
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Look.TABLE_WOOD.darkened(0.35))
	if _grid == null:
		return
	var fit: Dictionary = get_layout()
	var tile: float = fit["tile"]
	var origin: Vector2 = fit["origin"]
	# Camera effects, as a transform about the middle of the picture: zoom (above 1 is farther away) and shake.
	var zoom: float = _feel.camera_rig.zoom() if _feel != null else 1.0
	var shake: Vector2 = _feel.camera_rig.offset_ndc() * size * 0.5 if _feel != null else Vector2.ZERO
	_view_xf = Transform2D(0.0, size * 0.5 + shake).scaled_local(Vector2.ONE / zoom).translated_local(-size * 0.5)
	draw_set_transform_matrix(_view_xf)
	_draw_table(origin, tile)
	for y: int in _grid.get_height():
		for x: int in _grid.get_width():
			var rect := Rect2(origin + Vector2(x, y) * tile, Vector2(tile, tile))
			if _grid.is_wall(x, y):
				_draw_wall(rect, tile)
			else:
				_draw_floor(rect, tile, x, y)
	_draw_goal(origin, tile)
	_draw_bolt(origin, tile)
	_draw_pip(origin, tile)
	draw_set_transform_matrix(_view_xf)
	_draw_particles(origin, tile)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_table(origin: Vector2, tile: float) -> void:
	var pad: float = tile * 0.5
	var rect := Rect2(origin - Vector2(pad, pad), Vector2(_grid.get_width() * tile + 2.0 * pad, _grid.get_height() * tile + 2.0 * pad))
	draw_rect(rect, Look.TABLE_WOOD)
	for i: int in 7:
		var y: float = rect.position.y + rect.size.y * (i + 1) / 8.0
		draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), Look.TABLE_WOOD.darkened(0.3), 2.0)
	draw_rect(rect, Look.TABLE_WOOD.lightened(0.25), false, 3.0)


func _draw_floor(rect: Rect2, tile: float, x: int, y: int) -> void:
	var shade: float = 0.9 + 0.1 * float((x * 7 + y * 13) % 5) / 4.0
	var base: Color = Color("e9b878") * Color(shade, shade, shade)
	var inner: Rect2 = rect.grow(-tile * 0.03)
	draw_rect(inner, base)
	for i: int in 3:
		var line_y: float = inner.position.y + inner.size.y * (i + 1) / 4.0
		draw_line(Vector2(inner.position.x, line_y), Vector2(inner.end.x, line_y), base.darkened(0.25), maxf(tile * 0.02, 1.0))
	draw_line(inner.position, Vector2(inner.end.x, inner.position.y), base.lightened(0.25), maxf(tile * 0.03, 1.5))
	draw_line(Vector2(inner.position.x, inner.end.y), inner.end, base.darkened(0.4), maxf(tile * 0.03, 1.5))


func _draw_wall(rect: Rect2, tile: float) -> void:
	var outer: Rect2 = rect.grow(-tile * 0.01)
	draw_rect(outer, Look.WALL_STEEL)
	var top: Rect2 = outer.grow(-tile * 0.1)
	draw_rect(top, Look.WALL_TOP)
	var edge: float = maxf(tile * 0.04, 1.5)
	draw_line(outer.position, Vector2(outer.end.x, outer.position.y), Look.WALL_EDGE, edge)
	draw_line(outer.position, Vector2(outer.position.x, outer.end.y), Look.WALL_EDGE, edge)
	draw_line(Vector2(outer.position.x, outer.end.y), outer.end, Look.WALL_STEEL.darkened(0.5), edge)
	draw_line(Vector2(outer.end.x, outer.position.y), outer.end, Look.WALL_STEEL.darkened(0.5), edge)
	# Four rivets.
	for corner: Vector2 in [Vector2(0.22, 0.22), Vector2(0.78, 0.22), Vector2(0.22, 0.78), Vector2(0.78, 0.78)]:
		draw_circle(outer.position + corner * outer.size, tile * 0.035, Look.WALL_STEEL.darkened(0.35))


func _draw_goal(origin: Vector2, tile: float) -> void:
	var goal: Vector2i = _grid.get_goal()
	var centre: Vector2 = tile_centre(origin, tile, goal.x, goal.y)
	var pad := Rect2(centre - Vector2(tile, tile) * 0.36, Vector2(tile, tile) * 0.72)
	draw_rect(pad, Look.GOAL_GREEN.darkened(0.25))
	draw_rect(pad.grow(-tile * 0.04), Look.GOAL_GREEN)
	var pole_base: Vector2 = centre + Vector2(-0.2, 0.2) * tile
	var pole_top: Vector2 = pole_base + Vector2(0.0, -0.62) * tile
	draw_line(pole_base, pole_top, Color("dfe6ee"), maxf(tile * 0.04, 2.0))
	var sway: float = sin(_time * 3.2) * 0.05 * tile
	var flag := PackedVector2Array([pole_top, pole_top + Vector2(0.42 * tile, 0.13 * tile + sway), pole_top + Vector2(0.0, 0.26 * tile)])
	draw_colored_polygon(flag, Look.GOAL_GREEN)


func _draw_bolt(origin: Vector2, tile: float) -> void:
	if _bolt_tile.x < 0 or not _bolt_visible:
		return
	var centre: Vector2 = tile_centre(origin, tile, _bolt_tile.x, _bolt_tile.y)
	var scale_factor: float = maxf(1.0 + _bolt_pop * 0.6 - _bolt_pop * _bolt_pop * 1.4, 0.0)
	var radius: float = tile * 0.2 * scale_factor
	var points := PackedVector2Array()
	for i: int in 6:
		var angle: float = _time * 2.0 + i * TAU / 6.0
		points.append(centre + Vector2(cos(angle), sin(angle)) * radius)
	draw_colored_polygon(points, Look.BOLT_GOLD)
	draw_polyline(points + PackedVector2Array([points[0]]), Look.BOLT_GOLD.darkened(0.4), maxf(tile * 0.02, 1.0))
	draw_circle(centre, radius * 0.42, Color("3a2a05"))


func _draw_pip(origin: Vector2, tile: float) -> void:
	var centre: Vector2 = tile_centre(origin, tile, _pose.x, _pose.y)
	draw_circle(centre, tile * 0.34, Color(0, 0, 0, 0.22))
	var tilt: float = _feel.body.get_roll() * 2.0 if _feel != null else 0.0
	var squash: Vector3 = _feel.body.get_scale() if _feel != null else Vector3.ONE
	var pip := Transform2D(_pose.z + tilt, centre).scaled_local(Vector2(tile * squash.x, tile * squash.z))
	draw_set_transform_matrix(_view_xf * pip)
	# Wheels (top view): dark tyres with moving tread marks.
	for side: float in [-1.0, 1.0]:
		var travel: float = (_wheel_left if side < 0.0 else _wheel_right)
		var wheel := Rect2(Vector2(-0.21, side * 0.27 - 0.06), Vector2(0.32, 0.12))
		draw_rect(wheel, Look.WHEEL_DARK)
		var offset: float = fposmod(travel, 0.08) / 0.08 * 0.08
		for k: int in 4:
			var x: float = wheel.position.x + fposmod(offset + k * 0.08, 0.32)
			draw_line(Vector2(x, wheel.position.y + 0.01), Vector2(x, wheel.end.y - 0.01), Look.ACCENT_ORANGE, 0.018)
	# Hull, plate, stripes, nose, eye.
	draw_rect(Rect2(Vector2(-0.32, -0.2), Vector2(0.62, 0.4)), Look.BODY_BLUE)
	draw_rect(Rect2(Vector2(-0.32, -0.2), Vector2(0.62, 0.4)), Look.BODY_BLUE.lightened(0.45), false, 0.025)
	draw_rect(Rect2(Vector2(-0.2, -0.15), Vector2(0.3, 0.3)), Look.PLATE_CREAM)
	draw_rect(Rect2(Vector2(-0.2, -0.205), Vector2(0.38, 0.03)), Look.ACCENT_ORANGE)
	draw_rect(Rect2(Vector2(-0.2, 0.175), Vector2(0.38, 0.03)), Look.ACCENT_ORANGE)
	draw_rect(Rect2(Vector2(0.3, -0.13), Vector2(0.09, 0.26)), Look.NOSE_RED)
	draw_rect(Rect2(Vector2(0.2, -0.11), Vector2(0.09, 0.22)), Look.VISOR_DARK)
	draw_rect(Rect2(Vector2(0.23, -0.08), Vector2(0.05, 0.16)), Look.EYE_GLOW)
	draw_circle(Vector2(-0.2, 0.0), 0.04, Look.NOSE_RED)


func _draw_particles(origin: Vector2, tile: float) -> void:
	if _feel == null:
		return
	var system: ParticleSystem = _feel.particles
	for i: int in system.count:
		var at: Vector2 = tile_centre(origin, tile, system.px[i], system.pz[i]) - Vector2(0.0, system.py[i] * tile * 0.55)
		var half: float = system.size_of(i) * tile * 0.5
		var angle: float = system.spin[i] * system.age[i]
		var colour: Color = system.colour_of(i)
		var points := PackedVector2Array()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			points.append(at + corner.rotated(angle) * half)
		draw_colored_polygon(points, colour)
