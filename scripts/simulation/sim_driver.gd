class_name SimDriver
extends Node
## Scene-tree adapter for SimKernel: turns Godot's fixed physics frames into
## simulation ticks and feeds the kernel a list of primitive commands.
##
## This is the ONLY place the simulation touches the scene tree, and it holds
## no simulation rules of its own. All gameplay maths stays in SimKernel.
##
## Speed: 1x runs one tick per physics frame (60 ticks/s), 2x runs two. The
## kernel cannot tell the difference, so speed never changes a result, a tick
## count or a record.
##
## Command source: for milestone M0 the driver replays a plain list of command
## types. In M1 the program interpreter takes over this role; the kernel-facing
## half of this class (begin_command / tick / conclude_program) will not change.
##
## Lifecycle: when the app is backgrounded or loses focus the driver pauses.
## It NEVER resumes on its own, so the robot cannot start moving unexpectedly
## when a child returns to the game.

signal run_finished(outcome: int)

const SPEED_1X: int = 1
const SPEED_2X: int = 2

var _kernel: SimKernel = SimKernel.new()
var _commands: Array[int] = []
var _cursor: int = 0
var _running: bool = false
var _ticks_per_frame: int = SPEED_1X


func _ready() -> void:
	# Fixed-step logic belongs in _physics_process; nothing to do per render frame.
	set_process(false)
	set_physics_process(true)


## Read-only access for presentation. Treat as read-only.
func get_kernel() -> SimKernel:
	return _kernel


## Binds a grid and starting heading. Stops any run in progress.
func configure(grid: WorldGrid, start_heading: int) -> Error:
	_running = false
	_commands.clear()
	_cursor = 0
	return _kernel.setup(grid, start_heading)


## Resets the robot and starts replaying [param commands] from the beginning.
## Returns false (and starts nothing) when the driver is not configured.
func start(commands: Array[int]) -> bool:
	if _kernel.get_grid() == null:
		return false
	_kernel.reset()
	_commands = commands.duplicate()
	_cursor = 0
	_running = true
	return true


## Stops the run and returns Pip to the start tile. The grid is kept.
func reset() -> void:
	_running = false
	_commands.clear()
	_cursor = 0
	_kernel.reset()


## Playback speed: SPEED_1X or SPEED_2X. Returns false for anything else.
func set_speed(multiplier: int) -> bool:
	if multiplier != SPEED_1X and multiplier != SPEED_2X:
		return false
	_ticks_per_frame = multiplier
	return true


func get_speed() -> int:
	return _ticks_per_frame


func is_running() -> bool:
	return _running


func is_paused() -> bool:
	return _kernel.is_paused()


## Index of the next command to start (equals the count started so far).
func get_command_cursor() -> int:
	return _cursor


func get_command_count() -> int:
	return _commands.size()


func pause() -> bool:
	return _running and _kernel.pause()


func resume() -> bool:
	return _running and _kernel.resume()


func _physics_process(_delta: float) -> void:
	step_ticks(_ticks_per_frame)


## Advances the run by up to [param count] ticks. Public so tests can drive the
## clock deterministically without waiting for real frames.
func step_ticks(count: int) -> void:
	for _i: int in count:
		if not _running:
			return
		_advance_one_tick()


func _advance_one_tick() -> void:
	if _kernel.is_paused():
		return
	if not _kernel.is_action_active():
		if _kernel.is_run_over():
			_finish()
			return
		if _cursor >= _commands.size():
			_kernel.conclude_program()
			_finish()
			return
		var status: int = _kernel.begin_command(_commands[_cursor], "cmd_%d" % _cursor)
		_cursor += 1
		if status != SimKernel.BeginStatus.STARTED and status != SimKernel.BeginStatus.STARTED_BUMP:
			_finish()  # the kernel refused and already recorded why
			return
	_kernel.tick()
	if _kernel.is_run_over():
		_finish()


func _finish() -> void:
	_running = false
	run_finished.emit(_kernel.get_outcome())


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			pause()
		# Deliberately no case for RESUMED / FOCUS_IN: the player resumes explicitly.
