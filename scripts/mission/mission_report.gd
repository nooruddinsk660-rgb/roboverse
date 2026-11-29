class_name MissionReport
extends RefCounted
## Everything the mission validator found wrong. An empty report means the
## mission is sound.

var issues: Array[MissionIssue] = []


func add(code: int, detail: String = "") -> void:
	var issue := MissionIssue.new()
	issue.code = code
	issue.detail = detail
	issues.append(issue)


func is_valid() -> bool:
	return issues.is_empty()


func has_code(code: int) -> bool:
	for issue: MissionIssue in issues:
		if issue.code == code:
			return true
	return false


func codes() -> Array[int]:
	var out: Array[int] = []
	for issue: MissionIssue in issues:
		out.append(issue.code)
	return out


func describe_all() -> PackedStringArray:
	var out := PackedStringArray()
	for issue: MissionIssue in issues:
		out.append(issue.describe())
	return out
