class_name ProgramIssue
extends RefCounted
## One problem found while parsing or validating a program.
##
## `code` is the stable machine-readable reason. The UI maps codes to
## child-friendly sentences; `describe()` is a plain technical description for
## logs and tests, never for the game screen.

enum Code {
	NO_PROGRAM,
	NO_RULES,
	NOT_AN_OBJECT,
	MISSING_FIELD,
	WRONG_FIELD_TYPE,
	UNKNOWN_FIELD,
	UNSUPPORTED_SCHEMA_VERSION,
	MISSION_MISMATCH,
	EMPTY_PROGRAM,
	INVALID_ID,
	DUPLICATE_ID,
	UNKNOWN_BLOCK_TYPE,
	BLOCK_NOT_ALLOWED,
	REPEAT_COUNT_OUT_OF_RANGE,
	NESTED_REPEAT,
	TOO_DEEP,
	INVALID_CONTAINER,
	UNEXPECTED_COUNT,
	TOO_MANY_BLOCKS,
	TREE_TOO_LARGE,
	STRUCTURE_CORRUPT,
}

const _IDS: Array[String] = [
	"no_program", "no_rules", "not_an_object", "missing_field", "wrong_field_type",
	"unknown_field", "unsupported_schema_version", "mission_mismatch", "empty_program",
	"invalid_id", "duplicate_id", "unknown_block_type", "block_not_allowed",
	"repeat_count_out_of_range", "nested_repeat", "too_deep", "invalid_container",
	"unexpected_count", "too_many_blocks", "tree_too_large", "structure_corrupt",
]

var code: int = Code.STRUCTURE_CORRUPT
## Id of the offending block, or empty when the problem is not about one block.
var block_id: String = ""
## Extra technical detail (field name, offending value, limits).
var detail: String = ""


static func id_of(issue_code: int) -> String:
	if issue_code < 0 or issue_code >= _IDS.size():
		return ""
	return _IDS[issue_code]


func describe() -> String:
	var text: String = id_of(code)
	if block_id != "":
		text += " [block '%s']" % block_id
	if detail != "":
		text += ": " + detail
	return text
