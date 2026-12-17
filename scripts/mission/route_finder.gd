class_name RouteFinder
extends RefCounted
## Finds shortest command routes on a map by breadth-first search over
## (tile, heading, bolt collected).
##
## Used by the hint system (what should Pip do next from HERE?) and by the
## authoring tests (is par the true optimum? is a loop required?). It shares no
## code with the interpreter or the kernel: it reads the grid and applies the
## movement rules directly (a Forward into a wall or off the map is simply not a
## legal move here). Tests prove that a route it returns really succeeds on the
## real kernel.
##
## Neighbour order is always Forward, Turn Left, Turn Right, so the answer for a
## given state is deterministic.


## Shortest command list (SimCommand.Type values) from `position` facing `heading`
## to the goal, also collecting the bolt when `require_bonus` is set.
##
## Returns:
##   an Array[int], EMPTY when Pip is already done (on the goal, and holding the
##     bolt if one is required),
##   null when there is no route, the start tile is a wall or off the map, the
##     heading is invalid, or the grid is missing or unparsed.
## Standing ON the bolt tile counts as already holding the bolt.
static func find(grid: WorldGrid, position: Vector2i, heading: int, bolt_collected: bool,
		require_bonus: bool) -> Variant:
	if grid == null or not grid.is_valid() or not Heading.is_valid(heading):
		return null
	if not grid.is_walkable(position.x, position.y):
		return null

	var width: int = grid.get_width()
	var height: int = grid.get_height()
	var total: int = width * height * 4 * 2
	var parent := PackedInt32Array()
	parent.resize(total)
	parent.fill(-2)  # -2 = unvisited, -1 = the start state
	var move := PackedInt32Array()
	move.resize(total)
	var queue := PackedInt32Array()
	queue.resize(total)
	var head: int = 0
	var tail: int = 0

	var holds_bolt: int = 1 if (bolt_collected or grid.is_bonus(position.x, position.y)) else 0
	var origin: int = _encode(position.x, position.y, heading, holds_bolt, width)
	parent[origin] = -1
	queue[tail] = origin
	tail += 1

	while head < tail:
		var current: int = queue[head]
		head += 1
		var state: Array = _decode(current, width)
		var x: int = state[0]
		var y: int = state[1]
		var facing: int = state[2]
		var bolt: int = state[3]
		if grid.is_goal(x, y) and (bolt == 1 or not require_bonus):
			return _path_to(current, parent, move)
		var neighbours: Array = []
		var step: Vector2i = Heading.delta(facing)
		if grid.is_walkable(x + step.x, y + step.y):
			var next_bolt: int = 1 if (bolt == 1 or grid.is_bonus(x + step.x, y + step.y)) else 0
			neighbours.append([_encode(x + step.x, y + step.y, facing, next_bolt, width), SimCommand.Type.FORWARD])
		neighbours.append([_encode(x, y, Heading.turn_left(facing), bolt, width), SimCommand.Type.TURN_LEFT])
		neighbours.append([_encode(x, y, Heading.turn_right(facing), bolt, width), SimCommand.Type.TURN_RIGHT])
		for entry: Array in neighbours:
			var code: int = entry[0]
			if parent[code] == -2:
				parent[code] = current
				move[code] = entry[1]
				queue[tail] = code
				tail += 1
	return null


## Shortest route from the map's start tile, or an empty list when there is none.
static func shortest(grid: WorldGrid, start_heading: int, require_bonus: bool) -> Array[int]:
	if grid == null or not grid.is_valid():
		return [] as Array[int]
	var route: Variant = find(grid, grid.get_start(), start_heading, false, require_bonus)
	if typeof(route) != TYPE_ARRAY:
		return [] as Array[int]
	return route as Array[int]


## Length of the shortest route from the map's start, or -1 when there is none.
static func shortest_length(grid: WorldGrid, start_heading: int, require_bonus: bool) -> int:
	var path: Array[int] = shortest(grid, start_heading, require_bonus)
	return path.size() if not path.is_empty() else -1


## The first command of the goal-only route from this state, or -1 when Pip is
## already on the goal or no route exists.
static func next_command(grid: WorldGrid, position: Vector2i, heading: int) -> int:
	var route: Variant = find(grid, position, heading, false, false)
	if typeof(route) != TYPE_ARRAY:
		return -1
	var commands: Array[int] = route as Array[int]
	return -1 if commands.is_empty() else commands[0]


# ----------------------------------------------------------------- internals --

static func _encode(x: int, y: int, heading: int, bolt: int, width: int) -> int:
	return (((y * width + x) * 4 + heading) * 2) + bolt


static func _decode(code: int, width: int) -> Array:
	var bolt: int = code % 2
	var rest: int = code / 2
	var heading: int = rest % 4
	var tile: int = rest / 4
	return [tile % width, tile / width, heading, bolt]


static func _path_to(goal_state: int, parent: PackedInt32Array, move: PackedInt32Array) -> Array[int]:
	var commands: Array[int] = []
	var current: int = goal_state
	while parent[current] != -1:
		commands.append(move[current])
		current = parent[current]
	commands.reverse()
	return commands
