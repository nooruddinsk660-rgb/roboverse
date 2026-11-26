class_name SimKernel
extends RefCounted
## The deterministic simulation kernel: one robot, one grid, fixed-step ticks.
##
## Pure GDScript. It never touches the scene tree, the clock, the frame rate or
## any random source, so it runs identically in the game, in headless tests and
## in Prediction Mode dry runs. Presentation reads it; nothing writes to it
## except through the public methods below.
##
## HOW A RUN WORKS
##   1. [method setup] once per mission, or [method reset] to start over.
##   2. The interpreter calls [method begin_command] for each primitive.
##   3. The driver calls [method tick] once per fixed step (60 per second).
##      After 30 ticks a command completes; a blocked Forward ends after 9.
##   4. When the program has no more commands the interpreter calls
##      [method conclude_program], which decides SUCCESS or NOT_AT_GOAL.
##
## AUTHORITY
##   The discrete pose (grid x, y, heading) is committed once, at the END of a
##   command, and is the only thing gameplay reads. The float pose integrated
##   tick by tick exists for animation and the Motor Mirror, and is snapped back
##   to exact values at every command boundary.

## Emitted when a command is accepted. The record is still being filled in;
## only its identity and start_* fields are meaningful at this point.
signal action_started(record: ActionRecord)
## Emitted when a command ends, after the discrete pose has been committed.
signal action_finished(record: ActionRecord)
## Emitted exactly once per run when the verdict becomes known.
signal outcome_decided(outcome: int)

## What [method begin_command] did with the request.
enum BeginStatus {
	STARTED,
	STARTED_BUMP,
	REFUSED_NOT_CONFIGURED,
	REFUSED_BUSY,
	REFUSED_PAUSED,
	REFUSED_RUN_ENDED,
	REFUSED_CAP_EXCEEDED,
	REFUSED_INVALID_COMMAND,
}

var _grid: WorldGrid = null
var _start_heading: int = Heading.EAST
var _robot: RobotState = RobotState.new()

var _tick_count: int = 0
var _commands_started: int = 0
var _bonus_collected: bool = false
var _outcome: int = SimOutcome.Result.NONE
var _failing_block_id: String = ""
var _records: Array[ActionRecord] = []

# The command currently being executed (valid while exec_state is ACTING or
# PAUSED mid-action).
var _pending: ActionRecord = null
var _pending_total_ticks: int = 0
var _pending_ticks_done: int = 0
var _pending_is_bump: bool = false
var _pending_expected_x: float = 0.0
var _pending_expected_y: float = 0.0

var _state_before_pause: int = RobotState.ExecState.IDLE


## Binds the kernel to a grid and a starting heading, then resets the run.
## Returns OK, or ERR_INVALID_PARAMETER and leaves the kernel untouched.
func setup(grid: WorldGrid, start_heading: int) -> Error:
	if grid == null or not grid.is_valid():
		return ERR_INVALID_PARAMETER
	if not Heading.is_valid(start_heading):
		return ERR_INVALID_PARAMETER
	_grid = grid
	_start_heading = start_heading
	reset()
	return OK


## Restores the starting pose and clears every per-run fact (counters, bonus,
## verdict, records). The grid and starting heading are kept. A no-op before
## [method setup].
func reset() -> void:
	_tick_count = 0
	_commands_started = 0
	_bonus_collected = false
	_outcome = SimOutcome.Result.NONE
	_failing_block_id = ""
	_records.clear()
	_pending = null
	_pending_total_ticks = 0
	_pending_ticks_done = 0
	_pending_is_bump = false
	_state_before_pause = RobotState.ExecState.IDLE
	_robot = RobotState.new()
	if _grid == null:
		return
	var start: Vector2i = _grid.get_start()
	_robot.place(start.x, start.y, _start_heading)
	_robot.exec_state = RobotState.ExecState.IDLE


# ---------------------------------------------------------------- commands --

## Asks the kernel to start one primitive command.
##
## Never throws: every refusal is an explicit [enum BeginStatus]. A Forward into
## a wall or off the map is ACCEPTED (so Pip can visibly bump) and returns
## STARTED_BUMP; the run then fails when the command ends.
func begin_command(command_type: int, block_id: String = "", parent_block_id: String = "") -> int:
	if _grid == null:
		return BeginStatus.REFUSED_NOT_CONFIGURED
	match _robot.exec_state:
		RobotState.ExecState.ACTING:
			return BeginStatus.REFUSED_BUSY
		RobotState.ExecState.PAUSED:
			return BeginStatus.REFUSED_PAUSED
		RobotState.ExecState.FINISHED, RobotState.ExecState.FAILED:
			return BeginStatus.REFUSED_RUN_ENDED

	if not SimCommand.is_valid(command_type):
		_fail_run(SimOutcome.Result.INVALID_PROGRAM, block_id)
		return BeginStatus.REFUSED_INVALID_COMMAND
	if _commands_started >= SimConst.MAX_PRIMITIVE_COMMANDS:
		_fail_run(SimOutcome.Result.CAP_EXCEEDED, block_id)
		return BeginStatus.REFUSED_CAP_EXCEEDED

	var record := ActionRecord.new()
	record.event_id = _commands_started
	record.block_id = block_id
	record.parent_block_id = parent_block_id
	record.command_type = command_type
	record.start_position = _robot.grid_position()
	record.end_position = record.start_position
	record.start_heading = _robot.heading
	record.end_heading = _robot.heading
	record.start_tick = _tick_count

	_pending = record
	_pending_total_ticks = SimCommand.duration_ticks(command_type)
	_pending_ticks_done = 0
	_pending_is_bump = false

	var heading_step: Vector2i = Heading.delta(_robot.heading)
	if command_type == SimCommand.Type.FORWARD:
		var target: Vector2i = record.start_position + heading_step
		record.attempted_position = target
		var reason: int = _block_reason(target)
		if reason != ActionRecord.BumpReason.NONE:
			record.failure_reason = reason
			_pending_is_bump = true
			_pending_total_ticks = SimConst.BUMP_TICKS

	# Where the float pose should end up if the integration is consistent.
	# Used only to measure drift; never to decide gameplay.
	_pending_expected_x = float(record.start_position.x)
	_pending_expected_y = float(record.start_position.y)
	if command_type == SimCommand.Type.FORWARD:
		var travel: float = 0.3 if _pending_is_bump else 1.0
		_pending_expected_x += heading_step.x * travel
		_pending_expected_y += heading_step.y * travel

	_robot.left_wheel_speed = SimCommand.left_wheel_speed(command_type)
	_robot.right_wheel_speed = SimCommand.right_wheel_speed(command_type)
	_robot.exec_state = RobotState.ExecState.ACTING
	_commands_started += 1
	action_started.emit(record)
	return BeginStatus.STARTED_BUMP if _pending_is_bump else BeginStatus.STARTED


## Advances the simulation by exactly one fixed step.
## Returns true when a step was taken; false when there was nothing to advance
## (idle, paused, or the run has ended). Pausing never costs or skips a tick.
func tick() -> bool:
	if _robot.exec_state != RobotState.ExecState.ACTING:
		return false
	DiffDrive.integrate(_robot, _robot.left_wheel_speed, _robot.right_wheel_speed, SimConst.DT)
	_tick_count += 1
	_pending_ticks_done += 1
	if _pending_ticks_done >= _pending_total_ticks:
		_finish_action()
	return true


## Runs ticks until the current command ends. Returns how many ticks it took.
## Returns 0 when no command is active (including while paused). Always
## terminates: a command lasts at most SimConst.ACTION_TICKS ticks.
func finish_current_action() -> int:
	var consumed: int = 0
	while _robot.exec_state == RobotState.ExecState.ACTING:
		tick()
		consumed += 1
	return consumed


## Tells the kernel the program has no more commands. Decides the verdict:
## SUCCESS only if Pip is standing on the goal right now, otherwise
## NOT_AT_GOAL. Idempotent once the run has ended. While a command is still in
## flight (or paused) it refuses, returns NONE and changes nothing.
func conclude_program() -> int:
	if _grid == null:
		return SimOutcome.Result.NONE
	match _robot.exec_state:
		RobotState.ExecState.FINISHED, RobotState.ExecState.FAILED:
			return _outcome
		RobotState.ExecState.ACTING, RobotState.ExecState.PAUSED:
			return SimOutcome.Result.NONE
	var verdict: int = SimOutcome.Result.NOT_AT_GOAL
	if _grid.is_goal(_robot.grid_x, _robot.grid_y):
		verdict = SimOutcome.Result.SUCCESS
	_robot.exec_state = RobotState.ExecState.FINISHED
	_outcome = verdict
	outcome_decided.emit(verdict)
	return verdict


## Ends the run with a program-level failure decided OUTSIDE the kernel, for
## example when the interpreter hits its own command cap before the kernel sees
## the command. Only CAP_EXCEEDED and INVALID_PROGRAM are accepted: BUMP,
## SUCCESS and NOT_AT_GOAL are decided by the kernel alone. Valid only while
## idle (between commands). Returns false and changes nothing otherwise.
func abort_run(outcome: int, block_id: String = "") -> bool:
	if _grid == null or _robot.exec_state != RobotState.ExecState.IDLE:
		return false
	if outcome != SimOutcome.Result.CAP_EXCEEDED and outcome != SimOutcome.Result.INVALID_PROGRAM:
		return false
	_fail_run(outcome, block_id)
	return true


# ------------------------------------------------------------ pause/resume --

## Freezes the kernel between ticks. Valid while idle or mid-command.
func pause() -> bool:
	if _grid == null:
		return false
	match _robot.exec_state:
		RobotState.ExecState.IDLE, RobotState.ExecState.ACTING:
			_state_before_pause = _robot.exec_state
			_robot.exec_state = RobotState.ExecState.PAUSED
			return true
	return false


## Continues from the exact state the kernel was paused in.
func resume() -> bool:
	if _robot.exec_state != RobotState.ExecState.PAUSED:
		return false
	_robot.exec_state = _state_before_pause
	return true


# ----------------------------------------------------------------- queries --
# All getters are read-only views. Nothing returned here can alter the kernel,
# except records, which callers must treat as read-only.

func get_grid() -> WorldGrid:
	return _grid


func get_start_heading() -> int:
	return _start_heading


func get_exec_state() -> int:
	return _robot.exec_state


func get_outcome() -> int:
	return _outcome


## Authoritative tile of the robot.
func get_grid_position() -> Vector2i:
	return _robot.grid_position()


## Authoritative heading, 0..3.
func get_heading() -> int:
	return _robot.heading


## Animation-only pose: x and y in tile units (tile centres at integers), z is
## theta in radians. Vector3 stores 32-bit floats, which is plenty for drawing;
## use [method get_animation_x], [method get_animation_y] and
## [method get_animation_theta] when full 64-bit precision matters (tests).
## Do not use any of these for gameplay decisions.
func get_animation_pose() -> Vector3:
	return Vector3(_robot.pos_x, _robot.pos_y, _robot.theta)


func get_animation_x() -> float:
	return _robot.pos_x


func get_animation_y() -> float:
	return _robot.pos_y


## Animation angle in radians, positive clockwise on screen.
func get_animation_theta() -> float:
	return _robot.theta


## Current wheel rim speeds in tiles per second: x = left, y = right. Both are
## zero when no command is active. Drives the Motor Mirror.
func get_wheel_speeds() -> Vector2:
	return Vector2(_robot.left_wheel_speed, _robot.right_wheel_speed)


## Independent copy of the robot state; mutating it cannot affect the kernel.
func snapshot() -> RobotState:
	return _robot.duplicate_state()


func get_tick_count() -> int:
	return _tick_count


## Number of primitive commands accepted so far in this run (bumps included).
func get_commands_started() -> int:
	return _commands_started


func is_bonus_collected() -> bool:
	return _bonus_collected


func is_action_active() -> bool:
	return _robot.exec_state == RobotState.ExecState.ACTING


func is_paused() -> bool:
	return _robot.exec_state == RobotState.ExecState.PAUSED


## True once the run has a verdict (finished or failed).
func is_run_over() -> bool:
	return _robot.exec_state == RobotState.ExecState.FINISHED \
		or _robot.exec_state == RobotState.ExecState.FAILED


## Progress of the command in flight, 0.0 to 1.0. 0.0 when none is active.
func get_action_progress() -> float:
	if _pending == null or _pending_total_ticks == 0:
		return 0.0
	if _robot.exec_state != RobotState.ExecState.ACTING \
			and _robot.exec_state != RobotState.ExecState.PAUSED:
		return 0.0
	return float(_pending_ticks_done) / float(_pending_total_ticks)


## Command type in flight, or -1 when none is active.
func get_current_command() -> int:
	if _pending != null and (_robot.exec_state == RobotState.ExecState.ACTING \
			or _robot.exec_state == RobotState.ExecState.PAUSED):
		return _pending.command_type
	return -1


## Block that caused a BUMP, CAP_EXCEEDED or INVALID_PROGRAM. Empty otherwise.
func get_failing_block_id() -> String:
	return _failing_block_id


func get_record_count() -> int:
	return _records.size()


func get_record(index: int) -> ActionRecord:
	if index < 0 or index >= _records.size():
		return null
	return _records[index]


## Shallow copy of the record list (at most SimConst.MAX_PRIMITIVE_COMMANDS).
func get_records() -> Array[ActionRecord]:
	return _records.duplicate()


# --------------------------------------------------------------- internals --

## Why a tile cannot be entered, or NONE when it can.
func _block_reason(tile: Vector2i) -> int:
	if not _grid.is_in_bounds(tile.x, tile.y):
		return ActionRecord.BumpReason.OUT_OF_BOUNDS
	if _grid.is_wall(tile.x, tile.y):
		return ActionRecord.BumpReason.WALL
	return ActionRecord.BumpReason.NONE


func _finish_action() -> void:
	var record: ActionRecord = _pending
	record.end_tick = _tick_count

	# Measure the integration against the discrete expectation BEFORE snapping,
	# so the snap can never hide a real inconsistency.
	var drift: float = maxf(absf(_robot.pos_x - _pending_expected_x), absf(_robot.pos_y - _pending_expected_y))
	var expected_heading: int = _robot.heading
	if record.command_type == SimCommand.Type.TURN_RIGHT:
		expected_heading = Heading.turn_right(_robot.heading)
	elif record.command_type == SimCommand.Type.TURN_LEFT:
		expected_heading = Heading.turn_left(_robot.heading)
	drift = maxf(drift, absf(angle_difference(_robot.theta, Heading.angle(expected_heading))))
	record.pre_snap_drift = drift
	if drift > SimConst.SNAP_DRIFT_TOLERANCE:
		push_error("SimKernel: integrated pose drifted %.9f from the discrete pose; SimConst values are inconsistent." % drift)

	# Distance actually travelled, measured from the float pose.
	if record.command_type == SimCommand.Type.FORWARD:
		var dx: float = _robot.pos_x - float(record.start_position.x)
		var dy: float = _robot.pos_y - float(record.start_position.y)
		record.travelled_tiles = snappedf(sqrt(dx * dx + dy * dy), 1e-9)

	# Commit the authoritative discrete state.
	if _pending_is_bump:
		record.execution_status = ActionRecord.Status.BUMPED
		record.outcome = SimOutcome.Result.BUMP
		# Logical position and heading stay exactly where they were.
	else:
		match record.command_type:
			SimCommand.Type.FORWARD:
				_robot.grid_x = record.attempted_position.x
				_robot.grid_y = record.attempted_position.y
			SimCommand.Type.TURN_RIGHT:
				_robot.heading = Heading.turn_right(_robot.heading)
			SimCommand.Type.TURN_LEFT:
				_robot.heading = Heading.turn_left(_robot.heading)

	_robot.snap_to_grid()
	record.end_position = _robot.grid_position()
	record.end_heading = _robot.heading

	# Bonus bolts are collected the moment Pip's committed tile becomes the bolt's tile.
	if not _pending_is_bump and not _bonus_collected \
			and _grid.is_bonus(_robot.grid_x, _robot.grid_y):
		_bonus_collected = true
		record.bonus_events.append(_robot.grid_position())

	_records.append(record)
	_pending = null
	_pending_is_bump = false

	# The robot's state is settled BEFORE any signal fires, so a listener that
	# queries the kernel from inside the signal sees the post-command truth.
	if record.execution_status == ActionRecord.Status.BUMPED:
		_set_failed(SimOutcome.Result.BUMP, record.block_id)
		action_finished.emit(record)
		outcome_decided.emit(SimOutcome.Result.BUMP)
	else:
		_robot.exec_state = RobotState.ExecState.IDLE
		action_finished.emit(record)


func _fail_run(outcome: int, block_id: String) -> void:
	_set_failed(outcome, block_id)
	outcome_decided.emit(outcome)


func _set_failed(outcome: int, block_id: String) -> void:
	_robot.left_wheel_speed = 0.0
	_robot.right_wheel_speed = 0.0
	_robot.exec_state = RobotState.ExecState.FAILED
	_outcome = outcome
	_failing_block_id = block_id
