class_name EditFeedback
extends RefCounted
## One kind sentence for an editor operation that was refused ("Pip's program is
## full!"). The editor itself only reports a stable reason code; this class
## turns the code into words.


## The sentence for a refused edit, or an empty string when the edit worked (or
## there was no result). Keys: edit.<reason id>; {min}, {max} and {limit} come
## from the mission rules.
static func render(result: EditResult, rules: ProgramRules, translations: Translations) -> String:
	if result == null or result.ok or translations == null:
		return ""
	var params: Dictionary = {}
	if rules != null:
		params["min"] = rules.repeat_min
		params["max"] = rules.repeat_max
		params["limit"] = rules.max_blocks
	return translations.format("edit.%s" % EditResult.reason_id(result.reason), params)
