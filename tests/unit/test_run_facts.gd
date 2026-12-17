extends GutTest
## The extra facts a run records (failing block, last safe state, loop pass, goal
## passes) and the single scoring path MissionPlay.score_run.

const MF = preload("res://tests/support/mission_fixtures.gd")
const PT = preload("res://tests/support/program_text.gd")

var _m1: MissionDefinition = null
var _m2: MissionDefinition = null
var _m4: MissionDefinition = null
var _m5: MissionDefinition = null


func before_all() -> void:
	_m1 = MF.mission(MF.real_mission_dict("w1_m1_wake_up_pip"))
	_m2 = MF.mission(MF.real_mission_dict("w1_m2_turn_at_the_sign"))
	_m4 = MF.mission(MF.real_mission_dict("w1_m4_repeat_the_steps"))
	_m5 = MF.mission(MF.real_mission_dict("w1_m5_workshop_delivery"))


func _play(mission: MissionDefinition, text: String) -> MissionScore:
	return MissionPlay.evaluate(mission, MF.program_for(mission, text))


## A small open mission with turns allowed, built from a layout.
func _custom(rows: Array, blocks: Array = ["forward", "turn_left", "turn_right"], limit: int = 12) -> MissionDefinition:
	var data: Dictionary = MF.base_dict()
	data["layout"] = rows
	data["allowed_blocks"] = blocks
	data["max_blocks"] = limit
	data["par_blocks"] = 3
	if blocks.has("repeat"):
		data["repeat"] = {"min": 2, "max": 9, "allow_nesting": false}
	return MF.mission(data)


# ------------------------------------------------------------------ bump facts --

func test_a_wall_bump_records_where_and_why() -> void:
	var score: MissionScore = _play(_m2, "FF")  # the second Forward hits the wall
	assert_eq(score.outcome, SimOutcome.Result.BUMP)
	assert_eq(score.failing_block_id, "b2")
	assert_eq(score.failure_reason, ActionRecord.BumpReason.WALL)
	assert_eq(score.attempted_position, Vector2i(3, 2))
	assert_eq(score.last_safe_position, Vector2i(2, 2), "Pip stood here before the bump")
	assert_eq(score.last_safe_heading, Heading.EAST)


func test_an_edge_bump_is_told_apart_from_a_wall_bump() -> void:
	var mission: MissionDefinition = _custom(["S.G"])
	var score: MissionScore = _play(mission, "LF")  # turn to face north, then step off the map
	assert_eq(score.outcome, SimOutcome.Result.BUMP)
	assert_eq(score.failure_reason, ActionRecord.BumpReason.OUT_OF_BOUNDS)
	assert_eq(score.last_safe_position, Vector2i(0, 0))
	assert_eq(score.last_safe_heading, Heading.NORTH)


func test_a_run_without_a_bump_has_no_failing_block() -> void:
	var score: MissionScore = MissionPlay.evaluate(_m2, _m2.reference)
	assert_eq(score.failing_block_id, "")
	assert_eq(score.failure_reason, ActionRecord.BumpReason.NONE)
	assert_eq(score.attempted_position, SimConst.NO_TILE)
	assert_eq(score.last_safe_position, SimConst.NO_TILE)
	assert_eq(score.last_safe_heading, -1)


func test_the_loop_pass_of_a_bump_inside_a_repeat() -> void:
	var score: MissionScore = _play(_m5, "5[F]")  # the fifth pass runs into the wall
	assert_eq(score.outcome, SimOutcome.Result.BUMP)
	assert_eq(score.failing_block_id, "b2")
	assert_eq(score.repeat_pass, 5)
	assert_eq(score.repeat_total, 5)


func test_a_bump_outside_any_loop_has_no_loop_pass() -> void:
	var score: MissionScore = _play(_m2, "FF")
	assert_eq(score.repeat_pass, 0)
	assert_eq(score.repeat_total, 0)


func test_a_bump_after_a_finished_loop_has_no_loop_pass() -> void:
	# 2[F] walks two tiles; then a third Forward (outside the loop) hits the wall.
	var mission: MissionDefinition = _custom(["#S..#", "####G"], ["forward", "repeat"])
	var score: MissionScore = _play(mission, "2[F]F")
	assert_eq(score.outcome, SimOutcome.Result.BUMP)
	assert_eq(score.failing_block_id, "b3")
	assert_eq(score.repeat_pass, 0)
	assert_eq(score.repeat_total, 0)


func test_the_loop_pass_is_the_pass_in_which_the_bump_happened() -> void:
	var mission: MissionDefinition = _custom(["#S..#", "####G"], ["forward", "repeat"])
	var score: MissionScore = _play(mission, "9[F]")  # tiles: 2, 3, then the wall on pass 3
	assert_eq(score.repeat_pass, 3)
	assert_eq(score.repeat_total, 9)


# ------------------------------------------------------------ goal pass facts --

func test_passing_over_the_goal_and_leaving_it_is_recorded() -> void:
	var mission: MissionDefinition = _custom(["#S*G..#"], ["forward"])
	var score: MissionScore = _play(mission, "FFF")
	assert_eq(score.outcome, SimOutcome.Result.NOT_AT_GOAL)
	assert_true(score.passed_goal)
	assert_eq(score.left_goal_block_id, "b3", "the third Forward moved Pip off the flag")


func test_the_last_departure_from_the_goal_wins() -> void:
	# Pip crosses the flag going east, turns around, and crosses it again going west.
	var mission: MissionDefinition = _custom(["#S.G..#"], ["forward", "turn_left", "turn_right"])
	var score: MissionScore = _play(mission, "FFFFRRFFF")
	assert_true(score.passed_goal)
	assert_eq(score.left_goal_block_id, "b9", "the final step off the flag, not the first")


func test_a_run_that_never_touches_the_goal_did_not_pass_it() -> void:
	var score: MissionScore = _play(_m1, "FF")
	assert_false(score.passed_goal)
	assert_eq(score.left_goal_block_id, "")


func test_ending_on_the_goal_is_a_pass_with_no_departure() -> void:
	var score: MissionScore = MissionPlay.evaluate(_m1, _m1.reference)
	assert_true(score.passed_goal)
	assert_eq(score.left_goal_block_id, "")


func test_a_bump_while_standing_on_the_goal_is_not_a_departure() -> void:
	var score: MissionScore = _play(_m1, "FFFF")  # reaches the flag, then bumps into the wall behind it
	assert_eq(score.outcome, SimOutcome.Result.BUMP)
	assert_true(score.passed_goal)
	assert_eq(score.left_goal_block_id, "")
	assert_eq(score.last_safe_position, _m1.grid.get_goal())


func test_exceeding_the_command_cap_names_the_block() -> void:
	var mission: MissionDefinition = _custom(["S.G"], ["turn_left", "repeat"], 64)
	var score: MissionScore = _play(mission, "9[" + "L".repeat(56) + "]")
	assert_eq(score.outcome, SimOutcome.Result.CAP_EXCEEDED)
	assert_ne(score.failing_block_id, "")


# --------------------------------------------------------- the single scoring path --

func _run_live(mission: MissionDefinition, program: Program) -> MissionScore:
	var runner := ProgramRunner.new()
	assert_true(runner.load_run(mission.grid, mission.start_heading, program, mission.rules))
	runner.start()
	var guard: int = 0
	while runner.is_active() and guard < 200000:
		runner.tick()
		guard += 1
	return MissionPlay.score_run(mission, program, runner)


func _same(a: MissionScore, b: MissionScore, label: String) -> void:
	assert_eq(a.outcome, b.outcome, label + " outcome")
	assert_eq(a.block_count, b.block_count, label + " block_count")
	assert_eq(a.par, b.par, label + " par")
	assert_eq(a.bonus_collected, b.bonus_collected, label + " bonus")
	assert_eq(a.primitive_count, b.primitive_count, label + " primitives")
	assert_eq(a.ticks, b.ticks, label + " ticks")
	assert_eq(a.final_position, b.final_position, label + " final position")
	assert_eq(a.final_heading, b.final_heading, label + " final heading")
	assert_eq(a.failing_block_id, b.failing_block_id, label + " failing block")
	assert_eq(a.failure_reason, b.failure_reason, label + " reason")
	assert_eq(a.attempted_position, b.attempted_position, label + " attempted")
	assert_eq(a.last_safe_position, b.last_safe_position, label + " safe position")
	assert_eq(a.last_safe_heading, b.last_safe_heading, label + " safe heading")
	assert_eq(a.repeat_pass, b.repeat_pass, label + " pass")
	assert_eq(a.repeat_total, b.repeat_total, label + " total")
	assert_eq(a.passed_goal, b.passed_goal, label + " passed goal")
	assert_eq(a.left_goal_block_id, b.left_goal_block_id, label + " left goal")


func test_a_live_tick_by_tick_run_scores_like_the_headless_run() -> void:
	var cases: Array = [
		[_m1, "FFF"], [_m1, "FF"], [_m1, "FFFF"], [_m2, "FF"], [_m2, "FRFLF"], [_m2, "FRF"],
		[_m4, "4[FRFL]LR"], [_m4, "FFF"], [_m5, "5[F]"], [_m5, "4[F]RFFLFRFF"],
	]
	for entry: Array in cases:
		var mission: MissionDefinition = entry[0]
		var program: Program = MF.program_for(mission, entry[1])
		_same(_run_live(mission, program), MissionPlay.evaluate(mission, program), "%s %s" % [mission.id, entry[1]])


func test_a_run_that_is_still_going_has_no_verdict_and_no_stars() -> void:
	var program: Program = MF.program_for(_m1, "FFF")
	var runner := ProgramRunner.new()
	runner.load_run(_m1.grid, _m1.start_heading, program, _m1.rules)
	runner.start()
	runner.tick()
	var score: MissionScore = MissionPlay.score_run(_m1, program, runner)
	assert_eq(score.outcome, SimOutcome.Result.NONE)
	assert_eq(score.stars(), 0)
	assert_eq(score.earned_mask(), 0)


func test_a_run_that_is_halfway_carries_no_facts_either() -> void:
	# Partial progress must not leak out as if it were a result.
	var program: Program = MF.program_for(_m1, "FFF")
	var runner := ProgramRunner.new()
	runner.load_run(_m1.grid, _m1.start_heading, program, _m1.rules)
	runner.start()
	var guard: int = 0
	while runner.is_active() and runner.get_kernel().get_commands_started() < 2 and guard < 100000:
		runner.tick()
		guard += 1
	assert_true(runner.is_active(), "the run is still going")
	assert_gt(runner.get_kernel().get_commands_started(), 1, "and has made progress")
	var score: MissionScore = MissionPlay.score_run(_m1, program, runner)
	assert_eq(score.primitive_count, 0)
	assert_eq(score.ticks, 0)
	assert_eq(score.final_position, SimConst.NO_TILE)
	assert_false(score.bonus_collected)
	assert_false(score.passed_goal)
	assert_eq(score.block_count, 3, "what is known before the run is still reported")


func test_a_loaded_run_that_never_started_has_no_verdict() -> void:
	var program: Program = MF.program_for(_m1, "FFF")
	var runner := ProgramRunner.new()
	runner.load_run(_m1.grid, _m1.start_heading, program, _m1.rules)
	assert_eq(MissionPlay.score_run(_m1, program, runner).outcome, SimOutcome.Result.NONE)


func test_scoring_a_missing_or_unloaded_runner_is_safe() -> void:
	var program: Program = MF.program_for(_m1, "FFF")
	assert_eq(MissionPlay.score_run(_m1, program, null).outcome, SimOutcome.Result.NONE)
	assert_eq(MissionPlay.score_run(_m1, program, ProgramRunner.new()).outcome, SimOutcome.Result.NONE)


func test_score_rejected_marks_the_run_refused() -> void:
	var report := ValidationReport.new()
	report.add(ProgramIssue.Code.EMPTY_PROGRAM)
	var program: Program = MF.program_for(_m1, "F")
	var score: MissionScore = MissionPlay.score_rejected(_m1, program, report)
	assert_true(score.rejected)
	assert_eq(score.outcome, SimOutcome.Result.INVALID_PROGRAM)
	assert_eq(score.report, report)
	assert_eq(score.stars(), 0)
	assert_eq(score.block_count, 1)
	assert_eq(score.par, _m1.par_blocks)


func test_evaluate_sends_a_refused_program_through_score_rejected() -> void:
	var score: MissionScore = MissionPlay.evaluate(_m1, Program.new())
	assert_true(score.rejected)
	assert_eq(score.outcome, SimOutcome.Result.INVALID_PROGRAM)
	assert_true(score.report.has_code(ProgramIssue.Code.EMPTY_PROGRAM))
	assert_eq(score.failing_block_id, "")


func test_the_extra_facts_never_change_the_stars() -> void:
	# The same winning program earns the same stars however it is scored.
	var live: MissionScore = _run_live(_m4, _m4.reference)
	var headless: MissionScore = MissionPlay.evaluate(_m4, _m4.reference)
	assert_eq(live.earned_mask(), headless.earned_mask())
	assert_eq(live.stars(), 3)
