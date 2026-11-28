class_name EditResult
extends RefCounted
## Outcome of one editor operation (or of a "can I?" check).
##
## `ok` says whether the request was valid. `changed` says whether it altered
## (or, for a check, WOULD alter) the program: dropping a block back where it
## already is is valid but changes nothing and creates no undo step.
##
## `reason` is a stable machine code. The UI turns it into a short, kind
## sentence ("Pip's program is full!"); this class never holds child-facing text.

enum Reason {
	NONE,
	TYPE_NOT_ALLOWED,
	LIMIT_REACHED,
	NESTED_REPEAT,
	UNKNOWN_BLOCK,
	BAD_DESTINATION,
	BAD_INDEX,
	COUNT_OUT_OF_RANGE,
	NOT_A_REPEAT,
	NOTHING_SELECTED,
	NOTHING_TO_UNDO,
	NOTHING_TO_REDO,
}

const _IDS: Array[String] = [
	"none", "type_not_allowed", "limit_reached", "nested_repeat", "unknown_block",
	"bad_destination", "bad_index", "count_out_of_range", "not_a_repeat",
	"nothing_selected", "nothing_to_undo", "nothing_to_redo",
]

var ok: bool = true
var changed: bool = false
var reason: int = Reason.NONE
## The block the operation created or acted on, when there is one.
var block_id: String = ""


static func success(did_change: bool, affected_block_id: String = "") -> EditResult:
	var result := EditResult.new()
	result.ok = true
	result.changed = did_change
	result.block_id = affected_block_id
	return result


static func refused(why: int, affected_block_id: String = "") -> EditResult:
	var result := EditResult.new()
	result.ok = false
	result.changed = false
	result.reason = why
	result.block_id = affected_block_id
	return result


static func reason_id(why: int) -> String:
	if why < 0 or why >= _IDS.size():
		return ""
	return _IDS[why]


## Technical description for logs and tests, not for the game screen.
func describe() -> String:
	if ok:
		return "ok (changed)" if changed else "ok (no change)"
	return "refused: %s" % reason_id(reason)
