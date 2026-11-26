class_name ProgramRunner
extends RefCounted
## Runs one program on one map: owns a ProgramInterpreter and a SimKernel and
## connects them. Pure logic with no scene-tree access, so a whole run (or a
## Prediction Mode dry run) can execute headless and synchronously.
##
## Data flow, one fixed tick at a time:
##
##   interpreter.step()  -> PrimitiveRequest
##   kernel.begin_command / kernel.tick  (30 ticks per command, 9 for a bump)
##   command finished    -> interpreter.notify_command_completed()  or
##   bump / refusal      -> interpreter.report_failure()
##   program finished    -> kernel.conclude_program() -> SUCCESS / NOT_AT_GOAL
##
## Invalid programs never reach the kernel: [method load_run] validates through
## the interpreter first and refuses otherwise.
##
## Controls match the PRD: start (Run), pause, resume, step (exactly one
## primitive, then pause), reset (robot back to start, program kept).

## Emitted once when the run has a final verdict.
signal run_finished(outcome: int)

var _kernel: SimKernel = SimKernel.new()
var _interpreter: ProgramInterpreter = ProgramInterpreter.new()
var _loaded: bool = false
var _active: bool = false
var _paused: bool = false
var _pause_after_command: bool = false


## Read-only access for presentation. Never mutate these from the UI.
func get_kernel() -> SimKernel:
	return _kernel


func get_interpreter() -> ProgramInterpreter:
	return _interpreter


## Validates the program and binds it to a map. Returns false when the program
## or the map is rejected; the reason is in [method get_report] (for programs)
## and the kernel stays untouched by an invalid program.
func load_run(grid: WorldGrid, start_heading: int, program: Program, rules: ProgramRules) -> bool:
	_active = false
	_paused = false
	_pause_after_command = false
	_loaded = false
	if not _interpreter.load_program(program, rules):
		return false
	if _kernel.setup(grid, start_heading) != OK:
		_interpreter.reset()
		return false
	_loaded = true
	return true


func get_report() -> ValidationReport:
	return _interpreter.get_report()


func is_loaded() -> bool:
	return _loaded


## A run is in progress (started and not yet finished).
func is_active() -> bool:
	return _active


func is_paused() -> bool:
	return _paused


func get_outcome() -> int:
	return _kernel.get_outcome()


## Starts a fresh run from the start tile. Returns false when nothing is loaded.
func start() -> bool:
	if not _loaded:
		return false
	_kernel.reset()
	_interpreter.reset()
	if not _interpreter.start():
		return false
	_active = true
	_paused = false
	_pause_after_command = false
	return true


## Puts Pip back on the start tile and clears the run. The program stays loaded.
func reset() -> void:
	_active = false
	_paused = false
	_pause_after_command = false
	if _loaded:
		_kernel.reset()
		_interpreter.reset()


func pause() -> bool:
	if not _active or _paused:
		return false
	_paused = true
	_kernel.pause()
	_interpreter.pause()
	return true


func resume() -> bool:
	if not _active or not _paused:
		return false
	_paused = false
	_kernel.resume()
	_interpreter.resume()
	return true


## Executes exactly one primitive command, then pauses. Starts the run first if
## it has not started. Refused once a run has finished (reset first).
func step() -> bool:
	if not _loaded:
		return false
	if not _active:
		if _interpreter.get_state() != ProgramInterpreter.State.READY:
			return false
		if not start():
			return false
	_pause_after_command = true
	if _paused:
		resume()
	return true


## Advances the run by one simulation tick. Returns true when a tick of
## simulated time passed; false when nothing advanced (not running, paused, or
## the run just ended without a tick).
func tick() -> bool:
	if not _active or _paused:
		return false

	var records_before: int = _kernel.get_record_count()
	if not _kernel.is_action_active():
		var request: PrimitiveRequest = _interpreter.step()
		if request == null:
			_conclude_without_command()
			return false
		var status: int = _kernel.begin_command(request.command_type, request.block_id, request.parent_block_id)
		if status != SimKernel.BeginStatus.STARTED and status != SimKernel.BeginStatus.STARTED_BUMP:
			# The kernel refused (cap or invalid command) and has already failed the run.
			_interpreter.report_failure(_kernel.get_outcome(), request.block_id)
			_finish()
			return false

	_kernel.tick()
	if _kernel.get_record_count() > records_before:
		_on_command_ended()
	return true


## Runs to completion synchronously. Bounded by [param max_ticks] so it always
## returns; returns the outcome, which is NONE if the bound was hit or the run
## is paused.
func run_to_end(max_ticks: int = 200000) -> int:
	var ticks: int = 0
	while _active and ticks < max_ticks:
		if not tick():
			break
		ticks += 1
	return _kernel.get_outcome()


# ----------------------------------------------------------------- internals --

func _on_command_ended() -> void:
	if _kernel.is_run_over():
		# A bump: the kernel has failed the run. Tell the interpreter which block did it.
		_interpreter.report_failure(_kernel.get_outcome(), _kernel.get_failing_block_id())
		_finish()
		return
	_interpreter.notify_command_completed()
	if _interpreter.is_finished():
		_kernel.conclude_program()
		_finish()
	elif _pause_after_command:
		_pause_after_command = false
		pause()


## The interpreter had nothing to dispatch although the run is active. That
## means it failed on its own (command cap) or finished; mirror it in the kernel.
func _conclude_without_command() -> void:
	if _interpreter.has_failed():
		_kernel.abort_run(_interpreter.get_failure_outcome(), _interpreter.get_failing_block_id())
	elif _interpreter.is_finished():
		_kernel.conclude_program()
	else:
		# Unexpected: the interpreter is neither running nor finished. Fail safe.
		_kernel.abort_run(SimOutcome.Result.INVALID_PROGRAM, "")
	_finish()


func _finish() -> void:
	_active = false
	_paused = false
	_pause_after_command = false
	run_finished.emit(_kernel.get_outcome())
