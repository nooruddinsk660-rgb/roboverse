class_name MissionIssue
extends RefCounted
## One problem the mission validator found in a mission's design.

enum Code {
	NO_FORWARD_BLOCK,
	NO_BONUS_BOLT,
	GOAL_UNREACHABLE,
	BONUS_UNREACHABLE,
	PAR_ABOVE_MAX,
	REFERENCE_INVALID,
	REFERENCE_DOES_NOT_REACH_GOAL,
	REFERENCE_MISSES_BONUS,
	REFERENCE_OVER_PAR,
}

const _IDS: Array[String] = [
	"no_forward_block", "no_bonus_bolt", "goal_unreachable", "bonus_unreachable",
	"par_above_max", "reference_invalid", "reference_does_not_reach_goal",
	"reference_misses_bonus", "reference_over_par",
]

var code: int = Code.REFERENCE_INVALID
var detail: String = ""


static func id_of(issue_code: int) -> String:
	if issue_code < 0 or issue_code >= _IDS.size():
		return ""
	return _IDS[issue_code]


func describe() -> String:
	var text: String = id_of(code)
	if detail != "":
		text += ": " + detail
	return text
