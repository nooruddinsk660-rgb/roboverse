extends GutTest
## ProgramEditor: undo and redo restore EXACT earlier states.

const F = preload("res://tests/support/editor_fixtures.gd")
const P = preload("res://tests/support/program_text.gd")

const Reason = EditResult.Reason
const Kind = ProgramEditor.EditKind


## Every kind of edit from the PRD, each applied to a preloaded program.
## Each case is [label, program text, setup, edit]. `setup` runs first (selecting
## things is not an edit and is not undoable), and the "before" state is taken
## AFTER it, so undo is compared with the state just before the edit itself.
## The lambdas take only the editor, so they capture nothing.
func _edit_cases() -> Array:
	var nothing := func(_ed: ProgramEditor) -> void: pass
	return [
		["add a block", "F2[RL]", nothing, func(ed: ProgramEditor) -> void: ed.tap_add("turn_left")],
		["add into a repeat", "F2[RL]", func(ed: ProgramEditor) -> void: ed.select_destination("b2"), func(ed: ProgramEditor) -> void: ed.tap_add("forward")],
		["add a repeat", "FR", nothing, func(ed: ProgramEditor) -> void: ed.tap_add("repeat")],
		["add at a slot", "FRL", nothing, func(ed: ProgramEditor) -> void: ed.add_block("forward", "", 1)],
		["remove a block", "FRL", nothing, func(ed: ProgramEditor) -> void: ed.remove_block("b2")],
		["remove a repeat with children", "F2[RL]R", nothing, func(ed: ProgramEditor) -> void: ed.remove_block("b2")],
		["remove a child", "F2[RL]", nothing, func(ed: ProgramEditor) -> void: ed.remove_block("b3")],
		["delete selected", "FRL", func(ed: ProgramEditor) -> void: ed.select_block("b3"), func(ed: ProgramEditor) -> void: ed.delete_selected()],
		["remove the destination repeat", "F2[RL]", func(ed: ProgramEditor) -> void: ed.select_destination("b2"), func(ed: ProgramEditor) -> void: ed.remove_block("b2")],
		["reorder", "FRLF", nothing, func(ed: ProgramEditor) -> void: ed.move_block("b1", "", 3)],
		["move into a repeat", "F2[RL]", nothing, func(ed: ProgramEditor) -> void: ed.move_block("b1", "b2", 1)],
		["move out of a repeat", "F2[RL]", nothing, func(ed: ProgramEditor) -> void: ed.move_block("b3", "", 0)],
		["reorder inside a repeat", "3[FRL]", nothing, func(ed: ProgramEditor) -> void: ed.move_block("b2", "b1", 3)],
		["set repeat count", "2[F]", nothing, func(ed: ProgramEditor) -> void: ed.set_repeat_count("b1", 7)],
		["step repeat count", "5[F]", nothing, func(ed: ProgramEditor) -> void: ed.change_repeat_count("b1", -1)],
		["clear", "F2[RL]R", func(ed: ProgramEditor) -> void: ed.select_destination("b2"), func(ed: ProgramEditor) -> void: ed.clear()],
	]


func test_every_kind_of_edit_undoes_and_redoes_exactly() -> void:
	for case_data: Array in _edit_cases():
		var label: String = case_data[0]
		var ed: ProgramEditor = F.editor(case_data[1], 12)
		var setup: Callable = case_data[2]
		setup.call(ed)
		var before: Dictionary = F.state_of(ed)
		var apply: Callable = case_data[3]
		apply.call(ed)
		var after: Dictionary = F.state_of(ed)
		assert_ne(after["program"], before["program"], "%s changed something" % label)
		assert_true(ed.can_undo(), label)

		assert_true(ed.undo().ok, label)
		var undone: Dictionary = F.state_of(ed)
		assert_eq(undone["program"], before["program"], "%s: undo restores the exact program, ids included" % label)
		assert_eq(undone["selected"], before["selected"], "%s: undo restores the selection" % label)
		assert_eq(undone["destination"], before["destination"], "%s: undo restores the destination" % label)

		assert_true(ed.redo().ok, label)
		var redone: Dictionary = F.state_of(ed)
		assert_eq(redone["program"], after["program"], "%s: redo restores the exact program" % label)
		assert_eq(redone["selected"], after["selected"], label)
		assert_eq(redone["destination"], after["destination"], label)


func test_undo_restores_a_deleted_block_with_its_original_id() -> void:
	var ed: ProgramEditor = F.editor()
	ed.tap_add("forward")
	var second: String = ed.tap_add("turn_left").block_id
	ed.tap_add("forward")
	ed.remove_block(second)
	ed.undo()
	assert_eq(F.top_ids(ed), ["block_001", second, "block_003"] as Array[String])
	assert_eq(ed.get_program().blocks[1].type, "turn_left")


func test_undo_restores_a_deleted_repeat_and_all_its_children() -> void:
	var ed: ProgramEditor = F.editor("F2[RL]R", 12)
	var before: Program = ed.get_program()
	ed.remove_block("b2")
	assert_eq(ed.get_block_count(), 2)
	ed.undo()
	assert_true(ed.get_program().equals(before), "repeat, count, children, order and ids all back")
	assert_eq(ed.get_block_count(), 5)


func test_undo_restores_the_repeat_count() -> void:
	var ed: ProgramEditor = F.editor("2[F]")
	ed.set_repeat_count("b1", 9)
	ed.set_repeat_count("b1", 4)
	ed.undo()
	assert_eq(ed.get_program().blocks[0].count, 9)
	ed.undo()
	assert_eq(ed.get_program().blocks[0].count, 2)


func test_undo_restores_the_selection_and_destination() -> void:
	var ed: ProgramEditor = F.editor()
	var loop_id: String = ed.tap_add("repeat").block_id
	var child: String = ed.tap_add("forward").block_id
	assert_eq(ed.get_selected_id(), child)
	assert_eq(ed.get_destination_id(), loop_id)
	ed.remove_block(loop_id)
	assert_eq(ed.get_destination_id(), "")
	ed.undo()
	assert_eq(ed.get_destination_id(), loop_id, "the destination Repeat is back")
	assert_eq(ed.get_selected_id(), child, "and so is the selected child")
	ed.undo()  # undo adding the child
	assert_eq(ed.get_selected_id(), loop_id, "selection returns to what it was before the add")
	ed.undo()  # undo adding the repeat
	assert_eq(ed.get_selected_id(), "")
	assert_eq(ed.get_destination_id(), "")


func test_a_long_chain_undoes_all_the_way_back_and_redoes_all_the_way_forward() -> void:
	var ed: ProgramEditor = F.editor("", 12)
	var states: Array[Dictionary] = [F.state_of(ed)]
	var steps: Array[Callable] = [
		func(e: ProgramEditor) -> void: e.tap_add("forward"),
		func(e: ProgramEditor) -> void: e.tap_add("repeat"),
		func(e: ProgramEditor) -> void: e.tap_add("turn_right"),
		func(e: ProgramEditor) -> void: e.tap_add("turn_left"),
		func(e: ProgramEditor) -> void: e.set_repeat_count("block_002", 5),
		func(e: ProgramEditor) -> void: e.select_top_level(); e.tap_add("forward"),
		func(e: ProgramEditor) -> void: e.move_block("block_003", "", 0),
		func(e: ProgramEditor) -> void: e.remove_block("block_004"),
		func(e: ProgramEditor) -> void: e.move_block("block_005", "block_002", 0),
		func(e: ProgramEditor) -> void: e.clear(),
	]
	for step_index: int in steps.size():
		var step: Callable = steps[step_index]
		step.call(ed)
		var state: Dictionary = F.state_of(ed)
		assert_ne(state["program"], states.back()["program"], "step %d really changed the program (a refused step would hide a bug)" % (step_index + 1))
		states.append(state)
	for i: int in range(steps.size() - 1, -1, -1):
		assert_true(ed.undo().ok, "undo step %d" % i)
		assert_eq(F.state_of(ed)["program"], states[i]["program"], "state after undoing back to step %d" % i)
	assert_false(ed.can_undo())
	_assert_refused(ed.undo(), Reason.NOTHING_TO_UNDO, "nothing left to undo")
	for i: int in range(1, steps.size() + 1):
		assert_true(ed.redo().ok, "redo step %d" % i)
		assert_eq(F.state_of(ed)["program"], states[i]["program"], "state after redoing step %d" % i)
	assert_false(ed.can_redo())
	_assert_refused(ed.redo(), Reason.NOTHING_TO_REDO, "nothing left to redo")


func _assert_refused(result: EditResult, reason: int, label: String) -> void:
	assert_false(result.ok, label)
	assert_eq(result.reason, reason, label)


func test_a_new_edit_after_undo_discards_the_redo_history() -> void:
	var ed: ProgramEditor = F.editor()
	ed.tap_add("forward")
	ed.tap_add("turn_left")
	ed.undo()
	assert_true(ed.can_redo())
	ed.tap_add("turn_right")
	assert_false(ed.can_redo(), "a new branch replaces the undone one")
	_assert_refused(ed.redo(), Reason.NOTHING_TO_REDO, "redo after a new edit")


func test_refused_and_no_op_edits_create_no_undo_steps() -> void:
	var ed: ProgramEditor = F.editor("", 4)
	ed.tap_add("forward")
	ed.tap_add("repeat")
	ed.tap_add("forward")
	# Refusals:
	ed.tap_add("jump")
	ed.tap_add("repeat")              # nested
	ed.remove_block("nope")
	ed.move_block("block_001", "nope", 0)
	ed.set_repeat_count("block_002", 99)
	ed.add_block("forward", "", 99)
	ed.delete_selected()  # this one is valid: it deletes the selected child
	ed.undo()
	# No-ops:
	ed.set_repeat_count("block_002", 2)
	ed.move_block("block_001", "", 0)
	ed.select_block("block_001")
	ed.select_top_level()
	var undo_steps: int = 0
	while ed.undo().ok:
		undo_steps += 1
	assert_eq(undo_steps, 3, "exactly the three real adds remain; the delete was undone; nothing else counted")


func test_history_is_bounded() -> void:
	var ed: ProgramEditor = F.editor("", 64)
	for _i: int in 60:
		assert_true(ed.tap_add("forward").ok)
	var undone: int = 0
	while ed.can_undo():
		ed.undo()
		undone += 1
	assert_eq(undone, ProgramEditor.HISTORY_LIMIT, "only the most recent 50 steps are kept")
	assert_eq(ed.get_block_count(), 10, "60 adds minus the 50 that could be undone")


func test_redo_history_cannot_exceed_the_bound_either() -> void:
	var ed: ProgramEditor = F.editor("", 64)
	for _i: int in 60:
		ed.tap_add("forward")
	while ed.can_undo():
		ed.undo()
	var redone: int = 0
	while ed.can_redo():
		ed.redo()
		redone += 1
	assert_eq(redone, ProgramEditor.HISTORY_LIMIT)
	assert_eq(ed.get_block_count(), 60)


func test_undo_and_redo_never_touch_the_id_counter() -> void:
	var ed: ProgramEditor = F.editor()
	ed.tap_add("forward")
	ed.tap_add("forward")
	ed.undo()
	ed.undo()
	ed.redo()
	ed.redo()
	assert_eq(ed.tap_add("forward").block_id, "block_003", "counting continues, nothing was recycled")


func test_undo_works_after_a_load_only_for_later_edits() -> void:
	var ed: ProgramEditor = F.editor("FR")
	assert_false(ed.can_undo(), "a load is the starting point, not an edit")
	ed.tap_add("forward")
	assert_true(ed.undo().ok)
	assert_eq(F.top_ids(ed), ["b1", "b2"] as Array[String])
	assert_false(ed.can_undo())


func test_load_discards_existing_history() -> void:
	var ed: ProgramEditor = F.editor()
	ed.tap_add("forward")
	ed.tap_add("turn_left")
	ed.undo()
	ed.load_program(P.program("RL"))
	assert_false(ed.can_undo())
	assert_false(ed.can_redo())


# ---------------------------------------------------------------------- signals --

func test_add_emits_the_new_block_and_history_state() -> void:
	var ed: ProgramEditor = F.editor()
	watch_signals(ed)
	var id: String = ed.tap_add("forward").block_id
	assert_signal_emitted_with_parameters(ed, "program_changed", [Kind.ADD, id])
	assert_signal_emitted_with_parameters(ed, "history_changed", [true, false])
	assert_signal_emitted_with_parameters(ed, "selection_changed", [id, ""])
	assert_signal_emit_count(ed, "program_changed", 1)


func test_each_kind_of_edit_reports_its_kind() -> void:
	var cases: Array = [
		[Kind.REMOVE, "FRL", func(ed: ProgramEditor) -> void: ed.remove_block("b2")],
		[Kind.MOVE, "FRL", func(ed: ProgramEditor) -> void: ed.move_block("b1", "", 3)],
		[Kind.SET_REPEAT_COUNT, "2[F]", func(ed: ProgramEditor) -> void: ed.set_repeat_count("b1", 5)],
		[Kind.CLEAR, "FRL", func(ed: ProgramEditor) -> void: ed.clear()],
	]
	for c: Array in cases:
		var ed: ProgramEditor = F.editor(c[1])
		watch_signals(ed)
		var apply: Callable = c[2]
		apply.call(ed)
		assert_signal_emit_count(ed, "program_changed", 1, "kind %d" % c[0])
		var params: Array = get_signal_parameters(ed, "program_changed")
		assert_eq(params[0], c[0])


func test_undo_and_redo_emit_their_own_kinds_and_history_state() -> void:
	var ed: ProgramEditor = F.editor()
	ed.tap_add("forward")
	watch_signals(ed)
	ed.undo()
	assert_signal_emitted_with_parameters(ed, "program_changed", [Kind.UNDO, ""])
	assert_signal_emitted_with_parameters(ed, "history_changed", [false, true])
	ed.redo()
	assert_signal_emitted_with_parameters(ed, "program_changed", [Kind.REDO, ""])
	assert_signal_emitted_with_parameters(ed, "history_changed", [true, false])


func test_refused_undo_and_redo_emit_nothing() -> void:
	var ed: ProgramEditor = F.editor()
	watch_signals(ed)
	ed.undo()
	ed.redo()
	assert_signal_not_emitted(ed, "program_changed")
	assert_signal_not_emitted(ed, "history_changed")
	assert_signal_not_emitted(ed, "selection_changed")


func test_undo_reports_selection_changes_only_when_there_are_some() -> void:
	var ed: ProgramEditor = F.editor("FR")
	ed.select_block("b1")
	ed.move_block("b2", "", 0)   # selects b2
	watch_signals(ed)
	ed.undo()                     # selection returns to b1
	assert_signal_emitted_with_parameters(ed, "selection_changed", ["b1", ""])


# ------------------------------------------------------- listeners see settled state --

func test_listeners_see_the_finished_state() -> void:
	var ed: ProgramEditor = F.editor("F")
	var seen: Array = []
	var on_change := func(_kind: int, _id: String) -> void:
		seen.append("changed")
	ed.program_changed.connect(on_change)
	ed.tap_add("turn_left")
	ed.undo()
	ed.program_changed.disconnect(on_change)
	assert_eq(seen, ["changed", "changed"])
