extends GutTest
## ProgramRunner: the interpreter and the kernel working together.

const H = preload("res://tests/support/sim_test_helpers.gd")
const P = preload("res://tests/support/program_text.gd")

const STRIP: Array[String] = ["S....G"]
const MAZE: Array[String] = [
	"S.....",
	".....G",
]


func _runner(program_text: String, rows: Array = STRIP, rules: ProgramRules = null) -> ProgramRunner:
	var runner := ProgramRunner.new()
	var ok: bool = runner.load_run(H.grid_from(rows), Heading.EAST, P.program(program_text), rules if rules != null else P.rules())
	assert_true(ok, "'%s' loads" % program_text)
	return runner


## Ticks until the run ends or pauses. Returns the number of ticks that advanced time.
func _drive(runner: ProgramRunner, limit: int = 100000) -> int:
	var ticks: int = 0
	while runner.is_active() and not runner.is_paused() and ticks < limit:
		if not runner.tick():
			break
		ticks += 1
	return ticks


## Repeated Step presses: one primitive each, until the run is over.
func _step_through(runner: ProgramRunner) -> int:
	var presses: int = 0
	while presses < 1000:
		if not runner.step():
			break
		presses += 1
		_drive(runner)
		if not runner.is_active():
			break
	return presses


# --------------------------------------------------------------------- loading --

func test_load_run_accepts_a_valid_program() -> void:
	var runner: ProgramRunner = _runner("FFFFF")
	assert_true(runner.is_loaded())
	assert_false(runner.is_active())
	assert_true(runner.get_report().is_valid())


func test_invalid_programs_never_reach_the_kernel() -> void:
	var runner := ProgramRunner.new()
	var bad: Program = P.program("1[F]")
	assert_false(runner.load_run(H.grid_from(STRIP), Heading.EAST, bad, P.rules()))
	assert_false(runner.is_loaded())
	assert_false(runner.start(), "nothing valid to start")
	assert_false(runner.step())
	assert_null(runner.get_kernel().get_grid(), "the kernel was never even configured")
	assert_eq(runner.get_kernel().get_record_count(), 0)
	assert_eq(runner.get_kernel().get_tick_count(), 0)
	assert_true(runner.get_report().has_code(ProgramIssue.Code.REPEAT_COUNT_OUT_OF_RANGE))
	assert_false(runner.tick())


func test_every_validator_rejection_blocks_the_run() -> void:
	var only_forward: ProgramRules = P.rules(["forward"] as Array[String], 4)
	var cases: Array = [
		["FR", only_forward, "block not allowed"],
		["FFFFF", only_forward, "too many blocks"],
		["10[F]", P.rules(), "repeat above 9"],
		["F", ProgramRules.create("another_mission", P.ALL_BLOCKS, 12), "mission mismatch"],
	]
	for c: Array in cases:
		var runner := ProgramRunner.new()
		var program: Program = P.program(c[0])
		assert_false(runner.load_run(H.grid_from(STRIP), Heading.EAST, program, c[1]), c[2])
		assert_false(runner.start(), c[2])
		assert_eq(runner.get_kernel().get_record_count(), 0, c[2])


func test_an_unusable_grid_is_refused() -> void:
	var runner := ProgramRunner.new()
	assert_false(runner.load_run(WorldGrid.new(), Heading.EAST, P.program("F"), P.rules()))
	assert_false(runner.is_loaded())
	assert_false(runner.load_run(null, Heading.EAST, P.program("F"), P.rules()))
	assert_false(runner.load_run(H.grid_from(STRIP), 9, P.program("F"), P.rules()), "invalid heading")
	assert_false(runner.start())


func test_a_failed_load_unloads_a_previously_loaded_run() -> void:
	var runner: ProgramRunner = _runner("FF")
	assert_false(runner.load_run(H.grid_from(STRIP), Heading.EAST, P.program("1[F]"), P.rules()))
	assert_false(runner.is_loaded(), "the old program does not linger")
	assert_false(runner.start())


func test_nothing_happens_before_start() -> void:
	var runner: ProgramRunner = _runner("FF")
	assert_false(runner.tick())
	assert_eq(runner.get_kernel().get_tick_count(), 0)
	assert_eq(runner.get_kernel().get_grid_position(), Vector2i(0, 0))


# --------------------------------------------------------------------- full runs --

func test_a_correct_program_succeeds() -> void:
	var runner: ProgramRunner = _runner("FFFFF")
	watch_signals(runner)
	assert_true(runner.start())
	assert_true(runner.is_active())
	assert_eq(runner.run_to_end(), SimOutcome.Result.SUCCESS)
	assert_false(runner.is_active())
	assert_eq(runner.get_kernel().get_grid_position(), Vector2i(5, 0))
	assert_eq(runner.get_kernel().get_tick_count(), 150)
	assert_eq(runner.get_kernel().get_commands_started(), 5)
	assert_true(runner.get_interpreter().is_finished())
	assert_signal_emit_count(runner, "run_finished", 1)
	assert_signal_emitted_with_parameters(runner, "run_finished", [SimOutcome.Result.SUCCESS])


func test_a_program_that_stops_short_is_not_at_goal() -> void:
	var runner: ProgramRunner = _runner("FFF")
	runner.start()
	assert_eq(runner.run_to_end(), SimOutcome.Result.NOT_AT_GOAL)
	assert_eq(runner.get_kernel().get_grid_position(), Vector2i(3, 0))


func test_passing_the_goal_and_moving_on_is_not_a_success() -> void:
	var runner: ProgramRunner = _runner("FFFFF", ["S...G."])
	runner.start()
	assert_eq(runner.run_to_end(), SimOutcome.Result.NOT_AT_GOAL, "ends at (5,0) after passing the goal at (4,0)")


func test_repeat_runs_the_body_the_right_number_of_times() -> void:
	var runner: ProgramRunner = _runner("5[F]")
	runner.start()
	assert_eq(runner.run_to_end(), SimOutcome.Result.SUCCESS)
	assert_eq(runner.get_kernel().get_commands_started(), 5)
	assert_eq(runner.get_kernel().get_tick_count(), 150)


func test_records_carry_block_and_loop_ids() -> void:
	var runner: ProgramRunner = _runner("F2[FR]", MAZE)  # b1 F, b2 repeat, b3 F, b4 R
	runner.start()
	runner.run_to_end()
	var kernel: SimKernel = runner.get_kernel()
	var seen: Array = []
	for rec: ActionRecord in kernel.get_records():
		seen.append([rec.block_id, rec.parent_block_id])
	assert_eq(seen, [["b1", ""], ["b3", "b2"], ["b4", "b2"], ["b3", "b2"], ["b4", "b2"]])


func test_a_bump_fails_the_run_and_names_the_block() -> void:
	var runner: ProgramRunner = _runner("FFF", ["S.#G"])
	watch_signals(runner)
	runner.start()
	assert_eq(runner.run_to_end(), SimOutcome.Result.BUMP)
	assert_eq(runner.get_kernel().get_failing_block_id(), "b2", "the second instruction walked into the wall")
	var interpreter: ProgramInterpreter = runner.get_interpreter()
	assert_true(interpreter.has_failed())
	assert_eq(interpreter.get_failing_block_id(), "b2")
	assert_eq(interpreter.get_failure_outcome(), SimOutcome.Result.BUMP)
	assert_false(interpreter.is_finished())
	assert_signal_emit_count(runner, "run_finished", 1)
	assert_eq(runner.get_kernel().get_tick_count(), 30 + 9)


func test_a_bump_inside_a_repeat_names_the_inner_block_and_the_loop() -> void:
	var runner: ProgramRunner = _runner("5[F]", ["S..#G"])  # b1 repeat, b2 forward
	runner.start()
	assert_eq(runner.run_to_end(), SimOutcome.Result.BUMP)
	var bump: ActionRecord = runner.get_kernel().get_record(runner.get_kernel().get_record_count() - 1)
	assert_eq(bump.block_id, "b2")
	assert_eq(bump.parent_block_id, "b1")
	assert_eq(bump.attempted_position, Vector2i(3, 0))
	assert_eq(runner.get_interpreter().get_active_repeat_iteration(), 3, "it happened on the third pass")


func test_driver_events_arrive_in_a_consistent_order() -> void:
	var runner: ProgramRunner = _runner("F")
	var log: Array = []
	var interpreter: ProgramInterpreter = runner.get_interpreter()
	var kernel: SimKernel = runner.get_kernel()
	interpreter.command_requested.connect(func(_t: int, id: String, _p: String) -> void: log.append("requested " + id))
	kernel.action_started.connect(func(rec: ActionRecord) -> void: log.append("kernel started " + rec.block_id))
	kernel.action_finished.connect(func(rec: ActionRecord) -> void: log.append("kernel finished " + rec.block_id))
	interpreter.block_completed.connect(func(id: String, _p: String) -> void: log.append("completed " + id))
	interpreter.program_finished.connect(func() -> void: log.append("program finished"))
	kernel.outcome_decided.connect(func(outcome: int) -> void: log.append("outcome " + SimOutcome.id_of(outcome)))
	runner.start()
	runner.run_to_end()
	assert_eq(log, [
		"requested b1", "kernel started b1", "kernel finished b1",
		"completed b1", "program finished", "outcome not_at_goal",
	])


# ----------------------------------------------------------------- start / reset --

func test_start_twice_restarts_from_the_beginning() -> void:
	var runner: ProgramRunner = _runner("FFFFF")
	runner.start()
	runner.run_to_end()
	assert_true(runner.start())
	assert_eq(runner.get_kernel().get_grid_position(), Vector2i(0, 0))
	assert_eq(runner.get_outcome(), SimOutcome.Result.NONE)
	assert_eq(runner.run_to_end(), SimOutcome.Result.SUCCESS)


func test_reset_returns_to_the_start_and_keeps_the_program() -> void:
	var runner: ProgramRunner = _runner("FFFFF")
	runner.start()
	_drive(runner, 70)
	runner.reset()
	assert_false(runner.is_active())
	assert_true(runner.is_loaded(), "the edited program is retained")
	assert_eq(runner.get_kernel().get_grid_position(), Vector2i(0, 0))
	assert_eq(runner.get_kernel().get_tick_count(), 0)
	assert_eq(runner.get_interpreter().get_state(), ProgramInterpreter.State.READY)
	assert_false(runner.tick(), "a reset runner stays still until started")
	runner.start()
	assert_eq(runner.run_to_end(), SimOutcome.Result.SUCCESS, "and runs again")


func test_a_reset_run_replays_identically() -> void:
	var runner: ProgramRunner = _runner("F2[FR]F", MAZE)
	runner.start()
	runner.run_to_end()
	var first: Array = H.all_record_dicts(runner.get_kernel())
	runner.reset()
	runner.start()
	runner.run_to_end()
	assert_eq(H.all_record_dicts(runner.get_kernel()), first)


func test_reset_after_a_failure() -> void:
	var runner: ProgramRunner = _runner("FFFFFF", ["S.#..G"])
	runner.start()
	runner.run_to_end()
	assert_eq(runner.get_outcome(), SimOutcome.Result.BUMP)
	runner.reset()
	assert_eq(runner.get_outcome(), SimOutcome.Result.NONE)
	assert_eq(runner.get_kernel().get_failing_block_id(), "")
	assert_eq(runner.get_interpreter().get_failure_outcome(), SimOutcome.Result.NONE)


# --------------------------------------------------------------- pause / resume --

func test_pause_freezes_everything() -> void:
	var runner: ProgramRunner = _runner("FFF")
	runner.start()
	_drive(runner, 45)
	assert_true(runner.pause())
	assert_true(runner.is_paused())
	var ticks: int = runner.get_kernel().get_tick_count()
	for _i: int in 100:
		assert_false(runner.tick())
	assert_eq(runner.get_kernel().get_tick_count(), ticks, "no time passes while paused")
	assert_true(runner.get_interpreter().is_paused())
	assert_true(runner.get_kernel().is_paused())


func test_a_paused_run_matches_an_uninterrupted_one_exactly() -> void:
	var uninterrupted: ProgramRunner = _runner("F2[FR]F", MAZE)
	uninterrupted.start()
	uninterrupted.run_to_end()

	var interrupted: ProgramRunner = _runner("F2[FR]F", MAZE)
	interrupted.start()
	var ticks: int = 0
	while interrupted.is_active():
		interrupted.tick()
		ticks += 1
		if ticks % 11 == 0:  # pause at awkward moments: mid-command and on command edges
			interrupted.pause()
			for _i: int in 5:
				interrupted.tick()
			interrupted.resume()
	assert_eq(H.all_record_dicts(interrupted.get_kernel()), H.all_record_dicts(uninterrupted.get_kernel()))
	assert_eq(interrupted.get_kernel().get_tick_count(), uninterrupted.get_kernel().get_tick_count())
	assert_eq(interrupted.get_outcome(), uninterrupted.get_outcome())


func test_pause_and_resume_misuse() -> void:
	var runner: ProgramRunner = _runner("FF")
	assert_false(runner.pause(), "not started")
	assert_false(runner.resume())
	runner.start()
	assert_true(runner.pause())
	assert_false(runner.pause(), "already paused")
	assert_true(runner.resume())
	assert_false(runner.resume())
	runner.run_to_end()
	assert_false(runner.pause(), "finished")


func test_pausing_before_the_first_command_works() -> void:
	var runner: ProgramRunner = _runner("FF")
	runner.start()
	assert_true(runner.pause())
	assert_false(runner.tick())
	assert_eq(runner.get_kernel().get_commands_started(), 0, "nothing was dispatched while paused")
	runner.resume()
	assert_eq(runner.run_to_end(), SimOutcome.Result.NOT_AT_GOAL)


func test_run_to_end_returns_none_while_paused_or_out_of_ticks() -> void:
	var runner: ProgramRunner = _runner("FFFFF")
	runner.start()
	assert_eq(runner.run_to_end(10), SimOutcome.Result.NONE, "stopped by the tick bound")
	assert_true(runner.is_active(), "the run is still going")
	runner.pause()
	assert_eq(runner.run_to_end(), SimOutcome.Result.NONE, "a paused run does not spin forever")
	runner.resume()
	assert_eq(runner.run_to_end(), SimOutcome.Result.SUCCESS)


# ------------------------------------------------------------------------- step --

func test_step_executes_exactly_one_primitive_then_pauses() -> void:
	var runner: ProgramRunner = _runner("FFF")
	assert_true(runner.step())
	assert_true(runner.is_active(), "step starts the run")
	var ticks: int = _drive(runner)
	assert_eq(ticks, 30, "one forward is 30 ticks")
	assert_true(runner.is_paused())
	assert_eq(runner.get_kernel().get_grid_position(), Vector2i(1, 0), "exactly one tile")
	assert_eq(runner.get_kernel().get_commands_started(), 1)
	assert_eq(runner.get_interpreter().get_completed_count(), 1)


func test_each_step_press_moves_one_more_primitive() -> void:
	var runner: ProgramRunner = _runner("FRF", MAZE)
	var expected: Array = [
		[Vector2i(1, 0), Heading.EAST],
		[Vector2i(1, 0), Heading.SOUTH],
		[Vector2i(1, 1), Heading.SOUTH],
	]
	for state: Array in expected:
		assert_true(runner.step())
		_drive(runner)
		assert_eq(runner.get_kernel().get_grid_position(), state[0])
		assert_eq(runner.get_kernel().get_heading(), state[1])


func test_step_expands_a_repeat_one_primitive_at_a_time() -> void:
	var runner: ProgramRunner = _runner("2[FR]", MAZE)
	var presses: int = _step_through(runner)
	assert_eq(presses, 4, "2 x (forward, right) = 4 steps, not 1")
	assert_eq(runner.get_kernel().get_commands_started(), 4)


func test_stepping_to_the_end_equals_running_to_the_end() -> void:
	var stepped: ProgramRunner = _runner("F2[FR]F", MAZE)
	_step_through(stepped)
	var run: ProgramRunner = _runner("F2[FR]F", MAZE)
	run.start()
	run.run_to_end()
	assert_eq(H.all_record_dicts(stepped.get_kernel()), H.all_record_dicts(run.get_kernel()))
	assert_eq(stepped.get_outcome(), run.get_outcome())
	assert_eq(stepped.get_kernel().get_tick_count(), run.get_kernel().get_tick_count())


func test_the_last_step_finishes_the_run_with_a_verdict() -> void:
	var runner: ProgramRunner = _runner("FFFFF")
	watch_signals(runner)
	_step_through(runner)
	assert_false(runner.is_active())
	assert_eq(runner.get_outcome(), SimOutcome.Result.SUCCESS)
	assert_signal_emit_count(runner, "run_finished", 1)


func test_step_is_refused_after_the_run_ends_until_reset() -> void:
	var runner: ProgramRunner = _runner("F")
	_step_through(runner)
	assert_false(runner.step(), "a finished run cannot be stepped")
	runner.reset()
	assert_true(runner.step(), "after reset it can")


func test_step_after_a_bump_is_refused() -> void:
	var runner: ProgramRunner = _runner("FF", ["S#G"])
	_step_through(runner)
	assert_eq(runner.get_outcome(), SimOutcome.Result.BUMP)
	assert_false(runner.step())


func test_resume_after_a_step_continues_the_whole_program() -> void:
	var runner: ProgramRunner = _runner("FFFFF")
	runner.step()
	_drive(runner)
	assert_true(runner.is_paused())
	runner.resume()
	assert_eq(runner.run_to_end(), SimOutcome.Result.SUCCESS, "resume runs on without stopping again")


func test_step_while_running_stops_after_the_current_command() -> void:
	var runner: ProgramRunner = _runner("FFFFF")
	runner.start()
	_drive(runner, 10)  # mid-way through the first command
	assert_true(runner.step())
	_drive(runner)
	assert_true(runner.is_paused())
	assert_eq(runner.get_kernel().get_commands_started(), 1, "it finished the command in flight and no more")
	assert_eq(runner.get_kernel().get_tick_count(), 30)


func test_step_cannot_start_without_a_loaded_program() -> void:
	assert_false(ProgramRunner.new().step())


# --------------------------------------------------------------------- the cap --

func test_the_command_cap_fails_the_run_in_both_the_interpreter_and_the_kernel() -> void:
	var rules: ProgramRules = P.rules(P.ALL_BLOCKS, 64)
	var runner: ProgramRunner = _runner("9[RRRRRRR]".repeat(8), H.OPEN_ROOM, rules)
	watch_signals(runner)
	runner.start()
	assert_eq(runner.run_to_end(), SimOutcome.Result.CAP_EXCEEDED)
	var kernel: SimKernel = runner.get_kernel()
	var interpreter: ProgramInterpreter = runner.get_interpreter()
	assert_eq(kernel.get_record_count(), SimConst.MAX_PRIMITIVE_COMMANDS)
	assert_eq(kernel.get_tick_count(), 500 * 30)
	assert_eq(kernel.get_outcome(), SimOutcome.Result.CAP_EXCEEDED)
	assert_eq(kernel.get_exec_state(), RobotState.ExecState.FAILED)
	assert_true(interpreter.has_failed())
	assert_eq(interpreter.get_failure_outcome(), SimOutcome.Result.CAP_EXCEEDED)
	assert_eq(kernel.get_failing_block_id(), interpreter.get_failing_block_id(), "both name the same block")
	assert_ne(kernel.get_failing_block_id(), "")
	assert_signal_emit_count(runner, "run_finished", 1)
	assert_signal_emitted_with_parameters(runner, "run_finished", [SimOutcome.Result.CAP_EXCEEDED])


func test_a_program_just_under_the_cap_runs_to_completion() -> void:
	var text: String = "9[RRRRRRR]".repeat(7) + "9[RRRRRR]" + "R"  # 496 primitives
	var runner: ProgramRunner = _runner(text, H.OPEN_ROOM, P.rules(P.ALL_BLOCKS, 64))
	runner.start()
	assert_eq(runner.run_to_end(), SimOutcome.Result.NOT_AT_GOAL)
	assert_eq(runner.get_kernel().get_commands_started(), 496)


# ---------------------------------------------------------------- isolation --

func test_two_runners_on_one_grid_do_not_interfere() -> void:
	# The shape Prediction Mode relies on: a dry run beside the live run.
	var grid: WorldGrid = H.grid_from(MAZE)
	var live := ProgramRunner.new()
	var dry := ProgramRunner.new()
	live.load_run(grid, Heading.EAST, P.program("FF"), P.rules())
	dry.load_run(grid, Heading.EAST, P.program("FFFFFRFR"), P.rules())
	live.start()
	_drive(live, 45)
	var live_tick: int = live.get_kernel().get_tick_count()
	dry.start()
	dry.run_to_end()
	assert_eq(live.get_kernel().get_tick_count(), live_tick, "the dry run did not touch the live run")
	assert_eq(live.get_kernel().get_grid_position(), Vector2i(1, 0))
	assert_true(live.is_active())
	assert_eq(Array(grid.to_layout_rows()), Array(MAZE))


func test_editing_the_program_after_loading_does_not_change_the_run() -> void:
	var program: Program = P.program("FFFFF")
	var runner := ProgramRunner.new()
	runner.load_run(H.grid_from(STRIP), Heading.EAST, program, P.rules())
	program.blocks.clear()
	program.blocks.append(BlockNode.primitive("x", "turn_left"))
	runner.start()
	assert_eq(runner.run_to_end(), SimOutcome.Result.SUCCESS, "the loaded copy is what runs")
