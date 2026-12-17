class_name RunFeedback
extends RefCounted
## Turns a finished (or refused) run into the kind three-part message the PRD
## asks for: (1) what happened, (2) which instruction did it, (3) what to try.
##
## [method describe] decides WHAT happened (pure facts, no words).
## [method render] turns that into sentences using the translation table.
## The wording rules (short, never shaming, never technical) are enforced by tests
## over the whole text table.


## The three lines shown to the child. `which` and `try_this` may be empty.
class Lines extends RefCounted:
	var what: String = ""
	var which: String = ""
	var try_this: String = ""

	func is_empty() -> bool:
		return what.is_empty() and which.is_empty() and try_this.is_empty()


static func describe(mission: MissionDefinition, program: Program, score: MissionScore) -> FeedbackMessage:
	var message := FeedbackMessage.new()
	if mission != null:
		message.par = mission.par_blocks
		if mission.rules != null:
			message.repeat_min = mission.rules.repeat_min
			message.repeat_max = mission.rules.repeat_max
	if score == null or mission == null:
		return message

	if score.rejected:
		message.kind = _refusal_kind(score.report)
		return message

	match score.outcome:
		SimOutcome.Result.SUCCESS:
			message.kind = FeedbackMessage.Kind.SUCCESS
			message.par_missing = not score.is_within_par()
			message.bonus_missing = mission.grid.has_bonus() and not score.bonus_collected
		SimOutcome.Result.BUMP:
			_describe_bump(message, mission, program, score)
		SimOutcome.Result.NOT_AT_GOAL:
			_describe_not_at_goal(message, mission, program, score)
		SimOutcome.Result.CAP_EXCEEDED:
			message.kind = FeedbackMessage.Kind.CAP_EXCEEDED
			_point_at(message, program, score.failing_block_id)
	return message


## Sentences for a message. Keys: feedback.<kind>.what / .which / .which_loop /
## .try / .try_suggest / .try_par / .try_bonus. A missing key gives an empty line.
static func render(message: FeedbackMessage, translations: Translations) -> Lines:
	var lines := Lines.new()
	if message == null or translations == null:
		return lines
	var base: String = "feedback.%s" % message.id()
	var params: Dictionary = {
		"instruction": message.instruction,
		"block": translations.text("block.%s" % message.block_type) if not message.block_type.is_empty() else "",
		"pass": message.repeat_pass,
		"total": message.repeat_total,
		"suggested": translations.text("block.%s" % message.suggested_block_type) if not message.suggested_block_type.is_empty() else "",
		"par": message.par,
		"min": message.repeat_min,
		"max": message.repeat_max,
	}

	lines.what = translations.format(base + ".what", params)

	if message.instruction > 0:
		var loop_key: String = base + ".which_loop"
		if message.repeat_pass > 0 and message.repeat_total > 0 and translations.has(loop_key):
			lines.which = translations.format(loop_key, params)
		else:
			lines.which = translations.format(base + ".which", params)

	if message.is_success():
		if message.par_missing:
			lines.try_this = translations.format(base + ".try_par", params)
		elif message.bonus_missing:
			lines.try_this = translations.format(base + ".try_bonus", params)
	else:
		var suggest_key: String = base + ".try_suggest"
		var name: String = String(params["suggested"])
		if not message.suggested_block_type.is_empty() and not name.is_empty() and translations.has(suggest_key):
			lines.try_this = translations.format(suggest_key, params)
		else:
			lines.try_this = translations.format(base + ".try", params)
	return lines


# ----------------------------------------------------------------- internals --

static func _describe_bump(message: FeedbackMessage, mission: MissionDefinition, program: Program,
		score: MissionScore) -> void:
	_point_at(message, program, score.failing_block_id)
	message.repeat_pass = score.repeat_pass
	message.repeat_total = score.repeat_total
	if score.last_safe_position == mission.grid.get_goal():
		message.kind = FeedbackMessage.Kind.BUMP_AFTER_GOAL
		return
	if score.failure_reason == ActionRecord.BumpReason.OUT_OF_BOUNDS:
		message.kind = FeedbackMessage.Kind.BUMP_EDGE
	else:
		message.kind = FeedbackMessage.Kind.BUMP_WALL
	message.suggested_block_type = HintAdvisor.allowed_type(mission,
			RouteFinder.next_command(mission.grid, score.last_safe_position, score.last_safe_heading))


static func _describe_not_at_goal(message: FeedbackMessage, mission: MissionDefinition, program: Program,
		score: MissionScore) -> void:
	if score.passed_goal and not score.left_goal_block_id.is_empty():
		message.kind = FeedbackMessage.Kind.PASSED_GOAL
		_point_at(message, program, score.left_goal_block_id)
		return
	message.kind = FeedbackMessage.Kind.STOPPED_SHORT
	message.suggested_block_type = HintAdvisor.allowed_type(mission,
			RouteFinder.next_command(mission.grid, score.final_position, score.final_heading))


## Fills instruction number, block type and highlight for a block id. A missing
## program or id leaves the instruction at 0.
static func _point_at(message: FeedbackMessage, program: Program, block_id: String) -> void:
	if program == null or block_id.is_empty():
		return
	message.instruction = program.display_number(block_id)
	var block: BlockNode = program.find_block(block_id)
	if block != null:
		message.block_type = block.type
		message.highlight_block_id = block.id


## Priority when several problems are reported at once, most basic first:
## empty > too big > not allowed > repeat count > nesting > anything else.
static func _refusal_kind(report: ValidationReport) -> int:
	if report == null:
		return FeedbackMessage.Kind.REJECTED_OTHER
	if report.has_code(ProgramIssue.Code.EMPTY_PROGRAM):
		return FeedbackMessage.Kind.REJECTED_EMPTY
	if report.has_code(ProgramIssue.Code.TOO_MANY_BLOCKS) or report.has_code(ProgramIssue.Code.TREE_TOO_LARGE):
		return FeedbackMessage.Kind.REJECTED_FULL
	if report.has_code(ProgramIssue.Code.BLOCK_NOT_ALLOWED) or report.has_code(ProgramIssue.Code.UNKNOWN_BLOCK_TYPE):
		return FeedbackMessage.Kind.REJECTED_BLOCK
	if report.has_code(ProgramIssue.Code.REPEAT_COUNT_OUT_OF_RANGE):
		return FeedbackMessage.Kind.REJECTED_REPEAT
	if report.has_code(ProgramIssue.Code.NESTED_REPEAT) or report.has_code(ProgramIssue.Code.TOO_DEEP):
		return FeedbackMessage.Kind.REJECTED_NESTED
	return FeedbackMessage.Kind.REJECTED_OTHER
