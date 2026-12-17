extends GutTest
## EditFeedback (kind sentences for refused edits) and StarSummary.

const MF = preload("res://tests/support/mission_fixtures.gd")

var _m1: MissionDefinition = null
var _m4: MissionDefinition = null
var _text: Translations = null


func before_all() -> void:
	_m1 = MF.mission(MF.real_mission_dict("w1_m1_wake_up_pip"))
	_m4 = MF.mission(MF.real_mission_dict("w1_m4_repeat_the_steps"))
	_text = Translations.load_file("res://data/translations/en.json").table


# ----------------------------------------------------------------------- edits --

func test_a_successful_edit_has_no_message() -> void:
	assert_eq(EditFeedback.render(EditResult.success(true), _m1.rules, _text), "")
	assert_eq(EditFeedback.render(EditResult.success(false), _m1.rules, _text), "")


func test_a_successful_edit_gets_no_message_even_if_the_table_has_one() -> void:
	var odd: Translations = Translations.from_dict({"edit.none": "Something to say!"}).table
	assert_eq(EditFeedback.render(EditResult.success(true), _m1.rules, odd), "")


func test_a_missing_result_or_table_gives_nothing() -> void:
	assert_eq(EditFeedback.render(null, _m1.rules, _text), "")
	assert_eq(EditFeedback.render(EditResult.refused(EditResult.Reason.LIMIT_REACHED), _m1.rules, null), "")


func test_each_refusal_has_its_own_kind_sentence() -> void:
	var expected: Dictionary = {
		EditResult.Reason.TYPE_NOT_ALLOWED: "That block isn't ready for this mission yet.",
		EditResult.Reason.LIMIT_REACHED: "Pip's program is full! Take a block away first.",
		EditResult.Reason.NESTED_REPEAT: "A Repeat can't go inside another Repeat yet.",
		EditResult.Reason.UNKNOWN_BLOCK: "Pip can't find that block.",
		EditResult.Reason.BAD_DESTINATION: "That spot doesn't work. Try another place.",
		EditResult.Reason.BAD_INDEX: "That spot doesn't work. Try another place.",
		EditResult.Reason.NOT_A_REPEAT: "Only a Repeat block can do that.",
		EditResult.Reason.NOTHING_SELECTED: "Tap a block first, then press Delete.",
		EditResult.Reason.NOTHING_TO_UNDO: "There's nothing to undo yet.",
		EditResult.Reason.NOTHING_TO_REDO: "There's nothing to redo yet.",
	}
	for reason: int in expected:
		assert_eq(EditFeedback.render(EditResult.refused(reason), _m1.rules, _text), expected[reason],
				EditResult.reason_id(reason))


func test_the_repeat_range_comes_from_the_rules() -> void:
	var sentence: String = EditFeedback.render(EditResult.refused(EditResult.Reason.COUNT_OUT_OF_RANGE), _m4.rules, _text)
	assert_eq(sentence, "Repeat can be any number from %d to %d." % [_m4.rules.repeat_min, _m4.rules.repeat_max])


func test_the_block_limit_comes_from_the_rules() -> void:
	var table: Translations = Translations.from_dict({"edit.limit_reached": "Only {limit} blocks!"}).table
	assert_eq(EditFeedback.render(EditResult.refused(EditResult.Reason.LIMIT_REACHED), _m1.rules, table),
			"Only %d blocks!" % _m1.rules.max_blocks)


func test_without_rules_the_numbers_stay_visible() -> void:
	var sentence: String = EditFeedback.render(EditResult.refused(EditResult.Reason.COUNT_OUT_OF_RANGE), null, _text)
	assert_eq(sentence, "Repeat can be any number from {min} to {max}.")


func test_a_reason_with_no_text_gives_an_empty_string() -> void:
	var empty: Translations = Translations.from_dict({}).table
	assert_eq(EditFeedback.render(EditResult.refused(EditResult.Reason.LIMIT_REACHED), _m1.rules, empty), "")


func test_a_real_editor_refusal_gets_a_kind_sentence() -> void:
	var editor := ProgramEditor.new(_m1.rules)
	var result: EditResult = editor.tap_add("turn_left")  # Mission 1 allows only Move Forward
	assert_false(result.ok)
	assert_eq(EditFeedback.render(result, _m1.rules, _text), "That block isn't ready for this mission yet.")


func test_filling_the_editor_gets_the_full_program_sentence() -> void:
	var editor := ProgramEditor.new(_m1.rules)
	var result: EditResult = EditResult.success(true)
	for _i: int in _m1.rules.max_blocks + 1:
		result = editor.tap_add("forward")
	assert_false(result.ok)
	assert_eq(result.reason, EditResult.Reason.LIMIT_REACHED)
	assert_eq(EditFeedback.render(result, _m1.rules, _text), "Pip's program is full! Take a block away first.")


func test_undo_with_nothing_to_undo_is_kind() -> void:
	var editor := ProgramEditor.new(_m1.rules)
	assert_eq(EditFeedback.render(editor.undo(), _m1.rules, _text), "There's nothing to undo yet.")


# ----------------------------------------------------------------------- stars --

func test_a_mission_card_lists_the_three_goals_before_any_run() -> void:
	var lines: Array[Dictionary] = StarSummary.lines(null, _m4, _text)
	assert_eq(lines.size(), 3)
	assert_eq(lines[0]["text"], "Reach the flag!")
	assert_eq(lines[1]["text"], "Use %d blocks or fewer." % _m4.par_blocks)
	assert_eq(lines[2]["text"], "Pick up the bolt!")
	for line: Dictionary in lines:
		assert_false(line["earned"])


func test_the_goals_are_in_goal_par_bonus_order() -> void:
	var lines: Array[Dictionary] = StarSummary.lines(null, _m4, _text)
	assert_eq(lines[0]["bit"], MissionScore.STAR_GOAL)
	assert_eq(lines[1]["bit"], MissionScore.STAR_PAR)
	assert_eq(lines[2]["bit"], MissionScore.STAR_BONUS)


func test_a_perfect_run_earns_every_goal() -> void:
	var score: MissionScore = MissionPlay.evaluate(_m4, _m4.reference)
	for line: Dictionary in StarSummary.lines(score, _m4, _text):
		assert_true(line["earned"], line["text"])


func test_a_run_over_par_earns_only_the_goal_and_the_bolt() -> void:
	var program: Program = MF.program_for(_m1, "FFF")
	var score: MissionScore = MissionPlay.evaluate(_m1, program)
	score.par = 2  # pretend par was tighter
	var lines: Array[Dictionary] = StarSummary.lines(score, _m1, _text)
	assert_true(lines[0]["earned"])
	assert_false(lines[1]["earned"])
	assert_true(lines[2]["earned"])


func test_a_failed_run_earns_nothing() -> void:
	var score: MissionScore = MissionPlay.evaluate(_m1, MF.program_for(_m1, "FFFF"))
	for line: Dictionary in StarSummary.lines(score, _m1, _text):
		assert_false(line["earned"])


func test_the_summary_survives_missing_arguments() -> void:
	var lines: Array[Dictionary] = StarSummary.lines(null, null, null)
	assert_eq(lines.size(), 3)
	assert_eq(lines[0]["text"], "")
	assert_false(lines[0]["earned"])
