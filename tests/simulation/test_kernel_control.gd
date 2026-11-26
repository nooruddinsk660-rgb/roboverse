extends GutTest
## SimKernel: pause/resume, reset, chunked clocks, signals, snapshots, determinism.

const H = preload("res://tests/support/sim_test_helpers.gd")

const PATH_ROOM: Array[String] = [
	"S....",
	".....",
	".....",
	".....",
	"....G",
]


# ------------------------------------------------------- pause/resume --

func test_pause_freezes_the_clock_mid_command() -> void:
	var kernel: SimKernel = H.kernel_for(PATH_ROOM, Heading.EAST)
	kernel.begin_command(SimCommand.Type.FORWARD)
	for _i: int in 10:
		kernel.tick()
	var pose_x: float = kernel.get_animation_x()
	assert_true(kernel.pause())
	assert_true(kernel.is_paused())
	assert_eq(kernel.get_exec_state(), RobotState.ExecState.PAUSED)
	for _i: int in 50:
		assert_false(kernel.tick(), "a paused kernel never advances")
	assert_eq(kernel.get_tick_count(), 10, "pausing costs no ticks")
	assert_eq(kernel.get_animation_x(), pose_x, "pose is frozen")
	assert_eq(kernel.get_current_command(), SimCommand.Type.FORWARD, "the command is still in flight")
	assert_almost_eq(kernel.get_action_progress(), 10.0 / 30.0, 1e-12)


func test_resume_continues_from_the_exact_previous_state() -> void:
	var kernel: SimKernel = H.kernel_for(PATH_ROOM, Heading.EAST)
	kernel.begin_command(SimCommand.Type.FORWARD)
	for _i: int in 10:
		kernel.tick()
	kernel.pause()
	assert_true(kernel.resume())
	assert_eq(kernel.get_exec_state(), RobotState.ExecState.ACTING)
	assert_eq(kernel.finish_current_action(), 20, "only the remaining 20 ticks")
	assert_eq(kernel.get_grid_position(), Vector2i(1, 0))
	assert_eq(kernel.get_tick_count(), 30)


func test_paused_run_matches_an_uninterrupted_run_exactly() -> void:
	var program: Array[int] = H.commands("FFRFFLFRF")
	var straight: SimKernel = H.kernel_for(PATH_ROOM, Heading.EAST)
	H.run_all(straight, program)

	var paused: SimKernel = H.kernel_for(PATH_ROOM, Heading.EAST)
	for i: int in program.size():
		paused.begin_command(program[i], "b%d" % i)
		var ticks_done: int = 0
		while paused.is_action_active():
			paused.tick()
			ticks_done += 1
			if ticks_done % 7 == 0:  # pause and resume repeatedly mid-command
				paused.pause()
				paused.tick()
				paused.resume()
		if paused.is_run_over():
			break
	assert_eq(H.all_record_dicts(paused), H.all_record_dicts(straight), "records are identical")
	assert_eq(paused.get_tick_count(), straight.get_tick_count())
	assert_eq(paused.get_grid_position(), straight.get_grid_position())
	assert_eq(paused.get_heading(), straight.get_heading())


func test_pause_while_idle_blocks_new_commands_until_resumed() -> void:
	var kernel: SimKernel = H.kernel_for(PATH_ROOM, Heading.EAST)
	assert_true(kernel.pause())
	assert_eq(kernel.begin_command(SimCommand.Type.FORWARD), SimKernel.BeginStatus.REFUSED_PAUSED)
	assert_eq(kernel.get_commands_started(), 0)
	assert_true(kernel.resume())
	assert_eq(kernel.get_exec_state(), RobotState.ExecState.IDLE, "resumes back to idle, not acting")
	assert_eq(kernel.begin_command(SimCommand.Type.FORWARD), SimKernel.BeginStatus.STARTED)


func test_pause_during_a_bump_preserves_the_bump() -> void:
	var kernel: SimKernel = H.kernel_for(["S#G"], Heading.EAST)
	kernel.begin_command(SimCommand.Type.FORWARD, "blk")
	for _i: int in 4:
		kernel.tick()
	kernel.pause()
	kernel.resume()
	kernel.finish_current_action()
	assert_eq(kernel.get_tick_count(), 9)
	assert_eq(kernel.get_outcome(), SimOutcome.Result.BUMP)
	assert_eq(kernel.get_failing_block_id(), "blk")


func test_pause_resume_misuse_is_harmless() -> void:
	var kernel: SimKernel = H.kernel_for(["SG"], Heading.EAST)
	assert_false(kernel.resume(), "nothing to resume")
	assert_true(kernel.pause())
	assert_false(kernel.pause(), "cannot pause twice")
	assert_true(kernel.resume())
	assert_false(kernel.resume())
	H.run_all(kernel, H.commands("F"))
	kernel.conclude_program()
	assert_false(kernel.pause(), "a finished run cannot be paused")
	assert_eq(kernel.get_exec_state(), RobotState.ExecState.FINISHED)


func test_conclude_refuses_while_paused() -> void:
	var kernel: SimKernel = H.kernel_for(["SG"], Heading.EAST)
	kernel.pause()
	assert_eq(kernel.conclude_program(), SimOutcome.Result.NONE)
	assert_true(kernel.is_paused())


# -------------------------------------------------------------- reset --

func test_reset_restores_the_start_pose_and_clears_the_run() -> void:
	var kernel: SimKernel = H.kernel_for(["S..#G"], Heading.EAST)
	H.run_all(kernel, H.commands("FFRF"))
	kernel.reset()
	assert_eq(kernel.get_grid_position(), Vector2i(0, 0))
	assert_eq(kernel.get_heading(), Heading.EAST)
	assert_eq(kernel.get_exec_state(), RobotState.ExecState.IDLE)
	assert_eq(kernel.get_outcome(), SimOutcome.Result.NONE)
	assert_eq(kernel.get_tick_count(), 0)
	assert_eq(kernel.get_commands_started(), 0)
	assert_eq(kernel.get_record_count(), 0)
	assert_eq(kernel.get_failing_block_id(), "")
	assert_false(kernel.is_bonus_collected())
	assert_eq(kernel.get_wheel_speeds(), Vector2.ZERO)
	assert_eq(kernel.get_animation_x(), 0.0)
	assert_eq(kernel.get_animation_theta(), 0.0)
	assert_eq(kernel.get_current_command(), -1)


func _drive_to_state(kernel: SimKernel, state_name: String) -> void:
	match state_name:
		"idle":
			pass
		"acting":
			kernel.begin_command(SimCommand.Type.FORWARD)
			kernel.tick()
		"paused":
			kernel.begin_command(SimCommand.Type.FORWARD)
			kernel.tick()
			kernel.pause()
		"finished":
			H.run_all(kernel, H.commands("F"))
			kernel.conclude_program()
		"failed":
			H.run_all(kernel, H.commands("FF"))  # second move leaves the map
		_:
			fail_test("unknown state '%s'" % state_name)


func test_reset_from_every_state() -> void:
	for state_name: String in ["idle", "acting", "paused", "finished", "failed"]:
		var kernel: SimKernel = H.kernel_for(["SG"], Heading.EAST)
		_drive_to_state(kernel, state_name)
		kernel.reset()
		assert_eq(kernel.get_exec_state(), RobotState.ExecState.IDLE, state_name)
		assert_eq(kernel.get_grid_position(), Vector2i(0, 0), state_name)
		assert_eq(kernel.get_tick_count(), 0, state_name)
		assert_eq(kernel.get_outcome(), SimOutcome.Result.NONE, state_name)
		assert_eq(kernel.begin_command(SimCommand.Type.FORWARD), SimKernel.BeginStatus.STARTED, "usable again after %s" % state_name)


func test_a_reset_kernel_replays_identically() -> void:
	var kernel: SimKernel = H.kernel_for(PATH_ROOM, Heading.EAST)
	var program: Array[int] = H.commands("FFRFFLFRFL")
	H.run_all(kernel, program)
	var first: Array = H.all_record_dicts(kernel)
	var first_tick: int = kernel.get_tick_count()
	kernel.reset()
	H.run_all(kernel, program)
	assert_eq(H.all_record_dicts(kernel), first)
	assert_eq(kernel.get_tick_count(), first_tick)


func test_reset_keeps_grid_and_start_heading() -> void:
	var kernel: SimKernel = H.kernel_for(PATH_ROOM, Heading.SOUTH)
	var grid: WorldGrid = kernel.get_grid()
	H.run_all(kernel, H.commands("RF"))
	kernel.reset()
	assert_eq(kernel.get_grid(), grid)
	assert_eq(kernel.get_start_heading(), Heading.SOUTH)
	assert_eq(kernel.get_heading(), Heading.SOUTH)


# ------------------------------------------------ playback speed / clock --

func test_chunked_clocks_give_identical_results() -> void:
	# 1 tick per frame (1x), 2 per frame (2x) and an awkward 7: same logic, same ticks.
	var program: Array[int] = H.commands("FFRFFLFRFLFF")
	var reference: SimKernel = H.kernel_for(PATH_ROOM, Heading.EAST)
	H.run_chunked(reference, program, 1)
	var reference_records: Array = H.all_record_dicts(reference)
	for chunk: int in [2, 3, 7]:
		var kernel: SimKernel = H.kernel_for(PATH_ROOM, Heading.EAST)
		H.run_chunked(kernel, program, chunk)
		assert_eq(H.all_record_dicts(kernel), reference_records, "chunk size %d" % chunk)
		assert_eq(kernel.get_tick_count(), reference.get_tick_count(), "chunk size %d" % chunk)
		assert_eq(kernel.get_grid_position(), reference.get_grid_position())
		assert_eq(kernel.get_heading(), reference.get_heading())


# ------------------------------------------------------------- signals --

func test_signals_fire_in_order_for_a_normal_command() -> void:
	var kernel: SimKernel = H.kernel_for(["SG"], Heading.EAST)
	watch_signals(kernel)
	kernel.begin_command(SimCommand.Type.FORWARD, "blk")
	assert_signal_emit_count(kernel, "action_started", 1)
	assert_signal_not_emitted(kernel, "action_finished")
	kernel.finish_current_action()
	assert_signal_emit_count(kernel, "action_finished", 1)
	assert_signal_not_emitted(kernel, "outcome_decided", "a command alone is not a verdict")
	kernel.conclude_program()
	assert_signal_emit_count(kernel, "outcome_decided", 1)
	assert_signal_emitted_with_parameters(kernel, "outcome_decided", [SimOutcome.Result.SUCCESS])


func test_action_signals_carry_the_record() -> void:
	var kernel: SimKernel = H.kernel_for(["SG"], Heading.EAST)
	watch_signals(kernel)
	kernel.begin_command(SimCommand.Type.FORWARD, "blk_a", "rep_1")
	var started_params: Array = get_signal_parameters(kernel, "action_started")
	var started_record: ActionRecord = started_params[0]
	assert_eq(started_record.block_id, "blk_a")
	assert_eq(started_record.parent_block_id, "rep_1")
	assert_eq(started_record.start_position, Vector2i(0, 0))
	kernel.finish_current_action()
	var finished_params: Array = get_signal_parameters(kernel, "action_finished")
	assert_same(finished_params[0], started_record, "same record object, now completed")
	assert_eq((finished_params[0] as ActionRecord).end_position, Vector2i(1, 0))


func test_bump_emits_finished_before_outcome_and_state_is_already_settled() -> void:
	var kernel: SimKernel = H.kernel_for(["S#G"], Heading.EAST)
	var order: Array[String] = []
	var states_seen: Array[int] = []
	var on_finished := func(_rec: ActionRecord) -> void:
		order.append("finished")
		states_seen.append(kernel.get_exec_state())
	var on_outcome := func(_o: int) -> void:
		order.append("outcome")
		states_seen.append(kernel.get_exec_state())
	kernel.action_finished.connect(on_finished)
	kernel.outcome_decided.connect(on_outcome)
	kernel.begin_command(SimCommand.Type.FORWARD, "blk")
	kernel.finish_current_action()
	# The listeners capture `kernel`, so disconnect to avoid a reference cycle.
	kernel.action_finished.disconnect(on_finished)
	kernel.outcome_decided.disconnect(on_outcome)
	assert_eq(order, ["finished", "outcome"] as Array[String])
	assert_eq(states_seen, [RobotState.ExecState.FAILED, RobotState.ExecState.FAILED] as Array[int],
		"listeners see the settled post-command state")


func test_refused_commands_emit_no_action_signals() -> void:
	var kernel: SimKernel = H.kernel_for(["SG"], Heading.EAST)
	kernel.begin_command(SimCommand.Type.FORWARD)
	watch_signals(kernel)
	kernel.begin_command(SimCommand.Type.TURN_LEFT)  # busy
	assert_signal_not_emitted(kernel, "action_started")


# --------------------------------------------------- isolation / safety --

func test_snapshot_is_independent_of_the_kernel() -> void:
	var kernel: SimKernel = H.kernel_for(PATH_ROOM, Heading.EAST)
	var snap: RobotState = kernel.snapshot()
	snap.grid_x = 4
	snap.heading = Heading.NORTH
	snap.exec_state = RobotState.ExecState.FINISHED
	assert_eq(kernel.get_grid_position(), Vector2i(0, 0))
	assert_eq(kernel.get_heading(), Heading.EAST)
	assert_eq(kernel.get_exec_state(), RobotState.ExecState.IDLE)


func test_snapshot_reflects_the_moment_it_was_taken() -> void:
	var kernel: SimKernel = H.kernel_for(PATH_ROOM, Heading.EAST)
	H.run_all(kernel, H.commands("FR"))
	var snap: RobotState = kernel.snapshot()
	H.run_all(kernel, H.commands("FF"))
	assert_eq(snap.grid_position(), Vector2i(1, 0), "the snapshot did not follow the kernel")
	assert_eq(snap.heading, Heading.SOUTH)


func test_get_records_returns_a_copy_of_the_list() -> void:
	var kernel: SimKernel = H.kernel_for(PATH_ROOM, Heading.EAST)
	H.run_all(kernel, H.commands("FF"))
	var copy: Array[ActionRecord] = kernel.get_records()
	copy.clear()
	assert_eq(kernel.get_record_count(), 2, "clearing the copy does not touch the kernel")


func test_get_record_out_of_range_is_null() -> void:
	var kernel: SimKernel = H.kernel_for(PATH_ROOM, Heading.EAST)
	assert_null(kernel.get_record(0))
	assert_null(kernel.get_record(-1))
	H.run_all(kernel, H.commands("F"))
	assert_not_null(kernel.get_record(0))
	assert_null(kernel.get_record(1))


func test_two_kernels_can_share_one_grid_without_interfering() -> void:
	# This is what makes Prediction Mode safe: a dry run uses its own kernel
	# on the same immutable grid and can never disturb the live one.
	var grid: WorldGrid = H.grid_from(PATH_ROOM)
	var live := SimKernel.new()
	var dry := SimKernel.new()
	live.setup(grid, Heading.EAST)
	dry.setup(grid, Heading.EAST)
	H.run_all(live, H.commands("FF"))
	var live_records: Array = H.all_record_dicts(live)
	H.run_all(dry, H.commands("FFFRFFFF"))
	assert_eq(H.all_record_dicts(live), live_records, "live run untouched by the dry run")
	assert_eq(live.get_grid_position(), Vector2i(2, 0))
	assert_eq(Array(grid.to_layout_rows()), Array(PATH_ROOM), "the grid itself never changes")


func test_determinism_two_kernels_same_program() -> void:
	var program: Array[int] = H.commands("FFRFFLFRFLFFRRFF")
	var a: SimKernel = H.kernel_for(PATH_ROOM, Heading.EAST)
	var b: SimKernel = H.kernel_for(PATH_ROOM, Heading.EAST)
	H.run_all(a, program)
	H.run_all(b, program)
	assert_eq(H.all_record_dicts(a), H.all_record_dicts(b), "bit-identical records, including float drift")
	assert_eq(a.get_tick_count(), b.get_tick_count())
	assert_eq(a.get_outcome(), b.get_outcome())
	assert_eq(a.is_bonus_collected(), b.is_bonus_collected())
