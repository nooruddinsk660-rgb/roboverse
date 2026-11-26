extends GutTest
## Mission 4 through the REAL pipeline: mission file -> ProgramRules,
## reference AST -> ProgramParser -> ProgramValidator -> ProgramInterpreter ->
## ProgramRunner -> SimKernel. No test-local expansion or shortcuts.
##
## The numbers asserted here are the Mission 4 contract from the PRD.

const MISSION_PATH: String = "res://data/missions/w1_m4_repeat_the_steps.json"

var _mission: Dictionary = {}
var _rules: ProgramRules = null


func before_all() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MISSION_PATH))
	assert_typeof(parsed, TYPE_DICTIONARY, "mission file parses as a JSON object")
	_mission = parsed as Dictionary
	var result: ProgramRules.Result = ProgramRules.from_mission_dict(_mission)
	assert_true(result.is_ok(), ", ".join(result.errors))
	_rules = result.rules


func _program_dict(blocks: Array) -> Dictionary:
	return {"schema_version": 1, "mission": _mission["id"], "blocks": blocks}


## The reference blocks with the Repeat count replaced.
func _reference_with_count(count: int) -> Array:
	var blocks: Array = (_mission["reference"] as Array).duplicate(true)
	blocks[0]["n"] = count
	return blocks


func _parse(blocks: Array) -> ProgramParser.ParseResult:
	return ProgramParser.parse(_program_dict(blocks))


func _runner_for(program: Program) -> ProgramRunner:
	var grid: WorldGrid.ParseResult = WorldGrid.parse(_mission["layout"])
	assert_true(grid.is_ok())
	var runner := ProgramRunner.new()
	var loaded: bool = runner.load_run(grid.grid, Heading.from_letter(_mission["start_heading"]), program, _rules)
	assert_true(loaded, ", ".join(runner.get_report().describe_all()))
	return runner


func _run(blocks: Array) -> ProgramRunner:
	var parsed: ProgramParser.ParseResult = _parse(blocks)
	assert_true(parsed.is_ok(), ", ".join(parsed.report.describe_all()))
	var runner: ProgramRunner = _runner_for(parsed.program)
	runner.start()
	runner.run_to_end()
	return runner


## Asserts the program is refused (by the parser or validator) and never runs.
func _assert_refused(blocks: Array, code: int, label: String) -> void:
	var parsed: ProgramParser.ParseResult = _parse(blocks)
	var codes_found: Array[int] = []
	if parsed.is_ok():
		var report: ValidationReport = ProgramValidator.validate(parsed.program, _rules)
		assert_false(report.is_valid(), "%s should be invalid" % label)
		codes_found = report.codes()
		var runner := ProgramRunner.new()
		var grid: WorldGrid = WorldGrid.parse(_mission["layout"]).grid
		assert_false(runner.load_run(grid, Heading.EAST, parsed.program, _rules), "%s must not load" % label)
		assert_eq(runner.get_kernel().get_record_count(), 0, "%s never reached the kernel" % label)
		assert_null(runner.get_kernel().get_grid(), "%s left the kernel unconfigured" % label)
	else:
		codes_found = parsed.report.codes()
	assert_true(codes_found.has(code), "%s: expected %s in [%s]" % [label, ProgramIssue.id_of(code), str(codes_found)])


# ------------------------------------------------------- data and counting --

func test_mission_rules_match_the_prd() -> void:
	assert_eq(_rules.mission_id, "w1_m4_repeat_the_steps")
	assert_eq(_rules.max_blocks, 8)
	assert_eq(_rules.repeat_min, 2)
	assert_eq(_rules.repeat_max, 9)
	for block: String in ["forward", "turn_left", "turn_right", "repeat"]:
		assert_true(_rules.allows(block), block)


func test_the_reference_is_valid_and_exactly_at_par() -> void:
	var parsed: ProgramParser.ParseResult = _parse(_mission["reference"])
	assert_true(parsed.is_ok(), ", ".join(parsed.report.describe_all()))
	assert_true(ProgramValidator.validate(parsed.program, _rules).is_valid())
	var nodes: int = ProgramMetrics.count_blocks(parsed.program.blocks)
	assert_eq(nodes, 5, "all_nodes: one Repeat plus four children")
	assert_eq(nodes, int(_mission["par_blocks"]), "meets par exactly")
	assert_lte(nodes, int(_mission["max_blocks"]))
	assert_eq(ProgramMetrics.count_primitives(parsed.program.blocks), 16)


func test_the_reference_survives_a_json_text_round_trip() -> void:
	var parsed: ProgramParser.ParseResult = _parse(_mission["reference"])
	var again: ProgramParser.ParseResult = ProgramParser.parse(JSON.parse_string(JSON.stringify(parsed.program.to_dict())))
	assert_true(again.is_ok())
	assert_true(parsed.program.equals(again.program))


# --------------------------------------------------------------- reference run --

func test_reference_solution_succeeds_with_everything_in_the_prd() -> void:
	var runner: ProgramRunner = _run(_mission["reference"])
	var kernel: SimKernel = runner.get_kernel()
	assert_eq(runner.get_outcome(), SimOutcome.Result.SUCCESS)
	assert_eq(kernel.get_grid_position(), Vector2i(4, 4), "finishes on the goal")
	assert_eq(kernel.get_heading(), Heading.EAST, "facing east")
	assert_true(kernel.is_bonus_collected(), "bonus bolt collected")
	assert_eq(kernel.get_commands_started(), 16, "16 primitives: 4 repetitions of 4")
	assert_eq(kernel.get_record_count(), 16)
	assert_eq(kernel.get_tick_count(), 480, "16 x 30 ticks")
	assert_true(runner.get_interpreter().is_finished())
	assert_eq(runner.get_interpreter().get_dispatched_count(), 16)


func test_reference_solution_follows_the_staircase_route() -> void:
	var kernel: SimKernel = _run(_mission["reference"]).get_kernel()
	var stops: Array[Vector2i] = []
	for rec: ActionRecord in kernel.get_records():
		if rec.command_type == SimCommand.Type.FORWARD:
			stops.append(rec.end_position)
	assert_eq(stops, [
		Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(2, 2),
		Vector2i(3, 2), Vector2i(3, 3), Vector2i(4, 3), Vector2i(4, 4),
	] as Array[Vector2i])


func test_reference_records_carry_the_reference_block_ids() -> void:
	var kernel: SimKernel = _run(_mission["reference"]).get_kernel()
	var order: Array[String] = ["reference_forward_1", "reference_right", "reference_forward_2", "reference_left"]
	for i: int in 16:
		var rec: ActionRecord = kernel.get_record(i)
		assert_eq(rec.block_id, order[i % 4], "record %d" % i)
		assert_eq(rec.parent_block_id, "reference_repeat", "record %d" % i)


func test_the_bonus_bolt_is_collected_by_the_second_repetition() -> void:
	var kernel: SimKernel = _run(_mission["reference"]).get_kernel()
	var collected: Array[int] = []
	for rec: ActionRecord in kernel.get_records():
		if not rec.bonus_events.is_empty():
			collected.append(rec.event_id)
			assert_eq(rec.bonus_events[0], Vector2i(2, 2))
			assert_eq(rec.block_id, "reference_forward_2")
	assert_eq(collected, [6] as Array[int], "event 6 is the 2nd forward of the 2nd repetition (events 4 to 7)")


func test_the_interpreter_reports_four_repetitions_in_order() -> void:
	var parsed: ProgramParser.ParseResult = _parse(_mission["reference"])
	var runner: ProgramRunner = _runner_for(parsed.program)
	var interpreter: ProgramInterpreter = runner.get_interpreter()
	var kernel: SimKernel = runner.get_kernel()
	runner.start()
	var iterations: Array[int] = []
	var last_started: int = 0
	while runner.is_active():
		runner.tick()
		if kernel.get_commands_started() != last_started:
			last_started = kernel.get_commands_started()
			assert_eq(interpreter.get_active_repeat_id(), "reference_repeat")
			assert_eq(interpreter.get_active_repeat_total(), 4)
			iterations.append(interpreter.get_active_repeat_iteration())
	assert_eq(iterations, [1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4] as Array[int])


func test_the_bare_map_and_reference_agree_with_the_grid_parser() -> void:
	var grid: WorldGrid.ParseResult = WorldGrid.parse(_mission["layout"])
	assert_true(grid.is_ok())
	assert_true(grid.grid.is_goal_reachable())
	assert_true(grid.grid.is_bonus_reachable())
	assert_eq(grid.grid.shortest_path_length(grid.grid.get_start(), grid.grid.get_goal()), 8)


# ------------------------------------------------------------- wrong programs --

func test_three_repetitions_stop_short() -> void:
	var runner: ProgramRunner = _run(_reference_with_count(3))
	assert_eq(runner.get_outcome(), SimOutcome.Result.NOT_AT_GOAL)
	assert_eq(runner.get_kernel().get_grid_position(), Vector2i(3, 3))
	assert_true(runner.get_kernel().is_bonus_collected(), "the bolt still counts")


func test_five_repetitions_bump_on_the_fifth() -> void:
	var runner: ProgramRunner = _run(_reference_with_count(5))
	assert_eq(runner.get_outcome(), SimOutcome.Result.BUMP)
	assert_eq(runner.get_kernel().get_failing_block_id(), "reference_forward_1")
	assert_eq(runner.get_kernel().get_grid_position(), Vector2i(4, 4))
	assert_eq(runner.get_kernel().get_record_count(), 17)
	assert_eq(runner.get_interpreter().get_active_repeat_iteration(), 5)


func test_every_legal_repeat_count_gives_the_expected_verdict() -> void:
	var expected: Dictionary = {
		2: SimOutcome.Result.NOT_AT_GOAL, 3: SimOutcome.Result.NOT_AT_GOAL, 4: SimOutcome.Result.SUCCESS,
		5: SimOutcome.Result.BUMP, 6: SimOutcome.Result.BUMP, 7: SimOutcome.Result.BUMP,
		8: SimOutcome.Result.BUMP, 9: SimOutcome.Result.BUMP,
	}
	for count: int in expected:
		assert_eq(_run(_reference_with_count(count)).get_outcome(), expected[count], "Repeat %d" % count)


func test_walking_straight_hits_the_first_wall() -> void:
	var runner: ProgramRunner = _run([
		{"id": "f1", "t": "forward"}, {"id": "f2", "t": "forward"}, {"id": "f3", "t": "forward"},
	])
	assert_eq(runner.get_outcome(), SimOutcome.Result.BUMP)
	assert_eq(runner.get_kernel().get_failing_block_id(), "f2", "(1,0) is open, (2,0) is a wall")
	var bump: ActionRecord = runner.get_kernel().get_record(1)
	assert_eq(bump.attempted_position, Vector2i(2, 0))
	assert_eq(bump.failure_reason, ActionRecord.BumpReason.WALL)


func test_turning_left_first_leaves_the_route() -> void:
	var runner: ProgramRunner = _run([{"id": "r", "t": "repeat", "n": 4, "body": [
		{"id": "a", "t": "forward"}, {"id": "b", "t": "turn_left"},
		{"id": "c", "t": "forward"}, {"id": "d", "t": "turn_right"},
	]}])
	assert_eq(runner.get_outcome(), SimOutcome.Result.BUMP)
	assert_eq(runner.get_kernel().get_failing_block_id(), "c")


# ------------------------------------------------------------ refused programs --

func test_repeat_counts_outside_the_range_are_refused() -> void:
	for bad: int in [0, 1, 10, 50, -2]:
		_assert_refused(_reference_with_count(bad), ProgramIssue.Code.REPEAT_COUNT_OUT_OF_RANGE, "Repeat %d" % bad)


func test_nine_blocks_exceed_the_limit_of_eight() -> void:
	var blocks: Array = [{"id": "r", "t": "repeat", "n": 2, "body": []}]
	for i: int in 8:
		blocks[0]["body"].append({"id": "c%d" % i, "t": "forward"})
	_assert_refused(blocks, ProgramIssue.Code.TOO_MANY_BLOCKS, "1 repeat + 8 children")


func test_exactly_eight_blocks_are_allowed() -> void:
	var blocks: Array = [{"id": "r", "t": "repeat", "n": 2, "body": []}]
	for i: int in 7:
		blocks[0]["body"].append({"id": "c%d" % i, "t": "turn_right"})
	var parsed: ProgramParser.ParseResult = _parse(blocks)
	assert_true(ProgramValidator.validate(parsed.program, _rules).is_valid())


func test_unrolling_the_loop_exceeds_the_limit() -> void:
	var blocks: Array = []
	var pattern: Array[String] = ["forward", "turn_right", "forward", "turn_left"]
	for i: int in 16:
		blocks.append({"id": "u%d" % i, "t": pattern[i % 4]})
	_assert_refused(blocks, ProgramIssue.Code.TOO_MANY_BLOCKS, "16 flat blocks")


func test_nested_repeat_is_refused() -> void:
	_assert_refused([{"id": "o", "t": "repeat", "n": 2, "body": [
		{"id": "i", "t": "repeat", "n": 2, "body": [{"id": "x", "t": "forward"}]},
	]}], ProgramIssue.Code.TOO_DEEP, "repeat in repeat")


func test_a_program_for_another_mission_is_refused() -> void:
	var parsed: ProgramParser.ParseResult = ProgramParser.parse({
		"schema_version": 1, "mission": "w1_m3_follow_the_route", "blocks": _mission["reference"],
	})
	assert_true(parsed.is_ok())
	var report: ValidationReport = ProgramValidator.validate(parsed.program, _rules)
	assert_true(report.has_code(ProgramIssue.Code.MISSION_MISMATCH))


func test_an_unknown_block_type_is_refused() -> void:
	_assert_refused([{"id": "x", "t": "teleport"}], ProgramIssue.Code.UNKNOWN_BLOCK_TYPE, "teleport")


func test_duplicate_block_ids_are_refused() -> void:
	_assert_refused([{"id": "x", "t": "forward"}, {"id": "x", "t": "turn_left"}], ProgramIssue.Code.DUPLICATE_ID, "duplicate ids")


func test_an_empty_program_is_refused() -> void:
	_assert_refused([], ProgramIssue.Code.EMPTY_PROGRAM, "no blocks")
