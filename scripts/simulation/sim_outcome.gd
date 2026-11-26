class_name SimOutcome
extends RefCounted
## Final result of a run. NONE means "no verdict yet" and is the only value a
## run can hold while it is still in progress.
##
## SUCCESS is only ever produced when the program has finished AND Pip stands
## on the goal tile. Passing over the goal and leaving again is NOT_AT_GOAL.

enum Result { NONE, SUCCESS, BUMP, NOT_AT_GOAL, CAP_EXCEEDED, INVALID_PROGRAM }

const _IDS: Array[String] = [
	"none", "success", "bump", "not_at_goal", "cap_exceeded", "invalid_program",
]


static func is_valid(result: int) -> bool:
	return result >= 0 and result < _IDS.size()


## Stable string id, suitable for save data and test output.
static func id_of(result: int) -> String:
	if not is_valid(result):
		return ""
	return _IDS[result]


## True once the run has a verdict of any kind.
static func is_decided(result: int) -> bool:
	return result != Result.NONE and is_valid(result)
