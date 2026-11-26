extends GutTest
## SimKernel: movement, turning, snapping and per-command records.

const H = preload("res://tests/support/sim_test_helpers.gd")


func _kernel(heading: int = Heading.EAST) -> SimKernel:
	return H.kernel_for(H.OPEN_ROOM, heading)


# ------------------------------------------------------------- setup --

func test_setup_rejects_null_grid() -> void:
	var kernel := SimKernel.new()
	assert_eq(kernel.setup(null, Heading.EAST), ERR_INVALID_PARAMETER)
	assert_eq(kernel.begin_command(SimCommand.Type.FORWARD), SimKernel.BeginStatus.REFUSED_NOT_CONFIGURED)


func test_setup_rejects_unparsed_grid() -> void:
	var kernel := SimKernel.new()
	assert_eq(kernel.setup(WorldGrid.new(), Heading.EAST), ERR_INVALID_PARAMETER)


func test_setup_rejects_invalid_heading() -> void:
	var kernel := SimKernel.new()
	var grid: WorldGrid = H.grid_from(H.OPEN_ROOM)
	assert_eq(kernel.setup(grid, 4), ERR_INVALID_PARAMETER)
	assert_eq(kernel.setup(grid, -1), ERR_INVALID_PARAMETER)
	assert_null(kernel.get_grid(), "a rejected setup leaves the kernel unconfigured")


func test_failed_setup_does_not_disturb_a_configured_kernel() -> void:
	var kernel: SimKernel = _kernel(Heading.SOUTH)
	H.run_all(kernel, H.commands("F"))
	assert_eq(kernel.setup(null, Heading.EAST), ERR_INVALID_PARAMETER)
	assert_eq(kernel.get_grid_position(), Vector2i(2, 3), "untouched by the rejected setup")


func test_methods_before_setup_are_safe_no_ops() -> void:
	var kernel := SimKernel.new()
	assert_false(kernel.tick())
	assert_eq(kernel.finish_current_action(), 0)
	assert_eq(kernel.conclude_program(), SimOutcome.Result.NONE)
	assert_false(kernel.pause())
	assert_false(kernel.resume())
	assert_false(kernel.abort_run(SimOutcome.Result.INVALID_PROGRAM))
	kernel.reset()
	assert_eq(kernel.get_record_count(), 0)


func test_initial_state_after_setup() -> void:
	var kernel: SimKernel = _kernel(Heading.WEST)
	assert_eq(kernel.get_grid_position(), Vector2i(2, 2))
	assert_eq(kernel.get_heading(), Heading.WEST)
	assert_eq(kernel.get_exec_state(), RobotState.ExecState.IDLE)
	assert_eq(kernel.get_outcome(), SimOutcome.Result.NONE)
	assert_eq(kernel.get_tick_count(), 0)
	assert_eq(kernel.get_commands_started(), 0)
	assert_false(kernel.is_bonus_collected())
	assert_false(kernel.is_action_active())
	assert_false(kernel.is_run_over())
	assert_eq(kernel.get_current_command(), -1)
	assert_eq(kernel.get_action_progress(), 0.0)
	assert_eq(kernel.get_wheel_speeds(), Vector2.ZERO)
	assert_eq(kernel.get_animation_x(), 2.0)
	assert_eq(kernel.get_animation_y(), 2.0)
	assert_eq(kernel.get_animation_theta(), PI)
	assert_eq(kernel.get_animation_pose(), Vector3(2.0, 2.0, PI), "Vector3 view agrees (32-bit)")


# --------------------------------------------------------- forward --

func test_forward_moves_one_tile_in_every_heading() -> void:
	for heading: int in Heading.COUNT:
		var kernel: SimKernel = _kernel(heading)
		var status: int = kernel.begin_command(SimCommand.Type.FORWARD, "f")
		assert_eq(status, SimKernel.BeginStatus.STARTED, "heading %d" % heading)
		var ticks: int = kernel.finish_current_action()
		assert_eq(ticks, 30, "forward takes exactly 30 ticks")
		var expected: Vector2i = Vector2i(2, 2) + Heading.delta(heading)
		assert_eq(kernel.get_grid_position(), expected, "heading %d" % heading)
		assert_eq(kernel.get_heading(), heading, "forward never changes heading")
		assert_eq(kernel.get_exec_state(), RobotState.ExecState.IDLE)
		assert_eq(kernel.get_outcome(), SimOutcome.Result.NONE, "a finished command is not a verdict")


func test_forward_snaps_float_pose_to_exact_tile_centre() -> void:
	for heading: int in Heading.COUNT:
		var kernel: SimKernel = _kernel(heading)
		kernel.begin_command(SimCommand.Type.FORWARD)
		kernel.finish_current_action()
		var tile: Vector2i = kernel.get_grid_position()
		assert_eq(kernel.get_animation_x(), float(tile.x), "x exact after snap, heading %d" % heading)
		assert_eq(kernel.get_animation_y(), float(tile.y), "y exact after snap, heading %d" % heading)
		assert_eq(kernel.get_animation_theta(), Heading.angle(heading))


func test_forward_record_is_complete() -> void:
	var kernel: SimKernel = _kernel(Heading.SOUTH)
	kernel.begin_command(SimCommand.Type.FORWARD, "block_7", "repeat_1")
	kernel.finish_current_action()
	assert_eq(kernel.get_record_count(), 1)
	var rec: ActionRecord = kernel.get_record(0)
	assert_eq(rec.event_id, 0)
	assert_eq(rec.block_id, "block_7")
	assert_eq(rec.parent_block_id, "repeat_1")
	assert_eq(rec.command_type, SimCommand.Type.FORWARD)
	assert_eq(rec.start_position, Vector2i(2, 2))
	assert_eq(rec.end_position, Vector2i(2, 3))
	assert_eq(rec.start_heading, Heading.SOUTH)
	assert_eq(rec.end_heading, Heading.SOUTH)
	assert_eq(rec.start_tick, 0)
	assert_eq(rec.end_tick, 30)
	assert_eq(rec.execution_status, ActionRecord.Status.COMPLETED)
	assert_eq(rec.outcome, SimOutcome.Result.NONE)
	assert_eq(rec.failure_reason, ActionRecord.BumpReason.NONE)
	assert_eq(rec.attempted_position, Vector2i(2, 3))
	assert_almost_eq(rec.travelled_tiles, 1.0, 1e-9)
	assert_true(rec.bonus_events.is_empty())
	assert_lt(rec.pre_snap_drift, 1e-9, "integration agrees with the discrete move")
	assert_false(rec.was_blocked())


# ----------------------------------------------------------- turns --

func test_right_turn_in_every_heading() -> void:
	for heading: int in Heading.COUNT:
		var kernel: SimKernel = _kernel(heading)
		assert_eq(kernel.begin_command(SimCommand.Type.TURN_RIGHT), SimKernel.BeginStatus.STARTED)
		assert_eq(kernel.finish_current_action(), 30)
		assert_eq(kernel.get_heading(), Heading.turn_right(heading), "heading %d" % heading)
		assert_eq(kernel.get_grid_position(), Vector2i(2, 2), "a turn never moves the robot")
		assert_eq(kernel.get_animation_theta(), Heading.angle(Heading.turn_right(heading)), "theta snapped exactly")


func test_left_turn_in_every_heading() -> void:
	for heading: int in Heading.COUNT:
		var kernel: SimKernel = _kernel(heading)
		assert_eq(kernel.begin_command(SimCommand.Type.TURN_LEFT), SimKernel.BeginStatus.STARTED)
		assert_eq(kernel.finish_current_action(), 30)
		assert_eq(kernel.get_heading(), Heading.turn_left(heading), "heading %d" % heading)
		assert_eq(kernel.get_grid_position(), Vector2i(2, 2))
		assert_eq(kernel.get_animation_theta(), Heading.angle(Heading.turn_left(heading)))


func test_turn_records() -> void:
	var kernel: SimKernel = _kernel(Heading.NORTH)
	kernel.begin_command(SimCommand.Type.TURN_RIGHT, "r")
	kernel.finish_current_action()
	var rec: ActionRecord = kernel.get_record(0)
	assert_eq(rec.start_heading, Heading.NORTH)
	assert_eq(rec.end_heading, Heading.EAST, "north + right turn wraps to east")
	assert_eq(rec.attempted_position, SimConst.NO_TILE, "turns attempt no tile")
	assert_eq(rec.travelled_tiles, 0.0)
	assert_lt(rec.pre_snap_drift, 1e-9, "wrap through 2*PI is handled by angle_difference")


func test_four_right_turns_return_to_start_heading_from_every_heading() -> void:
	for heading: int in Heading.COUNT:
		var kernel: SimKernel = _kernel(heading)
		var accepted: int = H.run_all(kernel, H.commands("RRRR"))
		assert_eq(accepted, 4)
		assert_eq(kernel.get_heading(), heading, "heading %d" % heading)
		assert_eq(kernel.get_tick_count(), 120)
		assert_eq(kernel.get_animation_theta(), Heading.angle(heading), "no accumulated angle error")
		for i: int in 4:
			assert_lt(kernel.get_record(i).pre_snap_drift, 1e-9)


func test_four_left_turns_return_to_start_heading_from_every_heading() -> void:
	for heading: int in Heading.COUNT:
		var kernel: SimKernel = _kernel(heading)
		assert_eq(H.run_all(kernel, H.commands("LLLL")), 4)
		assert_eq(kernel.get_heading(), heading, "heading %d" % heading)
		assert_eq(kernel.get_tick_count(), 120)


func test_right_then_left_is_identity() -> void:
	for heading: int in Heading.COUNT:
		var kernel: SimKernel = _kernel(heading)
		H.run_all(kernel, H.commands("RL"))
		assert_eq(kernel.get_heading(), heading)


func test_square_loop_returns_to_start_pose() -> void:
	var kernel: SimKernel = _kernel(Heading.EAST)
	# Forward then right turn, four times: a loop around a 1x1 block.
	# Room is 5x5 with start in the middle, so all moves stay in bounds.
	assert_eq(H.run_all(kernel, H.commands("FRFRFRFR")), 8)
	assert_eq(kernel.get_grid_position(), Vector2i(2, 2))
	assert_eq(kernel.get_heading(), Heading.EAST)
	assert_eq(kernel.get_tick_count(), 240)


# ------------------------------------------------------- mid-action --

func test_state_halfway_through_a_forward_command() -> void:
	var kernel: SimKernel = _kernel(Heading.EAST)
	kernel.begin_command(SimCommand.Type.FORWARD)
	for _i: int in 15:
		assert_true(kernel.tick())
	assert_eq(kernel.get_grid_position(), Vector2i(2, 2), "discrete pose commits only at the end")
	assert_eq(kernel.get_exec_state(), RobotState.ExecState.ACTING)
	assert_true(kernel.is_action_active())
	assert_almost_eq(kernel.get_action_progress(), 0.5, 1e-12)
	assert_almost_eq(kernel.get_animation_x(), 2.5, 1e-9, "float pose is halfway")
	assert_eq(kernel.get_current_command(), SimCommand.Type.FORWARD)
	assert_eq(kernel.get_wheel_speeds(), Vector2(2.0, 2.0), "both wheels forward")
	assert_eq(kernel.get_record_count(), 0, "the record exists only once the command ends")


func test_state_halfway_through_a_right_turn() -> void:
	var kernel: SimKernel = _kernel(Heading.EAST)
	kernel.begin_command(SimCommand.Type.TURN_RIGHT)
	for _i: int in 15:
		kernel.tick()
	assert_eq(kernel.get_heading(), Heading.EAST, "discrete heading commits only at the end")
	assert_almost_eq(kernel.get_animation_theta(), PI / 4.0, 1e-9, "float angle is halfway")
	var wheels: Vector2 = kernel.get_wheel_speeds()
	assert_gt(wheels.x, 0.0, "left wheel drives forward in a right turn")
	assert_lt(wheels.y, 0.0, "right wheel drives backward in a right turn")


func test_wheel_speeds_report_left_turn_and_stop() -> void:
	var kernel: SimKernel = _kernel(Heading.EAST)
	kernel.begin_command(SimCommand.Type.TURN_LEFT)
	kernel.tick()
	var wheels: Vector2 = kernel.get_wheel_speeds()
	assert_lt(wheels.x, 0.0)
	assert_gt(wheels.y, 0.0)
	kernel.finish_current_action()
	assert_eq(kernel.get_wheel_speeds(), Vector2.ZERO, "motors stop when the command ends")


func test_command_in_flight_rejects_a_second_command() -> void:
	var kernel: SimKernel = _kernel()
	kernel.begin_command(SimCommand.Type.FORWARD)
	kernel.tick()
	var started: int = kernel.get_commands_started()
	assert_eq(kernel.begin_command(SimCommand.Type.TURN_LEFT), SimKernel.BeginStatus.REFUSED_BUSY)
	assert_eq(kernel.get_commands_started(), started, "refusal does not count as a command")
	assert_eq(kernel.get_current_command(), SimCommand.Type.FORWARD, "the original command carries on")
	kernel.finish_current_action()
	assert_eq(kernel.get_grid_position(), Vector2i(3, 2))
	assert_eq(kernel.get_tick_count(), 30)


func test_tick_when_idle_does_nothing() -> void:
	var kernel: SimKernel = _kernel()
	assert_false(kernel.tick())
	assert_eq(kernel.get_tick_count(), 0)
	assert_eq(kernel.finish_current_action(), 0)


func test_tick_counts_accumulate_across_commands() -> void:
	var kernel: SimKernel = _kernel()
	H.run_all(kernel, H.commands("FRF"))
	assert_eq(kernel.get_tick_count(), 90)
	assert_eq(kernel.get_commands_started(), 3)
	assert_eq(kernel.get_record(0).start_tick, 0)
	assert_eq(kernel.get_record(1).start_tick, 30)
	assert_eq(kernel.get_record(2).start_tick, 60)
	assert_eq(kernel.get_record(2).end_tick, 90)


func test_event_ids_are_sequential() -> void:
	var kernel: SimKernel = _kernel()
	H.run_all(kernel, H.commands("FRFL"))
	for i: int in 4:
		assert_eq(kernel.get_record(i).event_id, i)


func test_every_record_chains_from_the_previous_one() -> void:
	var kernel: SimKernel = _kernel()
	H.run_all(kernel, H.commands("FRFLFFR"))
	for i: int in range(1, kernel.get_record_count()):
		var prev: ActionRecord = kernel.get_record(i - 1)
		var cur: ActionRecord = kernel.get_record(i)
		assert_eq(cur.start_position, prev.end_position, "position continuity at %d" % i)
		assert_eq(cur.start_heading, prev.end_heading, "heading continuity at %d" % i)
		assert_eq(cur.start_tick, prev.end_tick, "tick continuity at %d" % i)


func test_idle_kernel_conclusion_after_commands_is_decided_by_position_only() -> void:
	var kernel: SimKernel = _kernel()
	H.run_all(kernel, H.commands("F"))
	assert_eq(kernel.conclude_program(), SimOutcome.Result.NOT_AT_GOAL)
	assert_eq(kernel.get_exec_state(), RobotState.ExecState.FINISHED)
