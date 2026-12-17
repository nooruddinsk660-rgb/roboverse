class_name Hint
extends RefCounted
## One hint, as data: which situation the child is in, how strong the hint is,
## what to highlight and which sentence to show.
##
## Level 1 is a conceptual nudge (text only, nothing is highlighted). Level 2
## names a helpful next action and highlights it. Text comes from the
## translation table by key, most specific key first, so a mission can word a
## situation its own way and every other mission falls back to the generic text.

enum Situation {
	SOLVED,
	EMPTY_PROGRAM,
	NOT_RUN_YET,
	BUMPED,
	BUMPED_AFTER_GOAL,
	STOPPED_SHORT,
	PASSED_GOAL,
	TOO_MANY_MOVES,
	TRY_REPEAT,
}

const _IDS: Array[String] = [
	"solved", "empty", "not_run", "bumped", "bumped_after_goal",
	"stopped_short", "passed_goal", "too_many_moves", "try_repeat",
]

## 1 (nudge) or 2 (highlighted next action).
var level: int = 1
var situation: int = Situation.NOT_RUN_YET
var mission_id: String = ""
var action: HintAction = HintAction.none()
## The block type the sentence may name ("forward", "turn_left", ...), or empty.
var suggested_block_type: String = ""


static func situation_id(which: int) -> String:
	if which < 0 or which >= _IDS.size():
		return ""
	return _IDS[which]


static func situation_count() -> int:
	return _IDS.size()


## Candidate translation keys, most specific first.
##   level 1:            hint.<mission>.<situation>.1, hint.<situation>.1
##   level 2, suggested: ...2s variants first, then the ...2 variants
##   level 2, plain:     hint.<mission>.<situation>.2, hint.<situation>.2
func text_keys() -> Array[String]:
	var id: String = situation_id(situation)
	var keys: Array[String] = []
	var specific: String = "hint.%s.%s" % [mission_id, id]
	var generic: String = "hint.%s" % id
	if level < 2:
		if not mission_id.is_empty():
			keys.append(specific + ".1")
		keys.append(generic + ".1")
		return keys
	if not suggested_block_type.is_empty():
		if not mission_id.is_empty():
			keys.append(specific + ".2s")
		keys.append(generic + ".2s")
	if not mission_id.is_empty():
		keys.append(specific + ".2")
	keys.append(generic + ".2")
	return keys


## The sentence to show: the first candidate key that exists, with {suggested}
## replaced by the block's display name. When the table has no display name for
## the suggested block, the "...2s" texts (which would read oddly) are skipped.
func render(translations: Translations) -> String:
	if translations == null:
		return ""
	var name: String = ""
	if not suggested_block_type.is_empty():
		name = translations.text("block.%s" % suggested_block_type)
	for key: String in text_keys():
		if key.ends_with(".2s") and name.is_empty():
			continue
		if translations.has(key):
			return translations.format(key, {"suggested": name})
	return ""
