class_name ProgramInterpreter
extends RefCounted
## Executes a validated Program one primitive command at a time.
##
## The interpreter is pure logic. It never touches the robot or the kernel: it
## hands out PrimitiveRequests and reports what happens through typed signals.
## The UI listens to those signals (to highlight the running block, show loop
## counters, and so on) and never changes simulation state itself. ProgramRunner
## is the glue that feeds requests to SimKernel and reports results back.
##
## HOW EXECUTION WORKS
##   1. [method load_program] validates (always) and keeps a private deep copy,
##      so later edits to the caller's Program cannot change a run.
##   2. [method start] begins the run.
##   3. [method step] dispatches exactly ONE primitive and emits
##      block_started + command_requested. Repeat containers are entered and
##      expanded internally; they never become primitives.
##   4. The caller performs the command, then calls
##      [method notify_command_completed] (emits block_completed and any
##      container completions, and program_finished after the last block) or
##      [method report_failure] (emits simulation_failed).
##
## No recursion and no dynamic code: execution is a loop over an explicit stack
## of frames, and every loop is bounded by the validated program.

## A block started executing. For a Repeat this is when it is entered.
signal block_started(block_id: String, parent_block_id: String)
## A block finished: a primitive whose command completed, or a Repeat whose
## last iteration ended. Never emitted for a block that failed.
signal block_completed(block_id: String, parent_block_id: String)
## A primitive wants the robot to act. Emitted right after its block_started.
signal command_requested(command_type: int, block_id: String, parent_block_id: String)
## The run ended in failure (BUMP, CAP_EXCEEDED, INVALID_PROGRAM). `block_id`
## names the block responsible.
signal simulation_failed(outcome: int, block_id: String)
## Every block has completed. Emitted exactly once per run.
signal program_finished()
## The program was rejected (at load, or because it proved corrupt while running).
signal program_invalid(report: ValidationReport)

enum State {
	UNLOADED,
	READY,
	RUNNING,
	AWAITING_COMPLETION,
	FINISHED,
	FAILED,
	INVALID,
}

## Upper bound on internal bookkeeping steps inside one step() call. A validated
## program needs at most (blocks x 9) of them, so reaching this means the data
## was corrupted after validation, which is reported rather than looped on.
const _MAX_INTERNAL_STEPS: int = 4096


## One level of the execution stack: the root program or one Repeat body.
class _Frame extends RefCounted:
	var blocks: Array[BlockNode] = []
	## The Repeat that owns this body; null for the root frame.
	var owner: BlockNode = null
	var index: int = 0
	var iteration: int = 0
	var total: int = 1


var _program: Program = null
var _state: int = State.UNLOADED
var _paused: bool = false
var _stack: Array[_Frame] = []
var _dispatched: int = 0
var _completed: int = 0
var _current: BlockNode = null
var _current_parent_id: String = ""
var _report: ValidationReport = ValidationReport.new()
var _failure_outcome: int = SimOutcome.Result.NONE
var _failing_block_id: String = ""


# ------------------------------------------------------------------ loading --

## Validates a program against a mission's rules without loading it.
func validate_program(program: Program, rules: ProgramRules) -> ValidationReport:
	return ProgramValidator.validate(program, rules)


## Validates and, only if valid, loads a private copy. Returns false (and emits
## program_invalid) otherwise. Replaces any previously loaded program and
## clears all run state.
func load_program(program: Program, rules: ProgramRules) -> bool:
	_clear_run_state()
	_program = null
	_report = ProgramValidator.validate(program, rules)
	if not _report.is_valid():
		_state = State.INVALID
		program_invalid.emit(_report)
		return false
	_program = program.duplicate_tree()
	_state = State.READY
	return true


# --------------------------------------------------------------- run control --

## Begins the run. Valid only from READY.
func start() -> bool:
	if _state != State.READY:
		return false
	_clear_run_state()
	var root := _Frame.new()
	root.blocks = _program.blocks
	_stack.append(root)
	_state = State.RUNNING
	return true


## Back to READY with the same program, or does nothing if no valid program is loaded.
func reset() -> void:
	if _program == null:
		return
	_clear_run_state()
	_report = ValidationReport.new()
	_state = State.READY


## Stops step() from dispatching. Valid while RUNNING or AWAITING_COMPLETION.
func pause() -> bool:
	if _paused or (_state != State.RUNNING and _state != State.AWAITING_COMPLETION):
		return false
	_paused = true
	return true


func resume() -> bool:
	if not _paused:
		return false
	_paused = false
	return true


## Dispatches exactly one primitive command, or returns null when nothing can
## be dispatched (not running, paused, still waiting for the previous command,
## the program has ended, or the command cap was hit).
func step() -> PrimitiveRequest:
	if _state != State.RUNNING or _paused:
		return null
	for _guard: int in _MAX_INTERNAL_STEPS:
		_unwind_completed_frames()
		if _state != State.RUNNING:
			return null  # unwinding finished the program
		var frame: _Frame = _stack.back()
		var block: BlockNode = frame.blocks[frame.index]
		frame.index += 1
		var parent_id: String = _owner_id(frame)

		if block.is_repeat():
			block_started.emit(block.id, parent_id)
			_stack.append(_frame_for_repeat(block))
			continue

		# A primitive. The hard cap is checked before anything is announced.
		if _dispatched >= SimConst.MAX_PRIMITIVE_COMMANDS:
			_fail(SimOutcome.Result.CAP_EXCEEDED, block.id)
			return null
		var request := PrimitiveRequest.new()
		request.command_type = block.command_type()
		request.block_id = block.id
		request.parent_block_id = parent_id
		request.sequence_index = _dispatched
		_dispatched += 1
		_current = block
		_current_parent_id = parent_id
		_state = State.AWAITING_COMPLETION
		block_started.emit(block.id, parent_id)
		command_requested.emit(request.command_type, block.id, parent_id)
		return request

	# Unreachable for a validated program. Treat as corruption, never loop.
	_report = ValidationReport.new()
	_report.add(ProgramIssue.Code.STRUCTURE_CORRUPT, "", "execution did not make progress")
	_state = State.INVALID
	program_invalid.emit(_report)
	return null


## The dispatched command finished successfully. Returns false (and does
## nothing) when no command is outstanding.
func notify_command_completed() -> bool:
	if _state != State.AWAITING_COMPLETION:
		return false
	var block: BlockNode = _current
	var parent_id: String = _current_parent_id
	_current = null
	_current_parent_id = ""
	_completed += 1
	_state = State.RUNNING
	block_completed.emit(block.id, parent_id)
	_unwind_completed_frames()
	return true


## The dispatched command (or the run) failed. Accepts only failure verdicts.
## Returns false (and does nothing) when no command is outstanding.
func report_failure(outcome: int, block_id: String) -> bool:
	if _state != State.AWAITING_COMPLETION:
		return false
	if outcome != SimOutcome.Result.BUMP and outcome != SimOutcome.Result.CAP_EXCEEDED \
			and outcome != SimOutcome.Result.INVALID_PROGRAM:
		return false
	_fail(outcome, block_id)
	return true


# ------------------------------------------------------------------- queries --

func get_state() -> int:
	return _state


func get_report() -> ValidationReport:
	return _report


func is_paused() -> bool:
	return _paused


## All blocks completed successfully.
func is_finished() -> bool:
	return _state == State.FINISHED


func has_failed() -> bool:
	return _state == State.FAILED


## No further commands will be dispatched without a reset (or a new load).
func is_over() -> bool:
	return _state == State.FINISHED or _state == State.FAILED or _state == State.INVALID


## Id of the primitive whose command is in flight, or empty.
func get_current_block_id() -> String:
	return _current.id if _current != null else ""


## Enclosing Repeat of the in-flight primitive, or empty.
func get_current_parent_id() -> String:
	return _current_parent_id


## Id of the Repeat currently being executed, or empty outside any Repeat.
func get_active_repeat_id() -> String:
	if _stack.is_empty():
		return ""
	return _owner_id(_stack.back())


## 1-based iteration of the active Repeat; 0 outside any Repeat.
func get_active_repeat_iteration() -> int:
	if _stack.is_empty() or _stack.back().owner == null:
		return 0
	return _stack.back().iteration + 1


## Total iterations of the active Repeat; 0 outside any Repeat.
func get_active_repeat_total() -> int:
	if _stack.is_empty() or _stack.back().owner == null:
		return 0
	return _stack.back().total


func get_dispatched_count() -> int:
	return _dispatched


func get_completed_count() -> int:
	return _completed


func get_failure_outcome() -> int:
	return _failure_outcome


func get_failing_block_id() -> String:
	return _failing_block_id


# ----------------------------------------------------------------- internals --

func _clear_run_state() -> void:
	_stack.clear()
	_paused = false
	_dispatched = 0
	_completed = 0
	_current = null
	_current_parent_id = ""
	_failure_outcome = SimOutcome.Result.NONE
	_failing_block_id = ""


func _owner_id(frame: _Frame) -> String:
	return frame.owner.id if frame.owner != null else ""


func _frame_for_repeat(block: BlockNode) -> _Frame:
	var frame := _Frame.new()
	frame.blocks = block.body
	frame.owner = block
	# Validation already guarantees the range. Clamping again keeps even a
	# corrupted count from turning an empty Repeat into a long spin.
	frame.total = clampi(block.count, 0, ProgramSchema.REPEAT_MAX)
	return frame


## Pops every frame that has nothing left to do, emitting completion events for
## finished Repeats and rolling a Repeat over to its next iteration. When the
## root frame empties the program is finished.
func _unwind_completed_frames() -> void:
	while not _stack.is_empty():
		var frame: _Frame = _stack.back()
		if frame.index < frame.blocks.size():
			return
		if frame.owner != null and frame.iteration + 1 < frame.total:
			frame.iteration += 1
			frame.index = 0
			continue
		_stack.pop_back()
		if frame.owner != null:
			var parent_id: String = _owner_id(_stack.back()) if not _stack.is_empty() else ""
			block_completed.emit(frame.owner.id, parent_id)
	_state = State.FINISHED
	program_finished.emit()


func _fail(outcome: int, block_id: String) -> void:
	_state = State.FAILED
	_failure_outcome = outcome
	_failing_block_id = block_id
	_current = null
	_current_parent_id = ""
	simulation_failed.emit(outcome, block_id)
