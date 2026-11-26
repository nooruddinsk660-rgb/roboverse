extends GutTest
## Mission 4 reference map and reference program, driven through SimKernel.
##
## The real interpreter does not exist yet (milestone M1). Until it does, this
## test expands the reference AST with a small test-local expander. When the
## interpreter lands, tests/missions gains the same assertions against it; the
## expected numbers below are the contract that both must satisfy.

const H = preload("res://tests/support/sim_test_helpers.gd")
const MISSION_PATH: String = "res://data/missions/w1_m4_repeat_the_steps.json"

var _mission: Dictionary = {}


func before_all() -> void:
	var text: String = FileAccess.get_file_as_string(MISSION_PATH)
	var parsed: Variant = JSON.parse_string(text)
	assert_typeof(parsed, TYPE_DICTIONARY, "mission file parses as a JSON object")
	_mission = parsed as Dictionary


## Test-only AST expansion: Repeat -> its body, n times. Returns [type_id, block_id, parent_id] triples.
func _expand(nodes: Array, parent_id: String = "") -> Array:
	var out: Array = []
	for node: Dictionary in nodes:
		if node["t"] == "repeat":
			for _i: int in int(node["n"]):
				out.append_array(_expand(node["body"], node["id"]))
		else:
			out.append([node["t"], node["id"], parent_id])
	return out


func _count_nodes(nodes: Array) -> int:
	var total: int = 0
	for node: Dictionary in nodes:
		total += 1
		if node.has("body"):
			total += _count_nodes(node["body"])
	return total


func _run_expanded(expanded: Array) -> SimKernel:
	var kernel: SimKernel = H.kernel_for(_mission["layout"], Heading.from_letter(_mission["start_heading"]))
	for entry: Array in expanded:
		var status: int = kernel.begin_command(SimCommand.from_id(entry[0]), entry[1], entry[2])
		if status != SimKernel.BeginStatus.STARTED and status != SimKernel.BeginStatus.STARTED_BUMP:
			break
		kernel.finish_current_action()
		if kernel.is_run_over():
			break
	if not kernel.is_run_over():
		kernel.conclude_program()
	return kernel


# --------------------------------------------------------- data integrity --

func test_mission_data_matches_the_specification() -> void:
	assert_eq(_mission["schema_version"], 1.0)
	assert_eq(_mission["id"], "w1_m4_repeat_the_steps")
	assert_eq(_mission["world"], 1.0)
	assert_eq(_mission["start_heading"], "E")
	assert_eq(_mission["max_blocks"], 8.0)
	assert_eq(_mission["par_blocks"], 5.0)
	assert_eq(_mission["block_count_policy"], "all_nodes")
	assert_eq(_mission["bonus_policy"], "collect_on_entry")
	assert_eq(_mission["allowed_blocks"], ["forward", "turn_left", "turn_right", "repeat"])


func test_map_parses_and_is_solvable() -> void:
	var result: WorldGrid.ParseResult = WorldGrid.parse(_mission["layout"])
	assert_true(result.is_ok(), ", ".join(result.errors))
	assert_eq(result.grid.get_start(), Vector2i(0, 0))
	assert_eq(result.grid.get_goal(), Vector2i(4, 4))
	assert_eq(result.grid.get_bonus(), Vector2i(2, 2))
	assert_true(result.grid.is_goal_reachable())
	assert_true(result.grid.is_bonus_reachable())


func test_reference_program_has_five_ast_nodes() -> void:
	assert_eq(_count_nodes(_mission["reference"]), 5, "all_nodes policy: repeat + 4 children")
	assert_eq(_count_nodes(_mission["reference"]), int(_mission["par_blocks"]), "reference meets par exactly")


func test_reference_block_ids_are_unique() -> void:
	var seen: Dictionary = {}
	var stack: Array = (_mission["reference"] as Array).duplicate()
	while not stack.is_empty():
		var node: Dictionary = stack.pop_back()
		assert_false(seen.has(node["id"]), "duplicate id %s" % node["id"])
		seen[node["id"]] = true
		if node.has("body"):
			stack.append_array(node["body"])
	assert_eq(seen.size(), 5)


# ------------------------------------------------------- reference run --

func test_reference_solution_succeeds() -> void:
	var kernel: SimKernel = _run_expanded(_expand(_mission["reference"]))
	assert_eq(kernel.get_outcome(), SimOutcome.Result.SUCCESS)
	assert_eq(kernel.get_grid_position(), Vector2i(4, 4), "finishes on the goal")
	assert_eq(kernel.get_heading(), Heading.EAST, "and facing east")
	assert_true(kernel.is_bonus_collected(), "bonus bolt collected on the way")


func test_reference_solution_executes_sixteen_primitives_in_480_ticks() -> void:
	var kernel: SimKernel = _run_expanded(_expand(_mission["reference"]))
	assert_eq(kernel.get_commands_started(), 16, "4 repetitions x 4 primitives")
	assert_eq(kernel.get_record_count(), 16)
	assert_eq(kernel.get_tick_count(), 480, "16 x 30 ticks")


func test_reference_solution_follows_the_staircase_route() -> void:
	var kernel: SimKernel = _run_expanded(_expand(_mission["reference"]))
	var forward_stops: Array[Vector2i] = []
	for rec: ActionRecord in kernel.get_records():
		if rec.command_type == SimCommand.Type.FORWARD:
			forward_stops.append(rec.end_position)
	var expected: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(1, 1),
		Vector2i(2, 1), Vector2i(2, 2),
		Vector2i(3, 2), Vector2i(3, 3),
		Vector2i(4, 3), Vector2i(4, 4),
	]
	assert_eq(forward_stops, expected)


func test_bonus_is_collected_by_the_second_repetition() -> void:
	var kernel: SimKernel = _run_expanded(_expand(_mission["reference"]))
	var collected_at: Array[int] = []
	for rec: ActionRecord in kernel.get_records():
		if not rec.bonus_events.is_empty():
			collected_at.append(rec.event_id)
			assert_eq(rec.bonus_events[0], Vector2i(2, 2))
			assert_eq(rec.parent_block_id, "reference_repeat")
			assert_eq(rec.block_id, "reference_forward_2")
	assert_eq(collected_at, [6] as Array[int], "event 6 = 2nd forward of the 2nd repetition (events 4-7)")


func test_records_carry_block_and_parent_ids() -> void:
	var kernel: SimKernel = _run_expanded(_expand(_mission["reference"]))
	var expected_block_order: Array[String] = ["reference_forward_1", "reference_right", "reference_forward_2", "reference_left"]
	for i: int in 16:
		var rec: ActionRecord = kernel.get_record(i)
		assert_eq(rec.block_id, expected_block_order[i % 4], "record %d" % i)
		assert_eq(rec.parent_block_id, "reference_repeat", "record %d" % i)


# ---------------------------------------------------- wrong programs --

func test_three_repetitions_stop_short_of_the_goal() -> void:
	var program: Array = _expand([{"id": "r", "t": "repeat", "n": 3, "body": _mission["reference"][0]["body"]}])
	var kernel: SimKernel = _run_expanded(program)
	assert_eq(kernel.get_outcome(), SimOutcome.Result.NOT_AT_GOAL)
	assert_eq(kernel.get_grid_position(), Vector2i(3, 3))
	assert_true(kernel.is_bonus_collected(), "the bolt was still collected")


func test_five_repetitions_bump_on_the_fifth() -> void:
	var program: Array = _expand([{"id": "r", "t": "repeat", "n": 5, "body": _mission["reference"][0]["body"]}])
	var kernel: SimKernel = _run_expanded(program)
	# Repetition 5 starts at the goal (4,4) facing east; the first forward hits the wall at (5,4).
	assert_eq(kernel.get_outcome(), SimOutcome.Result.BUMP)
	assert_eq(kernel.get_failing_block_id(), "reference_forward_1")
	assert_eq(kernel.get_grid_position(), Vector2i(4, 4))
	assert_eq(kernel.get_record_count(), 17)


func test_walking_straight_hits_the_first_wall() -> void:
	var program: Array = []
	for i: int in 3:
		program.append(["forward", "f%d" % i, ""])
	var kernel: SimKernel = _run_expanded(program)
	assert_eq(kernel.get_outcome(), SimOutcome.Result.BUMP)
	assert_eq(kernel.get_failing_block_id(), "f1", "(1,0) is fine, (2,0) is a wall")
	assert_eq(kernel.get_grid_position(), Vector2i(1, 0))
	assert_eq(kernel.get_record(1).attempted_position, Vector2i(2, 0))
	assert_eq(kernel.get_record(1).failure_reason, ActionRecord.BumpReason.WALL)


func test_swapping_the_turns_leaves_the_route() -> void:
	var program: Array = _expand([{"id": "r", "t": "repeat", "n": 4, "body": [
		{"id": "a", "t": "forward"}, {"id": "b", "t": "turn_left"},
		{"id": "c", "t": "forward"}, {"id": "d", "t": "turn_right"},
	]}])
	var kernel: SimKernel = _run_expanded(program)
	assert_eq(kernel.get_outcome(), SimOutcome.Result.BUMP, "turning left first sends Pip north off the map")
	assert_eq(kernel.get_failing_block_id(), "c")
