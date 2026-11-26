extends GutTest
## SimKernel: collisions, verdicts, the command cap and rejected input.

const H = preload("res://tests/support/sim_test_helpers.gd")

## Wall directly east of the start tile.
const WALLED: Array[String] = [
	"S#..",
	"...G",
]


# ----------------------------------------------------------- collisions --

func test_forward_into_wall_bumps() -> void:
	var kernel: SimKernel = H.kernel_for(WALLED, Heading.EAST)
	var status: int = kernel.begin_command(SimCommand.Type.FORWARD, "wall_block")
	assert_eq(status, SimKernel.BeginStatus.STARTED_BUMP)
	var ticks: int = kernel.finish_current_action()
	assert_eq(ticks, SimConst.BUMP_TICKS, "a bump lasts 9 ticks")
	assert_eq(kernel.get_grid_position(), Vector2i(0, 0), "logical position stays on the last safe tile")
	assert_eq(kernel.get_heading(), Heading.EAST)
	assert_eq(kernel.get_exec_state(), RobotState.ExecState.FAILED)
	assert_eq(kernel.get_outcome(), SimOutcome.Result.BUMP)
	assert_eq(kernel.get_failing_block_id(), "wall_block")
	assert_eq(kernel.get_tick_count(), 9)
	assert_true(kernel.is_run_over())


func test_bump_record_identifies_the_obstacle() -> void:
	var kernel: SimKernel = H.kernel_for(WALLED, Heading.EAST)
	kernel.begin_command(SimCommand.Type.FORWARD, "wall_block", "outer_repeat")
	kernel.finish_current_action()
	var rec: ActionRecord = kernel.get_record(0)
	assert_true(rec.was_blocked())
	assert_eq(rec.execution_status, ActionRecord.Status.BUMPED)
	assert_eq(rec.outcome, SimOutcome.Result.BUMP)
	assert_eq(rec.failure_reason, ActionRecord.BumpReason.WALL)
	assert_eq(rec.attempted_position, Vector2i(1, 0), "the wall tile Pip tried to enter")
	assert_eq(rec.start_position, Vector2i(0, 0))
	assert_eq(rec.end_position, Vector2i(0, 0), "last safe tile")
	assert_eq(rec.block_id, "wall_block")
	assert_eq(rec.parent_block_id, "outer_repeat")
	assert_eq(rec.start_tick, 0)
	assert_eq(rec.end_tick, 9)
	assert_almost_eq(rec.travelled_tiles, 0.3, 1e-9, "Pip nudges about 0.3 tile before stopping")
	assert_lt(rec.pre_snap_drift, 1e-9)


func test_bump_snaps_float_pose_back_to_the_safe_tile() -> void:
	var kernel: SimKernel = H.kernel_for(WALLED, Heading.EAST)
	kernel.begin_command(SimCommand.Type.FORWARD)
	for _i: int in 8:
		kernel.tick()
	assert_almost_eq(kernel.get_animation_x(), 0.0 + 8.0 * 2.0 / 60.0, 1e-9, "Pip visibly moves toward the wall")
	kernel.tick()
	assert_eq(kernel.get_animation_x(), 0.0, "after the bump the authoritative float pose is the tile centre")
	assert_eq(kernel.get_wheel_speeds(), Vector2.ZERO, "motors stop after a bump")


## 5x5 room with Pip on `tile` and the goal parked in whichever corner is free.
func _room_with_start_at(tile: Vector2i) -> Array:
	var goal: Vector2i = Vector2i(4, 4) if tile != Vector2i(4, 4) else Vector2i(0, 0)
	var rows: Array = []
	for y: int in 5:
		var line: String = ""
		for x: int in 5:
			var here := Vector2i(x, y)
			if here == tile:
				line += "S"
			elif here == goal:
				line += "G"
			else:
				line += "."
		rows.append(line)
	return rows


func test_bump_off_every_edge_of_the_map() -> void:
	# (start tile, heading) pairs that face out of the 5x5 room.
	var cases: Array = [
		[Vector2i(0, 2), Heading.WEST],
		[Vector2i(4, 2), Heading.EAST],
		[Vector2i(2, 0), Heading.NORTH],
		[Vector2i(2, 4), Heading.SOUTH],
		[Vector2i(0, 0), Heading.NORTH],
		[Vector2i(0, 0), Heading.WEST],
		[Vector2i(4, 4), Heading.SOUTH],
		[Vector2i(4, 4), Heading.EAST],
	]
	for c: Array in cases:
		var tile: Vector2i = c[0]
		var heading: int = c[1]
		var label: String = "%s facing %s" % [str(tile), Heading.to_name(heading)]
		var kernel: SimKernel = H.kernel_for(_room_with_start_at(tile), heading)
		assert_not_null(kernel, "fixture for %s" % label)
		var status: int = kernel.begin_command(SimCommand.Type.FORWARD, "edge")
		assert_eq(status, SimKernel.BeginStatus.STARTED_BUMP, label)
		kernel.finish_current_action()
		var rec: ActionRecord = kernel.get_record(0)
		assert_eq(rec.failure_reason, ActionRecord.BumpReason.OUT_OF_BOUNDS, label)
		assert_eq(rec.attempted_position, tile + Heading.delta(heading), label)
		assert_eq(kernel.get_grid_position(), tile, "stays on the edge tile: %s" % label)
		assert_eq(kernel.get_outcome(), SimOutcome.Result.BUMP, label)


func test_run_ends_at_the_bump_and_later_commands_are_refused() -> void:
	var kernel: SimKernel = H.kernel_for(WALLED, Heading.EAST)
	var accepted: int = H.run_all(kernel, H.commands("FFF"))
	assert_eq(accepted, 1, "the run stops at the first bump")
	assert_eq(kernel.begin_command(SimCommand.Type.TURN_LEFT), SimKernel.BeginStatus.REFUSED_RUN_ENDED)
	assert_eq(kernel.get_record_count(), 1)


func test_a_bump_halfway_through_a_program_keeps_earlier_progress() -> void:
	# S at (0,0); east is open for two tiles then wall.
	var kernel: SimKernel = H.kernel_for(["S..#G"], Heading.EAST)
	var accepted: int = H.run_all(kernel, H.commands("FFF"))
	assert_eq(accepted, 3)
	assert_eq(kernel.get_grid_position(), Vector2i(2, 0))
	assert_eq(kernel.get_outcome(), SimOutcome.Result.BUMP)
	assert_eq(kernel.get_failing_block_id(), "b2", "third instruction caused it")
	assert_eq(kernel.get_tick_count(), 30 + 30 + 9)


func test_bumps_count_toward_the_command_total() -> void:
	var kernel: SimKernel = H.kernel_for(WALLED, Heading.EAST)
	H.run_all(kernel, H.commands("F"))
	assert_eq(kernel.get_commands_started(), 1)


# ------------------------------------------------------------- verdicts --

func test_success_when_the_program_ends_on_the_goal() -> void:
	var kernel: SimKernel = H.kernel_for(["S..G"], Heading.EAST)
	H.run_all(kernel, H.commands("FFF"))
	assert_eq(kernel.get_outcome(), SimOutcome.Result.NONE, "no verdict until the program concludes")
	assert_eq(kernel.conclude_program(), SimOutcome.Result.SUCCESS)
	assert_eq(kernel.get_outcome(), SimOutcome.Result.SUCCESS)
	assert_eq(kernel.get_exec_state(), RobotState.ExecState.FINISHED)
	assert_true(kernel.is_run_over())


func test_not_at_goal_when_the_program_stops_short() -> void:
	var kernel: SimKernel = H.kernel_for(["S..G"], Heading.EAST)
	H.run_all(kernel, H.commands("FF"))
	assert_eq(kernel.conclude_program(), SimOutcome.Result.NOT_AT_GOAL)


func test_passing_over_the_goal_and_leaving_is_not_at_goal() -> void:
	var kernel: SimKernel = H.kernel_for(["S.G.."], Heading.EAST)
	H.run_all(kernel, H.commands("FFF"))
	assert_eq(kernel.get_grid_position(), Vector2i(3, 0))
	assert_eq(kernel.conclude_program(), SimOutcome.Result.NOT_AT_GOAL)


func test_leaving_and_returning_to_the_goal_is_success() -> void:
	var kernel: SimKernel = H.kernel_for(["S.G.."], Heading.EAST)
	H.run_all(kernel, H.commands("FFFRRF"))
	assert_eq(kernel.get_grid_position(), Vector2i(2, 0))
	assert_eq(kernel.conclude_program(), SimOutcome.Result.SUCCESS)


func test_goal_heading_does_not_matter() -> void:
	for turns: String in ["", "R", "RR", "L"]:
		var kernel: SimKernel = H.kernel_for(["SG"], Heading.EAST)
		H.run_all(kernel, H.commands("F" + turns))
		assert_eq(kernel.conclude_program(), SimOutcome.Result.SUCCESS, "turns '%s'" % turns)


func test_empty_program_on_a_map_whose_start_is_not_the_goal() -> void:
	var kernel: SimKernel = H.kernel_for(["SG"], Heading.EAST)
	assert_eq(kernel.conclude_program(), SimOutcome.Result.NOT_AT_GOAL)
	assert_eq(kernel.get_tick_count(), 0)


func test_conclude_is_idempotent_and_emits_once() -> void:
	var kernel: SimKernel = H.kernel_for(["SG"], Heading.EAST)
	watch_signals(kernel)
	H.run_all(kernel, H.commands("F"))
	assert_eq(kernel.conclude_program(), SimOutcome.Result.SUCCESS)
	assert_eq(kernel.conclude_program(), SimOutcome.Result.SUCCESS)
	assert_signal_emit_count(kernel, "outcome_decided", 1)


func test_conclude_after_a_bump_returns_the_bump() -> void:
	var kernel: SimKernel = H.kernel_for(WALLED, Heading.EAST)
	H.run_all(kernel, H.commands("F"))
	assert_eq(kernel.conclude_program(), SimOutcome.Result.BUMP, "a failed run cannot become a success")
	assert_eq(kernel.get_exec_state(), RobotState.ExecState.FAILED)


func test_conclude_refuses_while_a_command_is_in_flight() -> void:
	var kernel: SimKernel = H.kernel_for(["SG"], Heading.EAST)
	kernel.begin_command(SimCommand.Type.FORWARD)
	kernel.tick()
	assert_eq(kernel.conclude_program(), SimOutcome.Result.NONE)
	assert_eq(kernel.get_exec_state(), RobotState.ExecState.ACTING, "nothing changed")
	assert_eq(kernel.get_outcome(), SimOutcome.Result.NONE)
	kernel.finish_current_action()
	assert_eq(kernel.conclude_program(), SimOutcome.Result.SUCCESS)


func test_no_command_is_accepted_after_the_run_finishes() -> void:
	var kernel: SimKernel = H.kernel_for(["SG"], Heading.EAST)
	H.run_all(kernel, H.commands("F"))
	kernel.conclude_program()
	assert_eq(kernel.begin_command(SimCommand.Type.FORWARD), SimKernel.BeginStatus.REFUSED_RUN_ENDED)
	assert_eq(kernel.get_outcome(), SimOutcome.Result.SUCCESS, "late input cannot change a finished verdict")


# ---------------------------------------------------------- command cap --

func test_exactly_the_cap_is_allowed() -> void:
	var kernel: SimKernel = H.kernel_for(H.OPEN_ROOM, Heading.EAST)
	for i: int in SimConst.MAX_PRIMITIVE_COMMANDS:
		var status: int = kernel.begin_command(SimCommand.Type.TURN_RIGHT, "t%d" % i)
		assert_eq(status, SimKernel.BeginStatus.STARTED, "command %d" % i)
		kernel.finish_current_action()
	assert_eq(kernel.get_commands_started(), 500)
	assert_eq(kernel.get_record_count(), 500)
	assert_eq(kernel.get_tick_count(), 500 * 30)
	assert_eq(kernel.get_heading(), Heading.EAST, "500 right turns = 125 full circles")
	assert_eq(kernel.get_exec_state(), RobotState.ExecState.IDLE, "the cap is only hit by the NEXT command")
	assert_eq(kernel.get_outcome(), SimOutcome.Result.NONE)


func test_command_after_the_cap_fails_the_run() -> void:
	var kernel: SimKernel = H.kernel_for(H.OPEN_ROOM, Heading.EAST)
	for i: int in SimConst.MAX_PRIMITIVE_COMMANDS:
		kernel.begin_command(SimCommand.Type.TURN_RIGHT, "t%d" % i)
		kernel.finish_current_action()
	watch_signals(kernel)
	var status: int = kernel.begin_command(SimCommand.Type.FORWARD, "the_501st")
	assert_eq(status, SimKernel.BeginStatus.REFUSED_CAP_EXCEEDED)
	assert_eq(kernel.get_outcome(), SimOutcome.Result.CAP_EXCEEDED)
	assert_eq(kernel.get_exec_state(), RobotState.ExecState.FAILED)
	assert_eq(kernel.get_failing_block_id(), "the_501st")
	assert_eq(kernel.get_record_count(), 500, "the refused command leaves no record")
	assert_eq(kernel.get_grid_position(), Vector2i(2, 2), "and does not move Pip")
	assert_signal_emit_count(kernel, "outcome_decided", 1)
	assert_signal_not_emitted(kernel, "action_started")


func test_records_never_exceed_the_cap() -> void:
	var kernel: SimKernel = H.kernel_for(H.OPEN_ROOM, Heading.EAST)
	for _i: int in SimConst.MAX_PRIMITIVE_COMMANDS + 50:
		var status: int = kernel.begin_command(SimCommand.Type.TURN_LEFT)
		if status != SimKernel.BeginStatus.STARTED:
			break
		kernel.finish_current_action()
	assert_eq(kernel.get_record_count(), SimConst.MAX_PRIMITIVE_COMMANDS)


# ------------------------------------------------------- invalid input --

func test_unknown_command_type_fails_the_run_safely() -> void:
	for bad: int in [-1, 3, 99, 1000000]:
		var kernel: SimKernel = H.kernel_for(H.OPEN_ROOM, Heading.EAST)
		var status: int = kernel.begin_command(bad, "bad_block")
		assert_eq(status, SimKernel.BeginStatus.REFUSED_INVALID_COMMAND, "type %d" % bad)
		assert_eq(kernel.get_outcome(), SimOutcome.Result.INVALID_PROGRAM)
		assert_eq(kernel.get_exec_state(), RobotState.ExecState.FAILED)
		assert_eq(kernel.get_failing_block_id(), "bad_block")
		assert_eq(kernel.get_record_count(), 0)
		assert_eq(kernel.get_commands_started(), 0)
		assert_eq(kernel.get_tick_count(), 0)
		assert_eq(kernel.get_grid_position(), Vector2i(2, 2), "robot untouched")


func test_abort_run_only_works_while_idle() -> void:
	var idle: SimKernel = H.kernel_for(H.OPEN_ROOM, Heading.EAST)
	assert_true(idle.abort_run(SimOutcome.Result.INVALID_PROGRAM, "blk"))
	assert_eq(idle.get_outcome(), SimOutcome.Result.INVALID_PROGRAM)
	assert_eq(idle.get_failing_block_id(), "blk")
	assert_eq(idle.get_exec_state(), RobotState.ExecState.FAILED)
	assert_false(idle.abort_run(SimOutcome.Result.CAP_EXCEEDED, "again"), "already failed")
	assert_eq(idle.get_outcome(), SimOutcome.Result.INVALID_PROGRAM, "the first verdict stands")

	var busy: SimKernel = H.kernel_for(H.OPEN_ROOM, Heading.EAST)
	busy.begin_command(SimCommand.Type.FORWARD)
	assert_false(busy.abort_run(SimOutcome.Result.INVALID_PROGRAM, "blk"))
	assert_eq(busy.get_outcome(), SimOutcome.Result.NONE)

	var done: SimKernel = H.kernel_for(["SG"], Heading.EAST)
	H.run_all(done, H.commands("F"))
	done.conclude_program()
	assert_false(done.abort_run(SimOutcome.Result.INVALID_PROGRAM, "late"))
	assert_eq(done.get_outcome(), SimOutcome.Result.SUCCESS)


func test_abort_run_accepts_cap_exceeded() -> void:
	var kernel: SimKernel = H.kernel_for(H.OPEN_ROOM, Heading.EAST)
	watch_signals(kernel)
	assert_true(kernel.abort_run(SimOutcome.Result.CAP_EXCEEDED, "the_block"))
	assert_eq(kernel.get_outcome(), SimOutcome.Result.CAP_EXCEEDED)
	assert_eq(kernel.get_failing_block_id(), "the_block")
	assert_signal_emit_count(kernel, "outcome_decided", 1)


func test_abort_run_refuses_verdicts_the_kernel_alone_decides() -> void:
	for verdict: int in [SimOutcome.Result.NONE, SimOutcome.Result.SUCCESS, SimOutcome.Result.BUMP,
			SimOutcome.Result.NOT_AT_GOAL, 99, -1]:
		var kernel: SimKernel = H.kernel_for(H.OPEN_ROOM, Heading.EAST)
		assert_false(kernel.abort_run(verdict, "x"), "verdict %d" % verdict)
		assert_eq(kernel.get_exec_state(), RobotState.ExecState.IDLE, "verdict %d left the run untouched" % verdict)


func test_outcome_helpers() -> void:
	assert_false(SimOutcome.is_decided(SimOutcome.Result.NONE))
	for r: int in [SimOutcome.Result.SUCCESS, SimOutcome.Result.BUMP, SimOutcome.Result.NOT_AT_GOAL,
			SimOutcome.Result.CAP_EXCEEDED, SimOutcome.Result.INVALID_PROGRAM]:
		assert_true(SimOutcome.is_decided(r))
	assert_eq(SimOutcome.id_of(SimOutcome.Result.NOT_AT_GOAL), "not_at_goal")
	assert_eq(SimOutcome.id_of(SimOutcome.Result.CAP_EXCEEDED), "cap_exceeded")
	assert_eq(SimOutcome.id_of(99), "")
	assert_false(SimOutcome.is_decided(99))
