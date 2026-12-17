class_name PlainReplay
extends RefCounted
## Independent oracle for run feedback: replays a program on a map with plain
## integer arithmetic and reports the facts that hints and failure messages are
## built from.
##
## It shares NO production logic with the interpreter, kernel, MissionPlay or
## RunFeedback: it reads the layout text itself, expands Repeat itself, numbers
## the instructions itself and decides every verdict itself. It only reads the
## block tree (id, type, count, body) as data.
##
## Result keys:
##   outcome            "success" | "bump" | "not_at_goal" | "cap"
##   fail_block         id of the bumping or cap-failing block, else ""
##   fail_number        its instruction number (1 = first block from the top), else 0
##   reason             "wall" | "edge" | ""
##   safe_x/safe_y/safe_h   where Pip stood before the bump, -1 when no bump
##   pass_no/pass_total     the loop pass of the bump, 0 outside a loop
##   passed_goal        some command ended on the goal
##   left_number        instruction number of the LAST command that left the goal, else 0
##   left_block         its block id, else ""
##   final_x/final_y/final_h, bolt, commands (primitives started)

const DX: Array[int] = [1, 0, -1, 0]
const DY: Array[int] = [0, 1, 0, -1]
const CAP: int = 500


static func run(rows: Array, start_heading: int, program: Program) -> Dictionary:
	var steps: Array[Dictionary] = []
	var counter: Array[int] = [0]
	_expand(program.blocks, steps, counter, 0, 0)

	var height: int = rows.size()
	var width: int = (rows[0] as String).length()
	var x: int = -1
	var y: int = -1
	var goal_x: int = -1
	var goal_y: int = -1
	var bolt_x: int = -1
	var bolt_y: int = -1
	for row: int in height:
		for col: int in width:
			var c: String = (rows[row] as String)[col]
			if c == "S":
				x = col
				y = row
			elif c == "G":
				goal_x = col
				goal_y = row
			elif c == "*":
				bolt_x = col
				bolt_y = row
	var heading: int = start_heading
	var bolt: bool = false
	var result: Dictionary = {
		"outcome": "", "fail_block": "", "fail_number": 0, "reason": "",
		"safe_x": -1, "safe_y": -1, "safe_h": -1, "pass_no": 0, "pass_total": 0,
		"passed_goal": false, "left_number": 0, "left_block": "",
		"final_x": x, "final_y": y, "final_h": heading, "bolt": false, "commands": 0,
	}

	var started: int = 0
	for step: Dictionary in steps:
		if started >= CAP:
			result["outcome"] = "cap"
			result["fail_block"] = step["id"]
			result["fail_number"] = step["number"]
			break
		started += 1
		var kind: String = step["type"]
		if kind == "turn_left":
			heading = (heading + 3) % 4
		elif kind == "turn_right":
			heading = (heading + 1) % 4
		else:
			var nx: int = x + DX[heading]
			var ny: int = y + DY[heading]
			var inside: bool = nx >= 0 and ny >= 0 and nx < width and ny < height
			if not inside or (rows[ny] as String)[nx] == "#":
				result["outcome"] = "bump"
				result["fail_block"] = step["id"]
				result["fail_number"] = step["number"]
				result["reason"] = "edge" if not inside else "wall"
				result["safe_x"] = x
				result["safe_y"] = y
				result["safe_h"] = heading
				result["pass_no"] = step["pass"]
				result["pass_total"] = step["total"]
				break
			var was_on_goal: bool = x == goal_x and y == goal_y
			x = nx
			y = ny
			if x == bolt_x and y == bolt_y:
				bolt = true
			if x == goal_x and y == goal_y:
				result["passed_goal"] = true
			if was_on_goal and not (x == goal_x and y == goal_y):
				result["left_number"] = step["number"]
				result["left_block"] = step["id"]
	result["commands"] = started
	result["final_x"] = x
	result["final_y"] = y
	result["final_h"] = heading
	result["bolt"] = bolt
	if result["outcome"] == "":
		result["outcome"] = "success" if (x == goal_x and y == goal_y) else "not_at_goal"
	return result


## Flattens the program into primitive steps. Each step remembers its block id,
## its instruction number, and the pass of the Repeat it ran in.
static func _expand(blocks: Array[BlockNode], steps: Array[Dictionary], counter: Array[int],
		pass_no: int, pass_total: int) -> void:
	for block: BlockNode in blocks:
		counter[0] += 1
		var number: int = counter[0]
		if block.type == "repeat":
			var first_child_number: int = counter[0]
			var passes: int = block.count
			for i: int in passes:
				counter[0] = first_child_number  # every pass reuses the same instruction numbers
				_expand(block.body, steps, counter, i + 1, passes)
			# After the loop the numbering continues after the LAST child.
			counter[0] = first_child_number + _count_all(block.body)
		else:
			steps.append({"id": block.id, "type": block.type, "number": number, "pass": pass_no, "total": pass_total})


static func _count_all(blocks: Array[BlockNode]) -> int:
	var total: int = 0
	for block: BlockNode in blocks:
		total += 1 + _count_all(block.body)
	return total


## Number of commands on the shortest goal-only route from this state, or -1 when
## the goal cannot be reached. A plain level-by-level search written separately
## from RouteFinder, so the two can check each other.
static func distance_to_goal(rows: Array, x: int, y: int, heading: int) -> int:
	var height: int = rows.size()
	var width: int = (rows[0] as String).length()
	var goal_x: int = -1
	var goal_y: int = -1
	for row: int in height:
		var col: int = (rows[row] as String).find("G")
		if col >= 0:
			goal_x = col
			goal_y = row
	var seen: Dictionary = {}
	var frontier: Array = [[x, y, heading]]
	seen["%d,%d,%d" % [x, y, heading]] = true
	var distance: int = 0
	while not frontier.is_empty():
		var next_frontier: Array = []
		for state: Array in frontier:
			if state[0] == goal_x and state[1] == goal_y:
				return distance
			var options: Array = []
			var nx: int = state[0] + DX[state[2]]
			var ny: int = state[1] + DY[state[2]]
			if nx >= 0 and ny >= 0 and nx < width and ny < height and (rows[ny] as String)[nx] != "#":
				options.append([nx, ny, state[2]])
			options.append([state[0], state[1], (state[2] + 3) % 4])
			options.append([state[0], state[1], (state[2] + 1) % 4])
			for option: Array in options:
				var key: String = "%d,%d,%d" % [option[0], option[1], option[2]]
				if not seen.has(key):
					seen[key] = true
					next_frontier.append(option)
		frontier = next_frontier
		distance += 1
	return -1


## The state [x, y, heading] after one command from this state, or an empty array
## when a Forward would hit a wall or leave the map.
static func apply_command(rows: Array, x: int, y: int, heading: int, block_type: String) -> Array:
	if block_type == "turn_left":
		return [x, y, (heading + 3) % 4]
	if block_type == "turn_right":
		return [x, y, (heading + 1) % 4]
	if block_type != "forward":
		return []
	var nx: int = x + DX[heading]
	var ny: int = y + DY[heading]
	if nx < 0 or ny < 0 or ny >= rows.size() or nx >= (rows[0] as String).length():
		return []
	if (rows[ny] as String)[nx] == "#":
		return []
	return [nx, ny, heading]
