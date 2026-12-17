class_name FeedbackMessage
extends RefCounted
## What happened in a run (or why a program was refused), as plain data. The
## words come later, from the translation table, in RunFeedback.render. This
## class never holds child-facing text.

enum Kind {
	UNKNOWN,
	SUCCESS,
	BUMP_WALL,
	BUMP_EDGE,
	BUMP_AFTER_GOAL,
	STOPPED_SHORT,
	PASSED_GOAL,
	CAP_EXCEEDED,
	REJECTED_EMPTY,
	REJECTED_FULL,
	REJECTED_BLOCK,
	REJECTED_REPEAT,
	REJECTED_NESTED,
	REJECTED_OTHER,
}

const _IDS: Array[String] = [
	"unknown", "success", "bump_wall", "bump_edge", "bump_after_goal", "stopped_short",
	"passed_goal", "cap_exceeded", "rejected_empty", "rejected_full", "rejected_block",
	"rejected_repeat", "rejected_nested", "rejected_other",
]

var kind: int = Kind.UNKNOWN
## The instruction the sentence is about, as the child numbers blocks (1 = the
## first block from the top). 0 when no single instruction is involved.
var instruction: int = 0
## Type of that instruction's block ("forward", ...), or empty.
var block_type: String = ""
## When the instruction is inside a Repeat: which pass, out of how many (else 0).
var repeat_pass: int = 0
var repeat_total: int = 0
## The block the screen should pulse (a block id), or empty.
var highlight_block_id: String = ""
## A block type that would help (always one the mission allows), or empty.
var suggested_block_type: String = ""
## SUCCESS only: the run did not earn the par star / the bolt star.
var par_missing: bool = false
var bonus_missing: bool = false
## Numbers the sentences may mention.
var par: int = 0
var repeat_min: int = 0
var repeat_max: int = 0


static func kind_id(which: int) -> String:
	if which < 0 or which >= _IDS.size():
		return ""
	return _IDS[which]


static func kind_count() -> int:
	return _IDS.size()


func id() -> String:
	return kind_id(kind)


func is_success() -> bool:
	return kind == Kind.SUCCESS


## The program was refused before it ran.
func is_refusal() -> bool:
	return kind >= Kind.REJECTED_EMPTY
