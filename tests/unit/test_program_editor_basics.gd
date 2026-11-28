extends GutTest
## ProgramEditor: adding, removing, selection, palette, slots, queries, ids, loading.

const F = preload("res://tests/support/editor_fixtures.gd")
const P = preload("res://tests/support/program_text.gd")

const Reason = EditResult.Reason


func _assert_refused(result: EditResult, reason: int, label: String) -> void:
	assert_false(result.ok, "%s should be refused" % label)
	assert_false(result.changed, label)
	assert_eq(result.reason, reason, "%s: expected %s but got %s" % [label, EditResult.reason_id(reason), EditResult.reason_id(result.reason)])


# ------------------------------------------------------------------ adding --

func test_a_new_editor_is_empty() -> void:
	var ed: ProgramEditor = F.editor()
	assert_true(ed.is_empty())
	assert_eq(ed.get_block_count(), 0)
	assert_eq(ed.get_block_limit(), 8)
	assert_false(ed.is_at_limit())
	assert_false(ed.can_undo())
	assert_false(ed.can_redo())
	assert_eq(ed.get_selected_id(), "")
	assert_eq(ed.get_destination_id(), "")
	assert_eq(ed.get_mission_id(), P.MISSION)
	assert_eq(ed.get_program().mission_id, P.MISSION)


func test_tap_add_appends_and_selects_the_new_block() -> void:
	var ed: ProgramEditor = F.editor()
	var result: EditResult = ed.tap_add("forward")
	assert_true(result.ok)
	assert_true(result.changed)
	assert_eq(result.block_id, "block_001")
	assert_eq(F.top_ids(ed), ["block_001"] as Array[String])
	assert_eq(ed.get_program().blocks[0].type, "forward")
	assert_eq(ed.get_selected_id(), "block_001", "the new block is selected")
	assert_eq(ed.get_destination_id(), "", "a primitive does not change the destination")


func test_tap_add_keeps_program_order() -> void:
	var ed: ProgramEditor = F.editor()
	ed.tap_add("forward")
	ed.tap_add("turn_left")
	ed.tap_add("turn_right")
	var types: Array[String] = []
	for block: BlockNode in ed.get_program().blocks:
		types.append(block.type)
	assert_eq(types, ["forward", "turn_left", "turn_right"] as Array[String])
	assert_eq(F.top_ids(ed), ["block_001", "block_002", "block_003"] as Array[String])


func test_add_block_inserts_at_the_requested_slot() -> void:
	var ed: ProgramEditor = F.editor("FRL")  # b1 b2 b3
	var front: EditResult = ed.add_block("forward", "", 0)
	var middle: EditResult = ed.add_block("forward", "", 2)
	var end: EditResult = ed.add_block("forward", "", ProgramEditor.APPEND)
	assert_eq(F.top_ids(ed), [front.block_id, "b1", middle.block_id, "b2", "b3", end.block_id] as Array[String])


func test_a_new_repeat_starts_at_the_minimum_count_and_becomes_the_destination() -> void:
	var ed: ProgramEditor = F.editor()
	var result: EditResult = ed.tap_add("repeat")
	assert_true(result.ok)
	var repeat_node: BlockNode = ed.get_program().blocks[0]
	assert_eq(repeat_node.count, 2)
	assert_true(repeat_node.body.is_empty())
	assert_eq(ed.get_destination_id(), result.block_id, "later taps go into the new Repeat")
	assert_eq(ed.get_selected_id(), result.block_id)


func test_taps_go_into_the_active_destination_until_it_changes() -> void:
	var ed: ProgramEditor = F.editor()
	var loop_id: String = ed.tap_add("repeat").block_id
	var a: String = ed.tap_add("forward").block_id
	var b: String = ed.tap_add("turn_right").block_id
	assert_eq(F.body_ids(ed, loop_id), [a, b] as Array[String])
	assert_eq(F.top_ids(ed), [loop_id] as Array[String])
	ed.select_top_level()
	var after: String = ed.tap_add("forward").block_id
	assert_eq(F.top_ids(ed), [loop_id, after] as Array[String], "back at the top level")
	assert_eq(F.body_ids(ed, loop_id), [a, b] as Array[String])
	ed.select_destination(loop_id)
	var inside: String = ed.tap_add("turn_left").block_id
	assert_eq(F.body_ids(ed, loop_id), [a, b, inside] as Array[String], "the Repeat slot was selected again")


func test_adding_into_a_specific_repeat_does_not_move_the_destination() -> void:
	var ed: ProgramEditor = F.editor("2[RL]F")  # b1 repeat, b2 R, b3 L, b4 F
	var result: EditResult = ed.add_block("forward", "b1", 0)
	assert_true(result.ok)
	assert_eq(F.body_ids(ed, "b1"), [result.block_id, "b2", "b3"] as Array[String])
	assert_eq(ed.get_destination_id(), "", "drag-adding does not change the destination")


func test_nothing_is_refused_for_a_valid_add() -> void:
	var ed: ProgramEditor = F.editor()
	for type_id: String in ["forward", "turn_left", "turn_right", "repeat"]:
		ed.select_top_level()
		assert_true(ed.tap_add(type_id).ok, type_id)


# ---------------------------------------------------------------- add refusals --

func test_blocks_the_mission_does_not_allow_are_refused() -> void:
	var ed: ProgramEditor = F.editor("", 8, ["forward"] as Array[String])
	_assert_refused(ed.tap_add("turn_left"), Reason.TYPE_NOT_ALLOWED, "turn_left")
	_assert_refused(ed.tap_add("repeat"), Reason.TYPE_NOT_ALLOWED, "repeat")
	_assert_refused(ed.tap_add("jump"), Reason.TYPE_NOT_ALLOWED, "unknown type")
	_assert_refused(ed.tap_add(""), Reason.TYPE_NOT_ALLOWED, "empty type")
	assert_true(ed.is_empty())
	assert_true(ed.tap_add("forward").ok)


func test_the_block_limit_is_enforced() -> void:
	var ed: ProgramEditor = F.editor("", 3)
	for _i: int in 3:
		assert_true(ed.tap_add("forward").ok)
	assert_true(ed.is_at_limit())
	_assert_refused(ed.tap_add("forward"), Reason.LIMIT_REACHED, "4th block")
	assert_eq(ed.get_block_count(), 3)


func test_the_limit_counts_the_repeat_and_its_children() -> void:
	var ed: ProgramEditor = F.editor("", 8)  # Mission 4's limit
	ed.tap_add("repeat")
	for _i: int in 7:
		assert_true(ed.tap_add("forward").ok)
	assert_eq(ed.get_block_count(), 8, "1 repeat + 7 children")
	_assert_refused(ed.tap_add("forward"), Reason.LIMIT_REACHED, "9th node")


func test_a_repeat_can_be_the_last_block_that_fits() -> void:
	var ed: ProgramEditor = F.editor("FFFFFFF", 8)
	assert_true(ed.tap_add("repeat").ok, "the 8th block may be a Repeat")
	assert_true(ed.is_at_limit())


func test_repeat_cannot_go_inside_a_repeat() -> void:
	var ed: ProgramEditor = F.editor("2[F]")  # b1 repeat, b2 forward
	_assert_refused(ed.add_block("repeat", "b1", 0), Reason.NESTED_REPEAT, "drag-add into a repeat")
	ed.select_destination("b1")
	_assert_refused(ed.tap_add("repeat"), Reason.NESTED_REPEAT, "tap-add while the destination is a repeat")
	ed.select_top_level()
	assert_true(ed.tap_add("repeat").ok, "but a second top-level Repeat is fine")


func test_bad_destinations_are_refused() -> void:
	var ed: ProgramEditor = F.editor("2[F]R")  # b1 repeat, b2 F, b3 R
	_assert_refused(ed.add_block("forward", "nope", ProgramEditor.APPEND), Reason.BAD_DESTINATION, "unknown parent")
	_assert_refused(ed.add_block("forward", "b3", ProgramEditor.APPEND), Reason.BAD_DESTINATION, "a primitive is not a container")
	_assert_refused(ed.add_block("forward", "b2", 0), Reason.BAD_DESTINATION, "a block inside a repeat is not a container")


func test_bad_indexes_are_refused() -> void:
	var ed: ProgramEditor = F.editor("FR")
	for bad: int in [-2, -100, 3, 4, 99]:
		_assert_refused(ed.add_block("forward", "", bad), Reason.BAD_INDEX, "index %d" % bad)
	for good: int in [0, 1, 2, ProgramEditor.APPEND]:
		assert_true(ed.can_add("forward", "", good).ok, "index %d is a legal slot" % good)


func test_refusal_precedence_is_pinned() -> void:
	var ed: ProgramEditor = F.editor("2[F]", 2, ["forward", "repeat"] as Array[String])  # full, repeat b1 + F b2
	assert_true(ed.is_at_limit())
	_assert_refused(ed.can_add("turn_left", "b1"), Reason.TYPE_NOT_ALLOWED, "type is checked first")
	_assert_refused(ed.can_add("forward", "nope"), Reason.BAD_DESTINATION, "then the destination")
	_assert_refused(ed.can_add("forward", "b1", 99), Reason.BAD_INDEX, "then the index")
	_assert_refused(ed.can_add("repeat", "b1", 0), Reason.LIMIT_REACHED, "the limit beats nesting")


func test_a_refused_add_changes_nothing_and_says_nothing() -> void:
	var ed: ProgramEditor = F.editor("FFF", 3)
	var before: Dictionary = F.state_of(ed)
	watch_signals(ed)
	ed.tap_add("forward")  # limit
	ed.tap_add("jump")
	ed.add_block("forward", "nope")
	assert_eq(F.state_of(ed), before)
	assert_signal_not_emitted(ed, "program_changed")
	assert_signal_not_emitted(ed, "selection_changed")
	assert_signal_not_emitted(ed, "history_changed")


func test_can_add_never_changes_anything() -> void:
	var ed: ProgramEditor = F.editor("F2[R]")
	var before: Dictionary = F.state_of(ed)
	watch_signals(ed)
	for type_id: String in ["forward", "repeat", "jump"]:
		ed.can_add(type_id, "")
		ed.can_add(type_id, "b2", 0)
	assert_eq(F.state_of(ed), before)
	assert_signal_not_emitted(ed, "program_changed")


# -------------------------------------------------------------------- removing --

func test_remove_a_top_level_block() -> void:
	var ed: ProgramEditor = F.editor("FRL")
	var result: EditResult = ed.remove_block("b2")
	assert_true(result.ok and result.changed)
	assert_eq(result.block_id, "b2")
	assert_eq(F.top_ids(ed), ["b1", "b3"] as Array[String], "the other blocks keep their ids")


func test_remove_a_child_of_a_repeat() -> void:
	var ed: ProgramEditor = F.editor("F2[RL]")  # b1 F, b2 repeat, b3 R, b4 L
	assert_true(ed.remove_block("b3").ok)
	assert_eq(F.body_ids(ed, "b2"), ["b4"] as Array[String])
	assert_eq(ed.get_child_count("b2"), 1)


func test_removing_a_repeat_removes_everything_inside_it() -> void:
	var ed: ProgramEditor = F.editor("F2[RL]")
	assert_true(ed.remove_block("b2").ok)
	assert_eq(F.top_ids(ed), ["b1"] as Array[String])
	assert_false(ed.has_block("b3"))
	assert_false(ed.has_block("b4"))
	assert_eq(ed.get_block_count(), 1)


func test_removing_clears_the_selection_and_destination_that_pointed_at_it() -> void:
	var ed: ProgramEditor = F.editor()
	var loop_id: String = ed.tap_add("repeat").block_id
	var child_id: String = ed.tap_add("forward").block_id
	assert_eq(ed.get_selected_id(), child_id)
	assert_eq(ed.get_destination_id(), loop_id)
	ed.remove_block(loop_id)
	assert_eq(ed.get_selected_id(), "", "the selected child went with its Repeat")
	assert_eq(ed.get_destination_id(), "", "the destination went too")
	assert_true(ed.is_empty())


func test_removing_a_child_keeps_the_destination_repeat() -> void:
	var ed: ProgramEditor = F.editor()
	var loop_id: String = ed.tap_add("repeat").block_id
	var child_id: String = ed.tap_add("forward").block_id
	ed.remove_block(child_id)
	assert_eq(ed.get_destination_id(), loop_id)
	assert_eq(ed.get_selected_id(), "")
	assert_eq(ed.get_child_count(loop_id), 0)


func test_removing_an_unrelated_block_keeps_the_selection() -> void:
	var ed: ProgramEditor = F.editor("FRL")
	ed.select_block("b3")
	ed.remove_block("b1")
	assert_eq(ed.get_selected_id(), "b3")


func test_remove_unknown_block_is_refused() -> void:
	var ed: ProgramEditor = F.editor("F")
	_assert_refused(ed.remove_block("nope"), Reason.UNKNOWN_BLOCK, "unknown")
	_assert_refused(ed.remove_block(""), Reason.UNKNOWN_BLOCK, "empty id")


func test_delete_selected_removes_what_was_just_added() -> void:
	var ed: ProgramEditor = F.editor()
	ed.tap_add("forward")
	var second: String = ed.tap_add("turn_left").block_id
	var result: EditResult = ed.delete_selected()
	assert_true(result.ok)
	assert_eq(result.block_id, second)
	assert_eq(F.top_ids(ed), ["block_001"] as Array[String])
	assert_eq(ed.get_selected_id(), "")


func test_delete_selected_with_nothing_selected_is_refused() -> void:
	var ed: ProgramEditor = F.editor("F")
	_assert_refused(ed.delete_selected(), Reason.NOTHING_SELECTED, "no selection")
	assert_eq(ed.get_block_count(), 1)


func test_clear_removes_everything_and_resets_selection() -> void:
	var ed: ProgramEditor = F.editor()
	ed.tap_add("repeat")
	ed.tap_add("forward")
	var result: EditResult = ed.clear()
	assert_true(result.ok and result.changed)
	assert_true(ed.is_empty())
	assert_eq(ed.get_selected_id(), "")
	assert_eq(ed.get_destination_id(), "")


func test_clearing_an_empty_program_is_a_quiet_no_op() -> void:
	var ed: ProgramEditor = F.editor()
	watch_signals(ed)
	var result: EditResult = ed.clear()
	assert_true(result.ok)
	assert_false(result.changed)
	assert_false(ed.can_undo(), "nothing to undo")
	assert_signal_not_emitted(ed, "program_changed")


# ------------------------------------------------------------------- selection --

func test_select_block() -> void:
	var ed: ProgramEditor = F.editor("FR")
	var result: EditResult = ed.select_block("b2")
	assert_true(result.ok and result.changed)
	assert_eq(ed.get_selected_id(), "b2")
	var again: EditResult = ed.select_block("b2")
	assert_true(again.ok)
	assert_false(again.changed, "selecting the same block again changes nothing")
	_assert_refused(ed.select_block("nope"), Reason.UNKNOWN_BLOCK, "unknown")
	assert_eq(ed.get_selected_id(), "b2", "a refused selection leaves the old one")
	ed.clear_selection()
	assert_eq(ed.get_selected_id(), "")


func test_select_destination() -> void:
	var ed: ProgramEditor = F.editor("2[F]R")  # b1 repeat, b2 F, b3 R
	assert_true(ed.select_destination("b1").ok)
	assert_eq(ed.get_destination_id(), "b1")
	_assert_refused(ed.select_destination("b3"), Reason.NOT_A_REPEAT, "a primitive")
	_assert_refused(ed.select_destination("b2"), Reason.NOT_A_REPEAT, "a child")
	_assert_refused(ed.select_destination("nope"), Reason.UNKNOWN_BLOCK, "unknown")
	assert_eq(ed.get_destination_id(), "b1")
	ed.select_top_level()
	assert_eq(ed.get_destination_id(), "")


func test_selection_signals_fire_only_on_real_changes() -> void:
	var ed: ProgramEditor = F.editor("2[F]R")
	watch_signals(ed)
	ed.select_block("b3")
	assert_signal_emit_count(ed, "selection_changed", 1)
	assert_signal_emitted_with_parameters(ed, "selection_changed", ["b3", ""])
	ed.select_block("b3")
	ed.select_top_level()
	ed.clear_selection()
	ed.clear_selection()
	assert_signal_emit_count(ed, "selection_changed", 2, "only the first select and the first clear changed anything")
	ed.select_destination("b1")
	assert_signal_emitted_with_parameters(ed, "selection_changed", ["", "b1"])


func test_selection_does_not_touch_history() -> void:
	var ed: ProgramEditor = F.editor("FR")
	ed.select_block("b1")
	ed.select_top_level()
	ed.clear_selection()
	assert_false(ed.can_undo())


# ---------------------------------------------------------------------- palette --

func test_palette_lists_the_missions_blocks_in_order_and_all_enabled() -> void:
	var ed: ProgramEditor = F.editor("", 8, ["turn_right", "forward", "repeat"] as Array[String])
	var types: Array[String] = []
	for entry: PaletteEntry in ed.get_palette():
		types.append(entry.type)
		assert_true(entry.enabled, entry.type)
		assert_eq(entry.reason, Reason.NONE)
	assert_eq(types, ["turn_right", "forward", "repeat"] as Array[String], "authoring order is kept, nothing else appears")


func test_palette_disables_everything_when_the_program_is_full() -> void:
	var ed: ProgramEditor = F.editor("FFF", 3)
	for entry: PaletteEntry in ed.get_palette():
		assert_false(entry.enabled, entry.type)
		assert_eq(entry.reason, Reason.LIMIT_REACHED, entry.type)


func test_palette_disables_repeat_while_the_destination_is_a_repeat() -> void:
	var ed: ProgramEditor = F.editor()
	ed.tap_add("repeat")
	for entry: PaletteEntry in ed.get_palette():
		if entry.type == "repeat":
			assert_false(entry.enabled)
			assert_eq(entry.reason, Reason.NESTED_REPEAT)
		else:
			assert_true(entry.enabled, entry.type)
	ed.select_top_level()
	for entry: PaletteEntry in ed.get_palette():
		assert_true(entry.enabled, "%s is available again at the top level" % entry.type)


func test_palette_reflects_the_limit_as_it_changes() -> void:
	var ed: ProgramEditor = F.editor("FF", 3)
	assert_true(ed.get_palette()[0].enabled)
	ed.tap_add("forward")
	assert_false(ed.get_palette()[0].enabled)
	ed.undo()
	assert_true(ed.get_palette()[0].enabled, "undo makes room again")


# ----------------------------------------------------------------------- slots --

func _slot_pairs(slots: Array[InsertionSlot]) -> Array:
	var out: Array = []
	for slot: InsertionSlot in slots:
		out.append([slot.parent_id, slot.index])
	return out


func test_slots_for_adding_to_an_empty_program() -> void:
	var ed: ProgramEditor = F.editor()
	assert_eq(_slot_pairs(ed.get_valid_slots_for_add("forward")), [["", 0]])


func test_slots_for_adding_a_primitive_include_every_repeat_body() -> void:
	var ed: ProgramEditor = F.editor("F2[RL]")  # top: b1, b2(repeat); body of b2: b3, b4
	assert_eq(_slot_pairs(ed.get_valid_slots_for_add("forward")), [
		["", 0], ["", 1], ["", 2],
		["b2", 0], ["b2", 1], ["b2", 2],
	])


func test_slots_for_adding_a_repeat_are_top_level_only() -> void:
	var ed: ProgramEditor = F.editor("F2[RL]")
	assert_eq(_slot_pairs(ed.get_valid_slots_for_add("repeat")), [["", 0], ["", 1], ["", 2]])


func test_there_are_no_slots_for_a_full_program_or_a_forbidden_type() -> void:
	assert_true(F.editor("FFF", 3).get_valid_slots_for_add("forward").is_empty())
	assert_true(F.editor("", 8, ["forward"] as Array[String]).get_valid_slots_for_add("repeat").is_empty())
	assert_true(F.editor().get_valid_slots_for_add("jump").is_empty())


func test_slots_for_moving_leave_out_slots_that_change_nothing() -> void:
	var ed: ProgramEditor = F.editor("FR")  # b1 b2
	assert_eq(_slot_pairs(ed.get_valid_slots_for_move("b1")), [["", 2]], "slots 0 and 1 leave b1 where it is")
	assert_eq(_slot_pairs(ed.get_valid_slots_for_move("b2")), [["", 0]], "slots 1 and 2 leave b2 where it is")


func test_slots_for_moving_a_primitive_include_repeat_bodies() -> void:
	var ed: ProgramEditor = F.editor("F2[RL]")  # b1 F at top index 0; repeat b2
	assert_eq(_slot_pairs(ed.get_valid_slots_for_move("b1")), [["", 2], ["b2", 0], ["b2", 1], ["b2", 2]])


func test_slots_for_moving_a_repeat_exclude_other_repeats() -> void:
	var ed: ProgramEditor = F.editor("F2[RL]")  # repeat b2 sits at top index 1
	assert_eq(_slot_pairs(ed.get_valid_slots_for_move("b2")), [["", 0]], "no body slots: a Repeat cannot nest")


func test_slots_for_moving_an_unknown_block_are_empty() -> void:
	assert_true(F.editor("F").get_valid_slots_for_move("nope").is_empty())


func test_every_slot_reported_valid_really_is_valid() -> void:
	var ed: ProgramEditor = F.editor("FR2[LF]F")
	for block_id: String in ["b1", "b2", "b3", "b4", "b5", "b6"]:
		for slot: InsertionSlot in ed.get_valid_slots_for_move(block_id):
			var check: EditResult = ed.can_move(block_id, slot.parent_id, slot.index)
			assert_true(check.ok and check.changed, "%s -> (%s,%d)" % [block_id, slot.parent_id, slot.index])
	for type_id: String in ["forward", "repeat"]:
		for slot: InsertionSlot in ed.get_valid_slots_for_add(type_id):
			assert_true(ed.can_add(type_id, slot.parent_id, slot.index).ok)


# --------------------------------------------------------------------- queries --

func test_queries_describe_the_tree() -> void:
	var ed: ProgramEditor = F.editor("F2[RL]R")  # b1 F, b2 repeat, b3 R, b4 L, b5 R
	assert_eq(ed.get_block_count(), 5)
	assert_true(ed.has_block("b4"))
	assert_false(ed.has_block("nope"))
	assert_false(ed.has_block(""))
	assert_eq(ed.get_parent_id("b1"), "")
	assert_eq(ed.get_parent_id("b3"), "b2")
	assert_eq(ed.get_parent_id("nope"), "")
	assert_eq(ed.get_index_in_parent("b1"), 0)
	assert_eq(ed.get_index_in_parent("b2"), 1)
	assert_eq(ed.get_index_in_parent("b4"), 1)
	assert_eq(ed.get_index_in_parent("b5"), 2)
	assert_eq(ed.get_index_in_parent("nope"), -1)
	assert_eq(ed.get_child_count("b2"), 2)
	assert_eq(ed.get_child_count("b1"), -1, "not a Repeat")
	assert_eq(ed.get_child_count("nope"), -1)


func test_get_program_returns_a_copy() -> void:
	var ed: ProgramEditor = F.editor("FR")
	var copy: Program = ed.get_program()
	copy.blocks.clear()
	copy.blocks.append(BlockNode.primitive("hacked", "forward"))
	assert_eq(F.top_ids(ed), ["b1", "b2"] as Array[String], "editing the copy cannot change the editor")
	assert_true(ed.get_program().equals(ed.get_program()), "each call gives an equal program")


func test_runnable_follows_validity() -> void:
	var ed: ProgramEditor = F.editor()
	assert_false(ed.is_runnable(), "an empty program cannot run")
	assert_true(ed.validate().has_code(ProgramIssue.Code.EMPTY_PROGRAM))
	ed.tap_add("forward")
	assert_true(ed.is_runnable())
	assert_true(ed.validate().is_valid())
	ed.clear()
	assert_false(ed.is_runnable())


func test_an_empty_repeat_counts_as_a_runnable_program() -> void:
	# Decision D15: an empty Repeat is a valid block; it simply runs zero commands.
	var ed: ProgramEditor = F.editor()
	ed.tap_add("repeat")
	assert_true(ed.is_runnable())


# ------------------------------------------------------------------------- ids --

func test_ids_are_never_reused_after_a_delete() -> void:
	var ed: ProgramEditor = F.editor()
	ed.tap_add("forward")
	ed.tap_add("forward")
	var third: String = ed.tap_add("forward").block_id
	assert_eq(third, "block_003")
	ed.remove_block(third)
	assert_eq(ed.tap_add("forward").block_id, "block_004", "003 is not handed out again")


func test_ids_are_never_reused_after_undo() -> void:
	var ed: ProgramEditor = F.editor()
	var first: String = ed.tap_add("forward").block_id
	ed.undo()
	var second: String = ed.tap_add("forward").block_id
	assert_ne(second, first, "a new block after an undo gets a fresh id")
	ed.undo()
	ed.redo()
	assert_eq(F.top_ids(ed), [second] as Array[String], "redo restores the id that was undone")


func test_ids_are_unique_across_a_long_session() -> void:
	var ed: ProgramEditor = F.editor("", 64)
	var issued: Dictionary = {}
	for i: int in 200:
		var result: EditResult = ed.tap_add("forward")
		if result.ok:
			assert_false(issued.has(result.block_id), "id %s issued twice" % result.block_id)
			issued[result.block_id] = true
		if i % 3 == 2:
			ed.delete_selected()
		if i % 7 == 6:
			ed.undo()
	assert_gt(issued.size(), 100)


func test_loading_continues_numbering_above_existing_ids() -> void:
	var ed: ProgramEditor = F.editor()
	var program := Program.new()
	program.mission_id = P.MISSION
	program.blocks.append(BlockNode.primitive("block_007", "forward"))
	program.blocks.append(BlockNode.primitive("block_010", "turn_left"))
	program.blocks.append(BlockNode.primitive("my_own_id", "forward"))
	assert_true(ed.load_program(program).is_valid())
	assert_eq(ed.tap_add("forward").block_id, "block_011")


func test_loading_other_id_styles_starts_at_one() -> void:
	var ed: ProgramEditor = F.editor("FR")  # ids b1, b2
	assert_eq(ed.tap_add("forward").block_id, "block_001")


func test_loading_ignores_absurdly_long_numeric_suffixes() -> void:
	var ed: ProgramEditor = F.editor()
	var program := Program.new()
	program.mission_id = P.MISSION
	program.blocks.append(BlockNode.primitive("block_99999999999999999999", "forward"))
	program.blocks.append(BlockNode.primitive("block_x12", "forward"))
	program.blocks.append(BlockNode.primitive("block_", "forward"))
	assert_true(ed.load_program(program).is_valid())
	assert_eq(ed.tap_add("forward").block_id, "block_001", "overlong or non-numeric suffixes are ignored, not overflowed")


func test_loading_handles_the_largest_accepted_suffix() -> void:
	var ed: ProgramEditor = F.editor()
	var program := Program.new()
	program.mission_id = P.MISSION
	program.blocks.append(BlockNode.primitive("block_999999999", "forward"))
	assert_true(ed.load_program(program).is_valid())
	assert_eq(ed.tap_add("forward").block_id, "block_1000000000")


# --------------------------------------------------------------------- loading --

func test_load_replaces_the_program_and_clears_state() -> void:
	var ed: ProgramEditor = F.editor()
	ed.tap_add("repeat")
	ed.tap_add("forward")
	watch_signals(ed)
	var report: ValidationReport = ed.load_program(P.program("FRL"))
	assert_true(report.is_valid())
	assert_eq(F.top_ids(ed), ["b1", "b2", "b3"] as Array[String])
	assert_false(ed.can_undo(), "history does not survive a load")
	assert_false(ed.can_redo())
	assert_eq(ed.get_selected_id(), "")
	assert_eq(ed.get_destination_id(), "")
	assert_signal_emitted_with_parameters(ed, "program_changed", [ProgramEditor.EditKind.LOAD, ""])
	assert_signal_emitted_with_parameters(ed, "history_changed", [false, false])


func test_an_empty_program_can_be_loaded() -> void:
	var ed: ProgramEditor = F.editor("FR")
	var empty := Program.new()
	empty.mission_id = P.MISSION
	assert_true(ed.load_program(empty).is_valid())
	assert_true(ed.is_empty())


func test_load_refuses_a_program_from_another_mission() -> void:
	var ed: ProgramEditor = F.editor("FR")
	var report: ValidationReport = ed.load_program(P.program("F", "other_mission"))
	assert_true(report.has_code(ProgramIssue.Code.MISSION_MISMATCH))
	assert_eq(F.top_ids(ed), ["b1", "b2"] as Array[String], "the current program is untouched")
	var empty := Program.new()
	empty.mission_id = "other_mission"
	assert_true(ed.load_program(empty).has_code(ProgramIssue.Code.MISSION_MISMATCH), "an empty program for another mission is refused too")


func test_load_refuses_programs_the_mission_would_reject() -> void:
	var ed: ProgramEditor = F.editor("F", 4, ["forward", "repeat"] as Array[String])
	assert_true(ed.load_program(P.program("FFFFF")).has_code(ProgramIssue.Code.TOO_MANY_BLOCKS))
	assert_true(ed.load_program(P.program("FR")).has_code(ProgramIssue.Code.BLOCK_NOT_ALLOWED))
	assert_true(ed.load_program(P.program("10[F]")).has_code(ProgramIssue.Code.REPEAT_COUNT_OUT_OF_RANGE))
	assert_true(ed.load_program(null).has_code(ProgramIssue.Code.NO_PROGRAM))
	assert_eq(F.top_ids(ed), ["b1"] as Array[String], "every refusal left the program alone")


func test_load_takes_a_private_copy() -> void:
	var ed: ProgramEditor = F.editor()
	var program: Program = P.program("FR")
	ed.load_program(program)
	program.blocks.clear()
	assert_eq(F.top_ids(ed), ["b1", "b2"] as Array[String])


func test_load_from_dict_round_trips() -> void:
	var source: ProgramEditor = F.editor()
	source.tap_add("repeat")
	source.tap_add("forward")
	source.tap_add("turn_right")
	var text: String = JSON.stringify(source.get_program().to_dict())
	var target: ProgramEditor = F.editor()
	assert_true(target.load_from_dict(JSON.parse_string(text)).is_valid())
	assert_true(target.get_program().equals(source.get_program()))
	assert_eq(target.tap_add("forward").block_id, "block_004", "numbering carries on from the saved ids")


func test_load_from_dict_reports_bad_data() -> void:
	var ed: ProgramEditor = F.editor("F")
	assert_true(ed.load_from_dict(5).has_code(ProgramIssue.Code.NOT_AN_OBJECT))
	assert_true(ed.load_from_dict(null).has_code(ProgramIssue.Code.NOT_AN_OBJECT))
	var bad_type: Dictionary = {"schema_version": 1, "mission": P.MISSION, "blocks": [{"id": "x", "t": 5}]}
	assert_true(ed.load_from_dict(bad_type).has_code(ProgramIssue.Code.WRONG_FIELD_TYPE))
	var unknown_block: Dictionary = {"schema_version": 1, "mission": P.MISSION, "blocks": [{"id": "x", "t": "teleport"}]}
	assert_true(ed.load_from_dict(unknown_block).has_code(ProgramIssue.Code.UNKNOWN_BLOCK_TYPE))
	assert_eq(F.top_ids(ed), ["b1"] as Array[String], "bad data never replaces the program")


func test_a_closed_rule_set_allows_nothing() -> void:
	# A null rule set is a programming error; the editor degrades to a safe, empty, inert state.
	var ed := ProgramEditor.new(null)
	assert_push_error("needs rules")  # the guard reports the misuse loudly
	assert_false(ed.tap_add("forward").ok)
	assert_true(ed.is_empty())
