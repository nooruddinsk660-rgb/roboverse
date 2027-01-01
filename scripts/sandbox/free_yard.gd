class_name FreeYard
extends RefCounted
## The child's own map. It always has exactly one Pip, one flag and one bolt.
## Playing it builds an ordinary mission, so the same rules and the same proof
## ("can it be won?") apply as for the built-in ones.

const ID: String = "free_yard"
const WIDTH: int = 7
const HEIGHT: int = 5
const MAX_BLOCKS: int = 40

var walls: Dictionary = {}  # Vector2i -> true
var start := Vector2i(0, 2)
var heading: int = Heading.EAST
var goal := Vector2i(6, 2)
var bolt := Vector2i(3, 2)


## `tool` is "crate", "pip", "flag" or "bolt". False when nothing changed.
func paint(square: Vector2i, tool: String) -> bool:
	if square.x < 0 or square.y < 0 or square.x >= WIDTH or square.y >= HEIGHT:
		return false
	var taken: bool = square == start or square == goal or square == bolt
	match tool:
		"crate":
			if taken:
				return false
			if walls.has(square):
				walls.erase(square)
			else:
				walls[square] = true
			return true
		"pip":
			if square == start:  # tapping Pip turns it
				heading = Heading.turn_right(heading)
				return true
			if square == goal or square == bolt:
				return false
			start = square
		"flag":
			if square == start or square == bolt or square == goal:
				return false
			goal = square
		"bolt":
			if square == start or square == goal or square == bolt:
				return false
			bolt = square
		_:
			return false
	walls.erase(square)
	return true


func rows() -> PackedStringArray:
	var out := PackedStringArray()
	for y: int in HEIGHT:
		var row: String = ""
		for x: int in WIDTH:
			var square := Vector2i(x, y)
			row += "S" if square == start else "G" if square == goal else "*" if square == bolt \
					else "#" if walls.has(square) else "."
		out.append(row)
	return out


func to_dict() -> Dictionary:
	return {"rows": Array(rows()), "heading": heading}


## A saved yard is not trusted: anything odd gives the blank yard.
static func from_dict(raw: Variant) -> FreeYard:
	var yard := FreeYard.new()
	if typeof(raw) != TYPE_DICTIONARY:
		return yard
	var saved: Variant = (raw as Dictionary).get("rows")
	var facing: Variant = ProgramSchema.integral((raw as Dictionary).get("heading"))
	if typeof(saved) != TYPE_ARRAY or saved.size() != HEIGHT or facing == null or not Heading.is_valid(int(facing)):
		return yard
	var found: Dictionary = {"S": 0, "G": 0, "*": 0}
	var walls_read: Dictionary = {}
	var places: Dictionary = {}
	for y: int in HEIGHT:
		if typeof(saved[y]) != TYPE_STRING or (saved[y] as String).length() != WIDTH:
			return yard
		for x: int in WIDTH:
			var mark: String = saved[y][x]
			if found.has(mark):
				found[mark] += 1
				places[mark] = Vector2i(x, y)
			elif mark == "#":
				walls_read[Vector2i(x, y)] = true
			elif mark != ".":
				return yard
	if found.values() != [1, 1, 1]:
		return yard
	yard.walls = walls_read
	yard.start = places["S"]
	yard.goal = places["G"]
	yard.bolt = places["*"]
	yard.heading = int(facing)
	return yard


## The yard as a playable mission, or null when Pip cannot collect the bolt and
## reach the flag.
func build() -> MissionDefinition:
	var parsed_grid: WorldGrid.ParseResult = WorldGrid.parse(Array(rows()))
	if not parsed_grid.is_ok():
		return null
	var route: Array[int] = RouteFinder.shortest(parsed_grid.grid, heading, true)
	if route.is_empty() or route.size() > MAX_BLOCKS:
		return null
	var reference: Array = []
	for command: int in route:
		var type: String = "forward" if command == SimCommand.Type.FORWARD \
				else "turn_left" if command == SimCommand.Type.TURN_LEFT else "turn_right"
		reference.append({"id": "ref_%d" % (reference.size() + 1), "t": type})
	var result: MissionDefinition.ParseResult = MissionDefinition.from_dict({
			"schema_version": MissionDefinition.SCHEMA_VERSION, "id": ID, "world": 1, "layout": Array(rows()),
			"start_heading": ["E", "S", "W", "N"][Heading.normalize(heading)],
			"allowed_blocks": ["forward", "turn_left", "turn_right", "repeat"],
			"repeat": {"min": 2, "max": 9, "allow_nesting": false}, "block_count_policy": "all_nodes",
			"bonus_policy": MissionDefinition.BONUS_POLICY_COLLECT_ON_ENTRY, "max_blocks": MAX_BLOCKS,
			"par_blocks": route.size(), "reference": reference})
	if not result.is_ok() or not MissionValidator.validate(result.mission).describe_all().is_empty():
		return null
	return result.mission
