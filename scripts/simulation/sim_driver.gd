class_name SimDriver
extends Node
## Scene-tree adapter for ProgramRunner: turns Godot's fixed physics frames into
## simulation ticks and forwards the player's run controls.
##
## This is the ONLY place the simulation touches the scene tree, and it holds no
## rules of its own. Programs are interpreted by ProgramInterpreter, physics by
## SimKernel, and the two are connected by ProgramRunner; the driver just
## supplies time.
##
## Speed: 1x runs one tick per physics frame (60 ticks/s), 2x runs two. The
## runner cannot tell the difference, so speed never changes a result, a tick
## count or a record.
##
## Lifecycle: when the app is backgrounded or loses focus the driver pauses.
## It NEVER resumes on its own, so the robot cannot start moving unexpectedly
## when a child returns to the game.
##
## UI code should read state from get_runner() (interpreter and kernel signals
## and queries) and call the control methods below. It must never change the
## kernel directly.

## Re-emitted from the runner so scenes can connect to the driver alone.
signal run_finished(outcome: int)

const SPEED_1X: int = 1
const SPEED_2X: int = 2

var _runner: ProgramRunner = ProgramRunner.new()
var _ticks_per_frame: int = SPEED_1X


func _ready() -> void:
	_runner.run_finished.connect(_on_run_finished)
	# Fixed-step logic belongs in _physics_process; nothing to do per render frame.
	set_process(false)
	set_physics_process(true)


func get_runner() -> ProgramRunner:
	return _runner


func get_kernel() -> SimKernel:
	return _runner.get_kernel()


## Validates the program and binds it to a map. See ProgramRunner.load_run.
func load_run(grid: WorldGrid, start_heading: int, program: Program, rules: ProgramRules) -> bool:
	return _runner.load_run(grid, start_heading, program, rules)


func start() -> bool:
	return _runner.start()


## Back to the start tile; the program stays loaded.
func reset() -> void:
	_runner.reset()


## Executes exactly one primitive command, then pauses.
func step() -> bool:
	return _runner.step()


## Playback speed: SPEED_1X or SPEED_2X. Returns false for anything else.
func set_speed(multiplier: int) -> bool:
	if multiplier != SPEED_1X and multiplier != SPEED_2X:
		return false
	_ticks_per_frame = multiplier
	return true


func get_speed() -> int:
	return _ticks_per_frame


func is_running() -> bool:
	return _runner.is_active()


func is_paused() -> bool:
	return _runner.is_paused()


func pause() -> bool:
	return _runner.pause()


func resume() -> bool:
	return _runner.resume()


func _physics_process(_delta: float) -> void:
	# The frame delta is deliberately ignored: logic is tick-based, not time-based.
	step_ticks(_ticks_per_frame)


## Advances the run by up to [param count] ticks. Public so tests can drive the
## clock deterministically without waiting for real frames.
func step_ticks(count: int) -> void:
	for _i: int in count:
		if not _runner.is_active():
			return
		_runner.tick()


func _on_run_finished(outcome: int) -> void:
	run_finished.emit(outcome)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			pause()
		# Deliberately no case for RESUMED / FOCUS_IN: the player resumes explicitly.
