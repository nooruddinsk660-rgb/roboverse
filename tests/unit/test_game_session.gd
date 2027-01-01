extends GutTest
## GameSession: the rules of play, without any screen.

var _session: GameSession = null
var _ids: Array[String] = []


func before_each() -> void:
	_session = GameSession.create_default()
	add_child_autofree(_session)
	_ids = _session.get_mission_ids()
	_session.open_mission(_ids[0])


func _finish_run() -> RunReport:
	var holder: Array = [null]
	_session.run_finished.connect(func(report: RunReport) -> void: holder[0] = report)
	_session.run()
	if _session.is_running():
		_session.get_driver().step_ticks(200000)
	return holder[0]


func _build(letters: String) -> void:
	for letter: String in letters:
		match letter:
			"F":
				_session.tap_add("forward")
			"L":
				_session.tap_add("turn_left")
			"R":
				_session.tap_add("turn_right")


func test_the_default_session_has_fifteen_missions() -> void:
	assert_eq(_ids.size(), 15)
	assert_eq(_session.get_mission().id, _ids[0])
	assert_eq(_session.get_mission_number(), 1)


func test_an_unknown_mission_is_refused() -> void:
	assert_false(_session.open_mission("nope"))
	assert_eq(_session.get_mission().id, _ids[0], "the open mission stays")


func test_opening_a_mission_gives_an_empty_program_and_fresh_state() -> void:
	_build("FF")
	_session.open_mission(_ids[1])
	assert_true(_session.get_editor().is_empty())
	assert_eq(_session.get_tracker().get_total_requests(), 0)
	assert_null(_session.get_last_report())
	assert_false(_session.is_running())


func test_every_mission_opens_with_its_own_rules() -> void:
	for id: String in _ids:
		assert_true(_session.open_mission(id))
		assert_eq(_session.get_editor().get_rules().mission_id, id)


func test_each_mission_gets_a_new_simulation() -> void:
	var first: SimKernel = _session.get_kernel()
	_session.open_mission(_ids[1])
	assert_ne(_session.get_kernel(), first)
	assert_null(_session.get_kernel().get_grid(), "nothing is loaded until Run")


func test_tapping_blocks_builds_the_program() -> void:
	_build("FFF")
	assert_eq(_session.get_editor().get_block_count(), 3)


func test_a_block_the_mission_does_not_allow_is_refused_kindly() -> void:
	var texts: Array = []
	_session.edit_refused.connect(func(text: String) -> void: texts.append(text))
	var result: EditResult = _session.tap_add("turn_left")
	assert_false(result.ok)
	assert_eq(texts, ["That block isn't ready for this mission yet."])


func test_a_full_program_says_so() -> void:
	var texts: Array = []
	_session.edit_refused.connect(func(text: String) -> void: texts.append(text))
	_build("FFFFFF")
	_session.tap_add("forward")
	assert_eq(texts, ["Pip's program is full! Take a block away first."])


func test_editing_signals_the_screen() -> void:
	watch_signals(_session)
	_session.tap_add("forward")
	assert_signal_emit_count(_session, "program_edited", 1)


func test_a_winning_run_is_reported_with_three_stars() -> void:
	_build("FFF")
	var report: RunReport = _finish_run()
	assert_not_null(report)
	assert_true(report.is_success())
	assert_eq(report.stars(), 3)
	assert_eq(report.lines.what, "Pip made it!")
	assert_eq(report.star_lines.size(), 3)
	assert_false(report.refused)


func test_a_winning_run_records_the_best_stars() -> void:
	_build("FFF")
	_finish_run()
	assert_eq(_session.get_best_stars(_ids[0]), 3)
	assert_eq(_session.get_best_mask(_ids[0]), MissionScore.ALL_STARS)
	assert_eq(_session.get_best_stars(_ids[1]), 0)


func test_a_worse_later_run_never_lowers_the_best_stars() -> void:
	_build("FFF")
	_finish_run()
	_session.reset_run()
	_session.clear_program()
	_build("FFFFF")
	var report: RunReport = _finish_run()
	assert_false(report.is_success())
	assert_eq(_session.get_best_stars(_ids[0]), 3)


func test_stars_combine_across_runs() -> void:
	# First run gets the goal and the bolt but is over par; a later tighter run gets par too.
	_session.open_mission(_ids[1])
	_build("FRFLFLR")  # 7 blocks, par is 5: goal and bolt only
	_finish_run()
	assert_eq(_session.get_best_stars(_ids[1]), 2)
	_session.reset_run()
	_session.clear_program()
	_build("FRFLF")
	_finish_run()
	assert_eq(_session.get_best_stars(_ids[1]), 3)


func test_a_bump_is_explained_kindly() -> void:
	_session.open_mission(_ids[1])
	_build("FF")
	var report: RunReport = _finish_run()
	assert_false(report.is_success())
	assert_eq(report.lines.what, "Pip bumped into a wall!")
	assert_eq(report.lines.which, "Instruction 2 tried to move Pip into a blocked tile.")
	assert_eq(report.lines.try_this, "Try a Turn Right before moving forward.")
	assert_ne(report.highlight_block_id, "")
	assert_eq(report.suggested_block_type, "turn_right")
	assert_eq(report.stars(), 0)


func test_an_empty_program_is_refused_without_a_run() -> void:
	var report: RunReport = _finish_run()
	assert_not_null(report)
	assert_true(report.refused)
	assert_eq(report.lines.what, "Pip needs some blocks first!")
	assert_false(_session.is_running())
	assert_eq(_session.get_best_stars(_ids[0]), 0)


func test_a_refused_program_is_not_a_failed_run_for_hints() -> void:
	for _i: int in 4:
		_finish_run()
	assert_false(_session.should_pulse())
	assert_eq(_session.get_tracker().get_failed_runs_since_hint(), 0)


func test_run_started_fires_for_a_real_run_only() -> void:
	watch_signals(_session)
	_session.run()
	assert_signal_not_emitted(_session, "run_started")
	_build("FFF")
	_session.run()
	assert_signal_emitted(_session, "run_started")
	assert_true(_session.is_running())


func test_editing_is_locked_while_running() -> void:
	_build("FF")
	_session.run()
	var before: int = _session.get_editor().get_block_count()
	var result: EditResult = _session.tap_add("forward")
	assert_true(result.ok)
	assert_false(result.changed)
	_session.clear_program()
	_session.undo()
	assert_eq(_session.get_editor().get_block_count(), before)


func test_running_twice_does_not_restart_the_run() -> void:
	_build("FFF")
	_session.run()
	_session.get_driver().step_ticks(10)
	var tick: int = _session.get_kernel().get_tick_count()
	_session.run()
	assert_eq(_session.get_kernel().get_tick_count(), tick)


func test_editing_after_a_run_puts_pip_back_at_the_start() -> void:
	_build("FFF")
	_finish_run()
	assert_ne(_session.get_kernel().get_grid_position(), _session.get_mission().grid.get_start())
	_session.undo()
	assert_eq(_session.get_kernel().get_grid_position(), _session.get_mission().grid.get_start())
	assert_null(_session.get_last_report())


func test_reset_puts_pip_back_and_clears_the_result() -> void:
	_build("FFF")
	_finish_run()
	watch_signals(_session)
	_session.reset_run()
	assert_eq(_session.get_kernel().get_grid_position(), _session.get_mission().grid.get_start())
	assert_null(_session.get_last_report())
	assert_signal_emitted(_session, "run_reset")


func test_the_same_program_can_be_run_again_after_a_reset() -> void:
	_build("FFF")
	_finish_run()
	_session.reset_run()
	var again: RunReport = _finish_run()
	assert_true(again.is_success())


func test_speed_changes_do_not_change_the_result() -> void:
	_build("FFF")
	_session.set_speed(SimDriver.SPEED_2X)
	assert_eq(_session.get_speed(), SimDriver.SPEED_2X)
	var report: RunReport = _finish_run()
	assert_true(report.is_success())
	assert_eq(report.stars(), 3)


func test_hints_follow_the_ladder_and_never_cost_stars() -> void:
	_session.open_mission(_ids[1])
	_build("FF")
	_finish_run()
	var first: Hint = _session.request_hint()
	var second: Hint = _session.request_hint()
	assert_eq(first.level, 1)
	assert_eq(second.level, 2)
	assert_eq(second.situation, Hint.Situation.BUMPED)
	assert_eq(second.action.block_id, _session.get_editor().get_program().blocks[1].id, "the second Forward is the one that bumped")
	_session.clear_program()
	_build("FRFLF")
	assert_eq(_finish_run().stars(), 3)


func test_a_hint_arrives_with_its_sentence() -> void:
	var received: Array = []
	_session.hint_given.connect(func(_hint: Hint, text: String) -> void: received.append(text))
	_build("FF")
	_finish_run()
	_session.request_hint()
	assert_eq(received.size(), 1)
	assert_ne(received[0], "")


func test_the_pulse_starts_after_three_failed_runs() -> void:
	_session.open_mission(_ids[1])
	_build("FF")
	for _i: int in 2:
		_finish_run()
		_session.reset_run()
	assert_false(_session.should_pulse())
	_finish_run()
	assert_true(_session.should_pulse())
	_session.request_hint()
	assert_false(_session.should_pulse())


func test_the_pulse_signal_fires_when_it_starts() -> void:
	_session.open_mission(_ids[1])
	_build("FF")
	watch_signals(_session)
	for _i: int in 3:
		_finish_run()
		_session.reset_run()
	assert_signal_emitted(_session, "pulse_changed")


func test_next_mission_moves_on_and_stops_at_the_end() -> void:
	assert_true(_session.has_next_mission())
	assert_true(_session.open_next_mission())
	assert_eq(_session.get_mission().id, _ids[1])
	_session.open_mission(_ids[14])
	assert_false(_session.has_next_mission())
	assert_false(_session.open_next_mission())
	assert_eq(_session.get_mission().id, _ids[14])


func test_every_mission_reference_solution_wins_with_three_stars_in_the_session() -> void:
	for id: String in _ids:
		_session.open_mission(id)
		var report: Array = [null]
		_session.run_finished.connect(func(value: RunReport) -> void: report[0] = value, CONNECT_ONE_SHOT)
		assert_eq(_session.get_editor().load_program(_session.get_mission().reference).is_valid(), true, id)
		_session.run()
		_session.get_driver().step_ticks(500000)
		assert_not_null(report[0], id)
		assert_eq((report[0] as RunReport).stars(), 3, id)
		assert_eq(_session.get_best_stars(id), 3, id)


func test_mission_texts_are_available() -> void:
	assert_eq(_session.mission_text("name"), "Wake Up, Pip")
	assert_eq(_session.mission_text("task"), "Make Pip drive forward 3 tiles.")
	assert_eq(_session.block_name("forward"), "Move Forward")


func test_star_lines_can_be_asked_for_before_a_run() -> void:
	var lines: Array[Dictionary] = _session.star_lines_for(null)
	assert_eq(lines.size(), 3)
	assert_false(lines[0]["earned"])


func test_an_unset_up_session_reports_safely() -> void:
	var bare := GameSession.new()
	add_child_autofree(bare)
	assert_false(bare.is_running())
	assert_false(bare.should_pulse())
	assert_null(bare.get_kernel())
	assert_eq(bare.get_speed(), SimDriver.SPEED_1X)
	assert_eq(bare.mission_text("name"), "")
