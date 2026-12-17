class_name HintTracker
extends RefCounted
## The hint state for ONE mission session: how strong the next hint is, and
## whether the hint button should pulse.
##
## RULES (PRD section 11):
##   - hints never appear by themselves; the only automatic output is the pulse flag
##   - after three failed runs without asking, the hint indicator pulses gently
##   - asking for a hint stops the pulse; three MORE failed runs start it again
##   - a new run is new information, so the ladder restarts at the nudge (level 1)
##   - a program that was refused never ran, so it is not a failed run
##   - hints never cost stars: nothing in scoring reads this class

signal changed()

const PULSE_AFTER_FAILED_RUNS: int = 3
const MAX_LEVEL: int = 2

var _level: int = 0
var _failed_runs_since_hint: int = 0
var _total_requests: int = 0
var _last_attempt: MissionScore = null
var _last_program: Program = null


## Call after every finished run, with the score and the program that was run.
## Refused, unfinished or missing runs are ignored.
func record_run(score: MissionScore, program: Program) -> void:
	if score == null or program == null or score.rejected:
		return
	if score.outcome == SimOutcome.Result.NONE:
		return
	_last_attempt = score
	_last_program = program.duplicate_tree()
	_level = 0
	if score.is_complete():
		_failed_runs_since_hint = 0
	else:
		_failed_runs_since_hint += 1
	changed.emit()


## The child asked for a hint. Each request since the last run is one level
## stronger, up to MAX_LEVEL.
func request_hint(mission: MissionDefinition, program: Program) -> Hint:
	_level = mini(_level + 1, MAX_LEVEL)
	_total_requests += 1
	_failed_runs_since_hint = 0
	var hint: Hint = HintAdvisor.advise(mission, program, _last_attempt, _last_program, _level)
	changed.emit()
	return hint


## True when the hint indicator should pulse.
func should_pulse() -> bool:
	return _failed_runs_since_hint >= PULSE_AFTER_FAILED_RUNS


## 0 before any hint was asked since the last run, then 1 or 2.
func get_level() -> int:
	return _level


func get_failed_runs_since_hint() -> int:
	return _failed_runs_since_hint


func get_total_requests() -> int:
	return _total_requests


func get_last_attempt() -> MissionScore:
	return _last_attempt


## A copy of the program of the last counted run (editing it changes nothing).
func get_last_program() -> Program:
	return _last_program.duplicate_tree() if _last_program != null else null


func reset() -> void:
	_level = 0
	_failed_runs_since_hint = 0
	_total_requests = 0
	_last_attempt = null
	_last_program = null
	changed.emit()
