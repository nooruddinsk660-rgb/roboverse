extends GutTest
## HintAdvisor and the Hint data: which hint, how strong, what it highlights.

const MF = preload("res://tests/support/mission_fixtures.gd")

var _m1: MissionDefinition = null
var _m2: MissionDefinition = null
var _m3: MissionDefinition = null
var _m4: MissionDefinition = null
var _m5: MissionDefinition = null
var _text: Translations = null


func before_all() -> void:
	_m1 = MF.mission(MF.real_mission_dict("w1_m1_wake_up_pip"))
	_m2 = MF.mission(MF.real_mission_dict("w1_m2_turn_at_the_sign"))
	_m3 = MF.mission(MF.real_mission_dict("w1_m3_follow_the_route"))
	_m4 = MF.mission(MF.real_mission_dict("w1_m4_repeat_the_steps"))
	_m5 = MF.mission(MF.real_mission_dict("w1_m5_workshop_delivery"))
	_text = Translations.load_file("res://data/translations/en.json").table


## Runs `text` on the mission and asks for a hint at `level`, as the game would
## right after the run.
func _advise(mission: MissionDefinition, text: String, level: int = 2) -> Hint:
	var program: Program = MF.program_for(mission, text)
	var attempt: MissionScore = MissionPlay.evaluate(mission, program)
	return HintAdvisor.advise(mission, program, attempt, program, level)


func _custom(rows: Array, blocks: Array, heading: String = "E", limit: int = 12) -> MissionDefinition:
	var data: Dictionary = MF.base_dict()
	data["layout"] = rows
	data["allowed_blocks"] = blocks
	data["start_heading"] = heading
	data["max_blocks"] = limit
	data["par_blocks"] = 3
	if blocks.has("repeat"):
		data["repeat"] = {"min": 2, "max": 9, "allow_nesting": false}
	return MF.mission(data)


# --------------------------------------------------------------- empty program --

func test_an_empty_program_gets_the_first_block_of_the_route() -> void:
	var hint: Hint = HintAdvisor.advise(_m2, Program.new(), null, null, 2)
	assert_eq(hint.situation, Hint.Situation.EMPTY_PROGRAM)
	assert_eq(hint.suggested_block_type, "forward")
	assert_eq(hint.action.type, HintAction.Type.PALETTE_BLOCK)
	assert_eq(hint.action.block_type, "forward")


func test_a_missing_program_counts_as_empty() -> void:
	assert_eq(HintAdvisor.advise(_m1, null, null, null, 2).situation, Hint.Situation.EMPTY_PROGRAM)


func test_the_first_block_can_be_a_turn() -> void:
	var mission: MissionDefinition = _custom([".....", "..S.G", "....."], ["forward", "turn_left", "turn_right"], "N")
	var hint: Hint = HintAdvisor.advise(mission, Program.new(), null, null, 2)
	assert_eq(hint.suggested_block_type, "turn_right", "facing north, the flag is to the east")


func test_a_first_turn_the_mission_does_not_allow_falls_back_to_forward() -> void:
	var mission: MissionDefinition = _custom(["S#", ".G"], ["forward"])
	var hint: Hint = HintAdvisor.advise(mission, Program.new(), null, null, 2)
	assert_eq(hint.suggested_block_type, "forward")
	assert_eq(hint.action.block_type, "forward")


func test_the_empty_program_hint_never_names_a_block_the_mission_lacks() -> void:
	for mission: MissionDefinition in [_m1, _m2, _m3, _m4, _m5]:
		var hint: Hint = HintAdvisor.advise(mission, Program.new(), null, null, 2)
		assert_true(mission.rules.allows(hint.suggested_block_type), mission.id)


# ------------------------------------------------------------- level behaviour --

func test_level_one_never_highlights_anything() -> void:
	for text: String in ["FF", "FFFF", "F", "FRF", "FFF"]:
		assert_true(_advise(_m2, text, 1).action.is_none(), text)
	assert_true(HintAdvisor.advise(_m2, Program.new(), null, null, 1).action.is_none())
	assert_true(_advise(_m4, "FFF", 1).action.is_none(), "even the loop nudge is text only")


func test_the_level_is_clamped_to_one_or_two() -> void:
	assert_eq(_advise(_m2, "FF", 0).level, 1)
	assert_eq(_advise(_m2, "FF", -5).level, 1)
	assert_eq(_advise(_m2, "FF", 1).level, 1)
	assert_eq(_advise(_m2, "FF", 2).level, 2)
	assert_eq(_advise(_m2, "FF", 9).level, 2)


func test_the_hint_carries_the_mission_id() -> void:
	assert_eq(_advise(_m3, "FF").mission_id, _m3.id)


# ------------------------------------------------------- not run / stale / solved --

func test_a_program_that_was_never_run_asks_for_a_run() -> void:
	var hint: Hint = HintAdvisor.advise(_m2, MF.program_for(_m2, "FF"), null, null, 2)
	assert_eq(hint.situation, Hint.Situation.NOT_RUN_YET)
	assert_eq(hint.action.type, HintAction.Type.RUN_BUTTON)


func test_a_stale_run_is_not_trusted() -> void:
	var ran: Program = MF.program_for(_m2, "FF")
	var attempt: MissionScore = MissionPlay.evaluate(_m2, ran)
	var changed: Program = MF.program_for(_m2, "FFF")
	var hint: Hint = HintAdvisor.advise(_m2, changed, attempt, ran, 2)
	assert_eq(hint.situation, Hint.Situation.NOT_RUN_YET)


func test_a_refused_run_is_not_trusted() -> void:
	var program: Program = MF.program_for(_m2, "FF")
	var refused: MissionScore = MissionPlay.score_rejected(_m2, program, ValidationReport.new())
	assert_eq(HintAdvisor.advise(_m2, program, refused, program, 2).situation, Hint.Situation.NOT_RUN_YET)


func test_a_refused_run_is_not_trusted_even_where_a_loop_could_help() -> void:
	# Mission 4 teaches Repeat; a refused flat program is still just "not run yet".
	var program: Program = MF.program_for(_m4, "FFF")
	var refused: MissionScore = MissionPlay.score_rejected(_m4, program, ValidationReport.new())
	var hint: Hint = HintAdvisor.advise(_m4, program, refused, program, 2)
	assert_eq(hint.situation, Hint.Situation.NOT_RUN_YET)
	assert_eq(hint.action.type, HintAction.Type.RUN_BUTTON)


func test_a_run_without_a_verdict_is_not_trusted() -> void:
	var program: Program = MF.program_for(_m2, "FF")
	assert_eq(HintAdvisor.advise(_m2, program, MissionScore.new(), program, 2).situation, Hint.Situation.NOT_RUN_YET)


func test_a_solved_mission_gets_the_solved_hint_with_no_action() -> void:
	var hint: Hint = _advise(_m2, "FRFLF")
	assert_eq(hint.situation, Hint.Situation.SOLVED)
	assert_true(hint.action.is_none())


func test_a_nearly_full_flat_program_is_nudged_toward_repeat_before_running() -> void:
	var hint: Hint = HintAdvisor.advise(_m4, MF.program_for(_m4, "FFFFFFF"), null, null, 2)  # 7 of 8 blocks
	assert_eq(hint.situation, Hint.Situation.TRY_REPEAT)
	assert_eq(hint.action.block_type, "repeat")


func test_a_roomy_program_is_not_nudged_toward_repeat_before_running() -> void:
	var hint: Hint = HintAdvisor.advise(_m4, MF.program_for(_m4, "FFFFFF"), null, null, 2)  # 6 of 8 blocks
	assert_eq(hint.situation, Hint.Situation.NOT_RUN_YET)


func test_the_repeat_nudge_is_only_for_missions_that_teach_repeat() -> void:
	var hint: Hint = HintAdvisor.advise(_m2, MF.program_for(_m2, "FFFFFFF"), null, null, 2)  # 7 of 8 blocks
	assert_eq(hint.situation, Hint.Situation.NOT_RUN_YET)


func test_the_repeat_nudge_is_skipped_when_a_repeat_is_already_used() -> void:
	var hint: Hint = HintAdvisor.advise(_m4, MF.program_for(_m4, "2[F]FFFF"), null, null, 2)  # 7 blocks, has a Repeat
	assert_eq(hint.situation, Hint.Situation.NOT_RUN_YET)


# ------------------------------------------------------------------- bump hints --

func test_a_wall_bump_highlights_the_block_and_suggests_a_turn() -> void:
	var hint: Hint = _advise(_m2, "FF")
	assert_eq(hint.situation, Hint.Situation.BUMPED)
	assert_eq(hint.suggested_block_type, "turn_right")
	assert_eq(hint.action.type, HintAction.Type.PROGRAM_BLOCK)
	assert_eq(hint.action.block_id, "b2")
	assert_eq(hint.action.block_type, "turn_right")


func test_a_bump_after_the_flag_points_at_the_extra_block() -> void:
	var hint: Hint = _advise(_m1, "FFFF")
	assert_eq(hint.situation, Hint.Situation.BUMPED_AFTER_GOAL)
	assert_eq(hint.action.block_id, "b4")
	assert_eq(hint.suggested_block_type, "")


func test_a_bump_suggestion_is_left_out_when_the_mission_lacks_that_block() -> void:
	var mission: MissionDefinition = _custom(["S#", ".G"], ["forward"])
	var hint: Hint = _advise(mission, "F")
	assert_eq(hint.situation, Hint.Situation.BUMPED)
	assert_eq(hint.suggested_block_type, "")
	assert_eq(hint.action.block_id, "b1")
	assert_eq(hint.action.block_type, "")


func test_a_bump_in_a_mission_with_a_loop_prefers_the_loop_nudge_until_a_repeat_is_used() -> void:
	assert_eq(_advise(_m5, "FFFFFFFFFF").situation, Hint.Situation.TRY_REPEAT)  # 10 flat blocks bump first


func test_a_bump_with_a_repeat_in_the_program_is_a_bump_hint() -> void:
	var hint: Hint = _advise(_m5, "5[F]")
	assert_eq(hint.situation, Hint.Situation.BUMPED)
	assert_eq(hint.action.block_id, "b2", "the Forward inside the loop")


# ----------------------------------------------------- stopped short, passed goal --

func test_stopping_early_suggests_the_next_step() -> void:
	var hint: Hint = _advise(_m1, "FF")
	assert_eq(hint.situation, Hint.Situation.STOPPED_SHORT)
	assert_eq(hint.suggested_block_type, "forward")
	assert_eq(hint.action.type, HintAction.Type.PALETTE_BLOCK)
	assert_eq(hint.action.block_type, "forward")


func test_stopping_early_can_suggest_a_turn() -> void:
	var hint: Hint = _advise(_m2, "FRF")
	assert_eq(hint.situation, Hint.Situation.STOPPED_SHORT)
	assert_eq(hint.suggested_block_type, "turn_left")


func test_walking_off_the_flag_points_at_the_block_that_left_it() -> void:
	var mission: MissionDefinition = _custom(["#S*G..#"], ["forward"])
	var hint: Hint = _advise(mission, "FFF")
	assert_eq(hint.situation, Hint.Situation.PASSED_GOAL)
	assert_eq(hint.action.type, HintAction.Type.PROGRAM_BLOCK)
	assert_eq(hint.action.block_id, "b3")


# -------------------------------------------------------------- loops and caps --

func test_a_failed_flat_program_is_nudged_toward_repeat() -> void:
	var hint: Hint = _advise(_m4, "FFF")
	assert_eq(hint.situation, Hint.Situation.TRY_REPEAT, "this overrides the route-specific hints")
	assert_eq(hint.action.type, HintAction.Type.PALETTE_BLOCK)
	assert_eq(hint.action.block_type, "repeat")
	assert_eq(hint.suggested_block_type, "repeat")


func test_missions_without_repeat_never_get_the_repeat_hint() -> void:
	for text: String in ["FF", "F", "FFFF", "FRF", "FFRFF"]:
		for mission: MissionDefinition in [_m1, _m2, _m3]:
			assert_ne(_advise(mission, text).situation, Hint.Situation.TRY_REPEAT, "%s %s" % [mission.id, text])


func test_a_program_that_already_uses_repeat_gets_a_route_hint() -> void:
	var hint: Hint = _advise(_m4, "2[FRFL]")  # two passes of the staircase: no bump, but short of the flag
	assert_eq(hint.situation, Hint.Situation.STOPPED_SHORT)


func test_a_solved_loop_mission_is_solved_not_a_repeat_nudge() -> void:
	assert_eq(_advise(_m4, "4[FRFL]LR").situation, Hint.Situation.SOLVED)


func test_too_many_moves_points_at_the_biggest_loop() -> void:
	var mission: MissionDefinition = _custom(["S.G"], ["turn_left", "repeat"], "E", 64)
	var hint: Hint = _advise(mission, "9[" + "L".repeat(30) + "]8[" + "L".repeat(29) + "]")
	assert_eq(hint.situation, Hint.Situation.TOO_MANY_MOVES)
	assert_eq(hint.action.block_id, "b1", "the 9x loop, not the 8x loop")


func test_a_tie_between_loops_picks_the_first() -> void:
	var mission: MissionDefinition = _custom(["S.G"], ["turn_left", "repeat"], "E", 64)
	var hint: Hint = _advise(mission, "9[" + "L".repeat(28) + "]9[" + "L".repeat(28) + "]")
	assert_eq(hint.situation, Hint.Situation.TOO_MANY_MOVES)
	assert_eq(hint.action.block_id, "b1")


func test_too_many_moves_with_no_loop_points_at_the_last_block() -> void:
	var program: Program = MF.program_for(_m1, "FFF")
	var attempt := MissionScore.new()
	attempt.outcome = SimOutcome.Result.CAP_EXCEEDED
	var hint: Hint = HintAdvisor.advise(_m1, program, attempt, program, 2)
	assert_eq(hint.situation, Hint.Situation.TOO_MANY_MOVES)
	assert_eq(hint.action.block_id, "b3")


func test_an_unexpected_verdict_just_asks_for_another_run() -> void:
	var program: Program = MF.program_for(_m1, "FFF")
	var attempt := MissionScore.new()
	attempt.outcome = SimOutcome.Result.INVALID_PROGRAM
	var hint: Hint = HintAdvisor.advise(_m1, program, attempt, program, 2)
	assert_eq(hint.situation, Hint.Situation.NOT_RUN_YET)
	assert_eq(hint.action.type, HintAction.Type.RUN_BUTTON)


# --------------------------------------------------------------------- purity --

func test_advising_changes_nothing() -> void:
	var program: Program = MF.program_for(_m4, "FFF")
	var attempt: MissionScore = MissionPlay.evaluate(_m4, program)
	var before: Program = program.duplicate_tree()
	var outcome: int = attempt.outcome
	HintAdvisor.advise(_m4, program, attempt, program, 2)
	assert_true(program.equals(before))
	assert_eq(attempt.outcome, outcome)


func test_a_hint_never_highlights_more_than_one_block_of_each_kind() -> void:
	# One action, one program block id, one palette type: by construction, but prove the sentences too.
	var names: PackedStringArray = PackedStringArray(["Move Forward", "Turn Left", "Turn Right", "Repeat"])
	for mission: MissionDefinition in [_m1, _m2, _m3, _m4, _m5]:
		for text: String in ["F", "FF", "FFF", "FFFF", "FRF", "FFRFF", "2[F]", "5[F]", "FFFFFFFFFF"]:
			for level: int in [1, 2]:
				var hint: Hint = _advise(mission, text, level)
				var sentence: String = hint.render(_text)
				assert_ne(sentence, "", "%s %s level %d has text" % [mission.id, text, level])
				var mentioned: int = 0
				for block_name: String in names:
					mentioned += sentence.count(block_name)
				assert_lte(mentioned, 1, "%s %s level %d: %s" % [mission.id, text, level, sentence])


# ----------------------------------------------------------- Hint text and keys --

func _hint(level: int, situation: int, mission_id: String, suggested: String = "") -> Hint:
	var hint := Hint.new()
	hint.level = level
	hint.situation = situation
	hint.mission_id = mission_id
	hint.suggested_block_type = suggested
	return hint


func test_level_one_keys_are_mission_first_then_generic() -> void:
	var keys: Array[String] = _hint(1, Hint.Situation.BUMPED, "m").text_keys()
	assert_eq(keys, ["hint.m.bumped.1", "hint.bumped.1"] as Array[String])


func test_level_two_keys_with_a_suggestion_try_the_s_variants_first() -> void:
	var keys: Array[String] = _hint(2, Hint.Situation.BUMPED, "m", "turn_left").text_keys()
	assert_eq(keys, ["hint.m.bumped.2s", "hint.bumped.2s", "hint.m.bumped.2", "hint.bumped.2"] as Array[String])


func test_level_two_keys_without_a_suggestion_skip_the_s_variants() -> void:
	var keys: Array[String] = _hint(2, Hint.Situation.BUMPED, "m").text_keys()
	assert_eq(keys, ["hint.m.bumped.2", "hint.bumped.2"] as Array[String])


func test_keys_without_a_mission_are_generic_only() -> void:
	assert_eq(_hint(1, Hint.Situation.SOLVED, "").text_keys(), ["hint.solved.1"] as Array[String])


func test_situation_ids_match_the_text_table() -> void:
	assert_eq(Hint.situation_count(), 9)
	for situation: int in Hint.situation_count():
		assert_ne(Hint.situation_id(situation), "")
	assert_eq(Hint.situation_id(-1), "")
	assert_eq(Hint.situation_id(99), "")


func test_a_mission_can_word_a_hint_its_own_way() -> void:
	var generic: String = _hint(1, Hint.Situation.STOPPED_SHORT, "").render(_text)
	var special: String = _hint(1, Hint.Situation.STOPPED_SHORT, "w1_m1_wake_up_pip").render(_text)
	assert_eq(special, "Each Move Forward block moves Pip one tile. Count the tiles to the flag.")
	assert_ne(special, generic)


func test_a_mission_without_special_wording_falls_back_to_the_generic_text() -> void:
	var other: String = _hint(1, Hint.Situation.BUMPED, "w1_m1_wake_up_pip").render(_text)
	assert_eq(other, "Pip ran into something. Which way was Pip facing?")


func test_the_suggested_block_is_named_in_the_level_two_sentence() -> void:
	var sentence: String = _advise(_m2, "FF", 2).render(_text)
	assert_eq(sentence, "The glowing block ran Pip into a wall. Try a Turn Right before it!")


func test_without_a_display_name_the_plain_level_two_text_is_used() -> void:
	var bare: Translations = Translations.from_dict({
		"hint.bumped.2s": "Try a {suggested}!", "hint.bumped.2": "Look at the glowing block.",
	}).table
	assert_eq(_hint(2, Hint.Situation.BUMPED, "", "turn_left").render(bare), "Look at the glowing block.")


func test_rendering_with_no_table_or_no_text_gives_an_empty_string() -> void:
	assert_eq(_hint(1, Hint.Situation.SOLVED, "").render(null), "")
	assert_eq(_hint(1, Hint.Situation.SOLVED, "").render(Translations.from_dict({}).table), "")


func test_hint_actions_are_built_correctly() -> void:
	assert_true(HintAction.none().is_none())
	assert_eq(HintAction.palette("forward").type, HintAction.Type.PALETTE_BLOCK)
	assert_true(HintAction.palette("").is_none(), "no block to glow means no action")
	var program_action: HintAction = HintAction.program_block("b3", "turn_left")
	assert_eq(program_action.type, HintAction.Type.PROGRAM_BLOCK)
	assert_eq(program_action.block_id, "b3")
	assert_eq(program_action.block_type, "turn_left")
	assert_true(HintAction.program_block("").is_none())
	assert_eq(HintAction.run_button().type, HintAction.Type.RUN_BUTTON)
