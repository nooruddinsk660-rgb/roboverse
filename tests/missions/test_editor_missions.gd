extends GutTest
## ProgramEditor -> ProgramRunner: building real programs the way a child does
## (taps, the Repeat stepper, delete, undo) and running what the editor produces.

const F = preload("res://tests/support/editor_fixtures.gd")
const M4_PATH: String = "res://data/missions/w1_m4_repeat_the_steps.json"

var _m4: Dictionary = {}
var _m4_rules: ProgramRules = null


func before_all() -> void:
	_m4 = JSON.parse_string(FileAccess.get_file_as_string(M4_PATH))
	var result: ProgramRules.Result = ProgramRules.from_mission_dict(_m4)
	assert_true(result.is_ok(), ", ".join(result.errors))
	_m4_rules = result.rules


func _run(program: Program, rules: ProgramRules, layout: Array, heading: int = Heading.EAST) -> ProgramRunner:
	var grid: WorldGrid.ParseResult = WorldGrid.parse(layout)
	assert_true(grid.is_ok(), ", ".join(grid.errors))
	var runner := ProgramRunner.new()
	var loaded: bool = runner.load_run(grid.grid, heading, program, rules)
	assert_true(loaded, "the editor's program is accepted: %s" % ", ".join(runner.get_report().describe_all()))
	if loaded:
		runner.start()
		runner.run_to_end()
	return runner


## Taps in the Mission 4 reference program: Repeat 4 of (forward, right, forward, left).
func _tap_in_the_reference(ed: ProgramEditor) -> void:
	ed.tap_add("repeat")
	ed.change_repeat_count(ed.get_destination_id(), 1)
	ed.change_repeat_count(ed.get_destination_id(), 1)
	ed.tap_add("forward")
	ed.tap_add("turn_right")
	ed.tap_add("forward")
	ed.tap_add("turn_left")


# ------------------------------------------------------------------ Mission 4 --

func test_tapping_in_the_reference_builds_exactly_the_reference() -> void:
	var ed := ProgramEditor.new(_m4_rules)
	_tap_in_the_reference(ed)
	var reference: ProgramParser.ParseResult = ProgramParser.parse({"schema_version": 1, "mission": _m4["id"], "blocks": _m4["reference"]})
	assert_true(reference.is_ok())
	assert_eq(F.shape(ed.get_program().blocks), F.shape(reference.program.blocks), "same blocks, counts and order (ids differ by design)")
	assert_eq(ed.get_block_count(), 5)
	assert_eq(ed.get_block_count(), int(_m4["par_blocks"]), "exactly at par")
	assert_true(ed.is_runnable())


func test_the_taps_in_the_reference_run_to_success() -> void:
	var ed := ProgramEditor.new(_m4_rules)
	_tap_in_the_reference(ed)
	var runner: ProgramRunner = _run(ed.get_program(), _m4_rules, _m4["layout"])
	assert_eq(runner.get_outcome(), SimOutcome.Result.SUCCESS)
	assert_eq(runner.get_kernel().get_grid_position(), Vector2i(4, 4))
	assert_eq(runner.get_kernel().get_heading(), Heading.EAST)
	assert_true(runner.get_kernel().is_bonus_collected())
	assert_eq(runner.get_kernel().get_tick_count(), 480)


func test_the_block_limit_stops_a_child_unrolling_the_loop() -> void:
	var ed := ProgramEditor.new(_m4_rules)
	var pattern: Array[String] = ["forward", "turn_right", "forward", "turn_left"]
	var added: int = 0
	var refusal: EditResult = null
	for i: int in 16:
		var result: EditResult = ed.tap_add(pattern[i % 4])
		if not result.ok:
			refusal = result
			break
		added += 1
	assert_eq(added, 8, "Mission 4 allows 8 blocks")
	assert_not_null(refusal)
	assert_eq(refusal.reason, EditResult.Reason.LIMIT_REACHED)
	assert_true(ed.is_at_limit())


func test_fixing_a_wrong_loop_count_with_the_stepper() -> void:
	var ed := ProgramEditor.new(_m4_rules)
	_tap_in_the_reference(ed)
	var loop_id: String = ed.get_program().blocks[0].id
	ed.change_repeat_count(loop_id, -1)  # 4 -> 3: one repetition short
	var short_run: ProgramRunner = _run(ed.get_program(), _m4_rules, _m4["layout"])
	assert_eq(short_run.get_outcome(), SimOutcome.Result.NOT_AT_GOAL)
	assert_eq(short_run.get_kernel().get_grid_position(), Vector2i(3, 3))
	ed.change_repeat_count(loop_id, 1)   # back to 4
	var fixed_run: ProgramRunner = _run(ed.get_program(), _m4_rules, _m4["layout"])
	assert_eq(fixed_run.get_outcome(), SimOutcome.Result.SUCCESS)


func test_undo_walks_back_through_a_build() -> void:
	var ed := ProgramEditor.new(_m4_rules)
	_tap_in_the_reference(ed)
	assert_eq(ed.get_block_count(), 5)
	ed.undo()  # the last turn_left
	assert_eq(ed.get_block_count(), 4)
	var broken: ProgramRunner = _run(ed.get_program(), _m4_rules, _m4["layout"])
	assert_ne(broken.get_outcome(), SimOutcome.Result.SUCCESS, "without the last block the route no longer works")
	ed.redo()
	var restored: ProgramRunner = _run(ed.get_program(), _m4_rules, _m4["layout"])
	assert_eq(restored.get_outcome(), SimOutcome.Result.SUCCESS, "redo brings the working program back")


func test_a_failed_run_names_a_block_the_editor_knows() -> void:
	# The id in the failure is the id the editor issued, so the UI can highlight that exact block.
	var ed := ProgramEditor.new(_m4_rules)
	var first: String = ed.tap_add("forward").block_id
	var second: String = ed.tap_add("forward").block_id
	ed.tap_add("forward")
	var runner: ProgramRunner = _run(ed.get_program(), _m4_rules, _m4["layout"])
	assert_eq(runner.get_outcome(), SimOutcome.Result.BUMP)
	var failing: String = runner.get_kernel().get_failing_block_id()
	assert_eq(failing, second, "the second block walked into the wall; the first was fine")
	assert_ne(failing, first)
	assert_true(ed.has_block(failing))
	assert_eq(ed.get_index_in_parent(failing), 1)


func test_blocks_inside_a_repeat_report_their_loop_in_the_failure_records() -> void:
	var ed := ProgramEditor.new(_m4_rules)
	var loop_id: String = ed.tap_add("repeat").block_id
	var forward_id: String = ed.tap_add("forward").block_id
	var runner: ProgramRunner = _run(ed.get_program(), _m4_rules, _m4["layout"])
	assert_eq(runner.get_outcome(), SimOutcome.Result.BUMP, "Repeat 2 of forward: (1,0) then the wall at (2,0)")
	var bump: ActionRecord = runner.get_kernel().get_record(runner.get_kernel().get_record_count() - 1)
	assert_eq(bump.block_id, forward_id)
	assert_eq(bump.parent_block_id, loop_id)
	assert_eq(ed.get_parent_id(forward_id), loop_id)


func test_reordering_can_fix_a_program() -> void:
	# R F ... is wrong; moving the turn after the forward makes Pip walk the first stair correctly.
	var ed := ProgramEditor.new(_m4_rules)
	var turn: String = ed.tap_add("turn_right").block_id
	var forward: String = ed.tap_add("forward").block_id
	var bad: ProgramRunner = _run(ed.get_program(), _m4_rules, _m4["layout"])
	assert_ne(bad.get_kernel().get_grid_position(), Vector2i(1, 0))
	assert_true(ed.move_block(turn, "", ProgramEditor.APPEND).ok)
	assert_eq(F.top_ids(ed), [forward, turn] as Array[String], "ids are unchanged by the move")
	var good: ProgramRunner = _run(ed.get_program(), _m4_rules, _m4["layout"])
	assert_eq(good.get_kernel().get_grid_position(), Vector2i(1, 0))


func test_the_editors_program_never_changes_a_run_in_progress() -> void:
	var ed := ProgramEditor.new(_m4_rules)
	_tap_in_the_reference(ed)
	var grid: WorldGrid = WorldGrid.parse(_m4["layout"]).grid
	var runner := ProgramRunner.new()
	assert_true(runner.load_run(grid, Heading.EAST, ed.get_program(), _m4_rules))
	runner.start()
	for _i: int in 100:
		runner.tick()
	ed.clear()  # the child edits while the run is still going
	assert_eq(runner.run_to_end(), SimOutcome.Result.SUCCESS, "the run carries on with the program it started with")


# ----------------------------------------------------------------- Mission 1 --

func _mission_one_rules() -> ProgramRules:
	return ProgramRules.create("w1_m1_wake_up_pip", ["forward"] as Array[String], 6)


func test_mission_one_tutorial_flow() -> void:
	var ed := ProgramEditor.new(_mission_one_rules())
	var palette: Array[PaletteEntry] = ed.get_palette()
	assert_eq(palette.size(), 1, "only Move Forward is offered")
	assert_eq(palette[0].type, "forward")
	for _i: int in 3:
		assert_true(ed.tap_add("forward").ok)
	var runner: ProgramRunner = _run(ed.get_program(), _mission_one_rules(), ["S..G"])
	assert_eq(runner.get_outcome(), SimOutcome.Result.SUCCESS)
	assert_eq(ed.get_block_count(), 3, "exactly par")


func test_mission_one_refuses_what_it_does_not_teach_yet() -> void:
	var ed := ProgramEditor.new(_mission_one_rules())
	assert_eq(ed.tap_add("turn_left").reason, EditResult.Reason.TYPE_NOT_ALLOWED)
	assert_eq(ed.tap_add("repeat").reason, EditResult.Reason.TYPE_NOT_ALLOWED)
	for _i: int in 6:
		assert_true(ed.tap_add("forward").ok)
	assert_eq(ed.tap_add("forward").reason, EditResult.Reason.LIMIT_REACHED, "the maximum is 6 blocks")


# --------------------------------------------------------------- save / restore --

func test_autosave_round_trip_through_json_text() -> void:
	var ed := ProgramEditor.new(_m4_rules)
	_tap_in_the_reference(ed)
	var saved_text: String = JSON.stringify(ed.get_program().to_dict())
	var restored := ProgramEditor.new(_m4_rules)
	var report: ValidationReport = restored.load_from_dict(JSON.parse_string(saved_text))
	assert_true(report.is_valid(), ", ".join(report.describe_all()))
	assert_true(restored.get_program().equals(ed.get_program()), "everything came back, ids included")
	assert_false(restored.can_undo(), "undo history is session-only")
	var next: EditResult = restored.tap_add("forward")
	assert_eq(next.block_id, "block_006", "numbering continues from the saved ids: block_001 to block_005 were used")
	var runner: ProgramRunner = _run(restored.get_program(), _m4_rules, _m4["layout"])
	assert_ne(runner.get_outcome(), SimOutcome.Result.NONE)


func test_a_saved_program_for_another_mission_is_not_loaded() -> void:
	var other := ProgramEditor.new(_mission_one_rules())
	other.tap_add("forward")
	var restored := ProgramEditor.new(_m4_rules)
	var report: ValidationReport = restored.load_from_dict(other.get_program().to_dict())
	assert_true(report.has_code(ProgramIssue.Code.MISSION_MISMATCH))
	assert_true(restored.is_empty())


func test_an_empty_editor_cannot_start_a_run() -> void:
	var ed := ProgramEditor.new(_m4_rules)
	assert_false(ed.is_runnable())
	var runner := ProgramRunner.new()
	var grid: WorldGrid = WorldGrid.parse(_m4["layout"]).grid
	assert_false(runner.load_run(grid, Heading.EAST, ed.get_program(), _m4_rules))
	assert_true(runner.get_report().has_code(ProgramIssue.Code.EMPTY_PROGRAM), "the UI can say 'add a block first'")


func test_everything_the_editor_exports_passes_the_runners_own_validation() -> void:
	# The editor and the runner validate independently; they must never disagree about a runnable program.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var grid: WorldGrid = WorldGrid.parse(_m4["layout"]).grid
	for round_index: int in 80:
		var ed := ProgramEditor.new(_m4_rules)
		for _op: int in 25:
			match rng.randi_range(0, 5):
				0, 1, 2:
					ed.tap_add(["forward", "turn_left", "turn_right", "repeat"][rng.randi_range(0, 3)])
				3:
					ed.select_top_level()
				4:
					ed.delete_selected()
				5:
					ed.undo()
		var runner := ProgramRunner.new()
		var accepted: bool = runner.load_run(grid, Heading.EAST, ed.get_program(), _m4_rules)
		assert_eq(accepted, ed.is_runnable(), "round %d: editor and runner agree" % round_index)
		if accepted:
			runner.start()
			assert_ne(runner.run_to_end(), SimOutcome.Result.NONE, "round %d: the run reaches a verdict" % round_index)
