class_name SimTestHelpers
extends RefCounted
## Shared fixtures for simulation tests. Not a test file (no "test_" prefix),
## so GUT does not collect it.

## 5x5 open room. Start in the middle so Forward is legal in all four headings.
const OPEN_ROOM: Array[String] = [
	".....",
	".....",
	"..S..",
	".....",
	"....G",
]

const F: int = SimCommand.Type.FORWARD
const L: int = SimCommand.Type.TURN_LEFT
const R: int = SimCommand.Type.TURN_RIGHT


static func grid_from(rows: Array) -> WorldGrid:
	var result: WorldGrid.ParseResult = WorldGrid.parse(rows)
	if not result.is_ok():
		push_error("SimTestHelpers: fixture layout is invalid: %s" % ", ".join(result.errors))
		return null
	return result.grid


static func kernel_for(rows: Array, heading: int = Heading.EAST) -> SimKernel:
	var kernel := SimKernel.new()
	var grid: WorldGrid = grid_from(rows)
	if grid == null or kernel.setup(grid, heading) != OK:
		push_error("SimTestHelpers: could not set up kernel.")
		return null
	return kernel


## "FFRL" -> [F, F, R, L]. Any other character is a fixture bug.
static func commands(text: String) -> Array[int]:
	var out: Array[int] = []
	for i: int in text.length():
		match text[i]:
			"F":
				out.append(F)
			"L":
				out.append(L)
			"R":
				out.append(R)
			_:
				push_error("SimTestHelpers: bad command letter '%s'." % text[i])
	return out


## Begins and fully executes each command in turn. Stops at the first refusal
## or failed run. Returns how many commands were accepted.
static func run_all(kernel: SimKernel, command_list: Array[int], block_prefix: String = "b") -> int:
	var accepted: int = 0
	for i: int in command_list.size():
		var status: int = kernel.begin_command(command_list[i], "%s%d" % [block_prefix, i])
		if status != SimKernel.BeginStatus.STARTED and status != SimKernel.BeginStatus.STARTED_BUMP:
			break
		accepted += 1
		kernel.finish_current_action()
		if kernel.is_run_over():
			break
	return accepted


## Like run_all but advances the clock in chunks of `ticks_per_frame`, the way
## a driver at 1x (1) or 2x (2) speed would, to prove chunking is irrelevant.
static func run_chunked(kernel: SimKernel, command_list: Array[int], ticks_per_frame: int) -> void:
	for i: int in command_list.size():
		var status: int = kernel.begin_command(command_list[i], "b%d" % i)
		if status != SimKernel.BeginStatus.STARTED and status != SimKernel.BeginStatus.STARTED_BUMP:
			return
		while kernel.is_action_active():
			for _step: int in ticks_per_frame:
				kernel.tick()
		if kernel.is_run_over():
			return


static func all_record_dicts(kernel: SimKernel) -> Array:
	var out: Array = []
	for record: ActionRecord in kernel.get_records():
		out.append(record.to_dict())
	return out


## Random size x size map: about 22% walls, one start, one goal and one bonus
## bolt on distinct tiles. Deterministic for a given generator state.
static func random_rows(rng: RandomNumberGenerator, size: int) -> Array:
	var grid: Array = []
	for y: int in size:
		var line: Array[String] = []
		for x: int in size:
			line.append("#" if rng.randf() < 0.22 else ".")
		grid.append(line)
	var start := Vector2i(rng.randi_range(0, size - 1), rng.randi_range(0, size - 1))
	var goal := start
	while goal == start:
		goal = Vector2i(rng.randi_range(0, size - 1), rng.randi_range(0, size - 1))
	var bolt := start
	while bolt == start or bolt == goal:
		bolt = Vector2i(rng.randi_range(0, size - 1), rng.randi_range(0, size - 1))
	grid[start.y][start.x] = "S"
	grid[goal.y][goal.x] = "G"
	grid[bolt.y][bolt.x] = "*"
	var rows: Array = []
	for y: int in size:
		rows.append("".join(grid[y]))
	return rows
