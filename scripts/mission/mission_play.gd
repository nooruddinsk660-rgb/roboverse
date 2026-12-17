class_name MissionPlay
extends RefCounted
## Runs a program on a mission headlessly, through the real pipeline (validator,
## interpreter, runner, kernel), and reports what happened as a MissionScore.
##
## Used by the mission validator (to prove each reference solution), by tests,
## by hints and failure feedback, and later by Prediction Mode. [method evaluate]
## builds its own runner and kernel, so it can never disturb a live run.
##
## [method score_run] is the SINGLE scoring path: the live game calls it with the
## runner the child just watched, and [method evaluate] calls it with a runner it
## drove itself, so what the screen reports and what a headless test computes are
## the same code.


## Runs `program` to the end on `mission` and scores it. A program the mission
## refuses (invalid for its rules) is reported as `rejected` with the reasons in
## `report`, and earns nothing.
static func evaluate(mission: MissionDefinition, program: Program) -> MissionScore:
	var runner := ProgramRunner.new()
	if not runner.load_run(mission.grid, mission.start_heading, program, mission.rules):
		return score_rejected(mission, program, runner.get_report())
	runner.start()
	runner.run_to_end()
	return score_run(mission, program, runner)


## Scores a runner whose run is over. A runner that is missing, not loaded, or
## still running gives outcome NONE and therefore no stars.
static func score_run(mission: MissionDefinition, program: Program, runner: ProgramRunner) -> MissionScore:
	var score: MissionScore = _base_score(mission, program)
	if runner == null or not runner.is_loaded() or runner.is_active():
		return score

	var kernel: SimKernel = runner.get_kernel()
	score.outcome = kernel.get_outcome()
	score.bonus_collected = kernel.is_bonus_collected()
	score.primitive_count = kernel.get_commands_started()
	score.ticks = kernel.get_tick_count()
	score.final_position = kernel.get_grid_position()
	score.final_heading = kernel.get_heading()
	_collect_facts(score, mission, runner)
	return score


## A program that was refused before it ran. `report` says why.
static func score_rejected(mission: MissionDefinition, program: Program, report: ValidationReport) -> MissionScore:
	var score: MissionScore = _base_score(mission, program)
	score.rejected = true
	score.report = report
	score.outcome = SimOutcome.Result.INVALID_PROGRAM
	return score


static func _base_score(mission: MissionDefinition, program: Program) -> MissionScore:
	var score := MissionScore.new()
	score.par = mission.par_blocks
	if program != null:
		score.block_count = ProgramMetrics.count_blocks(program.blocks)
	return score


## Reads the extra facts (failing block, last safe state, loop pass, goal
## passes) from the kernel's records and the interpreter. Read-only.
static func _collect_facts(score: MissionScore, mission: MissionDefinition, runner: ProgramRunner) -> void:
	var kernel: SimKernel = runner.get_kernel()
	var goal: Vector2i = mission.grid.get_goal()
	var records: Array[ActionRecord] = kernel.get_records()
	for record: ActionRecord in records:
		if record.execution_status != ActionRecord.Status.COMPLETED:
			continue
		if record.end_position == goal:
			score.passed_goal = true
		if record.start_position == goal and record.end_position != goal:
			score.left_goal_block_id = record.block_id

	if score.outcome == SimOutcome.Result.BUMP and not records.is_empty():
		var last: ActionRecord = records.back()
		if last.was_blocked():
			score.failing_block_id = kernel.get_failing_block_id()
			score.failure_reason = last.failure_reason
			score.attempted_position = last.attempted_position
			score.last_safe_position = last.start_position
			score.last_safe_heading = last.start_heading
			var interpreter: ProgramInterpreter = runner.get_interpreter()
			score.repeat_pass = interpreter.get_active_repeat_iteration()
			score.repeat_total = interpreter.get_active_repeat_total()
	elif score.outcome == SimOutcome.Result.CAP_EXCEEDED:
		score.failing_block_id = kernel.get_failing_block_id()
