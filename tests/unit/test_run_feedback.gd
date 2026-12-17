extends GutTest
## RunFeedback: what happened (facts) and the three kind sentences built from it.

const MF = preload("res://tests/support/mission_fixtures.gd")

var _m1: MissionDefinition = null
var _m2: MissionDefinition = null
var _m4: MissionDefinition = null
var _m5: MissionDefinition = null
var _text: Translations = null


func before_all() -> void:
	_m1 = MF.mission(MF.real_mission_dict("w1_m1_wake_up_pip"))
	_m2 = MF.mission(MF.real_mission_dict("w1_m2_turn_at_the_sign"))
	_m4 = MF.mission(MF.real_mission_dict("w1_m4_repeat_the_steps"))
	_m5 = MF.mission(MF.real_mission_dict("w1_m5_workshop_delivery"))
	_text = Translations.load_file("res://data/translations/en.json").table


func _custom(rows: Array, blocks: Array, limit: int = 12, par: int = 3) -> MissionDefinition:
	var data: Dictionary = MF.base_dict()
	data["layout"] = rows
	data["allowed_blocks"] = blocks
	data["max_blocks"] = limit
	data["par_blocks"] = par
	if blocks.has("repeat"):
		data["repeat"] = {"min": 2, "max": 9, "allow_nesting": false}
	return MF.mission(data)


func _describe(mission: MissionDefinition, text: String) -> FeedbackMessage:
	var program: Program = MF.program_for(mission, text)
	return RunFeedback.describe(mission, program, MissionPlay.evaluate(mission, program))


func _lines(mission: MissionDefinition, text: String) -> RunFeedback.Lines:
	return RunFeedback.render(_describe(mission, text), _text)


func _refused(mission: MissionDefinition, codes: Array) -> FeedbackMessage:
	var report := ValidationReport.new()
	for code: int in codes:
		report.add(code)
	var program: Program = MF.program_for(mission, "F")
	return RunFeedback.describe(mission, program, MissionPlay.score_rejected(mission, program, report))


# ---------------------------------------------------------------------- success --

func test_a_perfect_run_has_nothing_to_improve() -> void:
	var message: FeedbackMessage = _describe(_m1, "FFF")
	assert_eq(message.kind, FeedbackMessage.Kind.SUCCESS)
	assert_false(message.par_missing)
	assert_false(message.bonus_missing)
	var lines: RunFeedback.Lines = RunFeedback.render(message, _text)
	assert_eq(lines.what, "Pip made it!")
	assert_eq(lines.which, "")
	assert_eq(lines.try_this, "")


func test_a_success_over_par_invites_a_shorter_program() -> void:
	var message: FeedbackMessage = _describe(_m2, "FRFLFLR")  # 7 blocks, par is 5
	assert_eq(message.kind, FeedbackMessage.Kind.SUCCESS)
	assert_true(message.par_missing)
	assert_eq(RunFeedback.render(message, _text).try_this, "Try again with 5 blocks or fewer for another star!")


func test_a_success_without_the_bolt_invites_picking_it_up() -> void:
	var mission: MissionDefinition = _custom(["S.G", ".*."], ["forward"])
	var message: FeedbackMessage = _describe(mission, "FF")
	assert_eq(message.kind, FeedbackMessage.Kind.SUCCESS)
	assert_false(message.par_missing)
	assert_true(message.bonus_missing)
	assert_eq(RunFeedback.render(message, _text).try_this, "Try to pick up the bolt for another star!")


func test_the_par_invitation_comes_before_the_bolt_invitation() -> void:
	var mission: MissionDefinition = _custom(["S.G", ".*."], ["forward"], 12, 1)
	var message: FeedbackMessage = _describe(mission, "FF")
	assert_true(message.par_missing and message.bonus_missing)
	assert_string_contains(RunFeedback.render(message, _text).try_this, "blocks or fewer")


func test_a_success_has_no_instruction_line() -> void:
	assert_eq(_describe(_m2, "FRFLFLR").instruction, 0)


# -------------------------------------------------------------------------- bumps --

func test_a_wall_bump_names_the_instruction_and_suggests_a_turn() -> void:
	var message: FeedbackMessage = _describe(_m2, "FF")
	assert_eq(message.kind, FeedbackMessage.Kind.BUMP_WALL)
	assert_eq(message.instruction, 2)
	assert_eq(message.block_type, "forward")
	assert_eq(message.highlight_block_id, "b2")
	assert_eq(message.suggested_block_type, "turn_right")
	var lines: RunFeedback.Lines = RunFeedback.render(message, _text)
	assert_eq(lines.what, "Pip bumped into a wall!")
	assert_eq(lines.which, "Instruction 2 tried to move Pip into a blocked tile.")
	assert_eq(lines.try_this, "Try a Turn Right before moving forward.")


func test_an_edge_bump_is_told_apart() -> void:
	var mission: MissionDefinition = _custom(["S.G"], ["forward", "turn_left", "turn_right"])
	var message: FeedbackMessage = _describe(mission, "LF")
	assert_eq(message.kind, FeedbackMessage.Kind.BUMP_EDGE)
	var lines: RunFeedback.Lines = RunFeedback.render(message, _text)
	assert_eq(lines.what, "Pip bumped into the edge of the map!")
	assert_eq(lines.which, "Instruction 2 tried to move Pip off the map.")
	assert_eq(lines.try_this, "Try a Turn Right before moving forward.")


func test_a_bump_after_reaching_the_flag_says_so() -> void:
	var message: FeedbackMessage = _describe(_m1, "FFFF")
	assert_eq(message.kind, FeedbackMessage.Kind.BUMP_AFTER_GOAL)
	assert_eq(message.instruction, 4)
	assert_eq(message.suggested_block_type, "")
	var lines: RunFeedback.Lines = RunFeedback.render(message, _text)
	assert_eq(lines.what, "Pip reached the flag, then kept going!")
	assert_eq(lines.which, "Instruction 4 moved Pip into a wall.")
	assert_eq(lines.try_this, "Take that block away so Pip stops on the flag.")


func test_a_bump_inside_a_loop_names_the_pass() -> void:
	var message: FeedbackMessage = _describe(_m4, "2[F]")
	assert_eq(message.kind, FeedbackMessage.Kind.BUMP_WALL)
	assert_eq(message.instruction, 2, "the Repeat is instruction 1, the Forward inside it is 2")
	assert_eq(message.repeat_pass, 2)
	assert_eq(message.repeat_total, 2)
	assert_eq(RunFeedback.render(message, _text).which, "Instruction 2 bumped Pip into a wall on loop 2 of 2.")


func test_the_loop_pass_is_used_for_a_long_loop() -> void:
	var message: FeedbackMessage = _describe(_m5, "5[F]")
	assert_eq(RunFeedback.render(message, _text).which, "Instruction 2 bumped Pip into a wall on loop 5 of 5.")


func test_a_bump_after_the_flag_inside_a_loop_names_the_pass() -> void:
	var mission: MissionDefinition = _custom(["#SG#"], ["forward", "repeat"])
	var message: FeedbackMessage = _describe(mission, "4[F]")
	assert_eq(message.kind, FeedbackMessage.Kind.BUMP_AFTER_GOAL)
	assert_eq(RunFeedback.render(message, _text).which, "Instruction 2 moved Pip into a wall on loop 2 of 4.")


func test_a_bump_suggestion_is_dropped_when_the_mission_lacks_the_block() -> void:
	var mission: MissionDefinition = _custom(["S#", ".G"], ["forward"])
	var message: FeedbackMessage = _describe(mission, "F")
	assert_eq(message.suggested_block_type, "")
	assert_eq(RunFeedback.render(message, _text).try_this, "Try changing the route before moving forward.")


func test_an_instruction_after_a_loop_is_numbered_after_the_loop_body() -> void:
	# 2[R]L F...: numbers are 1 Repeat, 2 Turn Right, 3 Turn Left, 4 Forward.
	var mission: MissionDefinition = _custom(["S#G", "###"], ["forward", "turn_left", "turn_right", "repeat"])
	var message: FeedbackMessage = _describe(mission, "2[R]LF")
	assert_eq(message.kind, FeedbackMessage.Kind.BUMP_WALL)
	assert_eq(message.instruction, 4)


# ------------------------------------------------------ stopped short, passed goal --

func test_stopping_early_suggests_the_next_step() -> void:
	var message: FeedbackMessage = _describe(_m1, "FF")
	assert_eq(message.kind, FeedbackMessage.Kind.STOPPED_SHORT)
	assert_eq(message.instruction, 0)
	var lines: RunFeedback.Lines = RunFeedback.render(message, _text)
	assert_eq(lines.what, "Pip stopped before the flag.")
	assert_eq(lines.which, "")
	assert_eq(lines.try_this, "Try adding a Move Forward at the end.")


func test_stopping_early_without_an_allowed_suggestion_stays_general() -> void:
	var mission: MissionDefinition = _custom(["S.", "#G"], ["forward"])
	var message: FeedbackMessage = _describe(mission, "F")
	assert_eq(message.kind, FeedbackMessage.Kind.STOPPED_SHORT)
	assert_eq(message.suggested_block_type, "")
	assert_eq(RunFeedback.render(message, _text).try_this, "Look at where Pip stopped, then add blocks to reach the flag.")


func test_walking_off_the_flag_names_the_instruction_that_did_it() -> void:
	var mission: MissionDefinition = _custom(["#S*G..#"], ["forward"])
	var message: FeedbackMessage = _describe(mission, "FFF")
	assert_eq(message.kind, FeedbackMessage.Kind.PASSED_GOAL)
	assert_eq(message.instruction, 3)
	assert_eq(message.highlight_block_id, "b3")
	var lines: RunFeedback.Lines = RunFeedback.render(message, _text)
	assert_eq(lines.what, "Pip passed the flag but didn't stop there!")
	assert_eq(lines.which, "Instruction 3 moved Pip away from the flag.")
	assert_eq(lines.try_this, "Try stopping Pip right on the flag.")


func test_too_many_moves_is_gentle_and_has_no_which_line() -> void:
	var mission: MissionDefinition = _custom(["S.G"], ["turn_left", "repeat"], 64)
	var message: FeedbackMessage = _describe(mission, "9[" + "L".repeat(56) + "]")
	assert_eq(message.kind, FeedbackMessage.Kind.CAP_EXCEEDED)
	assert_ne(message.highlight_block_id, "")
	var lines: RunFeedback.Lines = RunFeedback.render(message, _text)
	assert_eq(lines.what, "Pip got tired after too many moves!")
	assert_eq(lines.which, "", "this kind has no instruction sentence")
	assert_eq(lines.try_this, "Try a shorter program.")


# ------------------------------------------------------------------ refusals --

func test_an_empty_program_is_refused_kindly() -> void:
	var program := Program.new()
	program.mission_id = _m1.id
	var message: FeedbackMessage = RunFeedback.describe(_m1, program, MissionPlay.evaluate(_m1, program))
	assert_eq(message.kind, FeedbackMessage.Kind.REJECTED_EMPTY)
	assert_true(message.is_refusal())
	var lines: RunFeedback.Lines = RunFeedback.render(message, _text)
	assert_eq(lines.what, "Pip needs some blocks first!")
	assert_eq(lines.try_this, "Tap a block to add it.")


func test_a_too_long_program_is_refused_as_full() -> void:
	var message: FeedbackMessage = _describe(_m1, "F".repeat(30))
	assert_eq(message.kind, FeedbackMessage.Kind.REJECTED_FULL)
	assert_eq(RunFeedback.render(message, _text).what, "Pip's program is full!")


func test_a_block_the_mission_does_not_allow_is_refused() -> void:
	var message: FeedbackMessage = _describe(_m1, "FLF")
	assert_eq(message.kind, FeedbackMessage.Kind.REJECTED_BLOCK)
	assert_eq(RunFeedback.render(message, _text).what, "Pip doesn't know that block yet!")


func test_a_repeat_count_out_of_range_names_the_allowed_numbers() -> void:
	var message: FeedbackMessage = _describe(_m4, "1[F]")
	assert_eq(message.kind, FeedbackMessage.Kind.REJECTED_REPEAT)
	assert_eq(message.repeat_min, _m4.rules.repeat_min)
	assert_eq(message.repeat_max, _m4.rules.repeat_max)
	var lines: RunFeedback.Lines = RunFeedback.render(message, _text)
	assert_eq(lines.try_this, "Pick a number from %d to %d." % [_m4.rules.repeat_min, _m4.rules.repeat_max])


func test_a_repeat_inside_a_repeat_is_refused_kindly() -> void:
	# The text parser would stop this program itself, so build the tree by hand.
	var outer: BlockNode = BlockNode.repeat("outer", 2)
	var inner: BlockNode = BlockNode.repeat("inner", 2)
	inner.body.append(BlockNode.primitive("step", "forward"))
	outer.body.append(inner)
	var program := Program.new()
	program.mission_id = _m4.id
	program.blocks.append(outer)
	var message: FeedbackMessage = RunFeedback.describe(_m4, program, MissionPlay.evaluate(_m4, program))
	assert_eq(message.kind, FeedbackMessage.Kind.REJECTED_NESTED)
	assert_eq(RunFeedback.render(message, _text).what, "A Repeat can't go inside another Repeat yet!")


func test_any_other_refusal_is_general() -> void:
	var message: FeedbackMessage = _refused(_m1, [ProgramIssue.Code.DUPLICATE_ID])
	assert_eq(message.kind, FeedbackMessage.Kind.REJECTED_OTHER)
	assert_eq(RunFeedback.render(message, _text).what, "Pip can't read this program yet.")


func test_a_refusal_without_a_report_is_general() -> void:
	var program: Program = MF.program_for(_m1, "F")
	var score: MissionScore = MissionPlay.score_rejected(_m1, program, null)
	assert_eq(RunFeedback.describe(_m1, program, score).kind, FeedbackMessage.Kind.REJECTED_OTHER)


func test_refusal_priority_starts_with_the_most_basic_problem() -> void:
	var c: Dictionary = {
		"empty": ProgramIssue.Code.EMPTY_PROGRAM, "full": ProgramIssue.Code.TOO_MANY_BLOCKS,
		"size": ProgramIssue.Code.TREE_TOO_LARGE, "block": ProgramIssue.Code.BLOCK_NOT_ALLOWED,
		"unknown": ProgramIssue.Code.UNKNOWN_BLOCK_TYPE, "count": ProgramIssue.Code.REPEAT_COUNT_OUT_OF_RANGE,
		"nested": ProgramIssue.Code.NESTED_REPEAT, "deep": ProgramIssue.Code.TOO_DEEP,
		"dup": ProgramIssue.Code.DUPLICATE_ID,
	}
	assert_eq(_refused(_m4, [c["dup"], c["nested"], c["count"], c["block"], c["full"], c["empty"]]).kind, FeedbackMessage.Kind.REJECTED_EMPTY)
	assert_eq(_refused(_m4, [c["dup"], c["nested"], c["count"], c["block"], c["full"]]).kind, FeedbackMessage.Kind.REJECTED_FULL)
	assert_eq(_refused(_m4, [c["dup"], c["nested"], c["count"], c["block"]]).kind, FeedbackMessage.Kind.REJECTED_BLOCK)
	assert_eq(_refused(_m4, [c["dup"], c["nested"], c["count"]]).kind, FeedbackMessage.Kind.REJECTED_REPEAT)
	assert_eq(_refused(_m4, [c["dup"], c["nested"]]).kind, FeedbackMessage.Kind.REJECTED_NESTED)
	assert_eq(_refused(_m4, [c["dup"]]).kind, FeedbackMessage.Kind.REJECTED_OTHER)


func test_each_refusal_cause_maps_to_its_kind() -> void:
	assert_eq(_refused(_m4, [ProgramIssue.Code.TREE_TOO_LARGE]).kind, FeedbackMessage.Kind.REJECTED_FULL)
	assert_eq(_refused(_m4, [ProgramIssue.Code.UNKNOWN_BLOCK_TYPE]).kind, FeedbackMessage.Kind.REJECTED_BLOCK)
	assert_eq(_refused(_m4, [ProgramIssue.Code.TOO_DEEP]).kind, FeedbackMessage.Kind.REJECTED_NESTED)


func test_a_refusal_carries_no_highlight_or_instruction() -> void:
	var message: FeedbackMessage = _describe(_m1, "FLF")
	assert_eq(message.instruction, 0)
	assert_eq(message.highlight_block_id, "")


# ---------------------------------------------------------------- unknown / safety --

func test_a_missing_score_or_mission_gives_the_unknown_kind() -> void:
	assert_eq(RunFeedback.describe(_m1, null, null).kind, FeedbackMessage.Kind.UNKNOWN)
	assert_eq(RunFeedback.describe(null, null, MissionScore.new()).kind, FeedbackMessage.Kind.UNKNOWN)
	assert_eq(RunFeedback.describe(null, null, null).kind, FeedbackMessage.Kind.UNKNOWN)


func test_a_run_that_has_not_finished_gives_the_unknown_kind() -> void:
	assert_eq(RunFeedback.describe(_m1, MF.program_for(_m1, "FFF"), MissionScore.new()).kind, FeedbackMessage.Kind.UNKNOWN)


func test_the_unknown_kind_still_has_kind_words() -> void:
	var lines: RunFeedback.Lines = RunFeedback.render(FeedbackMessage.new(), _text)
	assert_eq(lines.what, "Let's try that again!")
	assert_eq(lines.try_this, "Press Run to see what Pip does.")


func test_the_numbers_for_sentences_come_from_the_mission() -> void:
	var message: FeedbackMessage = RunFeedback.describe(_m4, null, null)
	assert_eq(message.par, _m4.par_blocks)
	assert_eq(message.repeat_min, _m4.rules.repeat_min)
	assert_eq(message.repeat_max, _m4.rules.repeat_max)


func test_rendering_with_nothing_is_empty_and_safe() -> void:
	assert_true(RunFeedback.render(null, _text).is_empty())
	assert_true(RunFeedback.render(FeedbackMessage.new(), null).is_empty())
	assert_false(RunFeedback.render(_describe(_m2, "FF"), _text).is_empty())


func test_the_loop_sentence_falls_back_when_a_table_has_no_loop_text() -> void:
	var plain: Translations = Translations.from_dict({
		"feedback.bump_wall.what": "W", "feedback.bump_wall.which": "Instruction {instruction}.",
	}).table
	var lines: RunFeedback.Lines = RunFeedback.render(_describe(_m4, "2[F]"), plain)
	assert_eq(lines.which, "Instruction 2.")


func test_a_missing_sentence_is_an_empty_line_not_an_error() -> void:
	var sparse: Translations = Translations.from_dict({"feedback.bump_wall.what": "W"}).table
	var lines: RunFeedback.Lines = RunFeedback.render(_describe(_m2, "FF"), sparse)
	assert_eq(lines.what, "W")
	assert_eq(lines.which, "")
	assert_eq(lines.try_this, "")


func test_kind_ids_are_complete_and_unique() -> void:
	var seen: Dictionary = {}
	for kind: int in FeedbackMessage.kind_count():
		var id: String = FeedbackMessage.kind_id(kind)
		assert_ne(id, "")
		assert_false(seen.has(id), "duplicate id " + id)
		seen[id] = true
	assert_eq(FeedbackMessage.kind_count(), 14)
	assert_eq(FeedbackMessage.kind_id(-1), "")
	assert_eq(FeedbackMessage.kind_id(99), "")


func test_the_message_helpers_agree_with_the_kind() -> void:
	var success := FeedbackMessage.new()
	success.kind = FeedbackMessage.Kind.SUCCESS
	assert_true(success.is_success())
	assert_false(success.is_refusal())
	var refusal := FeedbackMessage.new()
	refusal.kind = FeedbackMessage.Kind.REJECTED_OTHER
	assert_true(refusal.is_refusal())
	var bump := FeedbackMessage.new()
	bump.kind = FeedbackMessage.Kind.BUMP_WALL
	assert_false(bump.is_refusal())
	assert_eq(bump.id(), "bump_wall")
