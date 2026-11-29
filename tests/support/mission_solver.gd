class_name MissionSolver
extends RefCounted
## Authoring and test tool: finds the SHORTEST sequence of primitive commands
## (forward, left, right) that gets Pip from the start to the goal, by
## breadth-first search over (tile, heading, bolt collected).
##
## It answers design questions the mission validator does not: how short can a
## flat (loop-free) program be? Is a mission solvable without Repeat inside its
## block limit? Is the par star set at the true optimum? It shares no code with
## the interpreter or kernel; it only reads the grid and applies the rules
## directly (a forward into a wall is simply not a legal move here).


## Returns the shortest command list as SimCommand.Type values, or an empty
## array if the goal (and the bolt, if required) cannot be reached.
## The start tile always differs from the goal, so a solution is never empty.
static func shortest(grid: WorldGrid, start_heading: int, require_bonus: bool) -> Array[int]:
	var width: int = grid.get_width()
	var height: int = grid.get_height()
	var total: int = width * height * 4 * 2
	var parent := PackedInt32Array()
	parent.resize(total)
	parent.fill(-2)  # -2 = unvisited
	var move := PackedInt32Array()
	move.resize(total)
	var queue := PackedInt32Array()
	queue.resize(total)
	var head: int = 0
	var tail: int = 0

	var start: Vector2i = grid.get_start()
	var origin: int = _encode(start.x, start.y, start_heading, 0, width)
	parent[origin] = -1
	queue[tail] = origin
	tail += 1

	while head < tail:
		var current: int = queue[head]
		head += 1
		var state: Array = _decode(current, width)
		var x: int = state[0]
		var y: int = state[1]
		var heading: int = state[2]
		var bolt: int = state[3]
		if grid.is_goal(x, y) and (bolt == 1 or not require_bonus):
			return _path_to(current, parent, move)
		var next_states: Array = []
		var step: Vector2i = Heading.delta(heading)
		if grid.is_walkable(x + step.x, y + step.y):
			var next_bolt: int = 1 if (bolt == 1 or grid.is_bonus(x + step.x, y + step.y)) else 0
			next_states.append([_encode(x + step.x, y + step.y, heading, next_bolt, width), SimCommand.Type.FORWARD])
		next_states.append([_encode(x, y, Heading.turn_left(heading), bolt, width), SimCommand.Type.TURN_LEFT])
		next_states.append([_encode(x, y, Heading.turn_right(heading), bolt, width), SimCommand.Type.TURN_RIGHT])
		for entry: Array in next_states:
			var code: int = entry[0]
			if parent[code] == -2:
				parent[code] = current
				move[code] = entry[1]
				queue[tail] = code
				tail += 1
	return [] as Array[int]


## Length of the shortest solution, or -1 when there is none.
static func shortest_length(grid: WorldGrid, start_heading: int, require_bonus: bool) -> int:
	var path: Array[int] = shortest(grid, start_heading, require_bonus)
	return path.size() if not path.is_empty() else -1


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
