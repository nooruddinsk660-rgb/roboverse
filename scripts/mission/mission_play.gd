class_name MissionPlay
extends RefCounted
## Runs a program on a mission headlessly, through the real pipeline (validator,
## interpreter, runner, kernel), and reports what happened as a MissionScore.
##
## Used by the mission validator (to prove each reference solution), by tests,
## and later by Prediction Mode. It builds its own runner and kernel, so it can
## never disturb a live run.


## A program the mission refuses (invalid for its rules) is reported as
## `rejected` with the reasons in `report`, and earns nothing.
static func evaluate(mission: MissionDefinition, program: Program) -> MissionScore:
	var score := MissionScore.new()
	score.par = mission.par_blocks
	if program != null:
		score.block_count = ProgramMetrics.count_blocks(program.blocks)

	var runner := ProgramRunner.new()
	if not runner.load_run(mission.grid, mission.start_heading, program, mission.rules):
		score.rejected = true
		score.report = runner.get_report()
		score.outcome = SimOutcome.Result.INVALID_PROGRAM
		return score

	runner.start()
	runner.run_to_end()
	var kernel: SimKernel = runner.get_kernel()
	score.outcome = kernel.get_outcome()
	score.bonus_collected = kernel.is_bonus_collected()
	score.primitive_count = kernel.get_commands_started()
	score.ticks = kernel.get_tick_count()
	score.final_position = kernel.get_grid_position()
	score.final_heading = kernel.get_heading()
	return score
