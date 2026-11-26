class_name ValidationReport
extends RefCounted
## Everything found wrong with a program. An empty report means valid.

## Stop collecting after this many so a badly broken program stays manageable.
const MAX_ISSUES: int = 30

var issues: Array[ProgramIssue] = []


func add(code: int, block_id: String = "", detail: String = "") -> void:
	if issues.size() >= MAX_ISSUES:
		return
	var issue := ProgramIssue.new()
	issue.code = code
	issue.block_id = block_id
	issue.detail = detail
	issues.append(issue)


func is_valid() -> bool:
	return issues.is_empty()


func has_code(code: int) -> bool:
	for issue: ProgramIssue in issues:
		if issue.code == code:
			return true
	return false


## The codes in the order they were found.
func codes() -> Array[int]:
	var out: Array[int] = []
	for issue: ProgramIssue in issues:
		out.append(issue.code)
	return out


func first() -> ProgramIssue:
	return null if issues.is_empty() else issues[0]


func issues_for_block(block_id: String) -> Array[ProgramIssue]:
	var out: Array[ProgramIssue] = []
	for issue: ProgramIssue in issues:
		if issue.block_id == block_id:
			out.append(issue)
	return out


func describe_all() -> PackedStringArray:
	var out := PackedStringArray()
	for issue: ProgramIssue in issues:
		out.append(issue.describe())
	return out
