extends GutTest
## ProgramEditor: reordering, moving in and out of a Repeat, Repeat counts.

const F = preload("res://tests/support/editor_fixtures.gd")
const P = preload("res://tests/support/program_text.gd")

const Reason = EditResult.Reason
const APPEND: int = ProgramEditor.APPEND


func _assert_refused(result: EditResult, reason: int, label: String) -> void:
	assert_false(result.ok, "%s should be refused" % label)
	assert_eq(result.reason, reason, "%s: expected %s but got %s" % [label, EditResult.reason_id(reason), EditResult.reason_id(result.reason)])


# ------------------------------------------------------- reordering (the table) --
# Program "FRLF" has top-level blocks b1 b2 b3 b4. The index is a slot in the
# list AS IT IS BEFORE THE MOVE: slot 2 means "just before b3".

func test_reorder_table() -> void:
	var cases: Array = [
		# [block, slot, expected order]
		["b1", 2, ["b2", "b1", "b3", "b4"]],   # forward, just before b3
		["b1", 3, ["b2", "b3", "b1", "b4"]],
		["b1", 4, ["b2", "b3", "b4", "b1"]],   # to the end
		["b1", APPEND, ["b2", "b3", "b4", "b1"]],
		["b4", 0, ["b4", "b1", "b2", "b3"]],   # to the front
		["b4", 2, ["b1", "b2", "b4", "b3"]],
		["b3", 1, ["b1", "b3", "b2", "b4"]],   # backward
		["b3", 0, ["b3", "b1", "b2", "b4"]],
		["b3", 4, ["b1", "b2", "b4", "b3"]],
		["b2", 0, ["b2", "b1", "b3", "b4"]],
		["b2", 4, ["b1", "b3", "b4", "b2"]],
		["b2", 3, ["b1", "b3", "b2", "b4"]],
	]
	for c: Array in cases:
		var ed: ProgramEditor = F.editor("FRLF")
		var result: EditResult = ed.move_block(c[0], "", c[1])
		assert_true(result.ok and result.changed, "move %s to slot %d" % [c[0], c[1]])
		assert_eq(F.top_ids(ed), c[2] as Array[String], "move %s to slot %d" % [c[0], c[1]])
		assert_eq(ed.get_selected_id(), c[0], "the moved block is selected")


func test_dropping_a_block_where_it_already_is_changes_nothing() -> void:
	# A block at index i is "already there" for slots i (just before itself) and i+1 (just after).
	var no_ops: Array = [["b1", 0], ["b1", 1], ["b2", 1], ["b2", 2], ["b3", 2], ["b3", 3], ["b4", 3], ["b4", 4], ["b4", APPEND]]
	for c: Array in no_ops:
		var ed: ProgramEditor = F.editor("FRLF")
		var before: Dictionary = F.state_of(ed)
		watch_signals(ed)
		var result: EditResult = ed.move_block(c[0], "", c[1])
		assert_true(result.ok, "%s to %d is valid" % [c[0], c[1]])
		assert_false(result.changed, "%s to %d moves nothing" % [c[0], c[1]])
		assert_eq(F.state_of(ed), before, "state untouched, including selection and history")
		assert_signal_not_emitted(ed, "program_changed")


func test_bad_move_indexes_are_refused() -> void:
	var ed: ProgramEditor = F.editor("FRLF")
	for bad: int in [-2, 5, 6, 100]:
		_assert_refused(ed.move_block("b1", "", bad), Reason.BAD_INDEX, "slot %d" % bad)
	assert_eq(F.top_ids(ed), ["b1", "b2", "b3", "b4"] as Array[String])


func test_move_does_not_change_ids_or_counts() -> void:
	var ed: ProgramEditor = F.editor("FRLF")
	var count: int = ed.get_block_count()
	for _i: int in 10:
		ed.move_block("b1", "", APPEND)
		ed.move_block("b4", "", 0)
	assert_eq(ed.get_block_count(), count)
	var ids: Array[String] = F.top_ids(ed)
	ids.sort()
	assert_eq(ids, ["b1", "b2", "b3", "b4"] as Array[String])


func test_reordering_works_when_the_program_is_full() -> void:
	var ed: ProgramEditor = F.editor("FRLF", 4)
	assert_true(ed.is_at_limit())
	assert_true(ed.move_block("b1", "", APPEND).ok, "moving adds no blocks, so the limit is irrelevant")


# --------------------------------------------------- into / out of / within repeat --
# Program "F2[RL]": top-level b1 (F), b2 (repeat); body of b2 is b3 (R), b4 (L).

func test_move_a_block_into_a_repeat() -> void:
	var ed: ProgramEditor = F.editor("F2[RL]")
	var result: EditResult = ed.move_block("b1", "b2", 1)
	assert_true(result.ok and result.changed)
	assert_eq(F.top_ids(ed), ["b2"] as Array[String])
	assert_eq(F.body_ids(ed, "b2"), ["b3", "b1", "b4"] as Array[String])
	assert_eq(ed.get_parent_id("b1"), "b2")
	assert_eq(ed.get_selected_id(), "b1")


func test_move_a_block_to_the_end_of_a_repeat() -> void:
	var ed: ProgramEditor = F.editor("F2[RL]")
	assert_true(ed.move_block("b1", "b2", APPEND).ok)
	assert_eq(F.body_ids(ed, "b2"), ["b3", "b4", "b1"] as Array[String])


func test_move_a_block_to_the_front_of_a_repeat() -> void:
	var ed: ProgramEditor = F.editor("F2[RL]")
	assert_true(ed.move_block("b1", "b2", 0).ok)
	assert_eq(F.body_ids(ed, "b2"), ["b1", "b3", "b4"] as Array[String])


func test_move_a_child_out_to_the_top_level() -> void:
	var ed: ProgramEditor = F.editor("F2[RL]")
	assert_true(ed.move_block("b3", "", 0).ok)
	assert_eq(F.top_ids(ed), ["b3", "b1", "b2"] as Array[String])
	assert_eq(F.body_ids(ed, "b2"), ["b4"] as Array[String])
	assert_eq(ed.get_parent_id("b3"), "")


func test_move_a_child_out_to_the_end_of_the_program() -> void:
	var ed: ProgramEditor = F.editor("F2[RL]")
	assert_true(ed.move_block("b4", "", APPEND).ok)
	assert_eq(F.top_ids(ed), ["b1", "b2", "b4"] as Array[String])
	assert_eq(F.body_ids(ed, "b2"), ["b3"] as Array[String])


func test_move_out_of_a_repeat_lands_before_the_block_at_that_slot() -> void:
	var ed: ProgramEditor = F.editor("F2[RL]")
	assert_true(ed.move_block("b3", "", 1).ok, "slot 1 of the top level is before the Repeat")
	assert_eq(F.top_ids(ed), ["b1", "b3", "b2"] as Array[String])


func test_reorder_within_a_repeat() -> void:
	var ed: ProgramEditor = F.editor("3[FRL]")  # b1 repeat, b2 F, b3 R, b4 L
	assert_true(ed.move_block("b2", "b1", APPEND).ok)
	assert_eq(F.body_ids(ed, "b1"), ["b3", "b4", "b2"] as Array[String])
	assert_true(ed.move_block("b4", "b1", 0).ok)
	assert_eq(F.body_ids(ed, "b1"), ["b4", "b3", "b2"] as Array[String])
	var already: EditResult = ed.move_block("b3", "b1", 1)
	assert_true(already.ok)
	assert_false(already.changed, "b3 is at index 1; slot 1 is just before it")


func test_moving_the_only_child_out_leaves_an_empty_repeat() -> void:
	var ed: ProgramEditor = F.editor("2[F]")
	assert_true(ed.move_block("b2", "", APPEND).ok)
	assert_eq(ed.get_child_count("b1"), 0)
	assert_true(ed.is_runnable(), "an empty Repeat is still a valid program (D15)")


func test_a_repeat_can_be_reordered_among_top_level_blocks() -> void:
	var ed: ProgramEditor = F.editor("F2[R]L")  # b1 F, b2 repeat, b3 R, b4 L
	assert_true(ed.move_block("b2", "", 0).ok)
	assert_eq(F.top_ids(ed), ["b2", "b1", "b4"] as Array[String])
	assert_eq(F.body_ids(ed, "b2"), ["b3"] as Array[String], "its children came with it")


func test_the_destination_survives_moves_of_its_repeat_and_children() -> void:
	var ed: ProgramEditor = F.editor("F2[RL]")
	ed.select_destination("b2")
	ed.move_block("b2", "", 0)
	assert_eq(ed.get_destination_id(), "b2")
	ed.move_block("b3", "", APPEND)
	assert_eq(ed.get_destination_id(), "b2", "taking a child out does not change the destination")


# ----------------------------------------------------------------- move refusals --

func test_a_repeat_cannot_be_moved_into_a_repeat() -> void:
	var ed: ProgramEditor = F.editor("2[F]2[R]")  # b1 repeat (b2), b3 repeat (b4)
	_assert_refused(ed.move_block("b3", "b1", 0), Reason.NESTED_REPEAT, "into another repeat")
	_assert_refused(ed.move_block("b1", "b1", 0), Reason.NESTED_REPEAT, "into itself")
	assert_eq(F.top_ids(ed), ["b1", "b3"] as Array[String])


func test_other_invalid_moves_are_refused() -> void:
	var ed: ProgramEditor = F.editor("F2[R]L")  # b1 F, b2 repeat, b3 R, b4 L
	_assert_refused(ed.move_block("nope", "", 0), Reason.UNKNOWN_BLOCK, "unknown block")
	_assert_refused(ed.move_block("b1", "nope", 0), Reason.BAD_DESTINATION, "unknown parent")
	_assert_refused(ed.move_block("b1", "b4", 0), Reason.BAD_DESTINATION, "into a primitive")
	_assert_refused(ed.move_block("b1", "b3", 0), Reason.BAD_DESTINATION, "into a child")
	_assert_refused(ed.move_block("b1", "b1", 0), Reason.BAD_DESTINATION, "a primitive into itself")


func test_a_refused_move_changes_nothing() -> void:
	var ed: ProgramEditor = F.editor("2[F]2[R]")
	var before: Dictionary = F.state_of(ed)
	watch_signals(ed)
	ed.move_block("b3", "b1", 0)
	ed.move_block("nope", "", 0)
	ed.move_block("b1", "", 9)
	assert_eq(F.state_of(ed), before)
	assert_signal_not_emitted(ed, "program_changed")


func test_can_move_agrees_with_move_block() -> void:
	var ed: ProgramEditor = F.editor("F2[RL]R")
	var ids: Array[String] = ["b1", "b2", "b3", "b4", "b5", "nope"]
	var parents: Array[String] = ["", "b2", "b1", "nope"]
	for block_id: String in ids:
		for parent_id: String in parents:
			for index: int in [-2, APPEND, 0, 1, 2, 3, 9]:
				var check: EditResult = ed.can_move(block_id, parent_id, index)
				var probe: ProgramEditor = F.editor("F2[RL]R")
				var actual: EditResult = probe.move_block(block_id, parent_id, index)
				assert_eq(actual.ok, check.ok, "%s -> (%s,%d) ok" % [block_id, parent_id, index])
				assert_eq(actual.changed, check.changed, "%s -> (%s,%d) changed" % [block_id, parent_id, index])
				assert_eq(actual.reason, check.reason, "%s -> (%s,%d) reason" % [block_id, parent_id, index])


func test_can_move_never_changes_anything() -> void:
	var ed: ProgramEditor = F.editor("F2[RL]")
	var before: Dictionary = F.state_of(ed)
	watch_signals(ed)
	ed.can_move("b1", "b2", 0)
	ed.can_move("b2", "b2", 0)
	assert_eq(F.state_of(ed), before)
	assert_signal_not_emitted(ed, "program_changed")


func test_every_move_leaves_a_valid_program() -> void:
	var start: String = "F2[RL]RF"
	var ids: Array[String] = ["b1", "b2", "b3", "b4", "b5", "b6"]
	var parents: Array[String] = ["", "b2"]
	for block_id: String in ids:
		for parent_id: String in parents:
			for index: int in [APPEND, 0, 1, 2, 3, 4]:
				var ed: ProgramEditor = F.editor(start)
				var result: EditResult = ed.move_block(block_id, parent_id, index)
				if result.ok:
					assert_true(ed.is_runnable(), "%s -> (%s,%d)" % [block_id, parent_id, index])
					assert_eq(ed.get_block_count(), 6, "no block was lost or duplicated")


# ------------------------------------------------------------------ repeat count --

func test_set_repeat_count_within_range() -> void:
	var ed: ProgramEditor = F.editor("2[F]")
	for n: int in range(2, 10):
		var result: EditResult = ed.set_repeat_count("b1", n)
		assert_true(result.ok, "n=%d" % n)
		assert_eq(ed.get_program().blocks[0].count, n)


func test_set_repeat_count_outside_the_range_is_refused() -> void:
	var ed: ProgramEditor = F.editor("4[F]")
	for bad: int in [-5, -1, 0, 1, 10, 11, 1000]:
		_assert_refused(ed.set_repeat_count("b1", bad), Reason.COUNT_OUT_OF_RANGE, "n=%d" % bad)
	assert_eq(ed.get_program().blocks[0].count, 4, "the count never moved")


func test_setting_the_same_count_changes_nothing() -> void:
	var ed: ProgramEditor = F.editor("4[F]")
	watch_signals(ed)
	var result: EditResult = ed.set_repeat_count("b1", 4)
	assert_true(result.ok)
	assert_false(result.changed)
	assert_false(ed.can_undo())
	assert_signal_not_emitted(ed, "program_changed")


func test_set_repeat_count_on_the_wrong_kind_of_block() -> void:
	var ed: ProgramEditor = F.editor("F2[R]")
	_assert_refused(ed.set_repeat_count("b1", 3), Reason.NOT_A_REPEAT, "a primitive")
	_assert_refused(ed.set_repeat_count("b3", 3), Reason.NOT_A_REPEAT, "a child")
	_assert_refused(ed.set_repeat_count("nope", 3), Reason.UNKNOWN_BLOCK, "unknown")


func test_a_mission_can_narrow_the_repeat_range() -> void:
	var rules: ProgramRules = ProgramRules.create(P.MISSION, P.ALL_BLOCKS, 8, 3, 5)
	var ed := ProgramEditor.new(rules)
	ed.tap_add("repeat")
	assert_eq(ed.get_program().blocks[0].count, 3, "a new Repeat starts at the mission's minimum")
	_assert_refused(ed.set_repeat_count("block_001", 2), Reason.COUNT_OUT_OF_RANGE, "below this mission's minimum")
	_assert_refused(ed.set_repeat_count("block_001", 6), Reason.COUNT_OUT_OF_RANGE, "above this mission's maximum")
	assert_true(ed.set_repeat_count("block_001", 5).ok)


func test_the_stepper_walks_the_whole_range_and_stops_at_both_ends() -> void:
	var ed: ProgramEditor = F.editor("2[F]")
	_assert_refused(ed.change_repeat_count("b1", -1), Reason.COUNT_OUT_OF_RANGE, "down from the minimum")
	for expected: int in range(3, 10):
		assert_true(ed.change_repeat_count("b1", 1).ok)
		assert_eq(ed.get_program().blocks[0].count, expected)
	_assert_refused(ed.change_repeat_count("b1", 1), Reason.COUNT_OUT_OF_RANGE, "up from the maximum")
	for expected: int in range(8, 1, -1):
		assert_true(ed.change_repeat_count("b1", -1).ok)
		assert_eq(ed.get_program().blocks[0].count, expected)
	assert_eq(ed.get_child_count("b1"), 1, "the children were not touched")


func test_the_stepper_on_other_blocks() -> void:
	var ed: ProgramEditor = F.editor("F2[R]")
	_assert_refused(ed.change_repeat_count("b1", 1), Reason.NOT_A_REPEAT, "a primitive")
	_assert_refused(ed.change_repeat_count("nope", 1), Reason.UNKNOWN_BLOCK, "unknown")
	var zero: EditResult = ed.change_repeat_count("b2", 0)
	assert_true(zero.ok)
	assert_false(zero.changed, "a zero step is a no-op")


func test_count_changes_keep_the_program_valid() -> void:
	var ed: ProgramEditor = F.editor("2[FR]")
	for n: int in [9, 2, 5, 3]:
		ed.set_repeat_count("b1", n)
		assert_true(ed.is_runnable())
