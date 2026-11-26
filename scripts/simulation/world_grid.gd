class_name WorldGrid
extends RefCounted
## Immutable tile map for one mission, parsed from text layout rows.
##
## Layout symbols:
##   "#"  wall
##   "."  floor
##   "S"  start tile (floor)
##   "G"  goal tile (floor)
##   "*"  bonus bolt on a floor tile
##
## A WorldGrid is only ever built by [method parse], which validates everything
## and returns either a usable grid or a list of human-readable errors. The grid
## never changes after parsing: collected bonus bolts, robot position and every
## other run-time fact live in SimKernel, so a failed run can never damage the
## map and a dry run can safely share the same grid object.

enum Tile { FLOOR, WALL }

const SYMBOL_FLOOR: String = "."
const SYMBOL_WALL: String = "#"
const SYMBOL_START: String = "S"
const SYMBOL_GOAL: String = "G"
const SYMBOL_BONUS: String = "*"

## Stop listing errors after this many so a badly broken map stays readable.
const MAX_REPORTED_ERRORS: int = 20


## Result of [method parse]. Check [method is_ok] before touching [member grid].
class ParseResult extends RefCounted:
	var grid: WorldGrid = null
	var errors: PackedStringArray = PackedStringArray()

	func is_ok() -> bool:
		return grid != null and errors.is_empty()


var _width: int = 0
var _height: int = 0
var _tiles: PackedByteArray = PackedByteArray()
var _start: Vector2i = SimConst.NO_TILE
var _goal: Vector2i = SimConst.NO_TILE
var _bonus: Vector2i = SimConst.NO_TILE


## Parses layout rows (an Array of Strings or a PackedStringArray).
## Never returns a partially valid grid: on any error [member ParseResult.grid]
## is null and [member ParseResult.errors] explains every problem found.
static func parse(rows: Variant) -> ParseResult:
	var result := ParseResult.new()
	var errors := PackedStringArray()

	var row_list: Array = []
	if rows is PackedStringArray:
		row_list = Array(rows as PackedStringArray)
	elif rows is Array:
		row_list = rows as Array
	else:
		errors.append("The layout must be a list of text rows.")
		result.errors = errors
		return result

	var height: int = row_list.size()
	if height == 0:
		errors.append("The layout has no rows.")
		result.errors = errors
		return result
	if height > SimConst.MAX_GRID_DIMENSION:
		errors.append("The layout has %d rows; the limit is %d." % [height, SimConst.MAX_GRID_DIMENSION])
		result.errors = errors
		return result

	# Shape check first: every row must be non-empty text of equal length.
	var width: int = -1
	for row_index: int in height:
		var row: Variant = row_list[row_index]
		if typeof(row) != TYPE_STRING:
			errors.append("Row %d is not text." % (row_index + 1))
			result.errors = errors
			return result
		var length: int = (row as String).length()
		if length == 0:
			errors.append("Row %d is empty." % (row_index + 1))
			result.errors = errors
			return result
		if width == -1:
			width = length
		elif length != width:
			errors.append("Row %d has %d tiles but row 1 has %d. Every row must be the same length." % [row_index + 1, length, width])
			result.errors = errors
			return result
	if width > SimConst.MAX_GRID_DIMENSION:
		errors.append("The layout is %d tiles wide; the limit is %d." % [width, SimConst.MAX_GRID_DIMENSION])
		result.errors = errors
		return result

	var grid := WorldGrid.new()
	grid._width = width
	grid._height = height
	grid._tiles.resize(width * height)
	grid._tiles.fill(Tile.FLOOR)

	var starts: Array[Vector2i] = []
	var goals: Array[Vector2i] = []
	var bonuses: Array[Vector2i] = []

	for y: int in height:
		var text: String = row_list[y]
		for x: int in width:
			var symbol: String = text[x]
			match symbol:
				SYMBOL_FLOOR:
					pass
				SYMBOL_WALL:
					grid._tiles[y * width + x] = Tile.WALL
				SYMBOL_START:
					starts.append(Vector2i(x, y))
				SYMBOL_GOAL:
					goals.append(Vector2i(x, y))
				SYMBOL_BONUS:
					bonuses.append(Vector2i(x, y))
				_:
					_add_error(errors, "Row %d, column %d: '%s' is not a valid tile symbol." % [y + 1, x + 1, symbol])

	if starts.is_empty():
		_add_error(errors, "The map has no start tile 'S'.")
	elif starts.size() > 1:
		_add_error(errors, "The map has %d start tiles; it needs exactly one." % starts.size())
	if goals.is_empty():
		_add_error(errors, "The map has no goal tile 'G'.")
	elif goals.size() > 1:
		_add_error(errors, "The map has %d goal tiles; it needs exactly one." % goals.size())
	if bonuses.size() > 1:
		_add_error(errors, "The map has %d bonus bolts; it can have at most one." % bonuses.size())

	if not errors.is_empty():
		result.errors = errors
		return result

	grid._start = starts[0]
	grid._goal = goals[0]
	if bonuses.size() == 1:
		grid._bonus = bonuses[0]
	result.grid = grid
	return result


static func _add_error(errors: PackedStringArray, message: String) -> void:
	if errors.size() < MAX_REPORTED_ERRORS:
		errors.append(message)
	elif errors.size() == MAX_REPORTED_ERRORS:
		errors.append("...and more problems not listed.")


## False only for a WorldGrid built with WorldGrid.new() instead of parse().
func is_valid() -> bool:
	return _width > 0 and _height > 0 and _start != SimConst.NO_TILE and _goal != SimConst.NO_TILE


func get_width() -> int:
	return _width


func get_height() -> int:
	return _height


func get_start() -> Vector2i:
	return _start


func get_goal() -> Vector2i:
	return _goal


## Position of the bonus bolt, or SimConst.NO_TILE when the map has none.
func get_bonus() -> Vector2i:
	return _bonus


func has_bonus() -> bool:
	return _bonus != SimConst.NO_TILE


func is_in_bounds(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < _width and y < _height


## True only for an in-bounds wall. Out-of-bounds tiles are NOT walls; ask
## [method is_in_bounds] separately so a bump can say which problem it hit.
func is_wall(x: int, y: int) -> bool:
	return is_in_bounds(x, y) and _tiles[y * _width + x] == Tile.WALL


## In bounds and not a wall: Pip may stand here.
func is_walkable(x: int, y: int) -> bool:
	return is_in_bounds(x, y) and _tiles[y * _width + x] != Tile.WALL


func is_goal(x: int, y: int) -> bool:
	return _goal.x == x and _goal.y == y


func is_bonus(x: int, y: int) -> bool:
	return has_bonus() and _bonus.x == x and _bonus.y == y


## Fewest tile-to-tile steps between two walkable tiles using 4-neighbour moves,
## or -1 when either tile is not walkable or no route exists. Turning in place
## is free in this game, so tile connectivity alone decides reachability.
func shortest_path_length(from_tile: Vector2i, to_tile: Vector2i) -> int:
	if not is_walkable(from_tile.x, from_tile.y) or not is_walkable(to_tile.x, to_tile.y):
		return -1
	if from_tile == to_tile:
		return 0

	var total: int = _width * _height
	var distance := PackedInt32Array()
	distance.resize(total)
	distance.fill(-1)
	# Every tile is queued at most once, so `total` slots is always enough.
	var queue := PackedInt32Array()
	queue.resize(total)
	var head: int = 0
	var tail: int = 0

	var origin: int = from_tile.y * _width + from_tile.x
	var target: int = to_tile.y * _width + to_tile.x
	distance[origin] = 0
	queue[tail] = origin
	tail += 1

	while head < tail:
		var current: int = queue[head]
		head += 1
		var cx: int = current % _width
		var cy: int = current / _width
		for heading: int in Heading.COUNT:
			var step: Vector2i = Heading.delta(heading)
			var nx: int = cx + step.x
			var ny: int = cy + step.y
			if not is_walkable(nx, ny):
				continue
			var neighbour: int = ny * _width + nx
			if distance[neighbour] != -1:
				continue
			distance[neighbour] = distance[current] + 1
			if neighbour == target:
				return distance[neighbour]
			queue[tail] = neighbour
			tail += 1
	return -1


func is_goal_reachable() -> bool:
	return shortest_path_length(_start, _goal) >= 0


## True when the map has a bonus bolt and Pip can walk to it from the start.
func is_bonus_reachable() -> bool:
	return has_bonus() and shortest_path_length(_start, _bonus) >= 0


## Rebuilds the layout text. parse(to_layout_rows()) yields an equal grid.
func to_layout_rows() -> PackedStringArray:
	var rows := PackedStringArray()
	for y: int in _height:
		var line: String = ""
		for x: int in _width:
			if x == _start.x and y == _start.y:
				line += SYMBOL_START
			elif x == _goal.x and y == _goal.y:
				line += SYMBOL_GOAL
			elif has_bonus() and x == _bonus.x and y == _bonus.y:
				line += SYMBOL_BONUS
			elif _tiles[y * _width + x] == Tile.WALL:
				line += SYMBOL_WALL
			else:
				line += SYMBOL_FLOOR
		rows.append(line)
	return rows
